"""Hearthvale audio DSP toolkit (Audio team).

Small, dependency-light building blocks for warm, polished procedural sound design:
envelopes, noise colours, (time-varying) filters, modal/FM/Karplus-Strong synthesis,
a synthetic-IR convolution reverb, loudness/peak normalisation and OGG export.
Everything is mono float64 numpy unless a function says stereo (shape [n, 2]).
"""
from __future__ import annotations

import os
import subprocess
import tempfile

import numpy as np
from scipy import signal

SR = 44100
rng = np.random.default_rng(20261220)


def reseed(seed: int) -> None:
    global rng
    rng = np.random.default_rng(seed)


# ------------------------------------------------------------------ basics
def secs(n: float) -> int:
    return int(round(n * SR))


def tvec(dur: float) -> np.ndarray:
    return np.arange(secs(dur)) / SR


def silence(dur: float) -> np.ndarray:
    return np.zeros(secs(dur))


def pad_to(x: np.ndarray, n: int) -> np.ndarray:
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros((n - len(x),) + x.shape[1:])])


def mix_at(dst: np.ndarray, src: np.ndarray, at: float, gain: float = 1.0) -> np.ndarray:
    """Add src into dst starting at `at` seconds (grows dst if needed). Returns dst."""
    i = secs(at)
    need = i + len(src)
    if need > len(dst):
        dst = pad_to(dst, need)
    dst[i:i + len(src)] += src * gain
    return dst


# ------------------------------------------------------------------ envelopes
def env_ad(dur: float, a: float = 0.005, curve: float = 4.0) -> np.ndarray:
    """Attack then exponential-ish decay to ~0 at dur."""
    n = secs(dur)
    na = max(1, secs(a))
    e = np.ones(n)
    e[:na] = np.linspace(0, 1, na) ** 0.7
    rest = n - na
    if rest > 0:
        e[na:] = np.exp(-curve * np.linspace(0, 1, rest))
        e[na:] *= np.linspace(1, 0, rest) ** 0.3   # guarantee zero at the end
    return e


def env_adsr(dur: float, a=0.01, d=0.1, s=0.7, r=0.2) -> np.ndarray:
    n = secs(dur)
    na, nd, nr = secs(a), secs(d), secs(r)
    ns = max(0, n - na - nd - nr)
    e = np.concatenate([
        np.linspace(0, 1, max(na, 1)) ** 0.8,
        np.linspace(1, s, max(nd, 1)),
        np.full(ns, s),
        np.linspace(s, 0, max(nr, 1)) ** 1.5,
    ])
    return pad_to(e, n)


def endfade(x: np.ndarray, frac: float = 0.2) -> np.ndarray:
    """Raised-cosine fade over the last `frac` of the sound, so truncated decays never click."""
    n = len(x)
    k = max(2, int(n * frac))
    w = 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, k))
    y = x.copy()
    y[-k:] *= w
    return y


def fade(x: np.ndarray, fin: float = 0.003, fout: float = 0.01) -> np.ndarray:
    x = x.copy()
    a, b = secs(fin), secs(fout)
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)[:, None] if x.ndim == 2 else np.linspace(0, 1, a)
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b)[:, None] if x.ndim == 2 else np.linspace(1, 0, b)
    return x


def smooth_curve(points, dur: float) -> np.ndarray:
    """Piecewise-linear control curve from [(t, v), ...] over dur seconds, then lightly smoothed."""
    t = tvec(dur)
    ts = [p[0] for p in points]
    vs = [p[1] for p in points]
    return np.interp(t, ts, vs)


# ------------------------------------------------------------------ noise
def white(dur: float) -> np.ndarray:
    return rng.standard_normal(secs(dur))


def pink(dur: float) -> np.ndarray:
    n = secs(dur)
    w = rng.standard_normal(n)
    f = np.fft.rfft(w)
    k = np.arange(len(f))
    k[0] = 1
    f /= np.sqrt(k)
    x = np.fft.irfft(f, n)
    return x / (np.std(x) + 1e-9)


def brown(dur: float) -> np.ndarray:
    n = secs(dur)
    w = rng.standard_normal(n)
    f = np.fft.rfft(w)
    k = np.arange(len(f)).astype(float)
    k[0] = 1
    f /= k
    x = np.fft.irfft(f, n)
    return x / (np.std(x) + 1e-9)


