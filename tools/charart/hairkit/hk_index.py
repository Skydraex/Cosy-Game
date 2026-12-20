"""Write assets/custom/characters/v2/kits/hair/hair_kit.json from cache/meta/*.json (run after hk_build.py)."""
import json
import glob
import os

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = "/home/claude/hearthvale/assets/custom/characters/v2/kits/hair"
styles = {}
for p in sorted(glob.glob(HERE + "/cache/meta/*.json")):
    d = json.load(open(p))
    build = os.path.basename(p).split("_", 1)[0]
    if build == "slim":
        s = styles.setdefault(d["id"], {})
        s.update({k: v for k, v in d.items()})
        s.setdefault("variants", {})
    else:
        s = styles.setdefault(d["id"], {"variants": {}})
        s.setdefault("variants", {})[build] = {k: d[k] for k in ("file", "hat_file", "spring_file") if k in d}
order = ["long_waves", "long_curls", "swept_undercut", "bob_fringe", "braided_pigtails", "messy_bun", "curly_crop", "shoulder_straight"]
out = {
    "version": 1,
    "owner": "hairkit (tools/charart/hairkit)",
    "rig": "v2 SkeletonProfileHumanoid (armature Rig); every file carries the rig, meshes skinned 100% to Head",
    "meshes": {"Locks": "all hair (material 'hair' = colour role hair_color)", "LocksTies": "hair ties (material 'secondary' = hair_color2)"},
    "vertex_data": {
        "COLOR.rgb": "baked painted value (dark roots -> light tips, inner layers darker, +-5% per lock); multiply by hair colour",
        "COLOR.a": "HAIR MASK: 1 = recolour with hair_color, 0 = keep (ties)",
        "UV": "x = root->tip along each lock (TANGENT = strand direction for the anisotropic highlight), y = around the lock",
        "UV2": "x = root->tip, y = per-lock random 0..1 (for shader variation)"},
    "material": "hair_kit.gdshader (preload hair_kit.gd and call HairKit.apply(node, hair_color, hair_color2)); NO fabric/normal map",
    "hats": "wearing a hat -> load hat_file instead of file (crown pressed flat under the hat line, locks emerge below the brim)",
    "spring": "optional: spring_file adds bones Hair<L|R|B>_1..3 under Head (Blender coords in joints_blender: Z up, -Y forward); "
              "add them to the shared Skeleton3D before binding, drive with SpringBoneSimulator3D",
    "styles": [styles[k] for k in order if k in styles] + [v for k, v in styles.items() if k not in order],
}
json.dump(out, open(KIT + "/hair_kit.json", "w"), indent=1)
print("wrote", KIT + "/hair_kit.json", len(out["styles"]), "styles")
