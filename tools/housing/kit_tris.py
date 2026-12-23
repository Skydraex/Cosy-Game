"""Triangle counts + material slots + bounds per housing kit piece (plain python, no Blender).
usage: python3 tools/housing/kit_tris.py                 # current assets/custom/housing/*.glb
       python3 tools/housing/kit_tris.py --ref <git-rev>   # before/after table against the GLBs at that revision
Prints one line per piece: name, triangles (before -> after), material slots, bounds size; flags any change in materials or size.
"""
import json, struct, glob, os, sys, subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DIR = os.path.join(ROOT, "assets", "custom", "housing")
KIT = ("wall_", "corner", "roof_", "floor_", "ceil_", "door_leaf", "fireplace", "porch_light")


def info(blob):
    l = struct.unpack("<I", blob[12:16])[0]
    j = json.loads(blob[20:20 + l])
    tris, mn, mx = 0, [1e9] * 3, [-1e9] * 3
    for m in j.get("meshes", []):
        for pr in m["primitives"]:
            if "indices" in pr:
                tris += j["accessors"][pr["indices"]]["count"] // 3
            a = j["accessors"][pr["attributes"]["POSITION"]]
            mn = [min(mn[i], a["min"][i]) for i in range(3)]
            mx = [max(mx[i], a["max"][i]) for i in range(3)]
    mats = sorted(m.get("name", "") for m in j.get("materials", []))
    size = tuple(round(mx[i] - mn[i], 2) for i in range(3))
    return tris, mats, size


def main():
    ref = sys.argv[sys.argv.index("--ref") + 1] if "--ref" in sys.argv else None
    rows, tot0, tot1 = [], 0, 0
    for p in sorted(glob.glob(os.path.join(DIR, "*.glb"))):
        name = os.path.basename(p)[:-4]
        if not name.startswith(KIT):
            continue
        t1, m1, s1 = info(open(p, "rb").read())
        line = "%-16s %7d" % (name, t1)
        if ref:
            try:
                old = subprocess.run(["git", "-C", ROOT, "show", "%s:assets/custom/housing/%s.glb" % (ref, name)], capture_output=True, check=True).stdout
                t0, m0, s0 = info(old)
                flags = ("" if m0 == m1 else " MATERIALS CHANGED %s -> %s" % (m0, m1)) + \
                        ("" if all(abs(a - b) <= 0.06 for a, b in zip(s0, s1)) else " SIZE %s -> %s" % (s0, s1))
                line = "%-16s %7d -> %6d  (%3d%%)  %s%s" % (name, t0, t1, round(100 * t1 / max(1, t0)), ",".join(m1), flags)
                tot0 += t0
            except subprocess.CalledProcessError:
                line += "  (new)"
        else:
            line += "  %s  size %s" % (",".join(m1), s1)
        tot1 += t1
        rows.append(line)
    print("[kit_tris] piece            before ->  after" if ref else "[kit_tris] piece            tris")
    for r in rows:
        print("[kit_tris] " + r)
    print("[kit_tris] TOTAL %d -> %d" % (tot0, tot1) if ref else "[kit_tris] TOTAL %d" % tot1)


if __name__ == "__main__":
    main()