def loop_noise(kind: str, dur: float) -> np.ndarray:
    """FFT-generated noise is naturally periodic over its length -> seamless loops."""
    return {"white": white, "pink": pink, "brown": brown}[kind](dur)


def slow_random(dur: float, rate_hz: float, seed_offset: int = 0, periodic: bool = True) -> np.ndarray:
    """Smooth random modulation in [-1, 1] with ~rate_hz wiggles. Periodic over dur (for loops)."""
    n = secs(dur)
    f = np.zeros(n // 2 + 1, dtype=complex)
    kmax = max(2, int(rate_hz * dur))
    ph = rng.uniform(0, 2 * np.pi, kmax)
    amp = 1.0 / np.sqrt(np.arange(1, kmax + 1))
    f[1:kmax + 1] = amp * np.exp(1j * ph)
    x = np.fft.irfft(f, n)
    return x / (np.max(np.abs(x)) + 1e-9)


# ------------------------------------------------------------------ filters
def _sos(kind, fc, order=2, q=None):
    nyq = SR / 2
    if kind in ("lp", "hp"):
        return signal.butter(order, min(fc / nyq, 0.999), btype="low" if kind == "lp" else "high", output="sos")
    if kind == "bp":
        lo, hi = fc
        return signal.butter(order, [max(lo / nyq, 1e-4), min(hi / nyq, 0.999)], btype="band", output="sos")
    raise ValueError(kind)


def lp(x, fc, order=2):
    return signal.sosfilt(_sos("lp", fc, order), x, axis=0)


def hp(x, fc, order=2):
    return signal.sosfilt(_sos("hp", fc, order), x, axis=0)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("bp", (lo, hi), order), x, axis=0)


def peak(x, fc, q=8.0, gain=1.0):
    """Resonant band (adds a resonance on top of the signal)."""
    b, a = signal.iirpeak(min(fc, SR / 2 - 100), q, fs=SR)
    return x + gain * signal.lfilter(b, a, x, axis=0)


def reson(x, fc, q=10.0):
    b, a = signal.iirpeak(min(fc, SR / 2 - 100), q, fs=SR)
    return signal.lfilter(b, a, x, axis=0)


def shelf_lo(x, fc, gain_db):
    """Cheap low shelf: blend in a lowpassed copy."""
    g = 10 ** (gain_db / 20) - 1
    return x + g * lp(x, fc, 2)


def shelf_hi(x, fc, gain_db):
    g = 10 ** (gain_db / 20) - 1
    return x + g * hp(x, fc, 2)


def svf_sweep(x: np.ndarray, fc_curve: np.ndarray, q: float = 0.9, mode: str = "lp") -> np.ndarray:
    """Time-varying Chamberlin state-variable filter (vectorised per block of 64 samples is
    not stable for SVF, so this runs per-sample but in a tight python loop over a pre-made
    array -> fine for sounds of a few seconds; for long beds use block_filter())."""
    n = len(x)
    fc_curve = pad_to(np.asarray(fc_curve, float), n)
    f = 2 * np.sin(np.pi * np.clip(fc_curve, 20, SR / 6) / SR)
    damp = 1.0 / q
    low = band = 0.0
    out = np.empty(n)
    for i in range(n):
        high = x[i] - low - damp * band
        band += f[i] * high
        low += f[i] * band
        out[i] = low if mode == "lp" else (band if mode == "bp" else high)
    return out


def block_filter(x: np.ndarray, fc_curve: np.ndarray, kind: str = "lp", order: int = 2, block: int = 512,
                 bw: float = 0.6) -> np.ndarray:
    """Time-varying Butterworth by blocks (coeffs updated per block, state carried). Fast for long beds.
    For 'bp', bandwidth is fc*(1±bw/2)."""
    n = len(x)
    fc_curve = pad_to(np.asarray(fc_curve, float), n)
    out = np.empty_like(x)
    zi = None
    for s in range(0, n, block):
        e = min(n, s + block)
        fc = float(np.mean(fc_curve[s:e]))
        if kind == "bp":
            sos = _sos("bp", (fc * (1 - bw / 2), fc * (1 + bw / 2)), order)
        else:
            sos = _sos(kind, fc, order)
        if zi is None:
            zi = np.zeros((sos.shape[0], 2))
        out[s:e], zi = signal.sosfilt(sos, x[s:e], zi=zi)
    return out


