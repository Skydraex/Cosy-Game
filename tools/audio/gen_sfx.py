"""Hearthvale SFX generator (Audio team).

Renders every sound effect to assets/audio/sfx/<name>[_<n>].ogg (mono, 44.1 kHz, Vorbis q5) and
writes src/audio/sound_bank.gd (names -> variant paths + mix settings) for the Godot side.

    python3 tools/audio/gen_sfx.py            # all
    python3 tools/audio/gen_sfx.py chop step  # only names starting with these prefixes

Every sound is pure synthesis (modal, FM, Karplus-Strong, filtered noise) -> CC0, our own work.
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import dsp  # noqa: E402
from dsp import SR, secs, tvec  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio", "sfx")

R = lambda: dsp.rng  # noqa: E731


def U(a, b):
    return dsp.rng.uniform(a, b)


# ====================================================================== shared pieces
def click(dur=0.006, lo=1500, hi=7000, amp=1.0):
    x = dsp.white(dur) * dsp.env_ad(dur, 0.0005, 6)
    return dsp.bp(x, lo, hi) * amp


def thump(f0=90, f1=45, dur=0.18, amp=1.0):
    fr = np.geomspace(f0, f1, secs(dur))
    return dsp.sine(fr, dur) * dsp.env_ad(dur, 0.002, 5) * amp


def grains(dur, rate, lo, hi, amp=1.0, decay=0.004, env_curve=3.0):
    """Sparse little crackles (debris, gravel, leaves, crunch)."""
    n = secs(dur)
    x = np.zeros(n)
    count = max(1, int(rate * dur))
    times = np.sort(dsp.rng.uniform(0, dur, count) ** 1.6 / max(dur ** 0.6, 1e-6))
    for t0 in times:
        g = dsp.white(decay * 3) * dsp.env_ad(decay * 3, 0.0003, 7) * U(0.3, 1.0)
        i = secs(min(t0, dur - decay * 3))
        x[i:i + len(g)] += g[:n - i]
    x = dsp.bp(x, lo, hi)
    return dsp.endfade(x * np.exp(-env_curve * np.linspace(0, 1, n)) * amp, 0.1)


def wood_body(base=220.0, dur=0.25, damp=1.0, n=7, spread=1.0):
    ratios = np.array([1.0, 1.58, 2.31, 2.97, 3.9, 5.1, 6.7, 8.2])[:n] * spread
    ratios = np.maximum(ratios, 1.0)
    freqs = base * ratios * np.array([U(0.96, 1.04) for _ in ratios])
    decays = np.array([0.09, 0.07, 0.05, 0.04, 0.03, 0.022, 0.016, 0.012])[:n] * damp
    amps = np.array([1.0, 0.7, 0.55, 0.4, 0.3, 0.2, 0.12, 0.08])[:n]
    return dsp.modal(freqs, decays, amps, dur)


def metal_ring(base=1800.0, dur=0.5, decay=0.18, amp=1.0, bright=1.0):
    ratios = [1.0, 2.76, 5.40, 8.93] if bright >= 1 else [1.0, 2.76, 5.40]
    amps = [1.0, 0.45 * bright, 0.2 * bright, 0.08 * bright]
    decs = [decay, decay * 0.6, decay * 0.4, decay * 0.25]
    return dsp.modal([base * r * U(0.99, 1.01) for r in ratios], decs, amps, dur) * amp


def bubble(f0=600, dur=0.06, amp=1.0, rise=2.2):
    fr = f0 * np.exp(np.linspace(0, np.log(rise), secs(dur)))
    return dsp.sine(fr, dur) * dsp.env_ad(dur, 0.001, 4) * amp


def chime(freqs, start=0.0, step=0.08, dur=1.2, decay=0.6, amp=1.0, ratio=3.5, index=1.2):
    out = np.zeros(secs(start + step * len(freqs) + dur))
    for i, f in enumerate(freqs):
        b = dsp.fm_bell(f, dur, ratio=ratio, index=index, decay=decay)
        b += 0.5 * dsp.soft_tone(f, dur, (1, 0.2, 0.05), decay=decay * 0.8)
        out = dsp.mix_at(out, b, start + i * step, amp)
    return out


def harp(notes, step=0.07, dur=1.6, bright=0.45, decay=1.6, amp=1.0, start=0.0):
    out = np.zeros(secs(start + step * len(notes) + dur))
    for i, f in enumerate(notes):
        out = dsp.mix_at(out, dsp.pluck(f, dur, bright=bright, decay_s=decay), start + i * step, amp)
    return out


def sparkle(dur=0.6, n=7, lo=2200, hi=4200, amp=0.5, decay=0.25):
    out = np.zeros(secs(dur + 0.4))
    for i in range(n):
        f = U(lo, hi)
        b = dsp.fm_bell(f, 0.4, ratio=2.0, index=0.6, decay=decay * U(0.6, 1.2))
        out = dsp.mix_at(out, b, i * dur / n + U(0, 0.03), U(0.4, 1.0) * amp)
    return out


def whoosh(dur=0.3, f_lo=300, f_hi=2400, peak_at=0.45, q=1.2, amp=1.0):
    x = dsp.pink(dur)
    fc = dsp.smooth_curve([(0, f_lo), (dur * peak_at, f_hi), (dur, f_lo * 0.8)], dur)
    y = dsp.svf_sweep(x, fc, q=q, mode="bp")
    e = dsp.smooth_curve([(0, 0), (dur * peak_at, 1), (dur, 0)], dur) ** 1.5
    return y * e * amp


def creak(dur=0.8, f0=120, f1=90, rough=0.6, amp=1.0, formants=(650, 1300, 2400)):
    """Wooden friction creak: stick-slip pulse train with wobbling rate through body resonances."""
    n = secs(dur)
    rate = np.linspace(f0, f1, n) * (1 + 0.08 * dsp.slow_random(dur, 6, periodic=False))
    ph = np.cumsum(rate) / SR
    pulses = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    pulses *= 1 + rough * dsp.rng.standard_normal(n)
    y = np.zeros(n)
    for i, f in enumerate(formants):
        y += dsp.reson(pulses, f, 6 + i * 2) * (0.9 ** i)
    e = dsp.smooth_curve([(0, 0), (dur * 0.15, 1), (dur * 0.7, 0.8), (dur, 0)], dur)
    return dsp.lp(y * e, 5000) * amp


def water_noise(dur, lo=600, hi=5000, rate=40, amp=1.0):
    x = dsp.bp(dsp.white(dur), lo, hi) * 0.4
    for _ in range(int(rate * dur)):
        x = dsp.mix_at(x, bubble(U(500, 2200), U(0.02, 0.07), U(0.2, 0.7), U(1.4, 2.6)), U(0, dur - 0.08))
    return x[:secs(dur)] * amp


def space(x, wet=0.15, dur=0.9, damp=0.55):
    return dsp.trim_tail(dsp.reverb(x, wet=wet, dur=dur, damp=damp), -62)


# notes
def nf(name: str) -> float:
    names = {"C": -9, "C#": -8, "Db": -8, "D": -7, "D#": -6, "Eb": -6, "E": -5, "F": -4, "F#": -3, "Gb": -3,
             "G": -2, "G#": -1, "Ab": -1, "A": 0, "A#": 1, "Bb": 1, "B": 2}
    p, o = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[p] + 12 * (o - 4)) / 12)


def N(*names):
    return [nf(n) for n in names]


# ====================================================================== gathering
WOOD_TIERS = {  # base freq, damping, brightness, thump f0, extra
    "birch": (300, 0.8, 1.15, 110, None),
    "oak": (210, 1.0, 1.0, 90, None),
    "maple": (240, 1.25, 0.95, 95, "hollow"),
    "elder": (165, 1.35, 0.85, 72, "deep"),
    "starwood": (230, 1.1, 1.0, 88, "magic"),
}


def chop(tier="oak", v=0):
    base, damp, bright, th, extra = WOOD_TIERS[tier]
    dur = 0.55
    out = np.zeros(secs(dur))
    out = dsp.mix_at(out, click(0.004, 1800, 7500, 0.9 * bright), 0)
    body = wood_body(base * U(0.94, 1.06), 0.4, damp)
    if extra == "hollow":
        body = dsp.peak(body, base * 0.9, 6, 0.6)
    out = dsp.mix_at(out, body, 0.001, 0.9)
    out = dsp.mix_at(out, thump(th * 1.4, th * 0.7, 0.16, 0.7 if extra != "deep" else 1.0), 0)
    out = dsp.mix_at(out, metal_ring(U(3100, 3600), 0.15, 0.03, 0.06), 0)   # tiny axe-head tick
    out = dsp.mix_at(out, grains(0.22, 70 * bright, 1200, 6500, 0.35, 0.003), 0.01)   # splinters
    out = dsp.lp(out, 6500 * bright)
    if extra == "magic":
        out = dsp.mix_at(out, sparkle(0.35, 5, 2600, 4800, 0.16, 0.25), 0.02)
        out = dsp.mix_at(out, dsp.fm_bell(nf("E5"), 0.8, 2.0, 0.5, 0.4) * 0.12, 0.01)
    return space(out, 0.12)


def tree_fall(v=0):
    dur = 3.6
    out = np.zeros(secs(dur))
    cr = creak(1.4, U(70, 90), U(40, 55), 0.5, 0.7, (420, 900, 1700))
    cr2 = creak(0.6, U(110, 130), 60, 0.7, 0.4, (500, 1100, 2100))
    out = dsp.mix_at(out, cr, 0.0)
    out = dsp.mix_at(out, cr2, 0.5)
    # crack / split
    out = dsp.mix_at(out, grains(0.4, 120, 600, 5000, 0.6, 0.004, 2), 0.95)
    # leaves whoosh as it falls
    out = dsp.mix_at(out, whoosh(1.2, 400, 3000, 0.75, 0.8, 0.6), 0.8)
    out = dsp.mix_at(out, dsp.bp(dsp.pink(1.0), 1500, 7000) * dsp.env_ad(1.0, 0.3, 3) * 0.25, 1.4)
    # impact
    imp = 1.95
    out = dsp.mix_at(out, thump(75, 32, 0.9, 1.4), imp)
    out = dsp.mix_at(out, dsp.lp(dsp.brown(0.8), 300) * dsp.env_ad(0.8, 0.005, 4) * 0.8, imp)
    out = dsp.mix_at(out, wood_body(110, 0.5, 1.8, 6) * 0.7, imp)
    out = dsp.mix_at(out, grains(0.9, 90, 1200, 7000, 0.45, 0.004, 3), imp + 0.02)
    out = dsp.mix_at(out, thump(60, 35, 0.4, 0.5), imp + 0.32 + U(-0.04, 0.04))   # bounce
    out = dsp.mix_at(out, wood_body(130, 0.3, 1.2, 5) * 0.3, imp + 0.32)
    return space(out, 0.18, 1.4)


ROCK_TIERS = {  # rock dullness, ring base, ring decay, ring amp, extra
    "stone": (1.0, 1500, 0.08, 0.15, None),
    "copper": (1.0, 1650, 0.16, 0.25, "warm"),
    "iron": (0.95, 1900, 0.2, 0.28, None),
    "gold": (0.9, 1400, 0.32, 0.3, "rich"),
    "crystal": (0.8, 2100, 0.5, 0.22, "glass"),
    "starstone": (0.8, 1750, 0.55, 0.22, "magic"),
}


def rock_body(dull=1.0, dur=0.3):
    freqs = [U(500, 800), U(900, 1300), U(1400, 2000), U(2100, 2900), U(3000, 4200)]
    decays = [0.05 * dull, 0.035, 0.025, 0.018, 0.012]
    amps = [1.0, 0.8, 0.6, 0.4, 0.25]
    return dsp.modal(freqs, decays, amps, dur)


def mine(tier="stone", v=0):
    dull, rb, rd, ra, extra = ROCK_TIERS[tier]
    dur = 1.2
    out = np.zeros(secs(dur))
    out = dsp.mix_at(out, click(0.003, 2000, 9000, 0.8), 0)
    out = dsp.mix_at(out, rock_body(dull), 0, 0.9)
    out = dsp.mix_at(out, thump(120, 60, 0.12, 0.5), 0)
    ring = metal_ring(rb * U(0.97, 1.03), 1.0, rd, ra, 0.6)
    if extra == "warm":
        ring = dsp.lp(ring, 4000) * 1.2
    if extra == "rich":
        ring += metal_ring(rb * 1.5, 1.0, rd * 0.8, ra * 0.5, 0.5)
    out = dsp.mix_at(out, ring, 0.001)
    out = dsp.mix_at(out, grains(0.35, 80, 1500, 8000, 0.4, 0.0025, 4), 0.005)   # chips
    if extra in ("glass", "magic"):
        notes = N("E6", "B6", "G#6") if extra == "glass" else N("C6", "G6", "E7")
        dsp.rng.shuffle(notes)
        out = dsp.mix_at(out, chime(notes[:2], 0.0, 0.03, 1.0, 0.45, 0.28, 3.0, 0.8), 0.0)
        if extra == "magic":
            out = dsp.mix_at(out, sparkle(0.5, 6, 3000, 5200, 0.15, 0.3), 0.04)
    out = dsp.lp(out, 7500)
    return space(out, 0.12)


def rock_break(v=0):
    dur = 1.6
    out = np.zeros(secs(dur))
    out = dsp.mix_at(out, click(0.004, 1500, 8000, 1.0), 0)
    out = dsp.mix_at(out, thump(110, 40, 0.5, 1.3), 0)
    for k in range(9):
        out = dsp.mix_at(out, rock_body(U(0.6, 1.2), 0.2) * U(0.2, 0.6), U(0, 0.12))
    out = dsp.mix_at(out, dsp.lp(dsp.brown(0.6), 500) * dsp.env_ad(0.6, 0.003, 5) * 0.7, 0)
    out = dsp.mix_at(out, grains(1.1, 160, 900, 7000, 0.7, 0.003, 3.5), 0.02)   # gravel trickle
    out = dsp.mix_at(out, grains(0.6, 30, 400, 2500, 0.5, 0.008, 2), 0.25)      # larger chunks settle
    out = dsp.lp(out, 7000)
    return space(out, 0.16, 1.1)


def leaf_rustle(v=0):
    dur = U(0.45, 0.7)
    base = dsp.bp(dsp.pink(dur), 1500, 7500) * dsp.smooth_curve([(0, 0), (dur * 0.25, 1), (dur * 0.6, 0.6), (dur, 0)], dur)
    am = 0.6 + 0.4 * np.abs(dsp.slow_random(dur, 18, periodic=False))
    out = base * am * 0.35 + grains(dur, 220, 1800, 8000, 1.0, 0.002, 1.2)
    return dsp.lp(out, 8000)


# ====================================================================== footsteps
# v0.2.2 (P39 "footsteps too harsh, thudding"): soft heel-toe scuffs instead of sine thumps + clicks.
#  - no sub/low thump at all; every set is high-passed (hard surfaces 170-190 Hz, soft ones 120-150 Hz)
#  - rounded attacks (4-15 ms raised-cosine) instead of 0.5 ms clicks -> low crest factor, no "tick"
#  - heel then toe/scuff 55-95 ms later (walk) or 30-50 ms (run), toe quieter, so a step reads as a roll
#  - 6 walk + 6 run variants per surface; run = tighter roll, a touch brighter, same softness
STEP_SURFACES = ("grass", "dirt", "stone", "wood", "sand", "water", "rug")


def soft_env(dur, a=0.006, curve=5.0):
    """Raised-cosine attack (no click) then exponential decay to zero at dur."""
    n = secs(dur)
    na = max(2, min(n - 1, secs(a)))
    e = np.empty(n)
    e[:na] = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, na))
    r = n - na
    e[na:] = np.exp(-curve * np.linspace(0, 1, r)) * np.linspace(1, 0, r) ** 0.5
    return e


def burst(dur, lo, hi, a=0.006, curve=5.0, kind="pink", amp=1.0):
    x = dsp.pink(dur) if kind == "pink" else dsp.white(dur)
    return dsp.bp(x, lo, hi) * soft_env(dur, a, curve) * amp


def soft_grains(dur, rate, lo, hi, amp=1.0, a=0.0012):
    """Sparse grit/leaf/sand crackles with rounded (not clicky) grains."""
    n = secs(dur)
    x = np.zeros(n)
    for t0 in np.sort(dsp.rng.uniform(0, dur * 0.85, max(1, int(rate * dur)))):
        gl = U(0.004, 0.009)
        g = dsp.white(gl) * soft_env(gl, a, 6) * U(0.25, 1.0)
        i = secs(t0)
        x[i:i + len(g)] += g[:n - i]
    return dsp.bp(x, lo, hi) * np.exp(-3.0 * np.linspace(0, 1, n)) * amp


def soften(x, over_db=3.0, ratio=5.0, rel=0.03):
    """Transient softener: look-ahead peak-hold envelope; everything more than over_db above the sound's own
    30 ms RMS body is compressed (ratio:1) with smooth gain, so heel strikes keep their shape but lose the
    spiky 'tick' that makes steps fatiguing."""
    from scipy.ndimage import maximum_filter1d
    env = maximum_filter1d(np.abs(x), secs(0.004))           # centred -> 2 ms look-ahead
    k = np.exp(-1.0 / (rel * SR))
    env = dsp.signal.lfilter([1 - k], [1, -k], env)           # smooth release
    env = np.maximum(env, maximum_filter1d(np.abs(x), secs(0.002)))
    w = secs(0.03)
    body = np.sqrt(np.max(np.convolve(x ** 2, np.ones(w) / w, mode="same")) + 1e-12)
    thr = body * 10 ** (over_db / 20)
    g = np.maximum(env / thr, 1.0) ** (1.0 / ratio - 1.0)
    g = np.convolve(g, np.hanning(secs(0.003)) / np.hanning(secs(0.003)).sum(), mode="same")
    return x * g


def step(surface="grass", v=0, run=False):
    gap = U(0.03, 0.045) if run else U(0.06, 0.09)       # heel -> toe roll
    toe = U(0.45, 0.65) if not run else U(0.6, 0.8)        # toe level relative to the heel
    bright = 1.25 if run else 1.0
    dur = 0.32
    out = np.zeros(secs(dur))
    if surface == "stone":       # village cobbles / tiles / stone steps: soft leather tap + light grit scuff
        heel = burst(0.06, 350, 2600 * bright, U(0.004, 0.006), 7.0)
        tock = dsp.modal([U(650, 800), U(1150, 1450)], [0.012, 0.008], [1.0, 0.45], 0.05) * soft_env(0.05, 0.003, 4)
        heel = dsp.add(heel, dsp.lp(tock, 2500) * 0.35)
        scuff = dsp.add(burst(0.08, 1200, 5200 * bright, U(0.008, 0.012), 5.0, amp=0.32), soft_grains(0.07, 120, 2500, 7000, 0.10))
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, burst(0.05, 400, 2200, 0.005, 7.0, amp=toe * 0.7), gap)
        out = dsp.mix_at(out, scuff, gap * 0.6)
        out = space(out, 0.05, 0.35, 0.7)
        hp_fc, lp_fc = 190, 5500 * bright
    elif surface == "dirt":      # packed earth path: muffled crunch
        heel = dsp.add(burst(0.07, 250, 1800, U(0.006, 0.009), 6.0), soft_grains(0.08, 140, 900, 3800, 0.25))
        toe_s = dsp.add(burst(0.07, 600, 3200 * bright, 0.009, 5.0, amp=toe * 0.6), soft_grains(0.07, 120, 1200, 4500, 0.18))
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, toe_s, gap)
        hp_fc, lp_fc = 150, 5000 * bright
    elif surface == "grass":     # soft swish, no impact
        heel = dsp.add(burst(0.11, 900, 4200 * bright, U(0.010, 0.015), 4.0), soft_grains(0.10, 170, 1800, 6500, 0.22))
        toe_s = dsp.add(burst(0.10, 1400, 5500 * bright, 0.012, 4.0, amp=toe * 0.7), soft_grains(0.08, 140, 2200, 7000, 0.18))
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, toe_s, gap * 1.1)
        hp_fc, lp_fc = 140, 6500 * bright
    elif surface == "wood":      # interior floorboards: gentle hollow tap, a little creak now and then
        f0 = U(260, 330)
        body = dsp.modal([f0, f0 * 1.9, f0 * 3.1, f0 * 4.6], [0.035, 0.022, 0.014, 0.009], [1.0, 0.5, 0.25, 0.1], 0.1)
        heel = dsp.add(body * soft_env(0.1, U(0.004, 0.006), 3.5) * 0.55, burst(0.05, 500, 2500, 0.005, 6.0, amp=0.35))
        toe_s = dsp.add(dsp.modal([f0 * 1.15, f0 * 2.2], [0.02, 0.012], [1.0, 0.4], 0.06) * soft_env(0.06, 0.004, 4) * 0.35 * toe,
                        burst(0.05, 900, 3500 * bright, 0.007, 6.0, amp=0.22 * toe))
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, toe_s, gap)
        if v % 3 == 1 and not run:
            out = dsp.mix_at(out, creak(0.16, U(150, 190), 130, 0.45, 0.06, (600, 1200, 2300)) * 0.5, 0.04)
        out = space(out, 0.06, 0.3, 0.75)
        hp_fc, lp_fc = 170, 4200 * bright
    elif surface == "sand":      # soft shhh with fine grains
        heel = dsp.add(burst(0.13, 1500, 6000 * bright, U(0.012, 0.018), 3.5, "white", 0.8), soft_grains(0.12, 300, 3000, 8000, 0.18))
        toe_s = burst(0.10, 2000, 7000 * bright, 0.012, 4.0, "white", toe * 0.55)
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, toe_s, gap * 1.2)
        hp_fc, lp_fc = 200, 7500
    elif surface == "water":     # shallow water: small slosh + a couple of bubbles
        out = dsp.mix_at(out, burst(0.22, 350, 2600 * bright, U(0.010, 0.016), 3.5, amp=0.8), 0)
        for _ in range(3):
            b = bubble(U(500, 1200), 0.03, U(0.08, 0.2))
            out = dsp.mix_at(out, b * soft_env(0.03, 0.004, 3)[:len(b)], U(0.03, 0.14))
        out = dsp.mix_at(out, burst(0.12, 800, 3500, 0.01, 4.0, amp=toe * 0.4), gap * 1.3)
        hp_fc, lp_fc = 150, 5500
    elif surface == "rug":       # muffled cloth pat
        heel = burst(0.06, 180, 1200, U(0.007, 0.010), 6.0)
        toe_s = burst(0.05, 300, 1600, 0.008, 6.0, amp=toe * 0.6)
        out = dsp.mix_at(out, heel, 0)
        out = dsp.mix_at(out, toe_s, gap)
        hp_fc, lp_fc = 120, 2000
    else:
        raise ValueError(surface)
    out = dsp.hp(dsp.hp(out, hp_fc, 2), hp_fc, 2)    # 4th-order low cut: no thud
    out = dsp.lp(out, lp_fc, 2)
    return dsp.trim_tail(soften(out, 4.0 if run else 3.0), -60, 0.12)


def sprint_breath(v=0):
    """Skill-feel SPEC v31: one soft, short exhale as a long sprint eases off (not panting, not gendered)."""
    dur = U(0.5, 0.62)
    x = dsp.pink(dur)
    y = sum(dsp.reson(x, f * U(0.95, 1.05), q) * g for f, q, g in ((620, 4, 1.0), (1250, 5, 0.6), (2500, 6, 0.3)))
    y = y * dsp.smooth_curve([(0, 0), (dur * 0.18, 1), (dur * 0.45, 0.7), (dur, 0)], dur) ** 1.4
    y = dsp.lp(dsp.hp(dsp.hp(y, 250), 250), 4500)
    return soften(y, 6.0, 3.0, 0.05)


def dice_roll(v=0):
    """Lantern Dice (Interiors): two or three wooden dice tumbling on a tavern table, settling. Soft, cosy."""
    dur = 1.0
    out = np.zeros(secs(dur))
    for die in range(2 + v % 2):
        t, gap, amp = U(0.0, 0.05), U(0.07, 0.11), U(0.7, 1.0)
        while amp > 0.06 and t < dur - 0.12:
            tap = wood_body(U(900, 1300), 0.08, 0.35, 5, U(0.9, 1.1)) * soft_env(0.08, 0.0015, 5)
            out = dsp.mix_at(out, tap, t, amp)
            if U(0, 1) < 0.5:   # a little roll/scrape between bounces
                out = dsp.mix_at(out, burst(gap * 0.8, 1500, 5000, 0.01, 3.0, amp=amp * 0.12), t + 0.01)
            t += gap
            gap *= U(0.68, 0.8)
            amp *= U(0.55, 0.7)
    out = dsp.hp(dsp.hp(out, 220), 220)
    return space(soften(dsp.lp(out, 6500), 7.0, 3.0, 0.05), 0.12, 0.6)


def repair(v=0):
    """Smithy repair (Interiors): three light hammer taps on a small piece of metal, then a short whetstone stroke."""
    out = np.zeros(secs(1.4))
    t = 0.0
    for k in range(3):
        ring = metal_ring(U(1500, 1700) * (1.0 + 0.03 * k), 0.4, 0.09, 1.0, 0.6)
        knock = wood_body(U(380, 460), 0.06, 0.5, 4) * 0.5
        out = dsp.mix_at(out, dsp.add(ring * 0.45, knock) * soft_env(0.4, 0.002, 4)[:secs(0.4)], t, [0.8, 0.7, 1.0][k])
        t += U(0.2, 0.26)
    stroke = burst(0.32, 1800, 6500, 0.05, 2.5, "white", 0.18)
    out = dsp.mix_at(out, stroke, t + 0.1)
    out = dsp.hp(dsp.hp(out, 200), 200)
    return space(soften(dsp.lp(out, 7000), 8.0, 3.0, 0.05), 0.14, 0.7)


def door_bell(v=0):
    """Shop door bell (Interiors): a small brass bell on a spring, two soft tinkles. Gentle, not a ding."""
    out = np.zeros(secs(1.6))
    f = [1975.5, 2217.5][v % 2]
    for i, t0 in enumerate([0.0, U(0.11, 0.15), U(0.27, 0.33)]):
        b = dsp.modal([f * U(0.995, 1.005), f * 2.73, f * 4.1], [0.5, 0.22, 0.1], [1.0, 0.3, 0.1], 1.2)
        out = dsp.mix_at(out, b * soft_env(1.2, 0.003, 4), t0, [1.0, 0.6, 0.3][i])
    out = dsp.hp(out, 400)
    return space(soften(dsp.lp(out, 7500), 8.0, 3.0, 0.08), 0.15, 0.8)


def jump(v=0):
    # cloth flutter + a light push-off scuff (no thump)
    w = whoosh(0.2, 500, 1800, 0.35, 0.9, 0.45)
    out = dsp.mix_at(w, burst(0.06, 600, 3000, 0.006, 6.0, amp=0.35), 0)
    return dsp.lp(dsp.hp(dsp.hp(out, 160), 160), 5500)


def land(v=0):
    # both feet: two soft scuffs a few ms apart, no sub thump
    out = np.zeros(secs(0.3))
    out = dsp.mix_at(out, dsp.add(burst(0.09, 300, 2400, U(0.006, 0.009), 5.0), soft_grains(0.1, 140, 1200, 5000, 0.2)), 0)
    out = dsp.mix_at(out, burst(0.08, 400, 2800, 0.008, 5.0, amp=0.7), U(0.02, 0.035))
    out = dsp.mix_at(out, burst(0.12, 900, 4000, 0.02, 4.0, amp=0.25), 0.03)   # cloth settle
    return dsp.trim_tail(soften(dsp.lp(dsp.hp(dsp.hp(out, 150), 150), 5000), 3.0), -60, 0.12)


# ====================================================================== pickups, economy, jingles
PENTA = N("C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6")


def pickup(v=0):
    pairs = [("G5", "C6"), ("A5", "D6"), ("E5", "A5")][v % 3]
    out = bubble(U(380, 460), 0.05, 0.5, 2.0)
    out = dsp.mix_at(out, harp(N(*pairs), 0.06, 0.7, 0.5, 0.6, 0.6), 0.01)
    out = dsp.mix_at(out, dsp.fm_bell(nf(pairs[1]) * 2, 0.5, 2.0, 0.4, 0.2) * 0.1, 0.07)
    return space(out, 0.15, 0.7)


def coin(v=0):
    out = np.zeros(secs(0.9))
    base = [2350, 2580, 2200][v % 3]
    for i, t0 in enumerate([0.0, 0.075]):
        b = dsp.modal([base * (1 + 0.04 * i), base * 2.41, base * 3.62, base * 4.9], [0.35, 0.22, 0.12, 0.06],
                      [1, 0.45, 0.25, 0.1], 0.8)
        out = dsp.mix_at(out, b * (1 if i else 0.7), t0)
        out = dsp.mix_at(out, click(0.002, 3000, 9000, 0.3), t0)
    out = dsp.lp(out, 7000)
    return space(out, 0.12, 0.8)


def coins_many(v=0):
    out = np.zeros(secs(1.4))
    for k in range(14):
        b = dsp.modal([U(2100, 2700), U(5000, 6200), U(8000, 9000)], [0.2, 0.1, 0.05], [1, 0.4, 0.15], 0.5)
        out = dsp.mix_at(out, b * U(0.3, 0.8), k * 0.045 + U(0, 0.02))
    out = dsp.mix_at(out, chime(N("E6", "G6", "C7"), 0.35, 0.07, 0.8, 0.4, 0.25), 0)
    return space(dsp.lp(out, 7000), 0.14, 0.9)


def level_up(v=0):
    out = harp(N("C5", "E5", "G5", "C6", "E6", "G6"), 0.055, 1.8, 0.45, 1.8, 0.6)
    out = dsp.mix_at(out, chime(N("G5", "C6", "E6"), 0.33, 0.16, 1.8, 0.9, 0.55, 3.0, 1.0), 0)
    out = dsp.mix_at(out, chime(N("G6"), 0.0, 0.1, 2.2, 1.2, 0.35, 2.0, 0.6), 0.85)
    pad = sum(dsp.soft_tone(f, 2.2, (1, 0.3, 0.1)) for f in N("C4", "G4", "E5"))
    pad *= dsp.env_adsr(2.2, 0.35, 0.3, 0.7, 1.2) * 0.12
    out = dsp.mix_at(out, pad, 0.25)
    out = dsp.mix_at(out, sparkle(0.9, 9, 2600, 5000, 0.12, 0.35), 0.6)
    return space(out, 0.28, 1.8)


def quest_complete(v=0):
    # warm little fanfare: I - IV - V - I with harp + bells + pad
    out = np.zeros(secs(3.6))
    seq = [(0.0, N("C4", "E4", "G4", "C5")), (0.38, N("F4", "A4", "C5", "F5")), (0.76, N("G4", "B4", "D5", "G5")),
           (1.14, N("C4", "E4", "G4", "C5", "E5"))]
    for t0, ch in seq:
        out = dsp.mix_at(out, harp(ch, 0.03, 1.6 if t0 < 1 else 2.4, 0.4, 1.6, 0.4), t0)
    mel = [(0.0, "E5"), (0.38, "A5"), (0.76, "B5"), (1.14, "C6"), (1.32, "E6"), (1.5, "G6")]
    for t0, n in mel:
        out = dsp.mix_at(out, chime([nf(n)], 0, 0, 1.6, 0.7, 0.35, 3.0, 0.9), t0)
    pad = sum(dsp.soft_tone(f, 2.6, (1, 0.35, 0.12)) for f in N("C3", "G3", "E4", "C5"))
    pad *= dsp.env_adsr(2.6, 0.2, 0.4, 0.7, 1.5) * 0.12
    out = dsp.mix_at(out, pad, 1.14)
    out = dsp.mix_at(out, sparkle(1.0, 10, 2500, 5200, 0.1, 0.4), 1.2)
    return space(out, 0.3, 2.0)


def quest_accept(v=0):
    out = chime(N("G5", "D6"), 0, 0.12, 1.4, 0.7, 0.6)
    out = dsp.mix_at(out, harp(N("G4", "B4", "D5"), 0.04, 1.4, 0.4, 1.3, 0.35), 0)
    return space(out, 0.25, 1.5)


def event_announce(v=0):
    # village bell + rising harp gliss + soft horn-ish pad
    out = np.zeros(secs(3.8))
    for t0, f in [(0.0, nf("G3")), (0.55, nf("C4"))]:
        b = dsp.add(dsp.fm_bell(f, 3.0, ratio=2.01, index=2.2, decay=1.5), 0.4 * dsp.fm_bell(f * 2.0, 2.5, 3.5, 1.0, 0.9))
        out = dsp.mix_at(out, b * 0.55, t0)
    out = dsp.mix_at(out, harp(N("C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6"), 0.04, 1.6, 0.5, 1.4, 0.35), 1.0)
    horn = np.zeros(secs(2.2))
    for f in N("C4", "E4", "G4"):
        h = dsp.soft_tone(f, 2.2, (1, 0.6, 0.35, 0.2, 0.1, 0.05))
        horn += dsp.lp(h, 2200)
    horn *= dsp.env_adsr(2.2, 0.25, 0.3, 0.75, 1.0) * 0.18
    out = dsp.mix_at(out, horn, 1.1)
    out = dsp.mix_at(out, sparkle(0.8, 8, 2800, 5200, 0.1, 0.35), 1.4)
    return space(out, 0.35, 2.2)


def friendship_up(v=0):
    out = harp(N("E5", "A5", "C#6"), 0.08, 1.3, 0.45, 1.2, 0.5)
    out = dsp.mix_at(out, chime(N("E6"), 0, 0, 1.2, 0.6, 0.35, 2.0, 0.5), 0.18)
    out = dsp.mix_at(out, sparkle(0.5, 6, 3000, 5000, 0.1, 0.3), 0.2)
    return space(out, 0.25, 1.4)


def gift(v=0):
    rustle = dsp.bp(dsp.pink(0.35), 1500, 7000) * dsp.env_ad(0.35, 0.05, 3) * 0.35
    out = dsp.mix_at(rustle, grains(0.3, 100, 2000, 8000, 0.4, 0.002, 2), 0)
    out = dsp.mix_at(out, chime(N("C6", "G6"), 0, 0.09, 1.0, 0.5, 0.4), 0.22)
    return space(out, 0.2, 1.2)


def sparkle_sfx(v=0):
    return space(sparkle(0.6, 8, 2400, 5200, 0.5, 0.3), 0.25, 1.2)


def craft(v=0):
    out = np.zeros(secs(1.3))
    for k in range(3):
        out = dsp.mix_at(out, wood_body(U(180, 240), 0.25, 1.0, 6) * 0.7, k * 0.17)
        out = dsp.mix_at(out, click(0.003, 1500, 6000, 0.35), k * 0.17)
    out = dsp.mix_at(out, chime(N("E6", "A6"), 0, 0.07, 0.9, 0.4, 0.25), 0.52)
    return space(out, 0.15, 1.0)


def cook(v=0):
    dur = 1.6
    sz = dsp.hp(dsp.white(dur), 2500) * (0.5 + 0.5 * np.abs(dsp.slow_random(dur, 30, periodic=False)))
    sz = dsp.lp(sz, 9000) * dsp.env_adsr(dur, 0.06, 0.2, 0.7, 0.6) * 0.25
    out = dsp.mix_at(sz, grains(dur, 70, 3000, 9000, 0.6, 0.002, 1), 0)
    for _ in range(8):
        out = dsp.mix_at(out, bubble(U(250, 500), 0.05, 0.25, 1.6), U(0.1, 1.3))
    return out


# ====================================================================== UI
def ui_click(v=0):
    b = dsp.modal([U(1150, 1300), U(2300, 2600), 3900], [0.016, 0.01, 0.006], [1, 0.5, 0.2], 0.08)
    out = dsp.add(b, thump(260, 180, 0.03, 0.25))
    return dsp.lp(out, 6500)


def ui_hover(v=0):
    b = dsp.modal([U(1900, 2100), 4100], [0.012, 0.006], [1, 0.3], 0.05)
    return dsp.lp(b, 6000) * 0.6


def ui_open(v=0):
    fw = whoosh(0.16, 600, 2600, 0.6, 1.0, 0.25)
    out = dsp.mix_at(fw, harp(N("G5", "C6"), 0.05, 0.6, 0.45, 0.5, 0.5), 0.04)
    out = dsp.mix_at(out, ui_click() * 0.5, 0.0)
    return space(out, 0.12, 0.6)


def ui_close(v=0):
    fw = whoosh(0.16, 2200, 700, 0.3, 1.0, 0.22)
    out = dsp.mix_at(fw, harp(N("C6", "G5"), 0.05, 0.6, 0.4, 0.5, 0.45), 0.02)
    return space(out, 0.12, 0.6)


def ui_tab(v=0):
    flip = dsp.bp(dsp.pink(0.09), 1500, 6000) * dsp.env_ad(0.09, 0.02, 4) * 0.4
    return dsp.mix_at(flip, ui_hover() * 0.6, 0.0)


def ui_error(v=0):
    out = np.zeros(secs(0.8))
    for t0, f in [(0, nf("E4")), (0.13, nf("C4"))]:
        m = dsp.soft_tone(f, 0.6, (1, 0.0, 0.2, 0.0, 0.05), decay=0.25)   # marimba-ish (odd partials)
        m += dsp.modal([f * 3.9], [0.05], [0.15], 0.6)
        out = dsp.mix_at(out, m * 0.6, t0)
    return space(out, 0.12, 0.6)


def notify(v=0):
    return space(chime(N("A5", "E6"), 0, 0.08, 1.0, 0.5, 0.5, 3.0, 0.8), 0.2, 1.0)


def page_turn(v=0):
    dur = 0.35
    x = dsp.bp(dsp.pink(dur), 1200, 7000) * dsp.smooth_curve([(0, 0), (0.08, 1), (0.2, 0.5), (dur, 0)], dur)
    return dsp.mix_at(x * 0.5, grains(dur, 60, 2000, 8000, 0.3, 0.002, 2), 0)


# ====================================================================== fishing / bugs
def cast(v=0):
    out = whoosh(0.38, 300, 2200 + v * 200, 0.35, 1.4, 0.8)
    # line zing: fast reel spin
    n = secs(0.45)
    rate = np.linspace(70, 25, n)
    ph = np.cumsum(rate) / SR
    tick = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    z = dsp.reson(tick, 3200, 12) * 0.3 + dsp.reson(tick, 1800, 8) * 0.25
    z *= dsp.env_ad(0.45, 0.02, 2)
    return dsp.lp(dsp.mix_at(out, z, 0.12), 7000)


def plop(v=0):
    out = bubble(U(280, 340), 0.07, 1.0, 3.2)
    out = dsp.mix_at(out, dsp.bp(dsp.white(0.12), 900, 4000) * dsp.env_ad(0.12, 0.002, 6) * 0.35, 0)
    for _ in range(3):
        out = dsp.mix_at(out, bubble(U(700, 1300), 0.03, 0.25, 1.8), U(0.04, 0.16))
    return space(out, 0.1, 0.5)


def bite(v=0):
    out = plop() * 0.7
    out = dsp.mix_at(out, plop() * 0.9, 0.16)
    out = dsp.mix_at(out, dsp.bp(dsp.pink(0.2), 400, 2500) * dsp.env_ad(0.2, 0.01, 4) * 0.4, 0.15)
    return out


def reel(v=0):
    dur = 0.9
    n = secs(dur)
    rate = 22 + 4 * dsp.slow_random(dur, 3, periodic=False)
    ph = np.cumsum(rate) / SR
    tick = (np.diff(np.floor(ph), prepend=0) > 0).astype(float) * (0.7 + 0.3 * dsp.rng.random(n))
    tick = dsp.lp(tick, 3000, 2)
    out = dsp.reson(tick, 2200, 14) * 0.5 + dsp.reson(tick, 1150, 9) * 0.5 + dsp.reson(tick, 3400, 16) * 0.12
    whirr = dsp.bp(dsp.pink(dur), 300, 1200) * 0.05
    return dsp.fade(dsp.lp(out + whirr, 4200, 4), 0.01, 0.05)


def splash(v=0):
    dur = 0.9
    out = dsp.bp(dsp.pink(dur), 400, 5000) * dsp.env_ad(dur, 0.006, 4) * 0.8
    out = dsp.mix_at(out, thump(110, 50, 0.15, 0.6), 0)
    for _ in range(14):
        out = dsp.mix_at(out, bubble(U(500, 2000), U(0.02, 0.06), U(0.15, 0.5), U(1.5, 2.5)), U(0.02, 0.7) ** 1.3)
    return space(dsp.lp(out, 7500), 0.12, 0.8)


def fish_jump(v=0):
    out = dsp.bp(dsp.pink(0.4), 600, 5000) * dsp.env_ad(0.4, 0.004, 5) * 0.5
    for _ in range(6):
        out = dsp.mix_at(out, bubble(U(700, 1800), U(0.02, 0.05), U(0.2, 0.5)), U(0.01, 0.25))
    out = dsp.mix_at(out, plop() * 0.5, 0.0)
    return dsp.lp(out, 7000)


def catch_fanfare(v=0):
    out = harp(N("D5", "F#5", "A5", "D6"), 0.06, 1.6, 0.5, 1.4, 0.55)
    out = dsp.mix_at(out, chime(N("A5", "D6", "F#6"), 0.25, 0.12, 1.4, 0.7, 0.45), 0)
    out = dsp.mix_at(out, splash() * 0.25, 0)
    return space(out, 0.25, 1.6)


def catch_rare(v=0):
    out = harp(N("D5", "F#5", "A5", "D6", "F#6", "A6"), 0.05, 2.0, 0.5, 1.8, 0.5)
    out = dsp.mix_at(out, chime(N("A5", "D6", "F#6", "A6"), 0.32, 0.13, 2.0, 1.0, 0.5, 3.0, 1.0), 0)
    pad = sum(dsp.soft_tone(f, 2.8, (1, 0.35, 0.12)) for f in N("D3", "A3", "F#4", "D5"))
    out = dsp.mix_at(out, pad * dsp.env_adsr(2.8, 0.3, 0.4, 0.7, 1.4) * 0.12, 0.3)
    out = dsp.mix_at(out, sparkle(1.4, 14, 2500, 5500, 0.13, 0.45), 0.35)
    out = dsp.mix_at(out, splash() * 0.25, 0)
    return space(out, 0.32, 2.2)


def line_snap(v=0):
    tw = dsp.pluck(nf("A3"), 0.6, 0.8, 0.5) * 0.6
    out = dsp.mix_at(tw, whoosh(0.2, 2500, 600, 0.2, 1.0, 0.3), 0)
    out = dsp.mix_at(out, ui_error() * 0.5, 0.2)
    return out


def net_swoosh(v=0):
    dur = U(0.26, 0.34)
    out = whoosh(dur, 350, U(1800, 2600), 0.4, 1.1, 0.9)
    am = 1 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * tvec(dur)))
    return dsp.lp(out * am, 6000)


def bug_catch(v=0):
    out = bubble(520, 0.05, 0.6, 2.0)
    out = dsp.mix_at(out, harp(N("E6", "B6"), 0.05, 0.6, 0.5, 0.5, 0.4), 0.02)
    out = dsp.mix_at(out, sparkle(0.35, 5, 3000, 5200, 0.2, 0.25), 0.03)
    return space(out, 0.15, 0.7)


def bug_flutter(v=0):
    dur = 0.5
    am = 0.5 + 0.5 * np.sin(2 * np.pi * U(18, 26) * tvec(dur))
    x = dsp.bp(dsp.pink(dur), 300, 1800) * am * dsp.smooth_curve([(0, 0), (0.1, 1), (0.4, 1), (0.5, 0)], dur)
    return x * 0.5


# ====================================================================== farming / building / home
def watering(v=0):
    dur = 1.4
    out = water_noise(dur, 900, 6000, 45, 0.8)
    out *= dsp.smooth_curve([(0, 0), (0.12, 1), (1.1, 0.9), (dur, 0)], dur)
    out = dsp.mix_at(out, grains(dur, 60, 2500, 8000, 0.25, 0.002, 0.5), 0.1)   # droplets on leaves
    return dsp.endfade(dsp.lp(out, 7500), 0.25)


def refill(v=0):
    dur = 1.3
    x = dsp.bp(dsp.pink(dur), 300, 2500) * 0.4
    fr = np.linspace(260, 700, secs(dur))   # rising resonance as the can fills
    x = dsp.mix_at(x, dsp.block_filter(dsp.white(dur), fr, "bp", 2, 256, 0.3) * 0.7, 0)
    for _ in range(25):
        x = dsp.mix_at(x, bubble(U(300, 900), U(0.03, 0.07), U(0.2, 0.5), 1.8), U(0, dur - 0.1))
    return dsp.fade(dsp.lp(x[:secs(dur)], 6000), 0.08, 0.2)


def till(v=0):
    out = thump(100, 50, 0.15, 0.8)
    out = dsp.mix_at(out, dsp.bp(dsp.pink(0.25), 300, 2000) * dsp.env_ad(0.25, 0.004, 4) * 0.6, 0)
    out = dsp.mix_at(out, grains(0.35, 140, 700, 5000, 0.7, 0.003, 3), 0.01)
    scrape = dsp.bp(dsp.pink(0.18), 1200, 4000) * dsp.env_ad(0.18, 0.04, 3) * 0.25
    out = dsp.mix_at(out, scrape, 0.12)
    return dsp.lp(out, 6000)


def plant(v=0):
    out = np.zeros(secs(0.6))
    for k, t0 in enumerate([0.0, 0.16]):
        out = dsp.mix_at(out, thump(140, 90, 0.06, 0.5), t0)
        out = dsp.mix_at(out, grains(0.12, 120, 800, 4000, 0.4, 0.002, 3), t0)
    seeds = grains(0.25, 200, 3000, 9000, 0.25, 0.0015, 2)
    out = dsp.mix_at(out, seeds, 0.25)
    return dsp.lp(out, 7000)


def harvest(v=0):
    fr = np.geomspace(U(700, 850), 220, secs(0.09))
    pop = dsp.sine(fr, 0.09) * dsp.env_ad(0.09, 0.001, 3) * 0.7
    out = dsp.mix_at(pop, grains(0.3, 120, 700, 5000, 0.5, 0.003, 3), 0.01)
    out = dsp.mix_at(out, harp([PENTA[(v * 2) % 6 + 2]], 0.0, 0.6, 0.5, 0.5, 0.25), 0.06)
    return space(out, 0.12, 0.6)


def build_hammer(v=0):
    out = wood_body(U(200, 260), 0.35, 0.8, 7)
    out = dsp.mix_at(out, metal_ring(U(2600, 3000), 0.3, 0.06, 0.25, 0.6), 0)
    out = dsp.mix_at(out, click(0.003, 2000, 8000, 0.6), 0)
    out = dsp.mix_at(out, thump(130, 70, 0.08, 0.45), 0)
    return space(dsp.lp(out, 7000), 0.12, 0.6)


def build_pop(v=0):
    poof = dsp.lp(dsp.pink(0.45), 1500) * dsp.env_ad(0.45, 0.02, 4) * 0.6
    out = dsp.mix_at(poof, thump(160, 70, 0.15, 0.6), 0)
    out = dsp.mix_at(out, harp(N("C5", "G5", "C6", "E6"), 0.045, 1.0, 0.5, 0.9, 0.35), 0.05)
    out = dsp.mix_at(out, sparkle(0.4, 6, 2800, 5000, 0.12, 0.3), 0.1)
    return space(out, 0.18, 1.0)


def build_remove(v=0):
    poof = dsp.lp(dsp.pink(0.4), 1800) * dsp.smooth_curve([(0, 0), (0.25, 1), (0.4, 0)], 0.4) * 0.5
    out = dsp.mix_at(poof, harp(N("E6", "C6", "G5"), 0.05, 0.8, 0.45, 0.7, 0.3), 0.08)
    return space(out, 0.15, 0.8)


def door_open(v=0):
    out = click(0.004, 1500, 6000, 0.5)   # latch
    out = dsp.mix_at(out, dsp.modal([1800, 3400], [0.03, 0.015], [1, 0.4], 0.1) * 0.25, 0)
    out = dsp.mix_at(out, creak(0.75, U(95, 115), U(60, 75), 0.6, 0.45, (500, 1050, 2200)), 0.06)
    out = dsp.mix_at(out, whoosh(0.5, 200, 700, 0.5, 0.8, 0.25), 0.15)
    return space(dsp.lp(out, 6000), 0.15, 0.8)


def door_close(v=0):
    out = whoosh(0.25, 300, 900, 0.7, 0.8, 0.25)
    out = dsp.mix_at(out, thump(95, 55, 0.2, 0.9), 0.22)
    out = dsp.mix_at(out, wood_body(140, 0.3, 1.3, 6) * 0.5, 0.22)
    out = dsp.mix_at(out, click(0.004, 1500, 6000, 0.45), 0.27)
    return space(dsp.lp(out, 6000), 0.15, 0.8)


def eat(v=0):
    out = np.zeros(secs(0.9))
    for k in range(3):
        t0 = k * U(0.2, 0.26)
        out = dsp.mix_at(out, grains(0.12, 260, 1200, 6500, 0.6, 0.0018, 3), t0)
        out = dsp.mix_at(out, thump(150, 100, 0.05, 0.2), t0)
        out = dsp.mix_at(out, dsp.bp(dsp.pink(0.1), 400, 1500) * dsp.env_ad(0.1, 0.01, 4) * 0.15, t0 + 0.04)
    return dsp.lp(out, 7000)


def drink(v=0):
    out = np.zeros(secs(0.9))
    for k in range(2):
        t0 = 0.05 + k * 0.33
        g = dsp.sine(np.geomspace(180, 320, secs(0.12)), 0.12) * dsp.env_ad(0.12, 0.01, 3) * 0.5
        out = dsp.mix_at(out, dsp.lp(g + dsp.bp(dsp.pink(0.12), 300, 1200) * 0.2 * dsp.env_ad(0.12), 1500), t0)
        out = dsp.mix_at(out, bubble(U(400, 600), 0.04, 0.2), t0 + 0.08)
    out = dsp.mix_at(out, harp(N("E5"), 0, 0.4, 0.4, 0.3, 0.15), 0.72)
    return out


def chest_open(v=0):
    out = creak(0.45, 140, 100, 0.5, 0.35, (600, 1300, 2500))
    out = dsp.mix_at(out, wood_body(170, 0.3, 1.0, 6) * 0.45, 0.38)
    out = dsp.mix_at(out, click(0.003, 1500, 6000, 0.35), 0.0)
    return space(dsp.lp(out, 6000), 0.12, 0.6)


def chest_close(v=0):
    out = thump(110, 60, 0.18, 0.8)
    out = dsp.mix_at(out, wood_body(150, 0.3, 1.2, 6) * 0.6, 0)
    out = dsp.mix_at(out, click(0.003, 1800, 6500, 0.3), 0.03)
    return space(dsp.lp(out, 6000), 0.12, 0.6)


# ====================================================================== critters
def bird_chirp(v=0):
    """Small songbird: a few FM-swept syllables (different song per variant)."""
    reseed_local = v * 31 + 5
    r = np.random.default_rng(reseed_local)
    out = np.zeros(secs(1.2))
    t = 0.0
    kind = v % 4
    syll = r.integers(2, 6)
    for i in range(syll):
        d = r.uniform(0.04, 0.12) if kind != 2 else 0.05
        f0 = r.uniform(2600, 4200)
        f1 = f0 * (r.uniform(1.2, 1.6) if kind in (0, 3) else r.uniform(0.55, 0.8))
        n = secs(d)
        fr = np.linspace(f0, f1, n) + 220 * np.sin(2 * np.pi * r.uniform(30, 70) * np.arange(n) / SR)
        s = dsp.sine(fr, d) * np.sin(np.linspace(0, np.pi, n)) ** 1.5
        s += 0.12 * dsp.sine(fr * 2, d) * np.sin(np.linspace(0, np.pi, n)) ** 2
        out = dsp.mix_at(out, s, t, r.uniform(0.6, 1.0))
        t += d + r.uniform(0.02, 0.09)
    return space(dsp.lp(out[:secs(t + 0.1)], 7500), 0.2, 1.0)


def quack(v=0):
    dur = U(0.18, 0.26)
    n = secs(dur)
    f = np.linspace(U(240, 280), U(170, 200), n)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1.0) - 1
    src = saw + 0.3 * dsp.white(dur)
    y = dsp.reson(src, 950, 5) + 0.8 * dsp.reson(src, 1650, 7) + 0.4 * dsp.reson(src, 2700, 9)
    y *= dsp.smooth_curve([(0, 0), (0.015, 1), (dur * 0.6, 0.8), (dur, 0)], dur)
    out = dsp.lp(y, 4500) * 0.5
    if v == 2:   # double quack
        out = dsp.mix_at(out, out * 0.8, dur + 0.06)
    return space(out, 0.12, 0.7)


def croak(v=0):
    dur = U(0.35, 0.55)
    n = secs(dur)
    rate = U(22, 34)
    ph = np.cumsum(np.full(n, rate)) / SR
    pulses = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    carrier = np.zeros(n)
    idx = np.where(pulses > 0)[0]
    f = U(240, 330)
    for i in idx:
        g = dsp.sine(f, 0.03) * dsp.env_ad(0.03, 0.002, 4)
        carrier[i:i + len(g)] += g[:n - i]
    y = dsp.reson(carrier, f * 2.1, 4) * 0.6 + carrier * 0.6 + dsp.reson(carrier, 900, 5) * 0.3
    y *= dsp.smooth_curve([(0, 0), (0.03, 1), (dur * 0.8, 0.9), (dur, 0)], dur)
    return space(dsp.lp(y, 3000), 0.15, 0.8)


def owl(v=0):
    """Tawny-owl style soft 'hoo ... hoo-hoo'."""
    pattern = [(0.0, 0.45, 1.0), (0.75, 0.18, 0.7), (0.98, 0.5, 0.9)] if v == 0 else [(0.0, 0.5, 1.0), (0.72, 0.6, 0.85)]
    out = np.zeros(secs(2.0))
    base = U(360, 400)
    for t0, d, a in pattern:
        n = secs(d)
        fr = base * (1 + 0.06 * np.sin(np.linspace(0, np.pi, n))) * np.linspace(1.0, 0.94, n)
        h = dsp.sine(fr, d) + 0.15 * dsp.sine(fr * 2, d)
        h += dsp.bp(dsp.white(d), 300, 900) * 0.08
        h *= np.sin(np.linspace(0, np.pi, n)) ** 0.8
        h *= 1 + 0.15 * np.sin(2 * np.pi * 9 * np.arange(n) / SR)   # slight tremolo
        out = dsp.mix_at(out, h, t0, a)
    return space(dsp.lp(out, 2000), 0.35, 1.8, 0.7)


def squeak(v=0):
    """Squirrel/hedgehog: a few tiny rapid high squeaks."""
    out = np.zeros(secs(0.5))
    for k in range(int(U(2, 5))):
        d = U(0.03, 0.06)
        f0 = U(2400, 3600)
        n = secs(d)
        fr = np.linspace(f0, f0 * U(0.75, 1.2), n)
        s = dsp.sine(fr, d) * np.sin(np.linspace(0, np.pi, n)) + 0.2 * dsp.sine(fr * 2, d) * np.sin(np.linspace(0, np.pi, n))
        out = dsp.mix_at(out, s, k * U(0.06, 0.09))
    return space(dsp.lp(out, 7000), 0.12, 0.6) * 0.8


def rabbit_hop(v=0):
    out = thump(120, 70, 0.07, 0.6)
    out = dsp.mix_at(out, grains(0.12, 120, 1500, 6000, 0.35, 0.002, 3), 0)
    out = dsp.mix_at(out, thump(115, 70, 0.07, 0.45), 0.14)
    return dsp.lp(out, 6000)


def wing_flap(v=0):
    dur = 0.7
    out = np.zeros(secs(dur))
    for k in range(int(U(4, 7))):
        f = whoosh(0.09, 250, 1200, 0.4, 0.8, U(0.5, 0.9))
        out = dsp.mix_at(out, f, k * U(0.07, 0.1))
    return dsp.lp(out, 5000)


def cricket_chirp(v=0):
    dur = 0.4
    t = tvec(dur)
    f = U(4300, 4900)
    am = (np.sin(2 * np.pi * U(28, 36) * t) > 0.2).astype(float)
    am = dsp.lp(am, 300)
    gate = (t < U(0.15, 0.3)).astype(float)
    y = np.sin(2 * np.pi * f * t) * am * gate * 0.5 + 0.1 * np.sin(2 * np.pi * f * 2 * t) * am * gate
    return dsp.fade(y, 0.005, 0.05)


# ====================================================================== weather / world
def thunder(v=0):
    dur = [6.0, 7.5, 5.0][v % 3]
    near = v == 2
    rumble = dsp.lp(dsp.brown(dur), 160 if not near else 260)
    e = np.zeros(secs(dur))
    for k in range(5):
        c = U(0.1, dur * 0.6)
        e += dsp.smooth_curve([(0, 0), (max(c - 0.15, 0.01), 0), (c, U(0.5, 1.0)), (min(c + U(1.2, 2.4), dur), 0), (dur, 0)], dur)
    e = dsp.lp(e, 8)
    e /= np.max(e) + 1e-9
    out = rumble * e
    out += dsp.lp(dsp.pink(dur), 700) * e * 0.25
    if near:
        cr = grains(0.6, 220, 300, 4000, 1.2, 0.004, 2)
        out = dsp.mix_at(out, cr, 0.05)
        out = dsp.mix_at(out, thump(70, 28, 1.2, 1.5), 0.08)
    out = dsp.reverb(out, 0.35, 2.5, 0.8)
    return dsp.fade(dsp.trim_tail(out, -55), 0.05, 0.8)


def village_bell(v=0):
    out = np.zeros(secs(5.0))
    f = [nf("D3"), nf("A3")][v % 2]
    for k in range(3):
        b = dsp.add(dsp.fm_bell(f, 3.5, ratio=2.01, index=2.0, decay=1.8), 0.5 * dsp.fm_bell(f * 2.4, 2.5, 3.0, 1.2, 1.0))
        out = dsp.mix_at(out, b * (0.9 - 0.15 * k), k * 1.1)
    return dsp.fade(space(out, 0.3, 2.5, 0.6), 0.0, 0.5)


def wind_chime(v=0):
    notes = [N("C6", "E6", "G6", "A6", "D7"), N("D6", "F#6", "A6", "B6", "E7")][v % 2]
    out = np.zeros(secs(3.0))
    for k in range(7):
        f = notes[int(U(0, len(notes)))]
        out = dsp.mix_at(out, dsp.fm_bell(f, 2.0, 2.76, 0.7, 1.0), U(0, 1.2), U(0.3, 0.8))
    return space(out, 0.3, 1.8) * 0.6


def fire_whoosh(v=0):
    dur = 1.0
    out = dsp.lp(dsp.pink(dur), 900) * dsp.smooth_curve([(0, 0), (0.15, 1), (dur, 0)], dur) * 0.8
    out = dsp.mix_at(out, grains(dur, 60, 1500, 7000, 0.6, 0.003, 2), 0.05)
    return out


def magic_poof(v=0):
    out = whoosh(0.5, 500, 3000, 0.3, 1.2, 0.5)
    out = dsp.mix_at(out, sparkle(0.6, 10, 2600, 5400, 0.25, 0.35), 0.05)
    out = dsp.mix_at(out, chime(N("C6", "E6", "G6", "C7")[v % 2:][:3], 0.0, 0.06, 1.2, 0.6, 0.25), 0.05)
    return space(out, 0.3, 1.8)


def talk(v=0):
    """Soft muffled 'villager voice' syllable (Animal-Crossing-ish babble, but warm and low-key)."""
    vowels = [(730, 1090, 2440), (530, 1840, 2480), (300, 870, 2240), (570, 840, 2410), (440, 1020, 2240), (660, 1700, 2400)]
    f1, f2, f3 = vowels[v % len(vowels)]
    dur = U(0.09, 0.13)
    n = secs(dur)
    f0 = np.linspace(220, 200, n) * (1 + 0.03 * np.sin(np.linspace(0, 3, n)))
    ph = np.cumsum(f0) / SR
    src = (2 * (ph % 1) - 1) * 0.6 + 0.1 * dsp.white(dur)
    y = dsp.reson(src, f1, 6) + 0.6 * dsp.reson(src, f2, 8) + 0.25 * dsp.reson(src, f3, 10)
    y *= np.sin(np.linspace(0, np.pi, n)) ** 0.7
    return dsp.lp(y, 3500) * 0.6




def quack_small(v=0):
    """Duckling peep: tiny high 'peep-peep'."""
    out = np.zeros(secs(0.5))
    for k in range(2 if v != 1 else 3):
        d = U(0.06, 0.09)
        n = secs(d)
        fr = np.linspace(U(2600, 3000), U(3200, 3600), n) * (1 - 0.15 * np.linspace(0, 1, n) ** 2)
        s = dsp.sine(fr, d) * np.sin(np.linspace(0, np.pi, n)) + 0.25 * dsp.sine(fr * 2, d) * np.sin(np.linspace(0, np.pi, n)) ** 2
        out = dsp.mix_at(out, s, k * U(0.11, 0.15))
    return space(dsp.lp(out, 7000), 0.12, 0.6)


def caw(v=0):
    """Gentle magpie chatter: a few raspy, nasal syllables (not harsh)."""
    out = np.zeros(secs(1.0))
    t = 0.0
    for k in range(int(U(3, 6))):
        d = U(0.05, 0.09)
        n = secs(d)
        f = np.linspace(U(900, 1100), U(750, 900), n)
        ph = np.cumsum(f) / SR
        src = (2 * (ph % 1) - 1) + 0.6 * dsp.white(d)
        y = dsp.reson(src, 1500, 4) + 0.7 * dsp.reson(src, 2600, 6)
        y *= np.sin(np.linspace(0, np.pi, n)) ** 0.8
        out = dsp.mix_at(out, y, t, U(0.6, 1.0))
        t += d + U(0.03, 0.07)
    return space(dsp.lp(out[:secs(t + 0.05)], 4500), 0.18, 0.8) * 0.6


def fox_yip(v=0):
    """Distant fox call at dusk: a short rising-falling yelp, soft and far away."""
    d = U(0.25, 0.35)
    n = secs(d)
    f = np.interp(np.linspace(0, 1, n), [0, 0.3, 1], [U(500, 600), U(900, 1100), U(550, 650)])
    ph = np.cumsum(f) / SR
    src = np.sin(2 * np.pi * ph) + 0.35 * np.sin(4 * np.pi * ph) + 0.15 * np.sin(6 * np.pi * ph) + 0.08 * dsp.white(d)
    y = src * np.sin(np.linspace(0, np.pi, n)) ** 0.6
    out = dsp.lp(y, 2500)
    if v == 1:
        out = dsp.mix_at(out, out * 0.7, d + 0.18)
    return dsp.trim_tail(dsp.reverb(out, 0.45, 2.2, 0.7), -60)


def deer_snort(v=0):
    d = U(0.25, 0.4)
    x = dsp.bp(dsp.pink(d), 300, 2200) * dsp.smooth_curve([(0, 0), (0.02, 1), (d * 0.4, 0.6), (d, 0)], d)
    x = dsp.peak(x, U(500, 700), 4, 1.0)
    return space(x * 0.8, 0.12, 0.6)


def water_plop(v=0):
    out = bubble(U(220, 300), 0.09, 1.0, 3.5)
    out = dsp.mix_at(out, dsp.bp(dsp.pink(0.35), 500, 4000) * dsp.env_ad(0.35, 0.004, 5) * 0.5, 0)
    for _ in range(5):
        out = dsp.mix_at(out, bubble(U(600, 1500), U(0.02, 0.05), U(0.15, 0.4)), U(0.03, 0.3))
    return space(dsp.lp(out, 6500), 0.12, 0.6)


def rainbow(v=0):
    out = harp(N("C5", "E5", "G5", "B5", "D6", "E6", "G6", "B6"), 0.09, 2.2, 0.45, 2.0, 0.4)
    out = dsp.mix_at(out, sparkle(1.6, 16, 2600, 5600, 0.12, 0.5), 0.2)
    pad = sum(dsp.soft_tone(f, 3.2, (1, 0.3, 0.1)) for f in N("C4", "G4", "E5", "B5"))
    out = dsp.mix_at(out, pad * dsp.env_adsr(3.2, 0.8, 0.4, 0.7, 1.8) * 0.1, 0.0)
    return space(out, 0.35, 2.4)


def friendship_down(v=0):
    out = harp(N("E5", "C5"), 0.12, 1.0, 0.4, 0.9, 0.4)
    return space(out, 0.2, 1.0)


def rare_pool(v=0):
    """Bubbling sparkle for the rare fishing pools appearing (mono one-shot)."""
    out = water_noise(1.2, 500, 3500, 30, 0.35) * dsp.smooth_curve([(0, 0), (0.2, 1), (1.2, 0)], 1.2)
    out = dsp.mix_at(out, sparkle(0.9, 9, 2400, 4800, 0.18, 0.35), 0.1)
    return space(out, 0.25, 1.2)


def bark(v=0):
    """Friendly small-dog 'wuff' (soft, rounded)."""
    out = np.zeros(secs(0.7))
    for k in range(1 if v == 0 else 2):
        d = U(0.11, 0.15)
        n = secs(d)
        f = np.interp(np.linspace(0, 1, n), [0, 0.25, 1], [U(380, 430), U(520, 600), U(300, 340)])
        ph = np.cumsum(f) / SR
        src = (2 * (ph % 1) - 1) * 0.7 + 0.25 * dsp.white(d)
        y = dsp.reson(src, 700, 4) + 0.7 * dsp.reson(src, 1300, 5) + 0.25 * dsp.reson(src, 2600, 7)
        y *= dsp.smooth_curve([(0, 0), (0.01, 1), (d * 0.5, 0.7), (d, 0)], d)
        out = dsp.mix_at(out, dsp.lp(y, 3500), k * U(0.2, 0.26))
    return space(out, 0.12, 0.7)


def hearth_blaze(v=0):
    """Finale swell for the Great Hearth: rising string-pad crescendo, harp gliss, bells resolving on a big G major."""
    dur = 7.0
    out = np.zeros(secs(dur))
    pad = np.zeros(secs(4.0))
    for f in N("G2", "D3", "B3", "D4", "G4"):
        pad = dsp.add(pad, dsp.lp(dsp.soft_tone(f, 4.0, (1, 0.5, 0.3, 0.18, 0.1, 0.05)), 2500))
    pad *= dsp.smooth_curve([(0, 0), (3.2, 1), (4.0, 0.9)], 4.0) ** 2 * 0.2
    out = dsp.mix_at(out, pad, 0.0)
    out = dsp.mix_at(out, harp(N("G4", "A4", "B4", "D5", "E5", "G5", "A5", "B5", "D6", "E6", "G6"), 0.11, 2.0, 0.5, 1.8, 0.35), 1.8)
    chord = np.zeros(secs(3.5))
    for f in N("G3", "D4", "G4", "B4", "D5"):
        chord = dsp.add(chord, dsp.soft_tone(f, 3.5, (1, 0.45, 0.25, 0.12)) * dsp.env_adsr(3.5, 0.05, 0.5, 0.6, 2.5))
    out = dsp.mix_at(out, chord * 0.18, 3.3)
    out = dsp.mix_at(out, chime(N("G5", "B5", "D6", "G6"), 0.0, 0.06, 3.0, 1.4, 0.45, 3.0, 1.0), 3.3)
    out = dsp.mix_at(out, thump(80, 40, 1.0, 0.6), 3.3)
    out = dsp.mix_at(out, sparkle(2.0, 18, 2500, 5500, 0.12, 0.5), 3.4)
    out = dsp.mix_at(out, fire_whoosh() * 0.5, 3.2)
    return space(out, 0.35, 2.6)


# ====================================================================== registry
# name -> (generator(v), variants, category)
REG: dict = {}


def reg(name, fn, variants=1, cat="sfx"):
    REG[name] = (fn, variants, cat)


for tier in WOOD_TIERS:
    reg(f"chop_{tier}", (lambda tier: lambda v: chop(tier, v))(tier), 3, "impact")
for tier in ROCK_TIERS:
    reg(f"mine_{tier}", (lambda tier: lambda v: mine(tier, v))(tier), 3, "impact")
reg("tree_fall", tree_fall, 2, "big")
reg("rock_break", rock_break, 3, "impact")
reg("leaf_rustle", leaf_rustle, 4, "soft")
for s in STEP_SURFACES:
    reg(f"step_{s}", (lambda s: lambda v: step(s, v))(s), 6, "step")
    reg(f"step_{s}_run", (lambda s: lambda v: step(s, v, True))(s), 6, "step_run")
reg("jump", jump, 2, "step")
reg("sprint_breath", sprint_breath, 3, "voice")
reg("dice_roll", dice_roll, 3, "action_soft")
reg("repair", repair, 2, "action")
reg("door_bell", door_bell, 2, "action_soft")
reg("land", land, 3, "step")
reg("pickup", pickup, 3, "reward")
reg("coin", coin, 3, "reward")
reg("coins_many", coins_many, 1, "reward")
reg("level_up", level_up, 1, "jingle")
reg("quest_complete", quest_complete, 1, "jingle")
reg("quest_accept", quest_accept, 1, "reward")
reg("event_announce", event_announce, 1, "jingle")
reg("friendship_up", friendship_up, 1, "reward")
reg("gift", gift, 1, "reward")
reg("sparkle", sparkle_sfx, 2, "reward")
reg("craft", craft, 2, "action")
reg("cook", cook, 2, "action")
reg("ui_click", ui_click, 3, "ui")
reg("ui_hover", ui_hover, 2, "ui_soft")
reg("ui_open", ui_open, 1, "ui")
reg("ui_close", ui_close, 1, "ui")
reg("ui_tab", ui_tab, 2, "ui_soft")
reg("ui_error", ui_error, 1, "ui")
reg("notify", notify, 1, "ui")
reg("page_turn", page_turn, 2, "ui")
reg("cast", cast, 2, "action")
reg("plop", plop, 3, "action")
reg("bite", bite, 2, "action")
reg("reel", reel, 1, "action_soft")
reg("splash", splash, 3, "action")
reg("fish_jump", fish_jump, 3, "action")
reg("catch", catch_fanfare, 1, "jingle")
reg("catch_rare", catch_rare, 1, "jingle")
reg("line_snap", line_snap, 1, "action")
reg("net", net_swoosh, 3, "action")
reg("bug_catch", bug_catch, 2, "reward")
reg("bug_flutter", bug_flutter, 2, "soft")
reg("watering", watering, 2, "action")
reg("refill", refill, 1, "action")
reg("till", till, 3, "action")
reg("plant", plant, 2, "action")
reg("harvest", harvest, 3, "action")
reg("build_hammer", build_hammer, 3, "impact")
reg("build_pop", build_pop, 2, "reward")
reg("build_remove", build_remove, 1, "action")
reg("door_open", door_open, 2, "action")
reg("door_close", door_close, 2, "action")
reg("chest_open", chest_open, 1, "action")
reg("chest_close", chest_close, 1, "action")
reg("eat", eat, 3, "action")
reg("drink", drink, 1, "action")
reg("chirp", bird_chirp, 6, "critter")
reg("quack", quack, 3, "critter")
reg("croak", croak, 3, "critter")
reg("owl", owl, 2, "critter")
reg("squeak", squeak, 3, "critter")
reg("rabbit_hop", rabbit_hop, 2, "critter_soft")
reg("wing_flap", wing_flap, 2, "critter")
reg("cricket", cricket_chirp, 3, "critter_soft")
reg("thunder", thunder, 3, "big")
reg("village_bell", village_bell, 2, "big")
reg("wind_chime", wind_chime, 2, "soft")
reg("fire_whoosh", fire_whoosh, 1, "action")
reg("magic_poof", magic_poof, 2, "reward")
reg("talk", talk, 6, "voice")
reg("quack_small", quack_small, 3, "critter")
reg("caw", caw, 3, "critter")
reg("fox_yip", fox_yip, 2, "critter")
reg("deer_snort", deer_snort, 2, "critter_soft")
reg("water_plop", water_plop, 3, "action")
reg("rainbow", rainbow, 1, "jingle")
reg("friendship_down", friendship_down, 1, "ui")
reg("rare_pool", rare_pool, 2, "action")
reg("hearth_blaze", hearth_blaze, 1, "jingle")
reg("bark", bark, 3, "critter")

# Category -> (target short-term loudness dBFS-ish for volume_db calc, pitch variance, max_distance m, bus)
CATS = {
    "impact": (-16, 0.05, 40, "SFX"), "big": (-15, 0.03, 80, "SFX"), "soft": (-24, 0.08, 20, "SFX"),
    "step": (-26, 0.065, 16, "SFX"), "step_run": (-24.5, 0.065, 18, "SFX"), "reward": (-19, 0.0, 25, "SFX"), "jingle": (-17, 0.0, 30, "SFX"),
    "action": (-19, 0.05, 30, "SFX"), "action_soft": (-24, 0.03, 20, "SFX"), "ui": (-23, 0.03, 0, "UI"),
    "ui_soft": (-29, 0.04, 0, "UI"), "critter": (-24, 0.07, 45, "SFX"), "critter_soft": (-28, 0.05, 20, "SFX"),
    "voice": (-24, 0.0, 20, "SFX"),
}

# Extra per-sound trim (dB) on top of the category target: surfaces sit at natural relative levels
# (cobbles/boards a touch more present than grass, sand, rugs) - P39.
TRIM = {"grass": -1.5, "sand": -2.0, "rug": -3.5, "water": 0.0, "dirt": -0.5, "stone": 0.0, "wood": 0.0}
# v0.2.2 harshness pass (P39 follow-up): per-sound trims for things that repeat a lot or stuck out.
SFX_TRIM = {"eat": -4.0, "fish_jump": -4.0, "mine_iron": -1.5, "mine_stone": -1.0}
# Per-category clean-up applied to every variant before levelling: (low-cut Hz, transient softener over-dB or 0).
# Removes sub thumps from doors/planting/tilling and takes the spiky first millisecond off hits and clicks.
POST = {"impact": (90, 9.0), "action": (110, 9.0), "action_soft": (110, 8.0), "ui": (150, 8.0), "ui_soft": (150, 8.0)}
# Random volume spread (+- dB) applied per play by the director, per category.
VRAND = {"step": 2.0, "step_run": 2.0}

# Legacy / convenience aliases (Gameplay's old Sfx names and obvious synonyms)
ALIASES = {
    "fishing_cast": "cast", "fishing_bite": "bite", "fishing_splash": "splash", "fishing_reel": "reel",
    "fishing_catch": "catch", "fishing_catch_rare": "catch_rare", "fishing_fail": "line_snap", "fishing_plop": "plop",
    "fishing_ui_click": "ui_click", "fishing_sparkle": "sparkle", "fishing_pool": "rare_pool", "fishing_jump": "fish_jump",
    "chop": "chop_birch", "chop_wood": "chop_birch", "mine": "mine_stone", "mine_copper_ore": "mine_copper",
    "rustle": "leaf_rustle", "step": "step_grass", "step_cobble": "step_stone", "step_tile": "step_stone",
    "step_carpet": "step_rug", "step_floor": "step_wood", "level": "level_up", "fail": "ui_error", "error": "ui_error",
    "catch_fanfare": "catch", "bug_net": "net", "swoosh": "net", "water": "watering", "hammer": "build_hammer",
    "place": "build_pop", "build": "build_pop", "remove": "build_remove", "door": "door_open", "dice": "dice_roll", "shop_bell": "door_bell", "anvil": "repair", "toast": "notify",
    "chop_log": "chop_birch", "chime": "notify", "event": "event_announce", "quest_done": "quest_complete",
    "duck": "quack", "dog": "bark", "woof": "bark", "frog": "croak", "bird": "chirp", "hoot": "owl", "thump": "rabbit_hop", "duckling": "quack_small", "magpie": "caw", "fox": "fox_yip", "deer": "deer_snort", "dive": "water_plop", "squirrel": "squeak", "hedgehog": "squeak",
    "fish_splash": "splash", "bobber": "plop", "escape": "line_snap", "sell": "coins_many", "buy": "coin",
    "click": "ui_click", "hover": "ui_hover", "open": "ui_open", "close": "ui_close", "bell": "village_bell",
    "heart": "friendship_up", "poof": "magic_poof", "chest": "chest_open", "eat_food": "eat",
    "chop_starsteel": "chop_starwood", "mine_starsteel": "mine_starstone", "mine_gold_ore": "mine_gold",
    "mine_iron_ore": "mine_iron", "mine_crystal_ore": "mine_crystal", "chop_log_oak": "chop_oak",
}


def loudness_db(x: np.ndarray) -> float:
    """Short-term loudness proxy: max 100 ms RMS of a K-ish weighted signal (dBFS)."""
    y = dsp.hp(x, 80, 2)
    y = dsp.shelf_hi(y, 1800, 4.0)
    w = secs(0.1)
    if len(y) < w:
        y = dsp.pad_to(y, w)
    p = np.convolve(y ** 2, np.ones(w) / w, mode="valid")
    return 10 * np.log10(np.max(p) + 1e-12)


def render(names_filter=None):
    os.makedirs(OUT, exist_ok=True)
    bank = {}
    for name, (fn, nvar, cat) in REG.items():
        if names_filter and not any(name.startswith(f) for f in names_filter):
            continue
        dsp.reseed(abs(hash(name)) % (2 ** 31))
        outs = []
        for v in range(nvar):
            dsp.reseed((sum(map(ord, name)) * 977 + v * 131) % (2 ** 31))
            x = np.asarray(fn(v), float)
            x = dsp.fade(x - np.mean(x[:64]) * 0, 0.0015, 0.015)
            x = dsp.hp(x, 35, 2)
            if cat in POST:
                lc, od = POST[cat]
                x = dsp.hp(dsp.hp(x, lc, 2), lc, 2)
                if od > 0:
                    x = soften(x, od, 3.0, 0.05)
            outs.append(x)
        # match loudness within the set, then common peak normalise to -1 dBFS
        lv = [loudness_db(x) for x in outs]
        med = float(np.median(lv))
        outs = [x * 10 ** ((med - l) / 20 * 0.8) for x, l in zip(outs, lv)]
        pk = max(np.max(np.abs(x)) for x in outs)
        g = 10 ** (-1.0 / 20) / pk
        outs = [x * g for x in outs]
        loud = float(np.median([loudness_db(x) for x in outs]))
        paths = []
        for v, x in enumerate(outs):
            fn_ = f"{name}_{v + 1}.ogg" if nvar > 1 else f"{name}.ogg"
            dsp.write_ogg(os.path.join(OUT, fn_), x, 5)
            paths.append("res://assets/audio/sfx/" + fn_)
        target, pv, maxd, bus = CATS[cat]
        trim = TRIM.get(name.removeprefix("step_").removesuffix("_run"), 0.0) if name.startswith("step_") else SFX_TRIM.get(name, 0.0)
        vol = round(float(np.clip(target - loud + trim, -30, 6)), 1)
        bank[name] = {"paths": paths, "vol": vol, "pitch": pv, "maxd": maxd, "bus": bus, "cat": cat,
                      "len": round(max(len(x) for x in outs) / SR, 2)}
        if cat in VRAND:
            bank[name]["vrand"] = VRAND[cat]
        print(f"  {name:18s} x{nvar}  {cat:12s} loud {loud:6.1f}  vol {vol:+5.1f} dB  {len(outs[0]) / SR:.2f}s")
    return bank


if __name__ == "__main__":
    import json
    flt = sys.argv[1:] or None
    bank = render(flt)
    jpath = os.path.join(os.path.dirname(__file__), "sfx_bank.json")
    old = {}
    if flt and os.path.exists(jpath):
        old = json.load(open(jpath))
    old.update(bank)
    json.dump(old, open(jpath, "w"), indent=1, sort_keys=True)
    print(f"rendered {len(bank)} sounds -> {OUT}")
