#!/usr/bin/env python3
"""Before/after tables for two QA sweep runs (JSON dirs from tests/qa_sweep_all.tscn).
   python3 tools/qa/qa_compare.py team/qa/raw_v1 /tmp/qa_v2   -> markdown on stdout
Village = within VILLAGE_R m of the fountain (0, 0), floating + overlap + reachability (SPEC v35 gate: S1 + S2 = 0)."""
import json, os, sys, math, collections
VILLAGE_R = 60.0
OWNERS = ["world", "lookdev", "props", "interiors", "systems", "content", "housing", "wardrobe"]
def load(d):
    out = []
    for n in ["floating", "overlap", "reachability", "scale", "rules"]:
        p = os.path.join(d, n + ".json")
        if os.path.exists(p):
            for f in json.load(open(p))["findings"]: out.append((n, f))
    return out
a, b = load(sys.argv[1]), load(sys.argv[2])
def cnt(rows, own):
    c = collections.Counter(f["sev"] for _, f in rows if f["owner"] == own)
    return c
print("| owner | v1 S1 | v1 S2 | v1 S3 | v2 S1 | v2 S2 | v2 S3 |\n|---|---|---|---|---|---|---|")
for o in OWNERS + sorted({f["owner"] for _, f in a + b} - set(OWNERS)):
    x, y = cnt(a, o), cnt(b, o)
    print(f"| {o} | {x['S1']} | {x['S2']} | {x['S3']} | {y['S1']} | {y['S2']} | {y['S3']} |")
print(f"| **all** | {sum(1 for _,f in a if f['sev']=='S1')} | {sum(1 for _,f in a if f['sev']=='S2')} | {sum(1 for _,f in a if f['sev']=='S3')} | {sum(1 for _,f in b if f['sev']=='S1')} | {sum(1 for _,f in b if f['sev']=='S2')} | {sum(1 for _,f in b if f['sev']=='S3')} |")
print("\n**Village centre (within %d m of the fountain), v35 gate = S1 + S2 must be 0**\n" % VILLAGE_R)
print("| sweep | v1 S1 | v1 S2 | v2 S1 | v2 S2 | v2 S3 |\n|---|---|---|---|---|---|")
def vil(rows, sw):
    return collections.Counter(f["sev"] for n, f in rows if n == sw and math.hypot(f["x"], f["z"]) <= VILLAGE_R)
tot = 0
for sw in ["floating", "overlap", "reachability", "rules"]:
    x, y = vil(a, sw), vil(b, sw)
    tot += y["S1"] + y["S2"]
    print(f"| {sw} | {x['S1']} | {x['S2']} | {y['S1']} | {y['S2']} | {y['S3']} |")
print(f"\n**v35 village gate: {'PASS' if tot == 0 else 'FAIL'} ({tot} S1/S2 left)**")
