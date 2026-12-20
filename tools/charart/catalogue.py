"""Writes assets/custom/characters/catalogue.json (+ MANIFEST.md tables) from the built parts.

Run: python3 tools/charart/catalogue.py   (plain python, no Blender needed)
"""
import json
import os
import glob

ROOT = "/home/claude/hearthvale"
OUT = ROOT + "/assets/custom/characters"
META = ROOT + "/tools/charart/cache/meta"

LABELS = {
    "body": {"slim": "Slim", "sturdy": "Sturdy"},
    "face": {"round": "Round & Sweet", "oval": "Soft Oval", "heart": "Heart", "square": "Strong Jaw"},
    "hair": {"bob": "Chin Bob", "long_wavy": "Long Waves", "curly_puff": "Curly Puff", "braids": "Twin Braids",
             "short_spiky": "Spiky Crop", "man_bun": "Top-knot Bun", "pigtails": "Bunches",
             "undercut": "Swoop Undercut", "ponytail": "High Ponytail", "tousled": "Tousled Mop",
             "messy_bun": "Messy Bun", "curly_long": "Big Curls", "bald": "Bald"},
}
SLOT_COLOURS = {
    "body": ["skin", "skin"], "face": ["skin", "skin"], "hair": ["hair_color", "hair_color2"],
    "top": ["top_color", "top_color2"], "bottom": ["legs_color", "legs_color2"],
    "shoes": ["shoes_color", "shoes_color2"], "hat": ["hat_color", "hat_color2"], "acc": ["acc_color", "acc_color2"],
}
DEFAULTS = {"skin": "#f6c8a2", "hair_color": "#7a4a2c", "hair_color2": "#e07a8a", "eye_color": "#4a7fbf",
            "top_color": "#8fb07a", "top_color2": "#f2e6c8", "legs_color": "#6b4632", "legs_color2": "#e2c17a",
            "shoes_color": "#6b4632", "shoes_color2": "#3d3d44", "hat_color": "#e2c17a", "hat_color2": "#a83a32",
            "acc_color": "#a83a32", "acc_color2": "#f2e6c8"}
PALETTES = {
    "skin": ["#ffe6d2", "#fcd5b8", "#f6c8a2", "#eab48c", "#d89c6e", "#bf8258", "#9c6440", "#7a4a2e", "#5a3622"],
    "hair": ["#2a2321", "#4b3024", "#7a4a2c", "#a0472a", "#d0702e", "#e8c473", "#f3e8c8", "#9a9a9e", "#f0f0f0",
             "#f08cb4", "#5a8ee0", "#5fb06a", "#8a5ac8", "#2f8f8f"],
    "eye": ["#4a3426", "#7a5432", "#3f7fbf", "#4f9a48", "#2e8b8b", "#6b6f7a", "#8a5ac8", "#c4622d"],
    "cloth": ["#f2e6c8", "#e2c17a", "#d9a42b", "#c4622d", "#a83a32", "#e07a8a", "#f4b6c2", "#8e2f5a", "#a48ad6",
              "#5f3c7a", "#2f4170", "#6fa8dc", "#2e8b8b", "#8fb07a", "#4f9a48", "#2f5e3a", "#6b7a3a", "#6b4632",
              "#3d3d44", "#6f7b8a", "#f4f4f0"],
}
HAIR_META = {"curly_puff": {"top": True}, "short_spiky": {"top": True}, "man_bun": {"top": True}}


def files(slot):
    return sorted(os.path.basename(p)[:-4] for p in glob.glob(f"{OUT}/{slot}/*.glb"))


