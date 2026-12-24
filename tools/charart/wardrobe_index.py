"""Writes assets/custom/characters/v2/wardrobe.json from tools/charart/cache/meta3/*.json (+ legacy catalogue entries).
Run with system python after wardrobe.py / wardrobe_hats.py:  python3 tools/charart/wardrobe_index.py"""
import json
import glob
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
V2 = ROOT + "/assets/custom/characters/v2"
TEX = "res://assets/textures"
BUILDS = ["slim", "sturdy", "soft", "elder", "child"]
PLAYER_BUILDS = ["slim", "sturdy", "soft", "elder"]
# Character Body lead (SPEC v25): masculine bodies <build>_m, one file per garment per body (assets/custom/characters/v2/body_types.json)
BODY_TYPES = json.load(open(V2 + "/body_types.json")) if os.path.exists(V2 + "/body_types.json") else {}
MASC = [b + BODY_TYPES.get("suffix", "_m") for b in BODY_TYPES.get("player_builds", [])]
BUILDS += MASC
PLAYER_BUILDS += MASC

# What the creator offers, in order. The FIRST entry of top / bottom / shoes is the default outfit.
# Only pieces that passed the pose audit (tools/charart/wardrobe_check.py) and exist for every body build are listed.
CREATOR = {
    "top": ["sweater", "blouse", "tshirt", "apron_dress", "cardigan", "tunic", "overalls", "work_apron", "vest_shirt", "raincoat",
            "hooded_cloak"],
    "bottom": ["trousers", "skirt", "long_skirt", "shorts", "work_trousers", "bloomers"],
    "shoes": ["ankle_boots", "boots", "slip_ons", "clogs", "slippers", "wellies"],
    "hat": ["beanie", "cap", "straw_hat", "bandana", "bear_hat", "flower_crown", "beret", "rain_hat", "witch_hat"],
    "acc": ["glasses", "scarf", "satchel", "beard"],
}
# Legacy (voxel) pieces kept on disk for NPC looks but not offered: ragged trim / no fit for every build / hair pokes
# through (hats). See team/inbox/artdirector.md "Wardrobe 1".
RETIRED = {"top": [], "bottom": [], "shoes": [], "hat": [], "acc": []}
# Pieces under redesign (AD r84 / Producer): not offered in the creator or wardrobe, but kept in saves; at display time
# they are drawn as the fallback piece. Remove the entry when the redesign is approved.
HIDDEN = {"top/hooded_cloak": "vest_shirt"}
# Hidden on masculine bodies only (v0.3, Producer r93: the kilt is not clean in motion; the sit pose tears it). The
# editor does not offer it there (body_types.json masc status "needs_design"), saved looks draw trousers.
HIDDEN_MASC = {"bottom/skirt": "trousers"}
# Producer (AD r98): skirt outfits get the side-saddle floor sit only once the AD approves its drape. While false they
# are refused the floor sit (Sit emote included) and sit on benches only.
SKIRT_SIDE_SIT_ENABLED = False
FABRICS = {}
# uv_scale < 1 = bigger weave than real life: the stylised, chunky knit / weave that still reads at 3 m (AD round 56 #4)
for f, (ns, rough, uvs) in {"fabric_knit": (1.25, 0.95, 0.45), "fabric_knit_rib": (1.2, 0.95, 0.5), "fabric_linen": (0.9, 0.9, 0.6),
                            "fabric_cotton": (0.8, 0.88, 0.6), "fabric_canvas": (0.9, 0.9, 0.6), "fabric_corduroy": (1.1, 0.92, 0.55),
                            "fabric_felt": (0.6, 0.95, 0.8), "fabric_denim": (1.0, 0.88, 0.55)}.items():
    FABRICS[f] = {"albedo": f"{TEX}/{f}/{f}_albedo.png", "normal": f"{TEX}/{f}/{f}_normal.png", "normal_scale": ns,
                  "roughness": rough, "uv_scale": uvs}
MACRO = {"albedo": "res://assets/custom/characters/v2/textures/cloth_macro_albedo.png",
         "normal": "res://assets/custom/characters/v2/textures/cloth_macro_normal.png", "normal_scale": 0.6}
# denim's library albedo is blue (not tint-ready): use the neutral cotton albedo with the denim twill normal
FABRICS["fabric_denim"]["albedo"] = f"{TEX}/fabric_cotton/fabric_cotton_albedo.png"
# leather: neutral grain albedo (tintable) + the library's leather normal
FABRICS["leather"] = {"albedo": f"{TEX}/fabric_felt/fabric_felt_albedo.png", "normal": f"{TEX}/leather/leather_normal.png",
                      "normal_scale": 1.0, "roughness": 0.7, "uv_scale": 0.5}
