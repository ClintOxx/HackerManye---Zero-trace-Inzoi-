"""caz_tailor_opus.py — Claude Opus alternate CAZ tailoring toolkit for Zero Trace (Blender 4.5).

Shared by build_gear_e_edgerunner_opus.py and build_outfit_c_acid_opus.py.
Builds on (read-only) caz_tailor.py / inzoi_blender_utils.py and adds:

  * Decimate-first body proxy -> razor bisect cuts -> largest-island cleanup
  * "Drape + push-out" conforming: heavy Laplacian smoothing removes anatomical muscle relief,
    then a BVH push-out guarantees a minimum clearance above Male_Body_Onemesh (0 penetrating verts)
  * Boundary re-projection onto their cut planes so hems / cuffs / plackets stay razor straight
  * Surface-conformed patch builder (pockets, flaps, emblems sit flush on the real garment surface)
  * WYSIWYG texel density: tiling is baked into the mesh UVs (NOT into a shader Mapping node),
    so the in-game MI_Char_Standard result matches the Blender preview 1:1
  * DirectX (-Y) normal maps, with a green-flip node in the Blender preview material
  * Studio QA renderer: AgX, softbox reflection world (metals read as metal), 3 sun rig, bloom
  * Penetration QA metric (garment verts inside the body)
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Callable, Iterable, Optional

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

import caz_tailor as ct
import inzoi_blender_utils as iz

ASSETS = Path(r"H:\Documents\Modding Dev\ZeroTrace\assets")
CAZ_DIR = ASSETS / "caz"
TEX_ROOT = ASSETS / "textures" / "caz"
EXPORTS = ASSETS / "exports" / "caz"
RENDERS = ASSETS / "renders" / "caz"
for _d in (CAZ_DIR, TEX_ROOT, EXPORTS, RENDERS):
    _d.mkdir(parents=True, exist_ok=True)

ZOI = ct.ZOI
UP = Vector((0.0, 0.0, 1.0))


def arm_pts(sgn: float) -> tuple[Vector, Vector, Vector]:
    """Upper-arm, elbow and wrist joint positions for side sgn (+1 = Zoi left / +X)."""
    ua, la, ha = ZOI["upperarm_l"], ZOI["lowerarm_l"], ZOI["hand_l"]
    return (Vector((sgn * ua.x, ua.y, ua.z)), Vector((sgn * la.x, la.y, la.z)), Vector((sgn * ha.x, ha.y, ha.z)))


# ===========================================================================
# Texture synthesis (numpy only)
# ===========================================================================
def tile_noise(size: int, freq: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    g = rng.random((freq, freq), dtype=np.float32)
    p = np.pad(g, ((0, 1), (0, 1)), mode="wrap")
    ys = np.linspace(0, freq, size, endpoint=False)
    y0 = np.floor(ys).astype(int)
    f = ys - y0
    f = f * f * (3 - 2 * f)
    fy, fx = f[:, None], f[None, :]
    a = p[y0[:, None], y0[None, :]]
    b = p[y0[:, None], (y0 + 1)[None, :]]
    c = p[(y0 + 1)[:, None], y0[None, :]]
    d = p[(y0 + 1)[:, None], (y0 + 1)[None, :]]
    return ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy).astype(np.float32)


def fbm(size: int, base_freq: int, octaves: int, seed: int, gain: float = 0.5) -> np.ndarray:
    out = np.zeros((size, size), np.float32)
    amp, tot, freq = 1.0, 0.0, base_freq
    for o in range(octaves):
        out += amp * tile_noise(size, min(freq, size), seed + 31 * o)
        tot += amp
        amp *= gain
        freq *= 2
    return out / tot


def blur(a: np.ndarray, passes: int = 1) -> np.ndarray:
    for _ in range(passes):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5.0
    return a


def voronoi_facets(size: int, cells: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """Tileable jittered-grid Voronoi. Returns (faceted height, crease mask) — crumpled foil / crinkle nylon."""
    rng = np.random.default_rng(seed)
    jit = rng.random((cells, cells, 2), dtype=np.float32) * 0.8 + 0.1
    slope = (rng.random((cells, cells, 2), dtype=np.float32) - 0.5) * 2.0
    base = rng.random((cells, cells), dtype=np.float32)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) * (cells / size)
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1 = np.full((size, size), 1e9, np.float32)
    f2 = np.full((size, size), 1e9, np.float32)
    h = np.zeros((size, size), np.float32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            nx, ny = cx + dx, cy + dy
            mx, my = nx % cells, ny % cells
            px = nx + jit[my, mx, 0]
            py = ny + jit[my, mx, 1]
            d = np.sqrt((x - px) ** 2 + (y - py) ** 2)
            hv = base[my, mx] * 0.35 + slope[my, mx, 0] * (x - px) * 0.5 + slope[my, mx, 1] * (y - py) * 0.5
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            h = np.where(closer, hv, h)
            f1 = np.where(closer, d, f1)
    crease = np.clip(1.0 - (f2 - f1) / 0.12, 0.0, 1.0)
    return h, crease


def height_to_normal_dx(h: np.ndarray, strength: float) -> np.ndarray:
    """DirectX (-Y / green-down) tangent-space normal map from a top-down height image."""
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    drow = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    nx, ny, nz = -dx, -drow, np.ones_like(h)  # DirectX: green = -dh/drow  (OpenGL would be +dh/drow)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    return (np.stack([nx * inv, ny * inv, nz * inv], -1) * 127.5 + 127.5).clip(0, 255).astype(np.uint8)


def _u8(a) -> np.ndarray:
    return np.clip(np.asarray(a, np.float32) * 255.0 + 0.5, 0, 255).astype(np.uint8)


def save_pack(
    out_dir: Path,
    prefix: str,
    albedo: np.ndarray,
    height: np.ndarray,
    rough,
    metal,
    ao=None,
    mask=(1.0, 0.0, 0.0),
    n_strength: float = 2.0,
    alpha: int = 166,
) -> dict[str, Path]:
    """Write the official CAZ MI_Char_Standard set: _D.tga (RGBA, A=0.65 tint base), _N.png (DX), _ARM.png, _M.png."""
    out_dir.mkdir(parents=True, exist_ok=True)
    s = height.shape[0]
    full = lambda v: np.full((s, s), v, np.float32) if np.isscalar(v) else np.asarray(v, np.float32)
    a = np.full((s, s), alpha, np.uint8)
    d = np.concatenate([_u8(albedo), a[..., None]], -1)
    ao_a = full(1.0) if ao is None else full(ao)
    arm = np.stack([_u8(ao_a), _u8(full(rough)), _u8(full(metal))], -1)
    if isinstance(mask, tuple):
        m = np.zeros((s, s, 3), np.uint8)
        m[...] = _u8(np.array(mask, np.float32))
    else:
        m = _u8(mask)
    return {
        "D": ct._save_np_image(d, out_dir / f"T_{prefix}_D.tga"),
        "N": ct._save_np_image(height_to_normal_dx(height, n_strength), out_dir / f"T_{prefix}_N.png"),
        "ARM": ct._save_np_image(arm, out_dir / f"T_{prefix}_ARM.png"),
        "M": ct._save_np_image(m, out_dir / f"T_{prefix}_M.png"),
    }


# ===========================================================================
# Materials (UV scale = 1 in shader; tiling lives in mesh UVs => WYSIWYG in-game)
# ===========================================================================
def make_mat(
    name: str,
    pack: dict[str, Path],
    n_strength: float = 1.0,
    emission_from_d: float = 0.0,
    emission_color: Optional[tuple] = None,
    emission_strength: float = 0.0,
    spec_tint: float = 0.0,
    coat: float = 0.0,
) -> bpy.types.Material:
    old = bpy.data.materials.get(name)
    if old is not None:
        bpy.data.materials.remove(old)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (700, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (380, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    uvn = nt.nodes.new("ShaderNodeUVMap")
    uvn.uv_map = "UVMap"
    uvn.location = (-900, 0)

    def _img(path: Path, color: bool, loc):
        img = bpy.data.images.load(str(path), check_existing=True)
        img.reload()
        img.colorspace_settings.name = "sRGB" if color else "Non-Color"
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        t.location = loc
        nt.links.new(uvn.outputs["UV"], t.inputs["Vector"])
        return t

    td = _img(pack["D"], True, (-500, 300))
    nt.links.new(td.outputs["Color"], bsdf.inputs["Base Color"])
    ta = _img(pack["ARM"], False, (-500, 0))
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-200, 0)
    nt.links.new(ta.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    tn = _img(pack["N"], False, (-500, -320))
    # DirectX -> OpenGL green flip for the Blender preview only (texture on disk stays DirectX for UE5)
    sepn = nt.nodes.new("ShaderNodeSeparateColor")
    sepn.location = (-220, -320)
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    inv.location = (-40, -380)
    comb = nt.nodes.new("ShaderNodeCombineColor")
    comb.location = (120, -320)
    nt.links.new(tn.outputs["Color"], sepn.inputs["Color"])
    nt.links.new(sepn.outputs["Red"], comb.inputs["Red"])
    nt.links.new(sepn.outputs["Green"], inv.inputs[1])
    nt.links.new(inv.outputs["Value"], comb.inputs["Green"])
    nt.links.new(sepn.outputs["Blue"], comb.inputs["Blue"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (260, -320)
    nm.inputs["Strength"].default_value = n_strength
    nt.links.new(comb.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emission_from_d > 0.0:
        nt.links.new(td.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_from_d
    elif emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.18
    if spec_tint > 0.0 and "Specular Tint" in bsdf.inputs:
        try:
            bsdf.inputs["Specular Tint"].default_value = (1.0, 1.0, 1.0, 1.0)
        except Exception:
            pass
    return mat


def flat_mat(name: str, color, metallic=0.0, roughness=0.5, emission=None, strength=0.0, coat=0.0) -> bpy.types.Material:
    old = bpy.data.materials.get(name)
    if old is not None:
        bpy.data.materials.remove(old)
    m = iz.make_pbr_material(name, base_color=color, metallic=metallic, roughness=roughness, emission_color=emission, emission_strength=strength)
    b = m.node_tree.nodes.get("Principled BSDF")
    if coat > 0.0 and b is not None and "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    return m


# ===========================================================================
# BMesh / geometry helpers
# ===========================================================================
def body_bvh(body: bpy.types.Object) -> BVHTree:
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.transform(body.matrix_world)
    bm.normal_update()
    t = BVHTree.FromBMesh(bm)
    bm.free()
    return t


def decimated_body_bmesh(body: bpy.types.Object, ratio: float = 0.55) -> bmesh.types.BMesh:
    """World-space bmesh copy of the body, decimated BEFORE any cut (so all later bisect edges stay razor clean)."""
    tmp = body.copy()
    tmp.data = body.data.copy()
    tmp.modifiers.clear()
    bpy.context.scene.collection.objects.link(tmp)
    if 0.05 < ratio < 0.99:
        dec = tmp.modifiers.new("Dec", "DECIMATE")
        dec.ratio = ratio
        dec.use_collapse_triangulate = False
    dg = bpy.context.evaluated_depsgraph_get()
    ev = tmp.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.transform(tmp.matrix_world)
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.meshes.remove(me)
    bm.normal_update()
    return bm


def bisect_all(bm, co: Vector, no: Vector, clear_inner=False, clear_outer=False) -> None:
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=no.normalized(), dist=0.0005, clear_inner=clear_inner, clear_outer=clear_outer)


def bisect_subset(bm, pred: Callable[[Vector], bool], co: Vector, no: Vector, clear_inner=False, clear_outer=False) -> None:
    vs = {v for v in bm.verts if pred(v.co)}
    if not vs:
        return
    faces = [f for f in bm.faces if any(v in vs for v in f.verts)]
    edges = [e for e in bm.edges if any(v in vs for v in e.verts)]
    bmesh.ops.bisect_plane(bm, geom=list(vs) + edges + faces, plane_co=co, plane_no=no.normalized(), dist=0.0005, clear_inner=clear_inner, clear_outer=clear_outer)


def keep_largest_island(bm) -> None:
    seen: set = set()
    islands = []
    for f in bm.faces:
        if f in seen:
            continue
        stack, isl = [f], []
        seen.add(f)
        while stack:
            c = stack.pop()
            isl.append(c)
            for e in c.edges:
                for nf in e.link_faces:
                    if nf not in seen:
                        seen.add(nf)
                        stack.append(nf)
        islands.append(isl)
    if len(islands) <= 1:
        return
    islands.sort(key=len, reverse=True)
    kill = [f for isl in islands[1:] for f in isl]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")


def snap_boundary(bm, planes: list[tuple[Vector, Vector]], tol: float = 3.0) -> None:
    """Re-project open boundary verts onto the cut plane they belong to (razor-straight hems/cuffs/plackets)."""
    for v in bm.verts:
        if not v.is_boundary:
            continue
        best = None
        for co, no in planes:
            d = (v.co - co).dot(no)
            if abs(d) < tol and (best is None or abs(d) < abs(best[0])):
                best = (d, no)
        if best is not None:
            v.co -= best[1] * best[0]


def push_out(bm, bvh: BVHTree, clear_fn: Callable[[Vector], float], verts=None) -> int:
    moved = 0
    for v in (verts if verts is not None else bm.verts):
        loc, nrm, _, _ = bvh.find_nearest(v.co)
        if loc is None:
            continue
        d = (v.co - loc).dot(nrm)
        c = clear_fn(v.co)
        if d < c:
            v.co += nrm * (c - d)
            moved += 1
    return moved


def drape(
    bm,
    bvh: BVHTree,
    offset_fn: Callable[[Vector, Vector], float],
    clear_fn: Callable[[Vector], float],
    planes: list[tuple[Vector, Vector]],
    smooth_iters: int = 16,
    relax_iters: int = 3,
) -> None:
    """Smooth away muscle relief, inflate, then iterate (relax -> push-out) for a clean, never-clipping drape."""
    for i in range(smooth_iters):
        bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        if i % 4 == 3:
            snap_boundary(bm, planes)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset_fn(v.co, v.normal)
    push_out(bm, bvh, clear_fn)
    for _ in range(relax_iters):
        bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=0.35, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        snap_boundary(bm, planes)
        push_out(bm, bvh, clear_fn)
    bm.normal_update()


def resample(pts: list[Vector], n: int, closed: bool = False) -> list[Vector]:
    P = list(pts) + ([pts[0]] if closed else [])
    seg = [(P[i + 1] - P[i]).length for i in range(len(P) - 1)]
    total = sum(seg)
    if total < 1e-6:
        return [P[0].copy() for _ in range(n)]
    out = []
    count = n if closed else n - 1
    for k in range(n):
        target = total * k / count
        acc = 0.0
        for i, L in enumerate(seg):
            if acc + L >= target or i == len(seg) - 1:
                t = 0.0 if L < 1e-9 else (target - acc) / L
                out.append(P[i].lerp(P[i + 1], min(max(t, 0.0), 1.0)))
                break
            acc += L
    return out


def chain_smooth(pts: list[Vector], iters: int = 2, closed: bool = False) -> list[Vector]:
    for _ in range(iters):
        n = len(pts)
        sm = []
        for i in range(n):
            if not closed and (i == 0 or i == n - 1):
                sm.append(pts[i].copy())
                continue
            sm.append((pts[(i - 1) % n] + pts[i] * 2.0 + pts[(i + 1) % n]) * 0.25)
        pts = sm
    return pts


def _walk_chains(edges) -> list[tuple[list, bool]]:
    adj: dict = {}
    for e in edges:
        a, b = e.verts
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    used: set = set()
    chains = []
    starts = [v for v, n in adj.items() if len(n) != 2] + list(adj.keys())
    for s in starts:
        for nb in adj[s]:
            k = frozenset((s, nb))
            if k in used:
                continue
            used.add(k)
            ch = [s, nb]
            cur = nb
            while True:
                nxt = None
                for c in adj[cur]:
                    kk = frozenset((cur, c))
                    if kk not in used:
                        used.add(kk)
                        nxt = c
                        break
                if nxt is None:
                    break
                ch.append(nxt)
                cur = nxt
            closed = len(ch) > 3 and ch[0] == ch[-1]
            if closed:
                ch = ch[:-1]
            if len(ch) >= 3:
                chains.append((ch, closed))
    return chains


def boundary_chains(bm, pred, lift: float = 0.0) -> list[tuple[list[Vector], bool]]:
    bm.normal_update()
    edges = [e for e in bm.edges if e.is_boundary and pred(e.verts[0].co) and pred(e.verts[1].co)]
    return [([v.co + v.normal * lift for v in ch], cl) for ch, cl in _walk_chains(edges)]


def seam_chains(bm, pred, lift: float = 0.15, mats: Optional[set] = None) -> list[tuple[list[Vector], bool]]:
    bm.normal_update()
    edges = []
    for e in bm.edges:
        if len(e.link_faces) != 2:
            continue
        m0, m1 = e.link_faces[0].material_index, e.link_faces[1].material_index
        if m0 == m1:
            continue
        if mats is not None and not ({m0, m1} & mats):
            continue
        if pred(e.verts[0].co) and pred(e.verts[1].co):
            edges.append(e)
    return [([v.co + v.normal * lift for v in ch], cl) for ch, cl in _walk_chains(edges)]


def finish(bm, name: str, mats, col, smooth_angle: float = 60.0, bevel: float = 0.0) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0 and bm.edges:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    col.objects.link(o)
    for m in (mats if isinstance(mats, (list, tuple)) else [mats]):
        o.data.materials.append(m)
    iz.set_smooth_by_angle(o, smooth_angle)
    return o


def tube(name, pts, r, mat, col, segs=10, closed=False, flat: float = 1.0, up_hint: Optional[Callable[[Vector], Vector]] = None, caps=True) -> bpy.types.Object:
    """Swept tube along pts. flat<1 squashes the profile (flat piping / welt); up_hint gives the squash axis."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    n = len(pts)
    rings = []
    acc = [0.0]
    for i in range(1, n):
        acc.append(acc[-1] + (pts[i] - pts[i - 1]).length)
    for i, p in enumerate(pts):
        pp = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
        pn = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
        t = (pn - pp)
        t = t.normalized() if t.length > 1e-8 else Vector((0, 0, 1))
        ref = up_hint(p) if up_hint else (Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0)))
        u = t.cross(ref)
        if u.length < 1e-6:
            u = t.cross(Vector((1, 0, 0)))
        u.normalize()
        v = t.cross(u).normalized()
        rings.append([bm.verts.new(p + u * (math.cos(a) * r) + v * (math.sin(a) * r * flat)) for a in [2 * math.pi * k / segs for k in range(segs)]])
    total = acc[-1] if acc[-1] > 0 else 1.0
    cnt = n if closed else n - 1
    for i in range(cnt):
        r0, r1 = rings[i], rings[(i + 1) % n]
        v0 = acc[i] / (2 * math.pi * r * 2.0)
        v1 = (acc[(i + 1) % n] if (i + 1) < n else total) / (2 * math.pi * r * 2.0)
        for k in range(segs):
            kn = (k + 1) % segs
            f = bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
            for lp, uv in zip(f.loops, [(k / segs, v0), ((k + 1) / segs, v0), ((k + 1) / segs, v1), (k / segs, v1)]):
                lp[uvl].uv = uv
    if caps and not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    return finish(bm, name, mat, col, smooth_angle=70.0)


