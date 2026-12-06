# inZOI 3D Asset Creation & ModKit Pipeline Guide

A practical, battle-tested reference documenting our end-to-end Blender 4.5 → inZOI ModKit (UE5) asset pipeline, tooling setup, and every hard-won gotcha discovered while building **HackerManye - Zero Trace**, **Industrial Modern Style Desk**, and **Cyberpunk Style Edgerunner Jacket**.

---

## 1. Workspace & Repository Architecture

| Location | Purpose | Visibility / Notes |
|---|---|---|
| `H:\Documents\Modding Dev\ZeroTrace` | Public mod repo (Lua, UIMod, `JsonPatch`, `String`, `Meta`, docs, helper tools) | **Public** (`ClintOxx/HackerManye---Zero-trace-Inzoi-`). Never commit secrets or 300+ MB cooked `.uasset` binaries. |
| `H:\Documents\Modding Dev\ZeroTrace\assets` | Private 3D source repo (`.blend`, `.py` builders, FBX exports, packed textures, thumbnails, QA renders) | **Private** (`ClintOxx/ZeroTrace-Assets`). Gitignored from the public repo (`assets/`). |
| `C:\Games\inZOIModKit\inZOIModKit\Mods\<PluginName>` | Live ModKit project source edited by Unreal Editor | Always sync back to `ZeroTrace/mod/` via `pwsh ZeroTrace/tools/sync-mod.ps1` before committing. |
| `H:\Documents\inZOI\Mods\Local\<PluginName>` | Packaged local Windows mods loaded by the game | Output target of `modkit_package`. Never edit installed/encrypted files in place. |

### Git Hygiene Rules
- **Public repo `.gitignore`** excludes `assets/`, `mod/Content/Mesh/`, `mod/Content/Textures/`, and `mod/Content/Materials/` so `JsonPatch/`, `String/`, `lua/`, `ui/`, and `Meta/` stay lightweight (~0.5 MB) while all raw 3D assets live safely in `ZeroTrace-Assets`.
- **Private assets repo `.gitignore`** excludes `*.blend1`, `__pycache__/`, and `*_tmpF/B.png`.
- Always verify repo-local identity (`ClintOxx` + GitHub noreply email) before committing, and only push the public repo when explicitly ready.

---

## 2. Blender 4.5 → inZOI / UE5 Asset Standards

All scripts share `ZeroTrace/assets/scripts/inzoi_blender_utils.py` and run headlessly via:
```powershell
& "H:\Documents\Modding Dev\ZeroTrace\assets\scripts\run_blender.ps1" -Script "<path_to_script.py>"
```