def main():
    parts = {}
    for slot in ("body", "face", "hair"):
        parts[slot] = []
        for f in files(slot):
            e = {"id": "ca_" + f, "file": f"{slot}/{f}.glb", "label": LABELS.get(slot, {}).get(f, f.replace("_", " ").title()),
                 "hides": [], "colours": {}}
            if slot == "hair":
                e["colours"] = {"hair": "Hair", "secondary": "Hair ties"}
                if True:
                    e["has_top"] = True
            if slot == "face":
                e["colours"] = {"skin": "Skin", "eye": "Eyes", "hair": "Brows"}
                e["blend_shapes"] = {"Eyes": ["blink", "happy"], "Brows": ["raise", "frown"], "Mouth": ["smile", "open"]}
            parts[slot].append(e)
    for slot in ("top", "bottom", "shoes", "hat", "acc"):
        parts[slot] = []
        for f in files(slot):
            mp = f"{META}/{slot}_{f}.json"
            meta = json.load(open(mp)) if os.path.exists(mp) else {}
            e = {"id": "ca_" + f, "file": f"{slot}/{f}.glb", "label": meta.get("label", f.replace("_", " ").title()),
                 "hides": meta.get("hides", []), "colours": meta.get("colours", {}), "materials": meta.get("materials", [])}
            if meta.get("replaces"):
                e["replaces"] = meta["replaces"]
            if meta.get("npc_only"):
                e["npc_only"] = True
            v = {}
            for b in ("sturdy",):
                if os.path.exists(f"{OUT}/{slot}/{b}/{f}.glb"):
                    v[b] = f"{slot}/{b}/{f}.glb"
            if v:
                e["variants"] = v
            parts[slot].append(e)
    looks = {}
    lp = ROOT + "/tools/charart/npc_looks.json"
    if os.path.exists(lp):
        looks = json.load(open(lp))
    cat = {"version": 1, "id_prefix": "ca_", "parts": parts, "slot_colours": SLOT_COLOURS, "defaults": DEFAULTS,
           "palettes": PALETTES, "looks": looks,
           "notes": "material name of each surface = colour role (skin, hair, eye, primary, secondary, fixed_*); "
                    "final colour = role colour x vertex colour COLOR_0. 'hides' lists Body_* meshes (and HairTop) to hide; "
                    "'replaces' lists slots to hide entirely; 'variants' maps a body build to its fitted file."}
    with open(f"{OUT}/catalogue.json", "w") as fh:
        json.dump(cat, fh, indent=1)
    write_manifest(parts, looks)
    n = sum(len(v) for v in parts.values())
    print("catalogue:", n, "parts,", len(looks), "looks")


HEADER = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "manifest_header.md")).read() \
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "manifest_header.md")) else ""


def write_manifest(parts, looks):
    L = [HEADER, "\n## Part list (generated by tools/charart/catalogue.py)\n"]
    for slot, items in parts.items():
        L.append(f"\n### {slot} ({len(items)})\n")
        L.append("| id | file | label | colour roles | hides / replaces | sturdy variant |")
        L.append("|---|---|---|---|---|---|")
        for e in items:
            cols = ", ".join(f"{k}={v}" for k, v in e.get("colours", {}).items())
            fixed = [m for m in e.get("materials", []) if m.startswith("fixed")]
            if fixed:
                cols += " (+" + ", ".join(fixed) + ")"
            hides = ", ".join(e.get("hides", []))
            if e.get("replaces"):
                hides += " / replaces " + ", ".join(e["replaces"])
            if e.get("has_top"):
                hides += " (has HairTop volume)"
            var = e.get("variants", {}).get("sturdy", "")
            L.append(f"| {e['id']} | {e['file']} | {e['label']} | {cols} | {hides} | {var} |")
    L.append("\n## Villager looks (catalogue.json `looks`)\n")
    for k, v in looks.items():
        L.append(f"- **{k}**: {v.get('note', '')} — body {v.get('body')}, face {v.get('face')}, hair {v.get('hair')}, top {v.get('top')}, "
                 f"bottom {v.get('bottom')}, shoes {v.get('shoes')}, hat {v.get('hat')}, acc {v.get('acc')}, scale {v.get('scale', 1.0)}")
    with open(f"{OUT}/MANIFEST.md", "w") as fh:
        fh.write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()


# ============================================================================ v2
META2 = ROOT + "/tools/charart/cache/meta2"
BUILDS2 = ["slim", "sturdy", "elder", "child"]
FABRIC_SCALE = {"knit": 12.0, "linen": 18.0, "denim": 15.0, "felt": 8.0, "leather": 8.0, "skin": 6.0, "hair": 7.0}
LABELS2_BODY = {"slim": "Slender", "sturdy": "Sturdy", "elder": "Elder", "child": "Child"}


