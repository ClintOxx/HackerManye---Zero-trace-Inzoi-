"""Create, wire, compile, and save animated Panner materials inside ZeroTrace_B5204066."""
import traceback
from pathlib import Path
import unreal

LOG = Path(r"h:\Documents\Modding Dev\ZeroTrace\tools\make_anim_materials.log")

SPECS = [
    {
        "name": "M_ZT_MatrixScreen_Anim",
        "pkg": "/ZeroTrace_B5204066/Materials",
        "tex": "/ZeroTrace_B5204066/Textures/T_ZT_MatrixRain_BC.T_ZT_MatrixRain_BC",
        "speed_y": -0.25,
        "emissive_mult": 5.5,
        "roughness": 0.12,
    },
    {
        "name": "M_ZT_EdgeU_CollarHolo_Anim",
        "pkg": "/ZeroTrace_B5204066/Materials",
        "tex": "/ZeroTrace_B5204066/Textures/T_ZTEdgeU_CollarHolo_D.T_ZTEdgeU_CollarHolo_D",
        "speed_y": -0.35,
        "emissive_mult": 8.0,
        "roughness": 0.15,
    },
]

lines = []
try:
    mel = unreal.MaterialEditingLibrary
    eal = unreal.EditorAssetLibrary
    at = unreal.AssetToolsHelpers.get_asset_tools()

    for s in SPECS:
        full_path = f"{s['pkg']}/{s['name']}"
        if eal.does_asset_exist(full_path):
            mat = eal.load_asset(full_path)
            mel.delete_all_material_expressions(mat)
            lines.append(f"REUSING {full_path}")
        else:
            mat = at.create_asset(s["name"], s["pkg"], unreal.Material, unreal.MaterialFactoryNew())
            lines.append(f"CREATED {full_path}")

        tex = eal.load_asset(s["tex"])
        if tex is None:
            raise RuntimeError(f"Texture not found: {s['tex']}")

        panner = mel.create_material_expression(mat, unreal.MaterialExpressionPanner, -700, 120)
        panner.set_editor_property("speed_x", 0.0)
        panner.set_editor_property("speed_y", float(s["speed_y"]))

        ts = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -460, 80)
        ts.set_editor_property("texture", tex)
        try:
            if tex.get_editor_property("virtual_texture_streaming"):
                ts.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_VIRTUAL_COLOR)
        except Exception:
            pass

        mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 80)
        mul.set_editor_property("const_b", float(s["emissive_mult"]))

        c_black = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, -140)
        c_black.set_editor_property("r", 0.0)

        c_rough = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -180, -40)
        c_rough.set_editor_property("r", float(s["roughness"]))

        mel.connect_material_expressions(panner, "", ts, "UVs")
        mel.connect_material_expressions(ts, "RGB", mul, "A")
        mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
        mel.connect_material_property(c_black, "", unreal.MaterialProperty.MP_BASE_COLOR)
        mel.connect_material_property(c_rough, "", unreal.MaterialProperty.MP_ROUGHNESS)

        mel.recompile_material(mat)
        saved = eal.save_asset(full_path, only_if_is_dirty=False)
        lines.append(f"SAVED {full_path}: {saved}")

    lines.append("ALL_DONE")
except Exception as e:
    lines.append("ERROR: " + repr(e))
    lines.append(traceback.format_exc())

LOG.write_text("\n".join(lines), encoding="utf-8")
unreal.log("\n".join(lines))
