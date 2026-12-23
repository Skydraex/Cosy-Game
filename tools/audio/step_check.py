"""Footstep level / character check (Audio team, P39).

    python3 tools/audio/step_check.py [--json out.json] [--wav-dir DIR]

For every step set in tools/audio/sfx_bank.json it reports, per file: peak dBFS, crest factor, 10-90 %
attack time, share of energy below 150 Hz (the "thud"), spectral centroid. It then simulates a 6 s walk and a
6 s run exactly the way the game mixes them (bank trim, +-pitch and +-dB randomisation, no-repeat variant
pick, Godot inverse-distance attenuation at the default camera distance, SFX and Master default bus gains)
and reports short-term (3 s) LUFS and true-ish peak at the Master output. Music tracks are measured at the
same output for reference (MUSIC_BASE_DB and default Music/Master settings).
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import sys

import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy.signal import resample_poly

ROOT = os.environ.get("HV_AUDIO_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BANK = os.environ.get("HV_AUDIO_BANK") or os.path.join(os.path.dirname(__file__), "sfx_bank.json")  # env overrides: compare against an old tree
SR = 44100

# Game defaults (src/audio/audio_director.gd apply_settings, player_camera DEFAULT_ZOOM, step tuning in audio.gd)
MASTER_LIN, SFX_LIN, MUSIC_LIN = 0.8, 0.8, 0.7
MUSIC_BASE_DB = -3.0
CAM_DIST = 5.5            # camera boom 5 m, pivot ~1.5 m above the feet
STEP_UNIT_SIZE = 4.5      # AudioStreamPlayer3D.unit_size used for steps (keep in sync with audio_director.gd)
RUN_DB = 1.5              # extra gain for run steps when there is no dedicated _run set
VOL_RAND_DB = 2.0


def db(x):
    return 20 * np.log10(max(float(x), 1e-12))


def load(path):
    x, sr = sf.read(path, always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        x = resample_poly(x, SR, sr)
    return x


def res_path(p):
    return os.path.join(ROOT, p.replace("res://", ""))


def file_stats(x):
    pk = np.max(np.abs(x)) + 1e-12
    rms = np.sqrt(np.mean(x[: max(1, int(0.15 * SR))] ** 2)) + 1e-12
    env = np.convolve(np.abs(x), np.ones(int(0.002 * SR)) / int(0.002 * SR), mode="same")
    i_pk = int(np.argmax(env))
    a10 = np.argmax(env[: i_pk + 1] >= 0.1 * env[i_pk])
    a90 = np.argmax(env[: i_pk + 1] >= 0.9 * env[i_pk])
    nf = 1 << int(np.ceil(np.log2(max(len(x), 1 << 14))))
    spec = np.abs(np.fft.rfft(x, n=nf)) ** 2 + 1e-30
    f = np.fft.rfftfreq(nf, 1 / SR)
    low = spec[f < 150].sum() / spec.sum()
    cen = float((spec * f).sum() / spec.sum())
    return {"peak_db": round(db(pk), 1), "crest_db": round(db(pk / rms), 1),
            "attack_ms": round((a90 - a10) / SR * 1000, 1), "low150_pct": round(100 * low, 1),
            "centroid_hz": int(cen)}


def godot_inverse_att_db(dist, unit):
    # AudioStreamPlayer3D INVERSE_DISTANCE: linear_to_db(1 / (d / unit_size)), capped by max_db (+3 dB)
    return min(db(1.0 / (dist / unit)), 3.0)


def simulate(entry, interval, run=False, secs=6.0, seed=3):
    rng = np.random.default_rng(seed)
    paths = entry["paths"]
    clips = [load(res_path(p)) for p in paths]
    out = np.zeros(int((secs + 1.0) * SR))
    t, last = 0.25, -1
    bus = db(SFX_LIN) + db(MASTER_LIN) + godot_inverse_att_db(CAM_DIST, entry.get("unit", STEP_UNIT_SIZE))
    vr = float(entry.get("vrand", 0.0))
    while t < secs:
        i = int(rng.integers(len(clips)))
        if len(clips) > 1 and i == last:
            i = (i + 1 + int(rng.integers(len(clips) - 1))) % len(clips)
        last = i
        ps = 1 + rng.uniform(-entry["pitch"], entry["pitch"])
        c = clips[i]
        c = np.interp(np.arange(0, len(c) - 1, ps), np.arange(len(c)), c)  # resample = pitch shift like Godot
        g = entry["vol"] + bus + rng.uniform(-vr, vr) + (entry.get("run_db", 0.0) if run else 0.0)
        a = int(t * SR)
        out[a:a + len(c)] += c[: len(out) - a] * 10 ** (g / 20)
        t += interval * rng.uniform(0.97, 1.03)
    return out


def st_lufs(x):
    meter = pyln.Meter(SR, block_size=3.0)
    vals = []
    hop = int(0.5 * SR)
    for a in range(0, len(x) - int(3 * SR), hop):
        seg = x[a:a + int(3 * SR)]
        try:
            vals.append(meter.integrated_loudness(np.stack([seg, seg], 1)))  # dual-mono: centred 3D voice in both speakers
        except Exception:
            pass
    vals = [v for v in vals if np.isfinite(v)]
    return (round(float(np.max(vals)), 1), round(float(np.mean(vals)), 1)) if vals else (None, None)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--wav-dir")
    ap.add_argument("--music", action="store_true")
    ap.add_argument("--wav", nargs="*", help="analyse game recordings instead (tests/audio_footstep_test.tscn)")
    a = ap.parse_args()
    if a.wav:
        for p in a.wav:
            x, sr = sf.read(p, always_2d=True)
            if sr != SR:
                x = resample_poly(x, SR, sr, axis=0)
            meter = pyln.Meter(SR, block_size=3.0)
            st = []
            for s0 in range(0, len(x) - 3 * SR, SR // 2):
                v = meter.integrated_loudness(x[s0:s0 + 3 * SR])
                if np.isfinite(v):
                    st.append(v)
            integ = pyln.Meter(SR).integrated_loudness(x)
            print(f"{os.path.basename(p):18s} {len(x) / SR:5.1f} s  sample peak {db(np.max(np.abs(x))):6.1f} dBFS  "
                  f"short-term LUFS max {max(st):6.1f} median {float(np.median(st)):6.1f}  integrated {integ:6.1f}")
        return
    bank = json.load(open(BANK))
    report = {"sets": {}, "walk": {}, "music": {}}
    steps = sorted(k for k in bank if k.startswith("step_") and not k.endswith("_run"))
    print(f"{'set':16s} n  {'peak':>6s} {'crest':>6s} {'atk ms':>6s} {'<150Hz%':>7s} {'centroid':>8s}  | walk ST-LUFS max/mean  pk | jog mean | sprint ST-LUFS max/mean  pk")
    for name in steps:
        e = bank[name]
        st = [file_stats(load(res_path(p))) for p in e["paths"]]
        avg = {k: round(float(np.mean([s[k] for s in st])), 1) for k in st[0]}
        walk = simulate(e, 0.52)
        jog = simulate(e, 0.31)              # the player's default move speed (4.8 m/s) uses the walk set
        jl = st_lufs(jog)
        re = bank.get(name + "_run", dict(e, run_db=e.get("run_db", RUN_DB)))
        run = simulate(re, 0.36, run=True)
        wl, rl = st_lufs(walk), st_lufs(run)
        wp, rp = round(db(np.max(np.abs(walk))), 1), round(db(np.max(np.abs(run))), 1)
        report["sets"][name] = {"n": len(e["paths"]), "avg": avg, "files": st, "vol": e["vol"]}
        report["walk"][name] = {"walk_st_lufs_max": wl[0], "walk_st_lufs_mean": wl[1], "walk_peak_db": wp,
                                "jog_st_lufs_max": jl[0], "jog_st_lufs_mean": jl[1], "jog_peak_db": round(db(np.max(np.abs(jog))), 1),
                                "run_st_lufs_max": rl[0], "run_st_lufs_mean": rl[1], "run_peak_db": rp}
        print(f"{name:16s} {len(e['paths'])}  {avg['peak_db']:6.1f} {avg['crest_db']:6.1f} {avg['attack_ms']:6.1f} "
              f"{avg['low150_pct']:7.1f} {avg['centroid_hz']:8.0f}  | {wl[0]!s:>6s} {wl[1]!s:>6s} {wp:6.1f} | {jl[1]!s:>6s} | {rl[0]!s:>6s} {rl[1]!s:>6s} {rp:6.1f}")
        if a.wav_dir:
            os.makedirs(a.wav_dir, exist_ok=True)
            sf.write(os.path.join(a.wav_dir, f"{name}_walk.wav"), walk, SR)
            sf.write(os.path.join(a.wav_dir, f"{name}_run.wav"), run, SR)
    if a.music:
        meter = pyln.Meter(SR)
        g = MUSIC_BASE_DB + db(MUSIC_LIN) + db(MASTER_LIN)
        for p in sorted(glob.glob(os.path.join(ROOT, "assets/audio/music/*.ogg"))):
            x, sr = sf.read(p, always_2d=True)
            x = x[: sr * 60] * 10 ** (g / 20)
            if sr != SR:
                x = resample_poly(x, SR, sr, axis=0)
            L = meter.integrated_loudness(x)
            report["music"][os.path.basename(p)] = round(L, 1)
            print(f"music {os.path.basename(p):14s} integrated (first 60 s, at Master) {L:6.1f} LUFS")
    if a.json:
        json.dump(report, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    sys.exit(main())
