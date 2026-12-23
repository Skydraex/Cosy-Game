#!/usr/bin/env python3
"""Summarise a Hearthvale PerfTelemetry session (src/debug/perf_telemetry.gd).

Usage: python3 tools/perf_report.py <perf_YYYYMMDD_HHMMSS.csv | perf_logs dir> [--top 15]
With a directory, the newest session is used. Prints the session header (hardware, settings), then per area:
samples, avg / p5 / min FPS, avg frame ms, p95 frame ms, hitches, avg and max draw calls and primitives; then the
worst hitches with their context. Standard library only.
"""
import csv, json, os, sys, statistics as st

def pct(vals, p):
    if not vals: return 0.0
    v = sorted(vals)
    return v[min(len(v) - 1, max(0, int(round(p / 100.0 * (len(v) - 1)))))]

def fnum(s, d=0.0):
    try: return float(s)
    except (TypeError, ValueError): return d

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    top = 15
    if "--top" in sys.argv:
        top = int(sys.argv[sys.argv.index("--top") + 1]); args = [a for a in args if a != str(top)]
    if not args:
        print(__doc__); return 2
    path = args[0]
    if os.path.isdir(path):
        csvs = sorted(f for f in os.listdir(path) if f.startswith("perf_") and f.endswith(".csv"))
        if not csvs: print("no perf_*.csv in", path); return 1
        path = os.path.join(path, csvs[-1])
    hdr_path = os.path.splitext(path)[0] + ".json"
    print("session:", os.path.basename(path))
    if os.path.exists(hdr_path):
        with open(hdr_path, encoding="utf-8") as f: h = json.load(f)
        for k in ["game_version", "build_commit", "os", "cpu", "cpu_threads", "ram_gb", "gpu", "gpu_vendor", "gpu_driver",
                  "rendering_method", "rendering_driver", "screen", "window", "window_mode", "vsync", "msaa_3d",
                  "scaling_3d_mode", "scaling_3d_scale", "directional_shadow_size", "max_fps"]:
            if k in h: print(f"  {k:24} {h[k]}")
    samples, hitches = [], []
    with open(path, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r.get("kind") == "sample": samples.append(r)
            elif r.get("kind") == "hitch": hitches.append(r)
    if not samples:
        print("no sample rows"); return 1
    dur = fnum(samples[-1]["t_s"])
    fps_all = [fnum(r["fps"]) for r in samples]
    print(f"\n{len(samples)} samples over {dur/60:.1f} min, {len(hitches)} hitches (>50 ms). "
          f"Overall FPS avg {st.mean(fps_all):.1f}, p5 {pct(fps_all, 5):.1f}, min {min(fps_all):.1f}")
    areas = {}
    for r in samples: areas.setdefault(r["area"] or "?", []).append(r)
    hit_by_area = {}
    for r in hitches: hit_by_area[r["area"] or "?"] = hit_by_area.get(r["area"] or "?", 0) + 1
    print(f"\n{'area':28} {'n':>5} {'fps avg':>8} {'p5':>6} {'min':>6} {'ms avg':>7} {'ms p95':>7} {'hitch':>6} "
          f"{'draws avg':>9} {'max':>6} {'prims avg':>10} {'max':>9}")
    for a, rows in sorted(areas.items(), key=lambda kv: -len(kv[1])):
        fps = [fnum(r["fps"]) for r in rows]
        ms = [fnum(r["ft_avg_ms"]) for r in rows]
        p95 = [fnum(r["ft_p95_ms"]) for r in rows]
        dc = [fnum(r["draw_calls"]) for r in rows]
        pr = [fnum(r["primitives"]) for r in rows]
        print(f"{a[:28]:28} {len(rows):5d} {st.mean(fps):8.1f} {pct(fps, 5):6.1f} {min(fps):6.1f} {st.mean(ms):7.1f} "
              f"{pct(p95, 95):7.1f} {hit_by_area.get(a, 0):6d} {st.mean(dc):9.0f} {max(dc):6.0f} {st.mean(pr):10.0f} {max(pr):9.0f}")
    mem = [fnum(r["static_mb"]) for r in samples]
    vid = [fnum(r["video_mb"]) for r in samples]
    print(f"\nmemory: static avg {st.mean(mem):.0f} MB max {max(mem):.0f} MB; video avg {st.mean(vid):.0f} MB max {max(vid):.0f} MB")
    if hitches:
        print(f"\nworst {min(top, len(hitches))} hitches:")
        print(f"{'t (s)':>8} {'ms':>7} {'area':22} {'near':18} {'action':12} {'indoors':>7} {'swim':>4} {'npcs':>4} {'draws':>6}")
        for r in sorted(hitches, key=lambda r: -fnum(r["ft_max_ms"]))[:top]:
            print(f"{fnum(r['t_s']):8.1f} {fnum(r['ft_max_ms']):7.0f} {r['area'][:22]:22} {r['near'][:18]:18} "
                  f"{r['last_action'][:12]:12} {r['indoors']:>7} {r['swimming']:>4} {r['npcs_near']:>4} {r['draw_calls']:>6}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
