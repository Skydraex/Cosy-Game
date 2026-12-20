"""Shared Blender preview materials: binds assets/textures sets to the kit's hs_* materials (mirrors house_kit.gd)."""
import bpy, os
from hkit import OUT

STYLES = [
    {"roof": (0.243, 0.494, 0.525), "plaster": (0.96, 0.92, 0.84), "kind": "shingle"},
    {"roof": (0.74, 0.48, 0.48), "plaster": (0.98, 0.94, 0.88), "kind": "shingle"},
    {"roof": (0.45, 0.58, 0.42), "plaster": (0.97, 0.9, 0.8), "kind": "thatch"},
]
_cache = {}



def lin(c):
    return tuple(x ** 2.2 for x in c)


TEX = os.path.join(os.path.dirname(OUT), "..", "textures")
# material -> (texture set candidates, tint key, fallback colour) — same table as src/housing/house_kit.gd SURFACES
SURF = {
    "hs_plaster": (["plaster_clean", "plaster"], "plaster", (0.95, 0.9, 0.82)),
    "hs_timber": (["wood_beam"], None, (0.45, 0.28, 0.17)),
    "hs_wood": (["wood_beam_honey", "wood_beam"], None, (0.6, 0.4, 0.24)),
    "hs_pine": (["wood_beam_honey", "wood_beam"], None, (0.75, 0.55, 0.36)),
    "hs_door": (["wood_planks_honey", "wood_beam_honey", "wood_beam"], None, (0.6, 0.38, 0.22)),
    "hs_cloth": (["fabric_cotton", "fabric_linen", "fabric_canvas"], None, (1, 1, 1)),
    "hs_rope": (["rope"], None, (0.79, 0.64, 0.42)),
    "hs_copper": (["metal_copper"], None, (0.78, 0.48, 0.29)),
    "hs_floor": (["wood_planks"], None, (0.72, 0.5, 0.3)),
    "hs_stone": (["fieldstone"], None, (0.75, 0.72, 0.68)),
    "hs_roof": (["roof_shingle_slate", "roof_shingle_clay"], "roof", (1, 1, 1)),
    "hs_thatch": (["thatch"], "thatch", (1, 1, 1)),
    "hs_paint": (["wood_planks_painted"], "roof", (1, 1, 1)),
    "hs_metal": (["metal_iron"], None, (0.3, 0.28, 0.32)),
    "hs_brass": (["metal_brass"], None, (0.85, 0.68, 0.32)),
}
TH = (0.86, 0.68, 0.4)


def _set(cands):
    for c in cands:
        d = os.path.join(TEX, c)
        if os.path.exists(os.path.join(d, c + "_albedo.png")):
            tile = 1.0
            try:
                import json
                tile = json.load(open(os.path.join(d, c + ".json")))["tile_m"]
            except Exception:
                pass
            return c, d, tile
    return None, None, 1.0


def tinted_mat(style_i, mname):
    base = mname.split(".")[0]
    key = (style_i, base)
    if key in _cache:
        return _cache[key]
    st = STYLES[style_i]
    m = bpy.data.materials.new("prev_%d_%s" % key)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Color"
    cands, tint_key, fb = SURF.get(base, ([], None, (1, 1, 1)))
    name, d, tile = _set(cands)
    col_out = ca.outputs["Color"]
    if name:
        uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.uv_map = "UVMap"
        mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / tile, 1 / tile, 1)
        nt.links.new(uvn.outputs["UV"], mp.inputs["Vector"])
        def img(suffix, color=True):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(d, "%s_%s.png" % (name, suffix)), check_existing=True)
            if not color:
                t.image.colorspace_settings.name = "Non-Color"
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            return t
        alb = img("albedo")
        mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs["Factor"].default_value = 1
        nt.links.new(ca.outputs["Color"], mul.inputs[6]); nt.links.new(alb.outputs["Color"], mul.inputs[7])
        col_out = mul.outputs[2]
        nm = img("normal", False)
        nmap = nt.nodes.new("ShaderNodeNormalMap"); nmap.uv_map = "UVMap"; nmap.inputs["Strength"].default_value = 0.9
        nt.links.new(nm.outputs["Color"], nmap.inputs["Color"]); nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        rg = img("rough", False); nt.links.new(rg.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.8
    tint = None
    if tint_key == "roof":
        tint = st["roof"]
    elif tint_key == "plaster":
        tint = st["plaster"]
    elif tint_key == "thatch":
        tint = TH
    if not name:
        tint = tuple((tint or (1, 1, 1))[i] * fb[i] for i in range(3))
    if tint:
        t = nt.nodes.new("ShaderNodeMix"); t.data_type = "RGBA"; t.blend_type = "MULTIPLY"; t.inputs["Factor"].default_value = 1
        nt.links.new(col_out, t.inputs[6]); t.inputs[7].default_value = lin(tint) + (1,)
        col_out = t.outputs[2]
    nt.links.new(col_out, bsdf.inputs["Base Color"])
    if base in ("hs_glass", "hs_fire"):
        nt.links.new(ca.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.6 if base == "hs_glass" else 4.0
    _cache[key] = m
    return m