def main2():
    out = OUT + "/v2"
    parts = {"body": []}
    for b in BUILDS2:
        if os.path.exists(f"{out}/body/{b}.glb"):
            parts["body"].append({"id": "ca2_" + b, "file": f"body/{b}.glb", "label": LABELS2_BODY[b], "build": b,
                                  "player": b in ("slim", "sturdy"),
                                  "colours": {"skin": "Skin", "eye": "Eyes", "hair": "Brows"},
                                  "fabric": {"skin": "skin"},
                                  "meshes": ["Body_Head", "Body_Torso", "Body_Arms", "Body_Hands", "Body_Legs", "Body_Feet",
                                             "Brows", "Lashes", "EyeLeft", "EyeRight"]})
    for slot in ("hair", "top", "bottom", "shoes", "hat", "acc"):
        parts[slot] = []
        for f in sorted(os.path.basename(p)[:-4] for p in glob.glob(f"{out}/{slot}/*.glb")):
            mp = f"{META2}/{slot}_{f}.json"
            meta = json.load(open(mp)) if os.path.exists(mp) else {}
            e = {"id": "ca2_" + f, "file": f"{slot}/{f}.glb",
                 "label": meta.get("label", LABELS.get("hair", {}).get(f, f.replace("_", " ").title())),
                 "hides": meta.get("hides", []), "colours": meta.get("colours", {}), "fabric": meta.get("fabric", {})}
            if slot == "hair":
                e["colours"] = {"hair": "Hair", "secondary": "Hair ties"}
                e["fabric"] = {"hair": "hair"}
                e["has_top"] = True
            if meta.get("replaces"):
                e["replaces"] = meta["replaces"]
            v = {}
            for b in BUILDS2[1:]:
                if os.path.exists(f"{out}/{slot}/{b}/{f}.glb"):
                    v[b] = f"{slot}/{b}/{f}.glb"
            e["variants"] = v
            e["builds"] = ["slim"] + list(v)
            parts[slot].append(e)
    looks = json.load(open(ROOT + "/tools/charart/npc_looks_v2.json")) if os.path.exists(ROOT + "/tools/charart/npc_looks_v2.json") else {}
    cat = {"version": 2, "id_prefix": "ca2_", "skeleton": "SkeletonProfileHumanoid names + LeftHandSlot/RightHandSlot; T-pose rest",
           "parts": parts, "slot_colours": SLOT_COLOURS, "defaults": DEFAULTS, "palettes": PALETTES, "looks": looks,
           "fabrics": {k: {"albedo": f"textures/{k}_albedo.png", "normal": f"textures/{k}_normal.png", "scale": v}
                       for k, v in FABRIC_SCALE.items()},
           "notes": "Files relative to res://assets/custom/characters/v2/. Use variants[build] when the body build isn't slim. "
                    "Surface material name = colour role; fabric[role] = tiling detail texture (triplanar, charart_v2.gdshader)."}
    json.dump(cat, open(f"{out}/catalogue.json", "w"), indent=1)
    hdr = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "manifest_v2_header.md")).read()
    L = [hdr, "\n## Part list (generated)\n"]
    for slot, items in parts.items():
        L.append(f"\n### {slot} ({len(items)})\n")
        L.append("| id | file | label | colour roles | fabric | hides / replaces | builds |")
        L.append("|---|---|---|---|---|---|---|")
        for e in items:
            cols = ", ".join(f"{k}={v}" for k, v in e.get("colours", {}).items())
            fab = ", ".join(f"{k}:{v}" for k, v in e.get("fabric", {}).items())
            hides = ", ".join(e.get("hides", [])) + ((" / replaces " + ", ".join(e["replaces"])) if e.get("replaces") else "")
            L.append(f"| {e['id']} | {e['file']} | {e['label']} | {cols} | {fab} | {hides} | {', '.join(e.get('builds', [e.get('build', '')]))} |")
    L.append("\n## Villager looks (`looks` in catalogue.json)\n")
    for k, v in looks.items():
        L.append(f"- **{k}** ({v.get('body')}): {v.get('note', '')}")
    open(f"{out}/MANIFEST.md", "w").write("\n".join(L) + "\n")
    print("catalogue v2:", sum(len(v) for v in parts.values()), "parts,", len(looks), "looks")


if __name__ == "__main__":
    main2()
