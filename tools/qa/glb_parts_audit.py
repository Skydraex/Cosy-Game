#!/usr/bin/env python3
"""Offline asset check for the QA sweep (no engine): per GLB, the AABB of every mesh part (glTF POSITION accessor
min/max under the node hierarchy) and whether every part touches the part(s) under it, starting from the lowest one.
Finds floating crowns, bulbs above lamps, detached roof pieces at the asset level.
   python3 tools/qa/glb_parts_audit.py assets/custom/environment/trees [more dirs/files] [--json out.json] [--gap 0.05]
Words in ALLOW (lights, flames, bunting...) may float on purpose. Scale-free: gaps are in the GLB's own metres."""
import json, struct, sys, os, math

ALLOW = ["glow", "flame", "fire", "light", "bunting", "flag", "rope", "string", "smoke", "halo", "spark", "fx", "water", "leaf_fall",
         "petal", "bubble", "mote", "cloud", "blade", "sail"]

def read_glb(p):
    b = open(p, "rb").read()
    if b[:4] != b"glTF": return None
    off = 12
    while off < len(b):
        ln, typ = struct.unpack_from("<II", b, off)
        if typ == 0x4E4F534A: return json.loads(b[off + 8: off + 8 + ln])
        off += 8 + ln
    return None

def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]

def node_mat(n):
    if "matrix" in n:
        m = n["matrix"]; return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    t = n.get("translation", [0, 0, 0]); r = n.get("rotation", [0, 0, 0, 1]); s = n.get("scale", [1, 1, 1])
    x, y, z, w = r
    R = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[R[i][0] * s[0], R[i][1] * s[1], R[i][2] * s[2], t[i]] for i in range(3)] + [[0, 0, 0, 1]]

def xf_box(m, lo, hi):
    pts = [(x, y, z) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    out = [[sum(m[i][k] * p[k] for k in range(3)) + m[i][3] for i in range(3)] for p in pts]
    return [min(o[i] for o in out) for i in range(3)], [max(o[i] for o in out) for i in range(3)]

def parts(g):
    out = []
    scene = g["scenes"][g.get("scene", 0)]
    def walk(ni, pm):
        n = g["nodes"][ni]
        m = mat_mul(pm, node_mat(n))
        if "mesh" in n:
            mesh = g["meshes"][n["mesh"]]
            lo, hi = [1e9] * 3, [-1e9] * 3
            for pr in mesh["primitives"]:
                acc = g["accessors"][pr["attributes"]["POSITION"]]
                a, b = xf_box(m, acc["min"], acc["max"])
                lo = [min(lo[i], a[i]) for i in range(3)]; hi = [max(hi[i], b[i]) for i in range(3)]
            out.append({"name": n.get("name", mesh.get("name", "?")), "lo": lo, "hi": hi})
        for c in n.get("children", []): walk(c, m)
    I = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]
    for r in scene["nodes"]: walk(r, I)
    return out

def touch(a, b, g):
    return all(a["lo"][i] - g <= b["hi"][i] and b["lo"][i] - g <= a["hi"][i] for i in range(3))

def audit(p, gap):
    g = read_glb(p)
    if not g: return None
    ps = parts(g)
    if not ps: return None
    lo = min(range(len(ps)), key=lambda i: ps[i]["lo"][1])
    base_y = ps[lo]["lo"][1]
    conn = {lo}
    for i, q in enumerate(ps):
        if q["lo"][1] <= base_y + 0.03: conn.add(i)
    ch = True
    while ch:
        ch = False
        for i in range(len(ps)):
            if i in conn: continue
            if any(touch(ps[i], ps[j], gap) for j in conn): conn.add(i); ch = True
    issues = []
    for i, q in enumerate(ps):
        if i in conn: continue
        if any(w in q["name"].lower() for w in ALLOW): continue
        under = [ps[j]["hi"][1] for j in conn if ps[j]["lo"][0] <= q["hi"][0] and ps[j]["hi"][0] >= q["lo"][0] and ps[j]["lo"][2] <= q["hi"][2] and ps[j]["hi"][2] >= q["lo"][2] and ps[j]["hi"][1] <= q["lo"][1] + gap]
        vgap = q["lo"][1] - max(under) if under else None
        issues.append({"part": q["name"], "lo": [round(v, 3) for v in q["lo"]], "hi": [round(v, 3) for v in q["hi"]], "gap_above_support": None if vgap is None else round(vgap, 3)})
    allhi = max(q["hi"][1] for q in ps)
    return {"file": p, "parts": len(ps), "height": round(allhi - base_y, 3), "base_y": round(base_y, 3), "detached": issues,
            "part_list": [{"name": q["name"], "lo": [round(v, 3) for v in q["lo"]], "hi": [round(v, 3) for v in q["hi"]]} for q in ps]}

def main():
    args = sys.argv[1:]
    out = None; gap = 0.05
    if "--json" in args: out = args[args.index("--json") + 1]; args = [a for a in args if a not in ("--json", out)]
    if "--gap" in args: gap = float(args[args.index("--gap") + 1]); args = [a for a in args if a not in ("--gap", str(gap))]
    files = []
    for a in args:
        if os.path.isdir(a):
            for r, _, fs in os.walk(a):
                files += [os.path.join(r, f) for f in fs if f.endswith(".glb")]
        elif a.endswith(".glb"): files.append(a)
    res = []
    for f in sorted(files):
        r = audit(f, gap)
        if r is None: continue
        res.append(r)
        if r["detached"]:
            print(f"DETACHED {f}: {len(r['detached'])} of {r['parts']} parts (h {r['height']} m, base y {r['base_y']})")
            for d in r["detached"][:6]: print(f"    {d['part']}  gap {d['gap_above_support']}  lo {d['lo']} hi {d['hi']}")
    print(f"{len(res)} GLBs checked, {sum(1 for r in res if r['detached'])} with detached parts")
    if out: json.dump(res, open(out, "w"), indent=1)

if __name__ == "__main__":
    main()
