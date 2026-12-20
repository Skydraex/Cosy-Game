"""Prints the clip table for assets/custom/animations/README.md from tools/anim/baked/*.json."""
import json, glob, os
rows = []
for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "baked", "*.json"))):
    d = json.load(open(f))
    if d["name"].startswith("test_"):
        continue
    L = (d["frames"] - 1) / d["fps"]
    imp = "" if d.get("impact") is None else "%.3f (%.2fs, f%d)" % (d["impact"], d["impact"] * L, round(d["impact"] * L * d["fps"]))
    ev = ", ".join("%s %.3f" % (k, v) for k, v in (d.get("events") or {}).items())
    sp = "" if not d.get("speed") else "%.2f m/s" % d["speed"]
    rows.append("| `%s` | %.2f | %s | %s | %s | %s | %s | %s |" % (
        d["name"], L, "loop" if d["loop"] else "once", imp or "–", ev or "–", d.get("held") or "–",
        d.get("replaces") or "–", (sp + " " if sp else "") + d.get("notes", "")))
print("| clip | length s | loop | impact (normalized, sec, frame@30) | events (normalized) | authored with | replaces | notes |")
print("|---|---|---|---|---|---|---|---|")
print("\n".join(rows))