# straw hats: the canvas weave read as a coarse plait
# straw: woven wheat plait with its colour baked in ("color" white = the hat colour does not tint it)
V2T = "res://assets/custom/characters/v2/textures"
FABRICS["straw"] = {"albedo": f"{V2T}/straw_albedo.png", "normal": f"{V2T}/straw_normal.png", "normal_scale": 1.0,
                    "roughness": 0.8, "uv_scale": 1.2, "color": "#ffffff"}
# ribbon band of a straw hat: the hat colour itself (not the pale trim tone other hats use)
FABRICS["ribbon"] = {"albedo": f"{TEX}/fabric_cotton/fabric_cotton_albedo.png", "normal": f"{TEX}/fabric_cotton/fabric_cotton_normal.png",
                     "normal_scale": 0.8, "roughness": 0.55, "uv_scale": 0.8, "raw_trim": True}

parts = {}
for path in sorted(glob.glob(ROOT + "/tools/charart/cache/meta3/*.json")):
    m = json.load(open(path))
    k = f"{m['slot']}/{m['id']}"
    e = parts.setdefault(k, {"label": m["label"], "v": 3, "builds": [], "mask": {}, "hides": m.get("hides", []),
                             "replaces": m.get("replaces", []), "fabric": m.get("fabric", {}), "colours": m.get("colours", {}),
                             "tris": {}})
    b = m["build"]
    sub = "" if b == "slim" else b + "/"
    if not os.path.exists(f"{V2}/{m['slot']}/{sub}{m['id']}.glb"):
        continue
    e["builds"].append(b)
    e["tris"][b] = m["tris"]
    if m.get("mask"):
        e["mask"][b] = m["mask"]
    if m.get("cover"):
        e.setdefault("cover", {})[b] = m["cover"]
    if m.get("drapes"):                   # skirt-type cloth: the player's floor sit becomes side-saddle (or bench only)
        e.setdefault("drapes", []).append(b)

cat = json.load(open(V2 + "/catalogue.json"))
for slot, entries in cat["parts"].items():
    if slot in ("body", "hair"):
        continue
    for e in entries:
        pid = e["id"].replace("ca2_", "")
        k = f"{slot}/{pid}"
        if k in parts:
            continue
        builds = [b for b in BUILDS if os.path.exists(f"{V2}/{slot}/{'' if b == 'slim' else b + '/'}{pid}.glb")]
        parts[k] = {"label": e.get("label", pid), "v": 2, "builds": builds, "mask": {}, "replaces": e.get("replaces", []),
                    "hides": [h for h in e.get("hides", []) if h != "HairTop"], "fabric": {}, "colours": e.get("colours", {})}

# per-body-type variant info (body_types.json): every part gets fem + masc blocks; the runtime resolves the file by body id
for k, e in parts.items():
    g = BODY_TYPES.get("garments", {}).get(k, {})
    fem_b = [b for b in e["builds"] if b not in MASC]
    masc_b = [b for b in e["builds"] if b in MASC]
    mi = dict(g.get("masc", {}))
    mi.setdefault("status", "designed" if k in BODY_TYPES.get("designed", []) else "refit")
    mi["builds"] = masc_b
    e["body_types"] = {"fem": dict(g.get("fem", {}), status=g.get("fem", {}).get("status", "designed"), builds=fem_b), "masc": mi}

missing = []
for slot, ids in CREATOR.items():
    for pid in ids:
        p = parts.get(f"{slot}/{pid}")
        # owner (SPEC v15): no child player body, so the creator needs the player builds; the child build is for NPC children
        if p is None or (slot != "acc" and not set(PLAYER_BUILDS) <= set(p["builds"])):
            missing.append((slot, pid, p and p["builds"]))
out = {"version": 3, "owner": "wardrobe (tools/charart/wardrobe.py, wardrobe_hats.py, wardrobe_index.py)",
       "notes": "mask zones are in mesh space (Y up); see wardrobe.gd. creator = offered parts in order, first = default.",
       "creator": {c: [i for i in ids if f"{c}/{i}" not in HIDDEN] for c, ids in CREATOR.items()},
       "hidden": HIDDEN, "hidden_masc": HIDDEN_MASC, "skirt_side_sit_enabled": SKIRT_SIDE_SIT_ENABLED, "retired": RETIRED, "fabrics": FABRICS, "macro": MACRO, "parts": parts}
json.dump(out, open(V2 + "/wardrobe.json", "w"), indent=1)
print("wardrobe.json:", len(parts), "parts;", "creator parts missing a build:", missing or "none")