# ------------------------------------------------------------------ synthesis
def sine(freq, dur, phase=0.0):
    """freq: scalar or per-sample array."""
    n = secs(dur)
    if np.isscalar(freq):
        return np.sin(2 * np.pi * freq * np.arange(n) / SR + phase)
    fr = pad_to(np.asarray(freq, float), n)
    return np.sin(2 * np.pi * np.cumsum(fr) / SR + phase)


def tri(freq, dur):
    n = secs(dur)
    ph = (np.cumsum(pad_to(np.full(n, freq) if np.isscalar(freq) else np.asarray(freq, float), n)) / SR) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def modal(freqs, decays, amps, dur, jitter=0.0) -> np.ndarray:
    """Sum of exponentially decaying sinusoids (wood, metal, glass, stone)."""
    t = tvec(dur)
    out = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        f2 = f * (1 + rng.uniform(-jitter, jitter)) if jitter else f
        if f2 >= SR / 2 - 200:
            continue
        out += a * np.sin(2 * np.pi * f2 * t + rng.uniform(0, 6.28)) * np.exp(-t / max(d, 1e-4))
    return endfade(out)


def fm_bell(freq, dur, ratio=3.5, index=2.5, decay=1.2, a=0.002) -> np.ndarray:
    t = tvec(dur)
    ienv = np.exp(-t / (decay * 0.35))
    mod = index * ienv * np.sin(2 * np.pi * freq * ratio * t)
    car = np.sin(2 * np.pi * freq * t + mod)
    e = np.exp(-t / decay)
    na = max(1, secs(a))
    e[:na] *= np.linspace(0, 1, na)
    return endfade(car * e)


def soft_tone(freq, dur, harmonics=(1, 0.35, 0.12, 0.05), decay=None, a=0.004):
    """Warm additive tone (marimba/kalimba-ish when decaying)."""
    t = tvec(dur)
    out = np.zeros_like(t)
    for k, amp in enumerate(harmonics, start=1):
        if freq * k < SR / 2 - 200:
            dk = (decay / (1 + 0.6 * (k - 1))) if decay else None
            out += amp * np.sin(2 * np.pi * freq * k * t) * (np.exp(-t / dk) if dk else 1)
    na = max(1, secs(a))
    out[:na] *= np.linspace(0, 1, na)
    return endfade(out) if decay else out


def karplus(freq: float, dur: float, brightness: float = 0.5, decay: float = 0.996, pick: float = 0.3) -> np.ndarray:
    """Karplus-Strong plucked string, computed period-by-period (vectorised)."""
    n = secs(dur)
    p = max(2, int(round(SR / freq)))
    buf = rng.uniform(-1, 1, p)
    # pick position comb + brightness lowpass on the excitation
    buf = lp(buf, 800 + brightness * 9000, 1)
    k = max(1, int(p * pick))
    buf = buf - np.roll(buf, k) * 0.5
    out = np.zeros(n + p + 1)
    out[1:p + 1] = buf
    i = p + 1
    while i < n + p + 1:
        m = min(p, n + p + 1 - i)
        out[i:i + m] = decay * 0.5 * (out[i - p:i - p + m] + out[i - p - 1:i - p - 1 + m])
        i += m
    return out[1:n + 1]


def pluck(freq, dur, bright=0.5, decay_s=1.5, body=True):
    """Warm plucked string (harp/guitar-like) via KS with decay tuned to seconds."""
    p = SR / freq
    # per-period loss to reach -60 dB at decay_s
    per = 10 ** (-3 / (decay_s * freq))
    x = karplus(freq, dur, brightness=bright, decay=min(0.99995, per))
    if body:
        x = peak(x, 220, 2.0, 0.3)
        x = peak(x, 480, 3.0, 0.15)
    return fade(x, 0.001, 0.05)


