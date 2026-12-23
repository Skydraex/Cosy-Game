"""Hearthvale ambience beds (Audio team) — seamless loops, pure synthesis.

Seamless looping: noise is FFT-generated (periodic), every event is mixed with wrap-around, filters are run
over three copies and the middle copy kept (steady state), and reverb is a circular FFT convolution.

    python3 tools/audio/gen_ambience.py [names...]
Output: assets/audio/ambience/amb_<name>.ogg (stereo beds; mono for positional emitters).
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import dsp  # noqa: E402
from dsp import SR, secs  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio", "ambience")


def U(a, b):
    return dsp.rng.uniform(a, b)


# ---------------------------------------------------------------- periodic helpers
def wrap_add(dst, src, at_s, gain=1.0):
    """Mix src into dst at time at_s with wrap-around (dst is mono [n] or stereo [n,2])."""
    n = len(dst)
    i = int(at_s * SR) % n
    m = len(src)
    if m > n:
        src = src[:n]
        m = n
    end = i + m
    if end <= n:
        dst[i:end] += src * gain
    else:
        k = n - i
        dst[i:] += src[:k] * gain
        dst[:m - k] += src[k:] * gain


def periodic(fn, x):
    """Apply a (causal, stateful) filter function so the result loops seamlessly."""
    n = len(x)
    y = fn(np.concatenate([x, x, x], axis=0))
    return y[n:2 * n]


def circ_reverb(x, wet=0.3, dur=1.8, damp=0.6, seed=3):
    """Circular convolution reverb (loop-safe). x mono or stereo -> stereo."""
    n = len(x)
    ir = dsp.make_ir(dur, 0.02, damp, stereo=True, seed=seed)
    ir = dsp.pad_to(ir, n)
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    out = np.empty_like(x)
    for c in range(2):
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c]) * np.fft.rfft(ir[:, c]), n)
    return x * (1 - wet * 0.5) + out * wet


def st(x, p=0.0):
    return dsp.pan(x, p)


def place_stereo(dst, mono, at, gain, p, dist=0.0):
    """dist 0..1: farther = quieter + darker."""
    if dist > 0:
        mono = dsp.lp(mono, 9000 - 6500 * dist, 1)
    wrap_add(dst, st(mono, p), at, gain * (1 - 0.75 * dist))


def bed_noise(dur, kind, lo, hi, mod_rate=0.1, mod_depth=0.3):
    x = dsp.loop_noise(kind, dur)
    x = periodic(lambda y: dsp.bp(y, lo, hi, 2), x)
    if mod_rate:
        x *= 1 + mod_depth * dsp.slow_random(dur, mod_rate)
    return x


def stereo_bed(dur, kind, lo, hi, mod_rate=0.1, mod_depth=0.3, width=0.8):
    a = bed_noise(dur, kind, lo, hi, mod_rate, mod_depth)
    b = bed_noise(dur, kind, lo, hi, mod_rate, mod_depth)
    mid = (a + b) / 2
    side = (a - b) / 2 * width
    return np.stack([mid + side, mid - side], axis=1)


# ---------------------------------------------------------------- bird species
def sp_warbler(r):
    out = np.zeros(secs(2.0))
    t = 0.0
    n = r.integers(8, 18)
    base = r.uniform(3200, 4800)
    rate = r.uniform(11, 17)
    for i in range(n):
        d = 1 / rate * 0.7
        f0 = base * r.uniform(0.92, 1.08) * (1 + 0.15 * np.sin(i * 0.9))
        fr = np.linspace(f0 * 1.25, f0 * 0.8, secs(d))
        s = dsp.sine(fr, d) * np.sin(np.linspace(0, np.pi, secs(d))) ** 2
        out = dsp.mix_at(out, s, t, 0.8 + 0.2 * np.sin(np.pi * i / n))
        t += 1 / rate
    return out[:secs(t + 0.05)]


def sp_robin(r):
    out = np.zeros(secs(2.5))
    t = 0.0
    for i in range(r.integers(3, 7)):
        d = r.uniform(0.08, 0.22)
        f0, f1 = r.uniform(2000, 3800), r.uniform(2000, 4200)
        n = secs(d)
        fr = np.interp(np.linspace(0, 1, n), [0, 0.5, 1], [f0, (f0 + f1) / 2 * r.uniform(0.9, 1.2), f1])
        fr += 120 * np.sin(2 * np.pi * r.uniform(20, 45) * np.arange(n) / SR)
        s = dsp.sine(fr, d) * np.sin(np.linspace(0, np.pi, n)) ** 1.3
        s += 0.1 * dsp.sine(fr * 2, d) * np.sin(np.linspace(0, np.pi, n)) ** 2
        out = dsp.mix_at(out, s, t, r.uniform(0.6, 1.0))
        t += d + r.uniform(0.04, 0.14)
    return out[:secs(t + 0.05)]


def sp_dove(r):
    out = np.zeros(secs(2.6))
    base = r.uniform(430, 520)
    t = 0.0
    for d, a, bend in [(0.35, 0.7, 1.0), (0.55, 1.0, 1.08), (0.3, 0.6, 0.97), (0.3, 0.6, 0.95)]:
        n = secs(d)
        fr = base * bend * (1 + 0.05 * np.sin(np.linspace(0, np.pi, n)))
        s = dsp.sine(fr, d) + 0.25 * dsp.sine(fr * 2, d) + dsp.bp(dsp.white(d), 300, 1200) * 0.05
        s *= np.sin(np.linspace(0, np.pi, n)) ** 0.9
        out = dsp.mix_at(out, dsp.lp(s, 1600), t, a)
        t += d + 0.08
    return out[:secs(t)]


def sp_feebee(r):
    out = np.zeros(secs(1.2))
    f = r.uniform(3300, 3800)
    for t0, d, ff in [(0.0, 0.32, f), (0.4, 0.38, f * 0.84)]:
        n = secs(d)
        s = dsp.sine(np.linspace(ff, ff * 0.98, n), d) * np.sin(np.linspace(0, np.pi, n)) ** 0.7
        out = dsp.mix_at(out, s, t0)
    return out


def sp_cuckoo(r):
    out = np.zeros(secs(1.0))
    for t0, f in [(0.0, 700), (0.35, 580)]:
        d = 0.28
        n = secs(d)
        s = (dsp.sine(f, d) + 0.2 * dsp.sine(f * 2, d)) * np.sin(np.linspace(0, np.pi, n)) ** 0.6
        out = dsp.mix_at(out, s, t0)
    return dsp.lp(out, 2000)


# ---------------------------------------------------------------- beds
def amb_birds(dur=64.0):
    r = np.random.default_rng(5)
    out = stereo_bed(dur, "pink", 300, 3000, 0.15, 0.5) * 0.02          # leafy air
    out += stereo_bed(dur, "pink", 2500, 8000, 0.3, 0.6) * 0.006       # distant leaves
    species = [(sp_robin, 12), (sp_warbler, 7), (sp_feebee, 6), (sp_dove, 4), (sp_cuckoo, 2)]
    for fn, count in species:
        # each species "individual" sings from a place, with natural repetition
        for ind in range(max(1, count // 3)):
            p = r.uniform(-0.9, 0.9)
            dist = r.uniform(0.1, 0.85)
            phr = [fn(r) for _ in range(2)]
            t = r.uniform(0, dur)
            for k in range(count):
                place_stereo(out, phr[k % 2] * r.uniform(0.7, 1.0), t, 0.22, p, dist)
                t += r.uniform(3.5, 11.0)
    out = circ_reverb(out, 0.35, 2.2, 0.6)
    return out


def amb_crickets(dur=48.0):
    r = np.random.default_rng(9)
    out = stereo_bed(dur, "brown", 60, 600, 0.08, 0.3) * 0.03          # night air
    t = np.arange(secs(dur)) / SR
    # field crickets: chirp groups at a steady (loop-divisible) rate
    for c in range(7):
        f = round(r.uniform(4100, 5000) * dur) / dur
        rate = round(r.uniform(1.2, 2.2) * dur) / dur                     # chirps per second, periodic over dur
        pulses = r.integers(3, 5)
        prate = r.uniform(26, 36)
        ph0 = r.uniform(0, 1)
        cyc = (t * rate + ph0) % 1.0
        gate_len = pulses / prate * rate
        am = ((cyc < gate_len) & (np.sin(2 * np.pi * prate * (cyc / rate)) > 0.0)).astype(float)
        am = periodic(lambda y: dsp.lp(y, 220, 2), am)
        s = np.sin(2 * np.pi * f * t) * am
        s *= 0.75 + 0.25 * dsp.slow_random(dur, 0.05)                    # some rest now and then
        place_stereo(out, s, 0.0, 0.05, r.uniform(-0.9, 0.9), r.uniform(0.0, 0.7))
    # tree cricket: soft continuous trill
    f = 2650
    am = 0.5 + 0.5 * np.sin(2 * np.pi * 48 * t)
    s = np.sin(2 * np.pi * f * t) * am * (0.6 + 0.4 * dsp.slow_random(dur, 0.08))
    place_stereo(out, s, 0, 0.018, -0.3, 0.6)
    place_stereo(out, np.roll(s, 12345), 0, 0.014, 0.5, 0.7)
    # a few distant frogs
    for k in range(9):
        n = secs(0.35)
        rate = r.uniform(18, 28)
        tt = np.arange(n) / SR
        pul = dsp.lp((np.sin(2 * np.pi * rate * tt) > 0.6).astype(float), 400, 2)
        fr = r.uniform(230, 320)
        s = dsp.reson(pul * np.sin(2 * np.pi * fr * tt), fr * 2, 4) + pul * np.sin(2 * np.pi * fr * tt) * 0.5
        s *= np.sin(np.linspace(0, np.pi, n))
        place_stereo(out, dsp.lp(s, 2000), r.uniform(0, dur), 0.05, r.uniform(-0.8, 0.8), 0.6)
    return circ_reverb(out, 0.3, 2.0, 0.65)


def drops(dur, rate, lo, hi, amp, plink_ratio=0.15, r=None, stereo=True):
    r = r or np.random.default_rng(2)
    n = secs(dur)
    out = np.zeros((n, 2)) if stereo else np.zeros(n)
    count = int(rate * dur)
    for _ in range(count):
        if r.random() < plink_ratio:
            d = r.uniform(0.015, 0.05)
            f0 = r.uniform(900, 3000)
            s = dsp.sine(f0 * np.exp(np.linspace(0, np.log(r.uniform(1.4, 2.4)), secs(d))), d) * dsp.env_ad(d, 0.001, 4)
            g = r.uniform(0.15, 0.5)
        else:
            d = r.uniform(0.003, 0.012)
            s = r.standard_normal(secs(d)) * dsp.env_ad(d, 0.0005, 6)
            g = r.uniform(0.2, 1.0)
        s = dsp.bp(s, lo, hi, 1)
        if stereo:
            wrap_add(out, dsp.pan(s, r.uniform(-1, 1)), r.uniform(0, dur), g * amp)
        else:
            wrap_add(out, s, r.uniform(0, dur), g * amp)
    return out


def amb_rain_light(dur=40.0):
    hiss = stereo_bed(dur, "pink", 1200, 9000, 0.2, 0.2) * 0.05
    body = stereo_bed(dur, "pink", 250, 1500, 0.15, 0.2) * 0.025
    out = hiss + body + drops(dur, 260, 1500, 9000, 0.18, 0.12, np.random.default_rng(21))
    out += drops(dur, 25, 600, 3000, 0.2, 0.6, np.random.default_rng(22))   # bigger drops off leaves
    return circ_reverb(out, 0.22, 1.2, 0.6)


def amb_rain_heavy(dur=40.0):
    hiss = stereo_bed(dur, "pink", 800, 10000, 0.25, 0.25) * 0.11
    body = stereo_bed(dur, "pink", 120, 900, 0.12, 0.3) * 0.08
    rumble = stereo_bed(dur, "brown", 40, 220, 0.08, 0.3) * 0.05
    out = hiss + body + rumble + drops(dur, 900, 1200, 9000, 0.16, 0.08, np.random.default_rng(23))
    out += drops(dur, 80, 400, 2500, 0.25, 0.4, np.random.default_rng(24))
    return circ_reverb(out, 0.25, 1.5, 0.6)


def amb_rain_roof(dur=40.0):
    """Rain heard from inside a cosy cottage: muffled roof patter + gutter drips."""
    r = np.random.default_rng(31)
    patter = drops(dur, 500, 250, 1600, 0.25, 0.0, r)
    hiss = stereo_bed(dur, "pink", 150, 1400, 0.15, 0.3) * 0.06
    out = patter + hiss
    for k in range(40):   # gutter / window drips (gentle plinks)
        d = 0.06
        f0 = r.uniform(700, 1400)
        s = dsp.sine(f0 * np.exp(np.linspace(0, np.log(1.8), secs(d))), d) * dsp.env_ad(d, 0.001, 4)
        place_stereo(out, s, r.uniform(0, dur), 0.08, r.uniform(-0.7, 0.7), 0.2)
    return circ_reverb(out, 0.3, 0.9, 0.7)


def amb_wind(dur=48.0):
    r = np.random.default_rng(41)
    n = secs(dur)
    gust = 0.35 + 0.65 * np.clip(0.5 + 0.7 * dsp.slow_random(dur, 0.09), 0, 1) ** 1.6
    out = np.zeros((n, 2))
    for c, p in ((0, -0.5), (1, 0.5)):
        x = dsp.loop_noise("pink", dur)
        fc = 280 + 700 * gust * (0.8 + 0.2 * dsp.slow_random(dur, 0.3))
        y = periodic(lambda z: dsp.block_filter(z, np.concatenate([fc, fc, fc]), "bp", 2, 512, 0.9), x)
        whistle = periodic(lambda z: dsp.block_filter(z, np.concatenate([fc * 2.2] * 3), "bp", 2, 512, 0.08), dsp.loop_noise("white", dur))
        out[:, c] = (y * 0.5 + whistle * 0.25) * gust
    lows = stereo_bed(dur, "brown", 40, 200, 0.1, 0.4) * 0.12
    out = out * 0.6 + lows * (0.5 + 0.5 * gust[:, None])
    return circ_reverb(out, 0.15, 1.2, 0.6)


def amb_leaves(dur=40.0):
    r = np.random.default_rng(43)
    gust = np.clip(0.5 + 0.7 * dsp.slow_random(dur, 0.12), 0.1, 1) ** 1.5
    bed = stereo_bed(dur, "pink", 1500, 8000, 0.4, 0.5) * 0.04 * gust[:, None]
    crack = drops(dur, 1400, 2000, 9000, 0.05, 0.0, r) * gust[:, None]
    return circ_reverb(bed + crack, 0.2, 1.0, 0.5)


def amb_river(dur=24.0):
    """Babbling brook (mono, for a positional emitter)."""
    r = np.random.default_rng(51)
    bed = bed_noise(dur, "pink", 250, 3500, 0.5, 0.3) * 0.12
    bed += bed_noise(dur, "brown", 60, 400, 0.3, 0.3) * 0.08
    n = secs(dur)
    gur = np.zeros(n)
    for _ in range(int(110 * dur)):
        d = r.uniform(0.008, 0.04)
        f0 = r.uniform(250, 1400) * (1 if r.random() < 0.8 else 1.6)
        fr = f0 * np.exp(np.linspace(0, np.log(r.uniform(1.3, 2.2)), secs(d)))
        s = dsp.sine(fr, d) * dsp.env_ad(d, 0.002, 3)
        wrap_add(gur, s, r.uniform(0, dur), r.uniform(0.02, 0.12))
    out = bed + gur * (0.7 + 0.3 * dsp.slow_random(dur, 0.8))
    return circ_reverb(out, 0.15, 0.8, 0.6).mean(axis=1)


def amb_lake(dur=30.0):
    """Gentle lapping at the shore (mono, positional)."""
    r = np.random.default_rng(61)
    out = bed_noise(dur, "pink", 150, 1200, 0.2, 0.3) * 0.02
    t = 0.0
    while t < dur - 0.5:
        w = r.uniform(1.4, 2.0)
        swell = dsp.lp(dsp.pink(w), 700) * dsp.smooth_curve([(0, 0), (w * 0.45, 1), (w, 0)], w) ** 1.5
        wash = dsp.bp(dsp.pink(w * 0.6), 800, 4500) * dsp.smooth_curve([(0, 0), (w * 0.1, 1), (w * 0.6, 0)], w * 0.6)
        wrap_add(out, swell, t, r.uniform(0.15, 0.25))
        wrap_add(out, wash, t + w * 0.35, r.uniform(0.04, 0.08))
        for _ in range(r.integers(2, 6)):
            d = 0.04
            s = dsp.sine(r.uniform(500, 1200) * np.exp(np.linspace(0, 0.7, secs(d))), d) * dsp.env_ad(d, 0.002, 4)
            wrap_add(out, s, t + w * r.uniform(0.3, 0.8), r.uniform(0.02, 0.06))
        t += r.uniform(2.6, 4.4)
    return circ_reverb(out, 0.15, 1.0, 0.6).mean(axis=1)


def amb_waterfall(dur=20.0):
    out = bed_noise(dur, "pink", 200, 5000, 0.6, 0.15) * 0.2
    out += bed_noise(dur, "brown", 40, 300, 0.3, 0.2) * 0.25
    out += bed_noise(dur, "white", 3000, 9000, 1.0, 0.25) * 0.03
    return circ_reverb(out, 0.25, 1.6, 0.6).mean(axis=1)


def amb_fire(dur=20.0):
    """Hearth / campfire crackle (mono, positional)."""
    r = np.random.default_rng(71)
    roar = bed_noise(dur, "brown", 50, 350, 0.6, 0.4) * 0.18
    hiss = bed_noise(dur, "pink", 1500, 6000, 1.5, 0.6) * 0.015
    pops = np.zeros(secs(dur))
    for _ in range(int(9 * dur)):
        d = r.uniform(0.002, 0.01)
        s = r.standard_normal(secs(d)) * dsp.env_ad(d, 0.0003, 6)
        s = dsp.bp(s, r.uniform(800, 2500), r.uniform(4000, 9000), 1)
        wrap_add(pops, s, r.uniform(0, dur), r.uniform(0.1, 1.0) ** 2 * 0.3)
    for _ in range(int(1.2 * dur)):   # occasional bigger snap
        s = r.standard_normal(secs(0.02)) * dsp.env_ad(0.02, 0.0005, 5)
        wrap_add(pops, dsp.bp(s, 500, 6000, 1), r.uniform(0, dur), 0.25)
    pops = np.tanh(pops * 12) / 12 * 1.4      # tame the biggest snaps
    return circ_reverb(roar * 1.6 + hiss * 3 + pops, 0.12, 0.7, 0.6).mean(axis=1)


def amb_brook(dur=28.0):
    """SPEC v33 narrow streams: a calm brook - soft low burble, sparse gentle bubbles, no hiss (mono, positional)."""
    r = np.random.default_rng(57)
    bed = bed_noise(dur, "pink", 200, 1800, 0.25, 0.35) * 0.07
    bed += bed_noise(dur, "brown", 80, 350, 0.2, 0.3) * 0.05
    gur = np.zeros(secs(dur))
    for _ in range(int(38 * dur)):
        d = r.uniform(0.015, 0.05)
        f0 = r.uniform(320, 900)
        fr = f0 * np.exp(np.linspace(0, np.log(r.uniform(1.2, 1.7)), secs(d)))
        sd = dsp.sine(fr, d) * dsp.env_ad(d, 0.004, 3)
        wrap_add(gur, sd, r.uniform(0, dur), r.uniform(0.015, 0.07))
    swell = 0.6 + 0.4 * dsp.slow_random(dur, 0.25)
    out = (bed + gur * (0.7 + 0.3 * dsp.slow_random(dur, 0.6))) * swell
    out = periodic(lambda y: dsp.lp(y, 4500, 2), out)
    return circ_reverb(out, 0.12, 0.7, 0.65).mean(axis=1)


def amb_fountain(dur=20.0):
    """Village fountain: a steady soft trickle into a stone basin with a few drips (mono, positional)."""
    r = np.random.default_rng(83)
    fall = bed_noise(dur, "pink", 500, 4000, 1.2, 0.15) * 0.05
    basin = bed_noise(dur, "brown", 120, 600, 0.4, 0.2) * 0.04
    drips = np.zeros(secs(dur))
    for _ in range(int(14 * dur)):
        d = r.uniform(0.02, 0.05)
        f0 = r.uniform(700, 1600)
        sd = dsp.sine(f0 * np.exp(np.linspace(0, np.log(r.uniform(1.3, 1.9)), secs(d))), d) * dsp.env_ad(d, 0.003, 4)
        wrap_add(drips, sd, r.uniform(0, dur), r.uniform(0.01, 0.05))
    out = periodic(lambda y: dsp.lp(y, 5000, 2), fall + basin + drips)
    return circ_reverb(out, 0.18, 0.9, 0.6).mean(axis=1)


def amb_chimney(dur=20.0):
    """A cottage hearth heard through the wall under a smoking chimney: muffled, warm crackle (mono, positional)."""
    x = amb_fire(dur)
    x = periodic(lambda y: dsp.lp(y, 1400, 2), x)
    return periodic(lambda y: dsp.hp(y, 90, 2), x)


def amb_cave(dur=40.0):
    r = np.random.default_rng(81)
    out = stereo_bed(dur, "brown", 30, 160, 0.05, 0.3) * 0.06
    out += stereo_bed(dur, "pink", 200, 900, 0.1, 0.5) * 0.008
    for _ in range(26):
        d = 0.05
        f0 = r.uniform(900, 2200)
        s = dsp.sine(f0 * np.exp(np.linspace(0, np.log(r.uniform(1.5, 2.3)), secs(d))), d) * dsp.env_ad(d, 0.001, 4)
        place_stereo(out, s, r.uniform(0, dur), r.uniform(0.06, 0.16), r.uniform(-0.8, 0.8), r.uniform(0, 0.5))
    return circ_reverb(out, 0.55, 3.5, 0.5)


def voice_babble(dur, talkers, r, dist_lo=0.2, dist_hi=0.9, level=0.05):
    out = np.zeros((secs(dur), 2))
    vowels = [(730, 1090), (530, 1840), (300, 870), (570, 840), (440, 1020), (660, 1700), (390, 2300), (270, 2290)]
    for k in range(talkers):
        f0b = r.uniform(95, 140) if r.random() < 0.5 else r.uniform(170, 250)
        p = r.uniform(-0.9, 0.9)
        dist = r.uniform(dist_lo, dist_hi)
        t = r.uniform(0, dur)
        spoken = 0.0
        while spoken < dur * 0.55:
            # a phrase of syllables
            ns = r.integers(3, 12)
            ph = []
            for s in range(ns):
                d = r.uniform(0.08, 0.2)
                n = secs(d)
                f0 = f0b * (1 + 0.12 * np.sin(np.pi * s / ns) + r.uniform(-0.05, 0.05)) * np.linspace(1.0, 0.95, n)
                phase = np.cumsum(f0) / SR
                src = (2 * (phase % 1) - 1) * 0.6 + 0.15 * r.standard_normal(n)
                f1, f2 = vowels[r.integers(len(vowels))]
                y = dsp.reson(src, f1, 5) + 0.6 * dsp.reson(src, f2, 7)
                y *= np.sin(np.linspace(0, np.pi, n)) ** 0.8
                ph.append(y)
                ph.append(np.zeros(secs(r.uniform(0.0, 0.06))))
            phrase = np.concatenate(ph)
            place_stereo(out, dsp.lp(phrase, 2800), t, level * r.uniform(0.6, 1.0), p, dist)
            t += len(phrase) / SR + r.uniform(0.4, 2.5)
            spoken += len(phrase) / SR
    return out


def amb_village(dur=48.0):
    r = np.random.default_rng(91)
    out = voice_babble(dur, 14, r, 0.35, 0.95, 0.05)
    out = periodic(lambda y: dsp.lp(y, 2200, 2), out)
    # distant clinks (cups, tools), a cart rumble, footsteps
    for _ in range(14):
        f = r.uniform(2000, 3200)
        s = dsp.modal([f, f * 2.7], [0.12, 0.06], [1, 0.3], 0.4)
        place_stereo(out, s, r.uniform(0, dur), 0.03, r.uniform(-0.9, 0.9), 0.6)
    for _ in range(3):
        d = 3.0
        cart = dsp.lp(dsp.brown(d), 300) * np.sin(np.linspace(0, np.pi, secs(d))) * (1 + 0.5 * np.sign(np.sin(np.linspace(0, 40, secs(d)))))
        place_stereo(out, cart, r.uniform(0, dur), 0.02, r.uniform(-0.8, 0.8), 0.5)
    out += stereo_bed(dur, "pink", 200, 2000, 0.1, 0.3) * 0.006
    return circ_reverb(out, 0.4, 1.8, 0.6)


def amb_tavern(dur=48.0):
    r = np.random.default_rng(101)
    out = voice_babble(dur, 10, r, 0.05, 0.6, 0.06)
    out = periodic(lambda y: dsp.lp(y, 3000, 2), out)
    for _ in range(26):   # mugs, plates
        f = r.uniform(1400, 2600)
        s = dsp.modal([f, f * 2.3, f * 3.9], [0.08, 0.05, 0.03], [1, 0.4, 0.2], 0.3)
        place_stereo(out, s, r.uniform(0, dur), 0.012, r.uniform(-0.9, 0.9), r.uniform(0.1, 0.6))
    fire = amb_fire(dur)
    out += st(dsp.pad_to(fire, len(out)), -0.6) * 0.25
    return circ_reverb(out, 0.3, 1.1, 0.65)


def amb_pool(dur=16.0):
    """Rare fishing pool: soft bubbling with an occasional magical shimmer (mono, positional)."""
    r = np.random.default_rng(111)
    n = secs(dur)
    out = bed_noise(dur, "pink", 400, 2500, 0.6, 0.4) * 0.012
    for _ in range(int(28 * dur)):
        d = r.uniform(0.015, 0.05)
        f0 = r.uniform(300, 1100)
        s = dsp.sine(f0 * np.exp(np.linspace(0, np.log(r.uniform(1.5, 2.4)), secs(d))), d) * dsp.env_ad(d, 0.002, 4)
        wrap_add(out, s, r.uniform(0, dur), r.uniform(0.03, 0.12))
    notes = [1046.5, 1318.5, 1568.0, 1760.0, 2093.0, 2637.0]
    for _ in range(int(0.9 * dur)):
        f = notes[r.integers(len(notes))]
        b = dsp.fm_bell(f, 1.6, 2.0, 0.6, 0.6)
        wrap_add(out, b, r.uniform(0, dur), r.uniform(0.02, 0.06))
    return circ_reverb(out, 0.3, 1.4, 0.5).mean(axis=1)


BEDS = {   # name -> (fn, stereo, lufs target)
    "birds": (amb_birds, True, -30), "crickets": (amb_crickets, True, -32), "rain_light": (amb_rain_light, True, -28),
    "rain_heavy": (amb_rain_heavy, True, -24), "rain_roof": (amb_rain_roof, True, -29), "wind": (amb_wind, True, -30),
    "leaves": (amb_leaves, True, -33), "river": (amb_river, False, -24), "lake": (amb_lake, False, -26),
    "waterfall": (amb_waterfall, False, -22), "fire": (amb_fire, False, -26), "cave": (amb_cave, True, -32),
    "village": (amb_village, True, -30), "pool": (amb_pool, False, -28), "tavern": (amb_tavern, True, -27),
    "brook": (amb_brook, False, -27), "fountain": (amb_fountain, False, -27), "chimney": (amb_chimney, False, -30),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in (sys.argv[1:] or BEDS):
        fn, stereo, lufs = BEDS[name]
        dsp.reseed(sum(map(ord, name)))
        x = fn()
        if stereo and x.ndim == 1:
            x = np.stack([x, x], axis=1)
        x = periodic(lambda y: dsp.hp(y, 30, 2), x)
        x = dsp.normalize_lufs(x, lufs, -3.0)
        dsp.write_ogg(os.path.join(OUT, f"amb_{name}.ogg"), x.astype(np.float32), 4)
        print(f"  amb_{name}: {len(x) / SR:.1f}s {'stereo' if stereo else 'mono'}")