def ribbon(name, pts, normals, width, thick, mat, col, tile_cm: float = 6.0) -> bpy.types.Object:
    """Flat strap/webbing: lies with its face along `normals` (outward), width across, thickness along normal."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    n = len(pts)
    rows = []
    acc = 0.0
    vcoords = []
    for i, p in enumerate(pts):
        if i > 0:
            acc += (pts[i] - pts[i - 1]).length
        vcoords.append(acc / tile_cm)
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        nn = normals[i].normalized()
        s = t.cross(nn).normalized()
        hw, ht = width * 0.5, thick * 0.5
        rows.append([bm.verts.new(p - s * hw - nn * ht), bm.verts.new(p + s * hw - nn * ht), bm.verts.new(p + s * hw + nn * ht), bm.verts.new(p - s * hw + nn * ht)])
    us = [0.0, width / tile_cm, width / tile_cm + thick / tile_cm, 2 * width / tile_cm + thick / tile_cm]
    for i in range(n - 1):
        for k in range(4):
            kn = (k + 1) % 4
            f = bm.faces.new([rows[i][k], rows[i][kn], rows[i + 1][kn], rows[i + 1][k]])
            uk = us[k]
            ukn = us[kn] if kn else us[-1] + thick / tile_cm
            for lp, uv in zip(f.loops, [(uk, vcoords[i]), (ukn, vcoords[i]), (ukn, vcoords[i + 1]), (uk, vcoords[i + 1])]):
                lp[uvl].uv = uv
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    return finish(bm, name, mat, col, smooth_angle=40.0)


def box(name, size, loc, mat, col, rot=(0, 0, 0), bevel=0.2, matrix: Optional[Matrix] = None) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    M = matrix if matrix is not None else Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return finish(bm, name, mat, col, smooth_angle=40.0)


def cylinder(name, r, depth, matrix: Matrix, mat, col, segs=16, bevel=0.0) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=depth)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6], offset=bevel, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
    return finish(bm, name, mat, col, smooth_angle=50.0)


def frame_from(origin: Vector, normal: Vector, up: Vector = UP) -> Matrix:
    """4x4 matrix: local Z = normal, local Y ~ up, at origin."""
    z = normal.normalized()
    x = up.cross(z)
    if x.length < 1e-6:
        x = Vector((1, 0, 0))
    x.normalize()
    y = z.cross(x).normalized()
    M = Matrix((x, y, z)).transposed().to_4x4()
    M.translation = origin
    return M


def surface_patch(
    name: str,
    bvh: BVHTree,
    center: Vector,
    u_axis: Vector,
    v_axis: Vector,
    ray_dir: Vector,
    w: float,
    h: float,
    mat,
    col,
    offset: float = 0.25,
    thick: float = 0.3,
    nu: int = 10,
    nv: int = 8,
    corner: float = 0.0,
    taper_bottom: float = 0.0,
    tile_cm: float = 0.0,
    bevel: float = 0.0,
    puff: float = 0.0,
) -> Optional[bpy.types.Object]:
    """Grid ray-cast onto the garment so pockets/flaps/emblems hug the exact garment surface (0 gaps, 0 floating)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rd = ray_dir.normalized()
    grid = []
    for j in range(nv + 1):
        row = []
        b = (j / nv - 0.5) * h
        for i in range(nu + 1):
            fu = i / nu - 0.5
            wscale = 1.0 - taper_bottom * (1.0 - j / nv)
            a = fu * w * wscale
            # rounded-corner superellipse pull-in
            if corner > 0.0:
                cu, cv = abs(fu) * 2.0, abs(j / nv - 0.5) * 2.0
                if cu > 1 - corner and cv > 1 - corner:
                    k = ((cu - (1 - corner)) ** 2 + (cv - (1 - corner)) ** 2) ** 0.5 / corner
                    if k > 1.0:
                        s = 1.0 / k
                        a = (math.copysign(1 - corner + (cu - (1 - corner)) * s, fu)) * 0.5 * w * wscale
                        b = (math.copysign(1 - corner + (cv - (1 - corner)) * s, j / nv - 0.5)) * 0.5 * h
            p = center + u_axis * a + v_axis * b
            loc, nrm, _, _ = bvh.ray_cast(p - rd * 25.0, rd, 60.0)
            if loc is None:
                bm.free()
                return None
            bulge = puff * math.sin(math.pi * i / nu) * math.sin(math.pi * j / nv)
            row.append(bm.verts.new(loc + nrm * (offset + bulge)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            f = bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
            tc = tile_cm if tile_cm > 0 else max(w, h)
            for lp, (ii, jj) in zip(f.loops, [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]):
                lp[uvl].uv = ((ii / nu) * w / tc, (jj / nv) * h / tc)
    bm.normal_update()
    # orient outward (against the ray)
    if sum(f.normal.dot(-rd) for f in bm.faces) < 0:
        for f in bm.faces:
            f.normal_flip()
    if thick > 0:
        res = bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=-thick)
    o = finish(bm, name, mat, col, smooth_angle=45.0)
    if bevel > 0:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bv.limit_method = "ANGLE"
        bv.angle_limit = math.radians(50)
        apply_mods(o)
    return o


def apply_mods(o: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def solidify(o: bpy.types.Object, thickness: float, offset: float, mat_offset: int = 0, rim: bool = True, clamp_to: Optional[int] = None) -> None:
    s = o.modifiers.new("Solidify", "SOLIDIFY")
    s.thickness = thickness
    s.offset = offset
    s.use_even_offset = False
    s.use_rim = rim
    s.material_offset = mat_offset
    s.material_offset_rim = mat_offset
    apply_mods(o)
    if clamp_to is not None:
        for p in o.data.polygons:
            if p.material_index > clamp_to:
                p.material_index = clamp_to


# ===========================================================================
# UVs: custom projections + density-normalised smart projection
# ===========================================================================
def uv_fix_wrap(bm, uvl, faces, period: float) -> None:
    """Fix the atan2 seam: faces straddling the wrap get their low-u loops shifted by one period."""
    for f in faces:
        us = [lp[uvl].uv.x for lp in f.loops]
        if max(us) - min(us) > period * 0.5:
            for lp in f.loops:
                if lp[uvl].uv.x < period * 0.5:
                    lp[uvl].uv.x += period


def smart_uv_density(obj: bpy.types.Object, mat_names: set, tile_cm: dict) -> None:
    """Smart-project faces whose material is in mat_names, then scale each material's UVs to a world-space repeat."""
    me = obj.data
    idx_names = {i: (m.name if m else "") for i, m in enumerate(me.materials)}
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in me.polygons:
        p.select = idx_names[p.material_index] in mat_names
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.context.tool_settings.mesh_select_mode = (False, False, True)
    bpy.ops.uv.smart_project(angle_limit=math.radians(62.0), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = me.uv_layers.active.data
    co = me.vertices
    for mname in mat_names:
        polys = [p for p in me.polygons if idx_names[p.material_index] == mname]
        if not polys:
            continue
        a3, auv = 0.0, 0.0
        for p in polys:
            a3 += p.area
            l = list(p.loop_indices)
            pts = [uv[i].uv for i in l]
            s = 0.0
            for k in range(len(pts)):
                x0, y0 = pts[k]
                x1, y1 = pts[(k + 1) % len(pts)]
                s += x0 * y1 - x1 * y0
            auv += abs(s) * 0.5
        if a3 <= 0 or auv <= 0:
            continue
        k_now = math.sqrt(auv / a3)  # uv units per cm
        scale = (1.0 / tile_cm.get(mname, 30.0)) / k_now
        for p in polys:
            for i in p.loop_indices:
                uv[i].uv = uv[i].uv * scale


# ===========================================================================
# Rig / export helpers
# ===========================================================================
def join(parts: list[bpy.types.Object], name: str) -> bpy.types.Object:
    parts = [p for p in parts if p is not None]
    for p in parts:
        if len(p.data.uv_layers) == 0:
            p.data.uv_layers.new(name="UVMap")
        else:
            p.data.uv_layers[0].name = "UVMap"
            while len(p.data.uv_layers) > 1:
                p.data.uv_layers.remove(p.data.uv_layers[-1])
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    iz.apply_transforms([o], location=False, rotation=True, scale=True)
    return o


def rig_and_export(obj, body, arm, fbx_path: Path, restrict: Optional[Callable[[Vector], bool]] = None, allowed_prefix=("spine_", "neck_01", "clavicle_")) -> None:
    """Transfer SK_Base weights; optionally strip head/neck_02 influence from verts matching `restrict` (stand-up collars)."""
    iz.transfer_caz_weights(obj, body, arm)
    if restrict is not None:
        names = {g.index: g.name for g in obj.vertex_groups}
        for v in obj.data.vertices:
            if not restrict(v.co):
                continue
            keep = [(g.group, g.weight) for g in v.groups if names[g.group].startswith(allowed_prefix)]
            tot = sum(w for _, w in keep)
            for g in list(v.groups):
                obj.vertex_groups[g.group].remove([v.index])
            if tot < 1e-4:
                gname = "neck_01"
                vg = obj.vertex_groups.get(gname) or obj.vertex_groups.new(name=gname)
                vg.add([v.index], 1.0, "REPLACE")
            else:
                for gi, w in keep:
                    obj.vertex_groups[gi].add([v.index], w / tot, "REPLACE")
    prev = arm.hide_viewport
    arm.hide_viewport = False
    iz.export_caz_fbx(arm, [obj], fbx_path)
    arm.hide_viewport = prev


def penetration_report(obj: bpy.types.Object, bvh: BVHTree, tol: float = 0.05) -> tuple[int, int]:
    """Count garment verts that sit INSIDE the body (signed distance < -tol)."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    mw = obj.matrix_world
    bad = 0
    for v in me.vertices:
        p = mw @ v.co
        loc, nrm, _, _ = bvh.find_nearest(p)
        if loc is not None and (p - loc).dot(nrm) < -tol:
            bad += 1
    n = len(me.vertices)
    ev.to_mesh_clear()
    return bad, n


def tri_count(obj: bpy.types.Object) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


# ===========================================================================
# Studio QA renderer
# ===========================================================================
def _studio_world() -> None:
    sc = bpy.context.scene
    w = bpy.data.worlds.get("ZT_Opus_StudioWorld") or bpy.data.worlds.new("ZT_Opus_StudioWorld")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    # Reflection environment: soft overhead softbox gradient (metals & satin read correctly)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = 0.30, (0.020, 0.022, 0.028, 1.0)
    el[1].position, el[1].color = 0.95, (0.85, 0.88, 0.95, 1.0)
    mid = el.new(0.55)
    mid.color = (0.16, 0.17, 0.20, 1.0)
    bg_env = nt.nodes.new("ShaderNodeBackground")
    bg_env.inputs["Strength"].default_value = 0.9
    nt.links.new(ramp.outputs["Color"], bg_env.inputs["Color"])
    # Camera sees a deep studio backdrop
    bg_cam = nt.nodes.new("ShaderNodeBackground")
    bg_cam.inputs["Color"].default_value = (0.030, 0.034, 0.044, 1.0)
    bg_cam.inputs["Strength"].default_value = 1.0
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(bg_env.outputs["Background"], mix.inputs[1])
    nt.links.new(bg_cam.outputs["Background"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])


def _setup_look() -> None:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    try:
        sc.view_settings.view_transform = "AgX"
        for look in ("AgX - Punchy", "Punchy"):
            try:
                sc.view_settings.look = look
                break
            except Exception:
                continue
    except Exception:
        pass
    sc.view_settings.exposure = 0.0
    ee = sc.eevee
    for attr, val in (("use_raytracing", True), ("use_shadows", True), ("taa_render_samples", 48), ("use_gtao", True), ("shadow_ray_count", 2), ("shadow_step_count", 8)):
        if hasattr(ee, attr):
            try:
                setattr(ee, attr, val)
            except Exception:
                pass
    # Bloom via compositor glare so emissive neon/holo reads like in-engine
    try:
        sc.use_nodes = True
        nt = sc.node_tree
        nt.nodes.clear()
        rl = nt.nodes.new("CompositorNodeRLayers")
        comp = nt.nodes.new("CompositorNodeComposite")
        gl = nt.nodes.new("CompositorNodeGlare")
        for attr, val in (("glare_type", "BLOOM"), ("quality", "HIGH"), ("threshold", 1.0), ("size", 7), ("mix", -0.55)):
            if hasattr(gl, attr):
                try:
                    setattr(gl, attr, val)
                except Exception:
                    pass
        for sock, val in (("Threshold", 1.0), ("Strength", 0.45), ("Size", 0.6)):
            if sock in gl.inputs:
                try:
                    gl.inputs[sock].default_value = val
                except Exception:
                    pass
        nt.links.new(rl.outputs["Image"], gl.inputs["Image"])
        nt.links.new(gl.outputs["Image"], comp.inputs["Image"])
        sc.render.use_compositing = True
    except Exception as exc:  # compositor optional
        print("glare setup skipped:", exc)


def render_studio(path: Path, objs: Iterable[bpy.types.Object], res=(900, 900), az: float = -20.0, el: float = 6.0, dist_mult: float = 2.2, center: Optional[Vector] = None, radius: Optional[float] = None, lens: float = 50.0) -> Path:
    sc = bpy.context.scene
    path = Path(path)
    objs = [o for o in objs if o is not None and o.type == "MESH"]
    bpy.context.view_layer.update()
    cs = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)))
    mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
    c0 = center if center is not None else (mn + mx) * 0.5
    rad = radius if radius is not None else max((mx - mn).length * 0.5, 10.0)
    _studio_world()
    _setup_look()
    temp = []
    cam_d = bpy.data.cameras.new("_OpusCam")
    cam_d.lens = lens
    cam_d.clip_start = 1.0
    cam_d.clip_end = 100000.0
    cam = bpy.data.objects.new("_OpusCam", cam_d)
    sc.collection.objects.link(cam)
    temp.append(cam)
    a, e = math.radians(az), math.radians(el)
    d = rad * dist_mult
    cam.location = c0 + Vector((d * math.cos(e) * math.sin(a), -d * math.cos(e) * math.cos(a), d * math.sin(e)))
    cam.rotation_euler = (c0 - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    rig = [
        ("_OpusKey", az + 38.0, 42.0, 3.6, (1.0, 0.97, 0.93), 6.0),
        ("_OpusFill", az - 62.0, 14.0, 1.15, (0.80, 0.90, 1.0), 14.0),
        ("_OpusRim", az + 165.0, 28.0, 2.8, (0.90, 0.97, 1.0), 4.0),
        ("_OpusRim2", az - 150.0, 20.0, 1.4, (1.0, 0.92, 0.85), 8.0),
    ]
    for nm, laz, lel, en, colr, ang in rig:
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = en
        ld.color = colr
        ld.angle = math.radians(ang)
        lo = bpy.data.objects.new(nm, ld)
        la, le = math.radians(laz), math.radians(lel)
        pos = c0 + Vector((math.cos(le) * math.sin(la), -math.cos(le) * math.cos(la), math.sin(le))) * 100.0
        lo.location = pos
        lo.rotation_euler = (c0 - pos).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(lo)
        temp.append(lo)
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.film_transparent = False
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    for t in temp:
        data = t.data
        bpy.data.objects.remove(t, do_unlink=True)
        if isinstance(data, bpy.types.Camera):
            bpy.data.cameras.remove(data)
        elif isinstance(data, bpy.types.Light):
            bpy.data.lights.remove(data)
    return path


def render_sheet(objs, out_path: Path, center: Vector, radius: float, res=(640, 1024), dist_mult: float = 2.35) -> Path:
    tf = out_path.with_name(out_path.stem + "_tmpF.png")
    tb = out_path.with_name(out_path.stem + "_tmpB.png")
    render_studio(tf, objs, res=res, az=-16.0, el=5.0, dist_mult=dist_mult, center=center, radius=radius)
    render_studio(tb, objs, res=res, az=164.0, el=5.0, dist_mult=dist_mult, center=center, radius=radius)
    a = bpy.data.images.load(str(tf), check_existing=False)
    b = bpy.data.images.load(str(tb), check_existing=False)
    w, h = a.size
    pa = np.array(a.pixels[:], np.float32).reshape(h, w, 4)
    pb = np.array(b.pixels[:], np.float32).reshape(h, w, 4)
    comb = np.concatenate([pa, pb], 1)
    img = bpy.data.images.new(f"_sheet_{out_path.stem}", w * 2, h, alpha=False)
    img.pixels.foreach_set(comb.ravel())
    img.filepath_raw = str(out_path)
    img.file_format = "PNG"
    img.save()
    for im in (a, b, img):
        bpy.data.images.remove(im)
    tf.unlink(missing_ok=True)
    tb.unlink(missing_ok=True)
    return out_path