# ------------------------------------------------------------------ space
def make_ir(dur=1.6, predelay=0.012, damp=0.5, stereo=True, seed=7, early=True) -> np.ndarray:
    """Synthetic room IR: early reflections + exponentially decaying noise that darkens over time."""
    r = np.random.default_rng(seed)
    n = secs(dur)
    t = np.arange(n) / SR
    chans = []
    for c in range(2 if stereo else 1):
        nz = r.standard_normal(n)
        # darken progressively: crossfade bright->dark
        dark = signal.sosfilt(_sos("lp", 2500 * (1 - damp) + 900, 2), nz)
        bright = signal.sosfilt(_sos("lp", 9000, 1), nz)
        mixw = np.clip(t / (dur * 0.6), 0, 1)
        tail = (bright * (1 - mixw) + dark * mixw) * np.exp(-6.9 * t / dur)
        tail = signal.sosfilt(_sos("hp", 120, 1), tail)
        if early:
            for _ in range(10):
                d = r.uniform(0.004, 0.06)
                i = secs(d)
                if i < n:
                    tail[i] += r.uniform(-0.8, 0.8) * (1 - d / 0.07)
        pd = secs(predelay)
        tail = np.concatenate([np.zeros(pd), tail])[:n]
        chans.append(tail)
    ir = np.stack(chans, axis=1) if stereo else chans[0]
    return ir / np.sqrt(np.sum(ir ** 2, axis=0, keepdims=stereo) + 1e-12)


_IR_CACHE = {}


def reverb(x: np.ndarray, wet=0.2, dur=1.4, damp=0.5, predelay=0.015, stereo_out=False, seed=7) -> np.ndarray:
    key = (dur, damp, predelay, seed, stereo_out)
    if key not in _IR_CACHE:
        _IR_CACHE[key] = make_ir(dur, predelay, damp, stereo=stereo_out, seed=seed)
    ir = _IR_CACHE[key]
    mono_in = x.ndim == 1
    if stereo_out:
        src = x if not mono_in else x
        if mono_in:
            w = np.stack([signal.fftconvolve(src, ir[:, c]) for c in range(2)], axis=1)
            dry = np.stack([x, x], axis=1)
        else:
            w = np.stack([signal.fftconvolve(x[:, c], ir[:, c]) for c in range(2)], axis=1)
            dry = x
        out = pad_to(dry, len(w)) * (1 - wet * 0.5) + w * wet
        return out
    w = signal.fftconvolve(x, ir)
    return pad_to(x, len(w)) * (1 - wet * 0.5) + w * wet


def trim_tail(x: np.ndarray, thresh_db=-60.0, min_len=0.05) -> np.ndarray:
    a = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    thr = (np.max(a) + 1e-12) * 10 ** (thresh_db / 20)
    idx = np.where(a > thr)[0]
    end = max(idx[-1] + 1 if len(idx) else len(x), secs(min_len))
    return fade(x[:min(len(x), end + secs(0.02))], 0.0, 0.02)


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def pan(x: np.ndarray, p: float) -> np.ndarray:
    """Equal-power pan, p in [-1, 1] -> stereo."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


# ------------------------------------------------------------------ output
def normalize_peak(x: np.ndarray, db=-1.0) -> np.ndarray:
    m = np.max(np.abs(x)) + 1e-12
    return x * (10 ** (db / 20) / m)


def normalize_lufs(x: np.ndarray, target=-20.0, peak_ceiling=-1.0) -> np.ndarray:
    import pyloudnorm as pyln
    meter = pyln.Meter(SR)
    try:
        lv = meter.integrated_loudness(x)
    except Exception:
        lv = -70
    if not np.isfinite(lv):
        return normalize_peak(x, peak_ceiling)
    y = x * 10 ** ((target - lv) / 20)
    m = np.max(np.abs(y))
    lim = 10 ** (peak_ceiling / 20)
    if m > lim:
        # gentle soft limiting above ~-6 dB rather than hard scaling everything down
        y = y / m * lim if m > lim * 1.6 else np.where(np.abs(y) > lim * 0.7,
                                                       np.sign(y) * (lim * 0.7 + (lim * 0.3) * np.tanh((np.abs(y) - lim * 0.7) / (lim * 0.3))), y)
    return y


def write_ogg(path: str, x: np.ndarray, quality: int = 5) -> None:
    """Writes float audio to OGG Vorbis via ffmpeg/libvorbis (mono or stereo)."""
    import soundfile as sf
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = np.clip(np.asarray(x, dtype=np.float32), -1, 1)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = tf.name
    sf.write(tmp, x, SR, subtype="PCM_24")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality), path],
                   check=True)
    os.unlink(tmp)


def write_wav(path: str, x: np.ndarray) -> None:
    import soundfile as sf
    sf.write(path, np.clip(x, -1, 1).astype(np.float32), SR, subtype="PCM_16")


def add(*xs) -> np.ndarray:
    """Sum arrays of different lengths (zero-padded)."""
    n = max(len(x) for x in xs)
    return sum(pad_to(np.asarray(x, float), n) for x in xs)