### Scale, Orientation & FBX Export
- **Scene units:** Metric with `scale_length = 0.01` (**1 Blender unit = 1 cm**), **Z-up**, front facing **-Y**.
- **Transforms:** Always run `Apply Rotation & Scale` (`iz.apply_transforms()`) before export. Floor-standing props/furniture pivot at world origin `(0, 0, 0)` with base resting on `Z = 0`.
- **FBX flags (CRITICAL — Static vs Skeletal differ!):**
  - **Static Meshes (BUILD furniture, props, static `AttachedAccessory`):** `apply_unit_scale=True`, `apply_scale_options='FBX_SCALE_ALL'`, `global_scale=1.0`, `axis_forward='-Z'`, `axis_up='Y'`, `mesh_smooth_type='FACE'`, `add_leaf_bones=False`. *(Using `apply_unit_scale=False` on a `0.01`-scaled static scene exports meshes at **100× scale** — e.g., a 192-meter-wide desk that disappears into the clouds when placed in-game!)*
  - **Skeletal Meshes (CAZ garments bound to `SK_Base`, matching KRAFTON's `Blender_intoZOI.py`):** `apply_unit_scale=False`, `global_scale=1.0`, `axis_forward='-Z'`, `axis_up='Y'`, `object_types={'ARMATURE', 'MESH'}`, `armature_nodetype='ROOT'`, `use_armature_deform_only=True`.
  - **Re-importing a fixed-scale Static Mesh into ModKit:** Calling `modkit_set_mesh` with the *same* asset path does NOT recompute `ObjectBP.size`. Import the corrected FBX under a fresh filename (e.g., `*_1to1.fbx`) and assign it with `modkit_set_mesh`, then verify `ObjectBP_patch.autosave.json` shows exact cm bounds (e.g., `192 × 84 × 75`).

### Exact Furniture Interaction Heights (Prevent Animation Clipping)
- **Desks & dining tables:** `75.0 cm` exact top surface
- **Bedside & TV tables:** `45.0 cm`
- **Counters, sinks & bar tables:** `90.0 cm`
- **Standard chair seat height:** `45.0 cm`
- **Collisions:** Include simplified convex `UCX_<MeshName>_01`, `_02`, ... boxes in the same static FBX export (e.g., separate desktop slab + left/right legs so Zois can tuck chairs cleanly under desks).

### CAZ Rigging & High-Detail Tailoring (`caz_tailor_opus.py` v3)
- Reference base body FBXs live in `%APPDATA%\Blender Foundation\Blender\4.5\scripts\addons\BlenderPlugin\BodyData\` (`MaleBody.fbx`, `FemaleBody.fbx`, `ChildBody.fbx`).
- Transfer skin weights from the official base body mesh to `SK_Base` via `iz.transfer_caz_weights()`.
- **What made the `_Ultra` outfits look next-gen instead of flat/low-poly:**
  1. **True 3D sculpted cloth geometry** (`subdivide_garment()`, `sculpt_sharp_torso_folds()`, `sculpt_sharp_limb_folds()`), NOT just painted 2D shading.
  2. **Subtle 2D albedo darkening (`<= 0.08`)** — cranking 2D wrinkle darkening too high (e.g., `0.28`) causes blotchy muddiness; let 3D geometry, DirectX normal maps, ARM Red-channel AO, and geometric Contact AO carry depth!
  3. **Calm folds under attached trims/pockets** (`pocket_calm` mask) — deep torso folds beneath patch pockets or ribbed hem strips cause raycast misses or fabric poking through straps. Always calm underlying folds in pocket/hem bands and raise trim `lift` (`0.30–0.36 cm`).
  4. **Neckline & shoulder raycasts:** Keep neckline cuts above `Z ≈ 154 cm` (`NECK_CO`) and place top-down shoulder raycast probes at `|X| >= 13 cm` so rays don't fall through the neck opening.
  5. **Photorealistic furniture geometry, UVs & materials (avoid the "PS3" look!):**
     - **Never run `smart_uv_unwrap()` after building furniture** — it rotates/stretches wood grain and leather randomly. Bake **explicit planar horizontal UVs** (`U = length`, `V = height`) on wood panels and **world-scale triplanar UVs** (`24–28 cm` tile) on leather directly in `bmesh`.
     - **Wood grain:** Stretch procedural FBM grain **14×–16× anisotropically** along the panel length. For luxury lacquered walnut/rosewood wings, sculpt **3D prism-faceted bevels** (`smooth_angle ≈ 28°`) with low satin-gloss roughness (`0.15–0.24`) so upper and lower facets split specular light dramatically.
     - **Mirror chrome:** Always use a **pure flat normal `(128, 128, 255)`** and uniform low roughness (`0.07–0.10`, metallic `0.99`) — any noisy normal/roughness map turns UE5 chrome into blotchy tin foil!
     - **Cushion piping:** Always match the cushion's exact inflated equator radius (`> belly`, e.g., `1.088` vs `1.075` at `Z = 0`) so welt piping hugs cleanly outside bolsters without clipping in and out.
  6. **Preventing CAZ dark lining slits, ribbon kinks & socket drift:**
     - Set `thickness_clamp = 0.85` on `SOLIDIFY` modifiers and keep shell thickness `<= 0.22 cm` so tight concave folds never invert.
     - Only assign dark `lining` to the torso interior and lower cuff rim (`< 4.5 cm` from cuff) — match upper sleeve/armpit inner walls to the outer shell material so extreme in-game arm animations can never expose dark slits on bright sleeves.
     - On curved 4-ribbed surface bands, keep bend radii `> band_width * 0.6`, smooth spine normals, and reject `bvh.find_nearest()` hits whose normal disagrees with the spine (`dot < 0.55`) so armpit bends never snap onto opposite-facing sleeves.
     - **`AttachedAccessory` `Head` socket:** inZOI's `Head` socket sits at the **top of the skull** (`head_center.z + 10.5 cm ≈ 182.5 cm`), NOT `head_center` (`172 cm`). For cap brims, multiply both forward extension and downward drop by `cos(u * π/2)` so temples taper cleanly to zero with no side flaps.
  7. **CAZ `BodyRegions` & `CoveringRegions` bitmasks (no floating hands or missing knees!):**
     - **3/4 sleeve open jackets:** `BodyRegions: ["ArmsAllShort", "UpperBody"]`, `CoveringRegions: ["ArmsAllShort", "BackBody", "LeftSide", "RightSide", "Gloves"]` (keeps forearms visible while hiding shirt back/sides underneath).
     - **Full-sleeve waist-length jackets:** `BodyRegions: ["ArmsAll", "UpperBody"]`, `CoveringRegions: ["ArmsAll", "BackBody", "LeftSide", "RightSide", "Gloves"]` — **never** leave inherited `BottomMid` / `LowerWaist` from `M_Jacket030_001_Closed`, which cuts out jeans at the waist/knees!
- **Visual QA & Catalog Icons:** Always visually inspect proportions, folds, UVs, and clipping **before** importing into ModKit. For in-game **catalog icons**, prefer bright ModKit UE5 viewport screenshots (or bright neutral architectural lighting) over dark studio backgrounds so dark wood and black metal assets stay clearly legible in Build Mode's small grid!

---

## 3. Texture Channel Packing & ModKit Import Presets

### Build / Prop Objects (`M_Prop_Main` — `type="Prop"`)
| Slot / Parameter | Suffix | Channels | sRGB | ModKit `preset` |
|---|---|---|---|---|
| `Color Tex` | `_BC.png` | RGB Base Color | ON | `BaseColor` |
| `Normal Tex` | `_N.png` | DirectX `-Y` Green Normal | OFF | `Normal` |
| `Packed Tex` | `_OMR.png` | **R = AO, G = Metallic, B = Roughness** | OFF | `ColorMask` |
| Catalog Icon | `_UI.png` | 256×256 PNG, NoMipMaps | ON | `UI` |

### CAZ Garments & Accessories (`M_Char_Standard_Master` — `type="Standard"`)
| Slot / Parameter | Suffix | Channels | sRGB | ModKit `preset` |
|---|---|---|---|---|
| `Base Color Map` | `_D.tga` | RGB Base Color + **Alpha = grayscale base (~0.65 avg)** for custom color blending | ON | `BaseColor` |
| `Normal Map` | `_N.png` | DirectX `-Y` Green Normal | OFF | `Normal` |
| `ARM Map` | `_ARM.png` | **R = AO, G = Roughness, B = Metallic** (+ optional A = Opacity) | OFF | `ARM` |
| `RGB Mask Map` | `_M.png` | **R = Zone 1, G = Zone 2, B = Zone 3** (Black `0,0,0` = non-recolorable) | OFF | `RGBMask` |
| Catalog Thumbnail | `_UI.png` | 256×256 PNG, NoMipMaps | ON | `UI` |

> **Watch the channel swap!** Build `OMR` is **AO / Metallic / Roughness**, while CAZ `ARM` is **AO / Roughness / Metallic** (G and B are swapped!).

---

## 4. Making a CAZ Garment Colorable In-Game (`bCustomizable: true`)

To make a jacket or garment cleanly recolorable in inZOI's CAZ color picker:
1. **3-Zone RGB Mask (`_M.png`):**
   - Paint Zone 1 pure Red `(255,0,0)`, Zone 2 pure Green `(0,255,0)`, Zone 3 pure Blue `(0,0,255)`.
   - Paint areas that must stay fixed (metallic hardware, crisp white lettering like `EMERGENCY`, reflective silver foil, spec labels) pure Black `(0,0,0)`.
2. **Detail-Preserving `_D.tga` Alpha Channel:**
   - Compute normalized grayscale luminance of the fabric weave/shadows centered around `~0.68` (clamped `0.18–0.96`) and store it in the `_D.tga` **Alpha** channel. When the player tints the garment any color (black, white, crimson, neon), fabric weave and shading stay razor-sharp instead of washing out!
3. **Data Table Flags (on `GarmentJacket` / `GarmentTop` / `GarmentBottom`):**
   - Set `bCustomizable = true`, `NumColorChannels = 3`, `AITextureChannels = 3`.
4. **CRITICAL Manual Step in ModKit Material Instance Editor:**
   - ModKit's MCP server only sets texture slots (`modkit_set_material_texture`) and **cannot** set scalar/vector parameters.
   - Open every recolorable `MI_*` material in ModKit's Content Browser and set:
     - **`Custom Color Intensity = 1.0`** (if left at `0`, the in-game color picker will NOT tint anything and `ModFileTypeValidator_UASSET` will warn you during packaging!).
     - Optional default colorway: set `Custom(R)`, `Custom(G)`, `Custom(B)` so the garment spawns in your signature default palette.
     - For glowing zones (e.g., inner holo collar or back emblem on Zone 2 Green): set **`Enable Emissive(G) = 1.0`** and **`Emissive Power = 3.0–3.5`** so the glow dynamically matches the player's chosen Zone 2 color!

---

## 5. inZOI ModKit & MCP Automation Gotchas (Must Remember!)

These are the exact traps we hit and solved during bulk importing:

1. **NEVER put spaces in a ModKit project name (`modkit_create_project`).**
   - Spaces produce invalid Unreal LongPackageNames (`/Game/Mod/My Mod/...`) and trigger blocking dialogs. Use PascalCase (`IndustrialModernStyleDesk`, `CyberpunkStyleEdgerunnerJacket`); set the human-readable title on CurseForge.
2. **Strictly sequential ModKit calls — NEVER mix parallel workspace opens/saves with imports.**
   - Unreal Editor's GameThread is single-threaded. Firing `open_workspace` in parallel with 15 texture imports will deadlock or crash UnrealEditor. Use a sequential Python MCP client (like our `McpClient` hitting `http://localhost:11213/mcp` one call at a time) for bulk work.
3. **Always use `open=True` on `modkit_add_workspace` and `modkit_save` before creating the next workspace.**
   - Workspaces created with `open=False` do NOT persist `modkit_set_data_batch` edits properly on CAZ items, and calling `modkit_open_workspace` on an uninitialized `open=False` BUILD workspace can freeze Unreal.
4. **The 1-Click Texture Format Migration Strategy (Avoid 25+ Popups!):**
   - ModKit triggers a blocking **"Migration issues detected — Textures formats need update (OK = Run migration / Cancel = Skip)"** modal whenever you open a workspace while newly material-referenced textures haven't been migrated yet.
   - Clicking **Cancel/X** skips them so the popup comes back on every future open. Clicking **OK** fixes them permanently.
   - **Optimal order:** Open Workspace #1 → bulk-import **ALL** project textures → create & wire **ALL** project materials → save → open Workspace #2 → click **OK ONCE** → every remaining workspace (even 25+ items!) opens and saves completely hands-free with **zero** popups!
5. **BUILD Chairs (`Chair02`, `Chair04`) have BOTH `SkeletalMesh` and `StaticMesh`:**
   - Leave the invisible `SkeletalMesh` alone (it drives the sit/pull-out chair animation!) and import/apply your custom `SM_*.fbx` onto `component="StaticMesh"`.
   - `modkit_set_mesh` and `modkit_assign_material` automatically clone and sync the `StateVariation` `Normal`/`Normal` row when the workspace is open.
6. **CAZ Two-Table Companion Writes & the `DeformedMesh` Trap:**
   - Every CAZ garment spans two tables (`GarmentTopMesh` + `GarmentTop`, `GarmentJacketMesh` + `GarmentJacket`, `GarmentBottomMesh` + `GarmentBottom`, `GarmentShoesMesh` + `GarmentShoes`). Always set `Mesh` + `Variants: [item_id]` + `Thumbnail` + `GenderType` + `BodyAgeType` on **both** tables via `modkit_set_data_batch`, and run `modkit_validate_workspace(repair=True)` (use `repair=False` on `AttachedAccessory`, and skip validation on `SkinnedAccessory` which has no MCP inspector).
   - **CRITICAL:** On `Top`, `Bottom`, and `SkinnedAccessory`, set **BOTH `Mesh` AND `DeformedMesh`** to your imported skeletal mesh path! If you forget `DeformedMesh`, layering a jacket over your custom shirt/pants will revert it to the vanilla mesh in-game!
   - Do **not** set `DescTextId` with `text` on CAZ tables (CAZ tables don't have a registered string table type for auto-key generation) and never touch `OverrideMaterial` on CAZ meshes.
7. **CAZ `SkinnedAccessory` Traps:**
   - Clone clean single-mesh vanilla books (**`M_Necklace001`**, **`M_Bracelet001_001`**) — NEVER multi-part `M_Custom_*` books (like `M_Custom_Necklace001`), which use variant groups instead of a single mesh row.
   - `SkinnedAccessory` is categorized as `CazSkin` for `modkit_create_material`, so create all `MI_Char_Standard` materials while inside a regular Garment workspace first, then reuse and `modkit_assign_material` them onto your `SkinnedAccessory` and `AttachedAccessory` slots!
8. **Large High-Poly FBX Import Timeouts:**
   - A 9 MB `_Ultra` skeletal jacket (~168k tris) takes ~3.5–4.5 minutes to import in UE5 (longer than the default 3-minute MCP timeout). Use a 600s HTTP timeout in batch scripts, and **never** call `modkit_import_mesh` twice for the same file even after a timeout — check `Content/Mesh/<Name>.uasset` on disk first!
9. **Packaging (`modkit_package`) & Live Testing Gotchas:**
   - **Always close inZOI (`inZOI*`) before packaging**, or packaging fails or drops `lua/B1/Zoi` and `lua/B2/Zoi`.
   - Always check `C:\Users\<user>\AppData\Local\inZOIModKit\Saved\Logs\inZOIModKit.log` if a call hangs — any modal dialog freezes Unreal's GameThread and blocks all MCP `tools/call` requests until answered.
   - **Lobby Character Studio visibility:** Set `"bEnableOnLobby": true` in `H:\Documents\inZOI\Mods\.modding\modstate.json` and ensure no stale duplicate mod folders exist outside `Mods\Local\`.
   - **ModKit `PreviewSkeletal` viewport quirk:** Re-importing a `SkeletalMesh` in-place while a CAZ workspace is already open can leave ModKit's `PreviewSkeletal` viewport actor stuck/hidden even though the mesh built cleanly on `SK_Base` and works in-game. Inspect the asset directly in UE5's Skeletal Mesh editor (double-click in `Mesh/`) or restart ModKit.
   - **Exact MCP parameter/field names:** `modkit_open_workspace` expects `workspace_id` (not `item`), and `modkit_list_meshes` returns `material_slots` (with `slot` + `material` keys).

---

## 6. Quick Reference Checklist for Any New Mod

1. **Create textures & Blender asset** (static FBX: `apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL'`; skeletal CAZ FBX: `apply_unit_scale=False`) → visually inspect QA render PNGs (`renders/`).
2. **Create ModKit project** (PascalCase, NO spaces) → `modkit_create_project`.
3. **Open Workspace #1 (`open=True`)** → import **ALL** project textures & create/wire **ALL** materials → finish Workspace #1 → `modkit_save`.
4. **Open Workspace #2 (`open=True`)** → click **OK once** on Texture Format Migration → import/wire/validate/save all remaining workspaces hands-free!
5. **Verify `ObjectBP_patch.autosave.json` `size` (BUILD items):** Confirm exact real-world cm (`192 × 84 × 75`, NOT `19200 × 8400 × 7500`!). If re-importing a rescaled static mesh, use a fresh filename (`*_1to1.fbx`) so UE5 recomputes `ObjectBP.size`.
6. **For colorable CAZ mods:** open recolorable `MI_*` materials in ModKit → set `Custom Color Intensity = 1.0` (and `Enable Emissive` / `Emissive Power` where desired) → **Ctrl+S**. Confirm `BodyRegions` / `CoveringRegions` match sleeve & waist length.
7. **Close inZOI game** → run `modkit_package` → verify `BUILD SUCCESSFUL` & `.pak`/`.ucas`/`.utoc` in `H:\Documents\inZOI\Mods\Local\<PluginName>`, and `"bEnableOnLobby": true` in `modstate.json`.
8. **Run the packaging verification in §7** (three timestamps, timestamp newer than assets, workspace mesh == packaged mesh). Do not skip this — a "successful-looking" editor with a stale pak is the #1 false alarm.
9. **Sync & backup:** run `pwsh ZeroTrace/tools/sync-mod.ps1` (for ZeroTrace), update `HANDOFF.md`, commit repo changes, and push raw 3D sources to private `ZeroTrace-Assets`.

---

## 7. Packaging Verification — the Stale-Pak Failure Mode

### 7.1 What actually goes wrong (learned the hard way, Industrial Modern Desk)

**Symptom:** ModKit's viewport shows the asset perfectly, the item appears in Build Mode's catalog, but in-game it is an empty cyan footprint, a black slab, or the *old* version of the mesh.

**Cause:** `modkit_package` **cannot replace `Content/Paks/Windows/<Mod>inZOIModKit-Windows.ucas` while inZOI has the mod mounted.** UAT gets as far as writing the new `.pak`, then dies on the replace step:

```
Delete error: The process cannot access the file '...-Windows.ucas'
  because it is being used by another process.
AutomationTool exiting with ExitCode=1 (Error_Unknown)
LogModAutomation: Error: Packaging failed: <PluginName>
```

Because the `.pak` was already rewritten, the mod is left in a **mixed state**: new `.pak` + old `.ucas`/`.utoc`. The editor's notification is easy to miss, so you keep testing the old content forever. In the desk case the workspace had moved to `SM_IndustrialModern_Desk_1to1`, but the installed pak still contained only `SM_IndustrialModern_Desk` — the mesh the game was told to load did not exist in the pak at all.

**Rule: close inZOI (process gone, not minimised) → package → verify → then launch.**

### 7.2 Verification after every package

Run all four checks. Any one failing means "do not test in game yet".

```powershell
$p = "H:\Documents\inZOI\Mods\Local\<PluginName>"

# 1. Build really succeeded (look for BUILD SUCCESSFUL, not "Packaging failed")
Select-String "C:\Users\$env:USERNAME\AppData\Local\inZOIModKit\Saved\Logs\inZOIModKit.log" `
  -Pattern 'BUILD SUCCESSFUL|Packaging failed|Delete error' | Select-Object -Last 3

# 2. All three pak files share ONE timestamp (a split timestamp = mixed state)
Get-ChildItem "$p\Content\Paks\Windows" | Select-Object Name,LastWriteTime

# 3. That timestamp is newer than every asset in the ModKit project
Get-ChildItem "C:\Games\inZOIModKit\inZOIModKit\Mods\<PluginName>\Content" -Recurse -File |
  Sort-Object LastWriteTime -Descending | Select-Object -First 5 Name,LastWriteTime

# 4. The pak really contains the meshes + materials the datatables point at
$t = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes("$p\Content\Paks\Windows\<PluginName>inZOIModKit-Windows.utoc"))
[regex]::Matches($t,'(SM|SK)_[A-Za-z0-9_]+') | ForEach-Object { $_.Value } | Sort-Object -Unique
```

### 7.3 Data ↔ package consistency (catches "I re-meshed but shipped the old mesh")

The workspace and the packaged row are two different sources of truth. Compare them explicitly:

| Where | How to read it |
|---|---|
| Live workspace | `modkit_list_meshes(plugin, item)` → `mesh_path` |
| Packaged rows | `<mod>\non_ufs\JsonPatch\ObjectBP_patch.autosave.json` → `PatchList[*].Value.ComponentDatas[componentName=StaticMesh].propertyMetaDatas.staticMesh` |

They must match **exactly**, including the `_1to1` suffix. Also confirm the `mod_manifest.json` `Assets[]` list contains that mesh — a mesh missing from the manifest is never packaged.

### 7.4 Confirm in-game through the `inzoi-game` MCP (no guesswork)

```
building.place_object(object_table_id="<ItemId>", x=900, y=1000, z=15, snap=false)
entity.get_object_info(entity_id)      # mesh_components[0].mesh must be the expected path
screenshot.capture(show_ui=false)      # then look at it
```

`z` is centimetres above the site origin; indoor floors sit at `z = 15`. Placing at `z = 0` sinks items into the slab and they look "missing" — that is a false negative, not a bug.

### 7.5 Things that are NOT bugs

- `objectCategory: "None"` on a BUILD row — vanilla `Table02_v01` has it too; the catalog grouping comes from `filterCategory`.
- The invisible `SkeletalMesh` component on `Chair02`/`Chair04` bases — it drives the sit/pull-out animation; leave it empty.
- A `Shadow` component pointing at `/Engine/BasicShapes/Plane` — normal fake-shadow plane.
- Black catalog thumbnail + invisible mesh together ⇒ suspect the pak (stale/mixed/missing asset), not the materials.
