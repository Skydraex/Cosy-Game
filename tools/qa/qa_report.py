#!/usr/bin/env python3
"""Build team/qa/QA_SWEEP_v<N>.md from the qa_*_sweep JSON files (tests/qa_sweep_all.tscn).
   python3 tools/qa/qa_report.py /tmp/qa_out team/qa/QA_SWEEP_v1.md [--shots /tmp/qa_out/shots.json] [--max-per-owner 60]
Findings are grouped by owner team, sorted by severity then size. Near-duplicates (same kind, same object type, within
3 m) are folded into one line with a count. shots.json maps a finding key "<sweep>:<index>" to a screenshot path."""
import json, os, sys, math, collections

OWNERS = [("world", "World: terrain, scatter, cliffs, piers"), ("lookdev", "Lookdev: trees, waterfall"), ("props", "Props"),
          ("interiors", "Interiors"), ("systems", "Systems: NPCs, events"), ("content", "Content: nodes, bugs"),
          ("housing", "Housing"), ("wardrobe", "Wardrobe")]
SEV = {"S1": 0, "S2": 1, "S3": 2}
WATERFALL = (-284.0, 228.0)       # World marker "waterfall" / "waterfall_pool" on the v31 map

def load(d):
    out = {}
    for n in ["floating", "overlap", "reachability", "scale", "rules"]:
        p = os.path.join(d, n + ".json")
        if os.path.exists(p):
            out[n] = json.load(open(p))
    return out

def fold(items):
    """Fold same kind + same object family within 3 m."""
    groups = []
    for sweep, i, f in items:
        fam = f["path"].split("#")[0]
        fam = fam.rstrip("0123456789_@")
        hit = None
        for g in groups:
            h = g[0][2]
            if h["kind"] == f["kind"] and g[1] == fam and math.hypot(h["x"] - f["x"], h["z"] - f["z"]) < 3.0:
                hit = g; break
        if hit: hit[2].append((sweep, i, f))
        else: groups.append([(sweep, i, f), fam, []])
    return groups

def main():
    src, dst = sys.argv[1], sys.argv[2]
    shots = {}
    maxper = 60
    a = sys.argv[3:]
    if "--shots" in a: shots = json.load(open(a[a.index("--shots") + 1]))
    if "--max-per-owner" in a: maxper = int(a[a.index("--max-per-owner") + 1])
    data = load(src)
    by_owner = collections.defaultdict(list)
    for sweep, d in data.items():
        for i, f in enumerate(d["findings"]):
            # the village waterfall and its rocks are Lookdev's (producer routing); World keeps the rest of the features
            if f["owner"] == "world" and math.hypot(f["x"] - WATERFALL[0], f["z"] - WATERFALL[1]) < 45.0 and not f["kind"].startswith("npc_"):
                f["owner"] = "lookdev"
            by_owner[f["owner"]].append((sweep, i, f))
    lines = []
    total = sum(len(v) for v in by_owner.values())
    lines.append("## Counts per owner (raw findings, before folding)\n")
    lines.append("| owner | S1 | S2 | S3 | total |\n|---|---|---|---|---|")
    for o, title in OWNERS + [(k, k) for k in by_owner if k not in dict(OWNERS)]:
        v = by_owner.get(o, [])
        c = collections.Counter(f["sev"] for _, _, f in v)
        lines.append(f"| {title} | {c['S1']} | {c['S2']} | {c['S3']} | {len(v)} |")
    lines.append(f"| **all** | | | | **{total}** |\n")
    lines.append("## Village centre (SPEC v35 gate: floating, overlap and reachability must be 0 within 60 m of the fountain)\n")
    lines.append("| sweep | S1 | S2 | S3 |\n|---|---|---|---|")
    for sweep, d in data.items():
        vc = collections.Counter(f["sev"] for f in d["findings"] if math.hypot(f["x"], f["z"]) <= 60.0 and not f["kind"].startswith("scale"))
        lines.append(f"| {sweep} | {vc['S1']} | {vc['S2']} | {vc['S3']} |")
    lines.append("")
    lines.append("## Sweep stats\n")
    for sweep, d in data.items():
        st = {k: v for k, v in d["stats"].items() if k != "categories"}
        lines.append(f"- **{sweep}**: `{json.dumps(st)}`")
    if "scale" in data and "categories" in data["scale"]["stats"]:
        lines.append("\n## Scale table (world-space, at spawn; player = %.2f m)\n" % data["scale"]["stats"].get("player_height", 1.7))
        lines.append("| category | n | min | median | max | expected | median / player | types |\n|---|---|---|---|---|---|---|---|")
        for cat, c in sorted(data["scale"]["stats"]["categories"].items()):
            types = ", ".join(f"{k} {v}" for k, v in sorted(c["types"].items(), key=lambda kv: -kv[1])[:6])
            lines.append(f"| {cat} ({c['measure']}) | {c['n']} | {c['min']} | {c['median']} | {c['max']} | {c['band'][0]}-{c['band'][1]} | {c['vs_player_median']} | {types} |")
    lines.append("\n## Findings by owner\n")
    lines.append("Columns: severity, kind, position x / z (map grid cell), object path, detail. Folded rows show `xN` for near-duplicates within 3 m.\n")
    for o, title in OWNERS + [(k, k) for k in by_owner if k not in dict(OWNERS)]:
        v = sorted(by_owner.get(o, []), key=lambda t: (SEV.get(t[2]["sev"], 3), -abs(t[2].get("value", 0))))
        lines.append(f"### {title} ({len(v)})\n")
        if not v:
            lines.append("No findings from these sweeps.\n"); continue
        groups = fold(v)
        lines.append("| sev | kind | x / z (cell) | object | detail | shot |\n|---|---|---|---|---|---|")
        for g in groups[:maxper]:
            sweep, i, f = g[0]
            n = 1 + len(g[2])
            shot = shots.get(f"{sweep}:{i}", "")
            if not shot:          # or keyed by a path substring / position "x,z" (nearest within 6 m)
                for k, v in shots.items():
                    if ":" in k and k.split(":")[0] in ("floating", "overlap", "reachability", "scale"): continue
                    if "," in k:
                        try:
                            kx, kz = (float(t) for t in k.split(","))
                            if math.hypot(kx - f["x"], kz - f["z"]) < 6.0: shot = v; break
                        except ValueError: pass
                    elif k in f["path"]: shot = v; break
            shot = f"[shot]({os.path.relpath(shot, os.path.dirname(dst))})" if shot else ""
            path = f["path"].replace("|", "/")
            lines.append(f"| {f['sev']} | {f['kind']}{' x%d' % n if n > 1 else ''} | {f['x']:.1f} / {f['z']:.1f} ({f['cell']}) | `{path}` | {f['detail'].replace('|', '/')} | {shot} |")
        if len(groups) > maxper:
            lines.append(f"\n... {len(groups) - maxper} more folded rows in the JSON (team/qa/raw/).")
        lines.append("")
    body = "\n".join(lines)
    head = open(dst).read().split("<!-- GENERATED -->")[0] if os.path.exists(dst) else "# QA sweep\n\n"
    open(dst, "w").write(head + "<!-- GENERATED -->\n" + body + "\n")
    print(f"wrote {dst}: {total} findings")

if __name__ == "__main__":
    main()
