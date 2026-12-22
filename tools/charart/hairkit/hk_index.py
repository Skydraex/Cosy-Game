"""Write assets/custom/characters/v2/kits/hair/hair_kit.json from cache/meta/*.json (run after hk_build.py)."""
import json
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = "/home/claude/hearthvale/assets/custom/characters/v2/kits/hair"
sys.path.insert(0, HERE)
from hk_tuning import SPRING_TUNING  # noqa: E402
styles = {}
for p in sorted(glob.glob(HERE + "/cache/meta/*.json")):
    d = json.load(open(p))
    build = os.path.basename(p).split("_", 1)[0]
    if build == "slim":
        s = styles.setdefault(d["id"], {})
        s.update({k: v for k, v in d.items()})
        s.setdefault("variants", {})
        if "spring_file" in d:
            s["spring_tuning"] = SPRING_TUNING.get(d["id"], {})
            s["spring_default"] = True
        else:
            s["sway"] = "rigid"
    else:
        s = styles.setdefault(d["id"], {"variants": {}})
        s.setdefault("variants", {})[build] = {k: d[k] for k in ("file", "hat_file", "spring_file") if k in d}
order = ["long_waves", "long_curls", "swept_undercut", "bob_fringe", "braided_pigtails", "messy_bun", "curly_crop", "shoulder_straight",
         "tousled_crop", "side_part", "pixie"]
out = {
    "version": 2,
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
    "spring": "styles with spring_file sway in game (spring_default): the file adds bones Hair<L|R|B>_1..3 under Head "
              "(spring_chains; joints_blender = Z up, -Y forward). hair_spring.gd adds them to the shared Skeleton3D and "
              "simulates them locally per client with spring_tuning (see tools/charart/hairkit/hk_tuning.py for the keys). "
              "Styles with sway=rigid stay Head-only. Hat variants are always rigid.",
    "styles": [styles[k] for k in order if k in styles] + [v for k, v in styles.items() if k not in order],
}
json.dump(out, open(KIT + "/hair_kit.json", "w"), indent=1)
print("wrote", KIT + "/hair_kit.json", len(out["styles"]), "styles")
