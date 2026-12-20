"""Hearthvale music composer + renderer (Audio team).

Six hand-composed cozy folk tracks (melodies written by hand below; accompaniment generated from the
chord charts with simple, idiomatic patterns), rendered per-instrument through the GeneralUser GS
SoundFont (see assets/audio/LICENSES.md) with TinySoundFont, then mixed with per-stem pan, reverb sends,
gentle mastering and a seamless loop seam (tails wrapped to the loop start).

    python3 tools/audio/compose.py            # all tracks
    python3 tools/audio/compose.py night day  # some
The SoundFont is fetched into /home/claude/audio_cache if missing (git clone, ~32 MB, not shipped).
"""
from __future__ import annotations

import os
import re
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import dsp  # noqa: E402
from dsp import SR  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio", "music")
SF2 = "/home/claude/audio_cache/GeneralUser-GS.sf2"

rng = np.random.default_rng(7)

# ---------------------------------------------------------------- pitch helpers
PC = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
      "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def midi(note: str) -> int:
    m = re.fullmatch(r"([A-G][#b]?)(-?\d)", note)
    return PC[m.group(1)] + 12 * (int(m.group(2)) + 1)


QUAL = {
    "": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11],
    "sus4": [0, 5, 7], "sus2": [0, 2, 7], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "add9": [0, 4, 7, 14],
    "9": [0, 4, 7, 10, 14], "m9": [0, 3, 7, 10, 14], "maj9": [0, 4, 7, 11, 14], "7sus4": [0, 5, 7, 10],
    "dim": [0, 3, 6], "aug": [0, 4, 8],
}


def parse_chord(sym: str):
    """'F#m7/C#' -> (root_pc, [intervals], bass_pc)"""
    bass = None
    if "/" in sym:
        sym, b = sym.split("/")
        bass = PC[b]
    m = re.fullmatch(r"([A-G][#b]?)(.*)", sym)
    root = PC[m.group(1)]
    q = m.group(2)
    return root, QUAL[q], (bass if bass is not None else root)


def chord_pcs(sym):
    r, iv, b = parse_chord(sym)
    return [(r + i) % 12 for i in iv], r, b


def voice(sym, lo, hi, prev=None, n=4):
    """Close voicing of chord tones within [lo, hi], led smoothly from prev."""
    pcs, r, _ = chord_pcs(sym)
    cands = sorted({p for p in range(lo, hi + 1) if p % 12 in pcs})
    if not cands:
        return []
    best = None
    for start in range(len(cands)):
        v = cands[start:start + n]
        if len(v) < min(n, len(pcs)):
            continue
        if prev:
            cost = sum(min(abs(a - b) for b in prev) for a in v)
        else:
            cost = abs(np.mean(v) - (lo + hi) / 2)
        # prefer voicings containing the root & third
        cost += 0 if (r % 12) in [x % 12 for x in v] else 4
        if best is None or cost < best[0]:
            best = (cost, v)
    return best[1] if best else cands[:n]


def nearest(pc, around):
    c = around - ((around - pc) % 12)
    return c if abs(c - around) <= 6 else c + 12


# ---------------------------------------------------------------- score model
class Score:
    def __init__(self, bpm, beats_per_bar=4, swing=0.0):
        self.bpm = bpm
        self.bpb = beats_per_bar
        self.swing = swing
        self.notes = {}   # stem -> list of (beat, dur_beats, key, vel)
        self.cc = {}      # stem -> list of (beat, cc, val)

    def add(self, stem, beat, dur, key, vel):
        if key is None:
            return
        self.notes.setdefault(stem, []).append((beat, dur, int(key), int(np.clip(vel, 1, 127))))

    def ctrl(self, stem, beat, cc, val):
        self.cc.setdefault(stem, []).append((beat, cc, int(np.clip(val, 0, 127))))

    def sec(self, beat):
        # light swing on off-8ths
        if self.swing:
            frac = beat % 1.0
            if abs(frac - 0.5) < 1e-6:
                beat += self.swing * 0.5
        return beat * 60.0 / self.bpm


def parse_mel(s: str):
    """'E5 1.5, D5 .5, r 1' -> [(key|None, dur)]  ('_' ties to previous note)"""
    out = []
    for tok in re.split(r"[,\n|]+", s):
        tok = tok.strip()
        if not tok:
            continue
        n, d = tok.split()
        out.append((None if n == "r" else midi(n), float(d)))
    return out


def place_melody(sc: Score, stem, mel, start_beat, vel=86, shape=True, transpose=0, legato=0.96, accent_bars=True):
    b = start_beat
    total = sum(d for _, d in mel)
    for i, (k, d) in enumerate(mel):
        if k is not None:
            pos = (b - start_beat) / max(total, 1)
            v = vel
            if shape:   # phrase arch + downbeat accents + tiny randomness
                v += 10 * np.sin(np.pi * pos) - 4
                if abs((b % sc.bpb)) < 1e-6:
                    v += 5
                v += rng.normal(0, 3)
            sc.add(stem, b, d * legato, k + transpose, v)
        b += d
    return b


def chords_to_bars(chart: str):
    """'C | G/B | Am F | G' -> list of bars, each list of chord symbols (split evenly)."""
    return [bar.split() for bar in chart.split("|")]


def diatonic_shift(key_root_pc, scale, note, steps):
    """Move a MIDI note by diatonic steps within the scale (for harmonies a 3rd/6th below)."""
    degs = sorted(scale)
    pcs = [(key_root_pc + d) % 12 for d in degs]
    # find nearest scale note at/below
    n = note
    while n % 12 not in pcs:
        n -= 1
    idx = pcs.index(n % 12)
    octv = (n - (n % 12))
    for _ in range(abs(steps)):
        if steps < 0:
            idx -= 1
            if idx < 0:
                idx = len(pcs) - 1
                octv -= 12
        else:
            idx += 1
            if idx >= len(pcs):
                idx = 0
                octv += 12
        n = octv + pcs[idx]
        # fix wrap where pc lower than previous within same octave
    return n


MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]


def harmony_line(mel, key_pc, scale, steps=-2):
    out = []
    for k, d in mel:
        if k is None:
            out.append((None, d))
        else:
            h = k
            # move down by `steps` scale degrees
            pcs = [(key_pc + x) % 12 for x in scale]
            cur = k
            cnt = 0
            while cnt < abs(steps):
                cur += -1 if steps < 0 else 1
                if cur % 12 in pcs:
                    cnt += 1
            h = cur
            out.append((h, d))
    return out


# ---------------------------------------------------------------- accompaniment patterns
def iter_bars(sc, bars, start_bar):
    for bi, bar in enumerate(bars):
        n = len(bar)
        for ci, sym in enumerate(bar):
            beat0 = (start_bar + bi) * sc.bpb + ci * sc.bpb / n
            yield bi, beat0, sc.bpb / n, sym


def pat_fingerpick(sc, stem, bars, start_bar, lo=52, hi=72, bass_lo=40, vel=62):
    prev = None
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        v = voice(sym, lo, hi, prev, 3)
        prev = v
        bass = nearest(bpc, bass_lo + 5)
        fifth = nearest((r + 7) % 12, bass_lo + 7)
        steps = int(length * 2)
        seq_up = [None, v[0], v[1], v[2], None, v[1], v[0], v[2]] if len(v) >= 3 else [None] * 8
        for s in range(steps):
            t = b0 + s * 0.5
            if s % 4 == 0:
                sc.add(stem, t, 1.9, bass if s == 0 else fifth, vel + 6 + rng.normal(0, 3))
            n = seq_up[s % 8]
            if n is not None:
                sc.add(stem, t, 1.2, n, vel - 6 + rng.normal(0, 4) + (4 if s % 2 == 0 else 0))


def pat_harp(sc, stem, bars, start_bar, lo=55, hi=84, vel=58, rate=0.5, updown=True):
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        tones = [p for p in range(lo, hi + 1) if p % 12 in pcs]
        steps = int(round(length / rate))
        seq = tones[:steps] if len(tones) >= steps else tones
        if updown and len(tones) >= 4:
            up = tones[::max(1, len(tones) // (steps // 2 + 1))][: steps // 2 + steps % 2]
            seq = up + up[-2:0:-1]
        for s in range(steps):
            n = seq[s % len(seq)]
            sc.add(stem, b0 + s * rate, rate * 4, n, vel + 8 * np.sin(np.pi * s / steps) + rng.normal(0, 3))


def pat_pad(sc, stem, bars, start_bar, lo=55, hi=76, vel=52, n=4):
    prev = None
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        v = voice(sym, lo, hi, prev, n)
        prev = v
        for k in v:
            sc.add(stem, b0, length * 0.995, k, vel + rng.normal(0, 2))


def pat_bass(sc, stem, bars, start_bar, lo=36, vel=72, style="half"):
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        root = nearest(bpc, lo + 6)
        fifth = nearest((r + 7) % 12, root + 5)
        if style == "whole":
            sc.add(stem, b0, length * 0.95, root, vel)
        elif style == "waltz":
            sc.add(stem, b0, 0.95, root, vel + 4)
        elif style == "walk":
            hits = [(0, root), (1, fifth), (2, root + 12 if root + 12 < lo + 20 else root), (3, fifth)]
            for off, k in hits:
                if off < length:
                    sc.add(stem, b0 + off, 0.8, k, vel - (6 if off % 2 else 0) + rng.normal(0, 3))
        else:   # half
            sc.add(stem, b0, min(1.9, length), root, vel + 3)
            if length >= 4:
                sc.add(stem, b0 + 2, 1.9, fifth, vel - 4)


def pat_waltz(sc, stem, bars, start_bar, lo=55, hi=72, vel=54):
    prev = None
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        v = voice(sym, lo, hi, prev, 3)
        prev = v
        for beat in (1, 2):
            if beat < length:
                for j, k in enumerate(v):
                    sc.add(stem, b0 + beat + j * 0.012, 0.8, k, vel - (4 if beat == 2 else 0) + rng.normal(0, 3))


def pat_strum(sc, stem, bars, start_bar, lo=60, hi=76, vel=58, pattern=((0, "D"), (1, "D"), (1.5, "U"), (2.5, "U"), (3, "D"), (3.5, "U"))):
    prev = None
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        v = voice(sym, lo, hi, prev, 4)
        prev = v
        scale = length / 4
        for off, d in pattern:
            off *= scale
            if off >= length:
                continue
            order = v if d == "D" else v[::-1]
            vv = vel + (6 if d == "D" else -6) + (6 if off == 0 else 0)
            for j, k in enumerate(order):
                sc.add(stem, b0 + off + j * 0.02, 0.45, k, vv + rng.normal(0, 3) - j * 2)


def pat_piano_broken(sc, stem, bars, start_bar, lo=43, vel=56, rate=0.5):
    """Left-hand broken chord: root - fifth - tenth - fifth ... (gentle)."""
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        root = nearest(bpc, lo + 6)
        third = [p for p in pcs if p != r]
        tones = [root, root + 7, nearest(third[0], root + 15) if third else root + 12, root + 12]
        if len(pcs) >= 4:
            tones[3] = nearest(pcs[3], root + 19)
        seq = [tones[0], tones[1], tones[2], tones[3], tones[2], tones[1], tones[2], tones[3]]
        steps = int(round(length / rate))
        for s in range(steps):
            sc.add(stem, b0 + s * rate, rate * 3, seq[s % 8], vel + (6 if s == 0 else 0) + rng.normal(0, 3))


def pat_sparkle(sc, stem, bars, start_bar, lo=79, hi=96, vel=48, prob=0.35):
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        tones = [p for p in range(lo, hi + 1) if p % 12 in pcs]
        for s in range(int(length * 2)):
            if rng.random() < prob and s % 2 == 1:
                sc.add(stem, b0 + s * 0.5, 1.5, int(rng.choice(tones)), vel + rng.normal(0, 5))


def pat_counter(sc, stem, bars, start_bar, lo=48, hi=64, vel=60, note_len=2):
    """Slow, voice-led countermelody from chord tones (half/whole notes)."""
    cur = (lo + hi) // 2
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        pcs, r, bpc = chord_pcs(sym)
        steps = max(1, int(length // note_len))
        for s in range(steps):
            cands = [p for p in range(lo, hi + 1) if p % 12 in pcs and p != cur]
            cands.sort(key=lambda p: abs(p - cur) + rng.random() * 2)
            cur = cands[0]
            sc.add(stem, b0 + s * note_len, note_len * 0.98, cur, vel + rng.normal(0, 3))


def pat_shaker(sc, stem, bars, start_bar, vel=34, kick=True):
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        for s in range(int(length * 2)):
            t = b0 + s * 0.5
            sc.add(stem, t, 0.25, 70, vel + (8 if s % 2 else 0) + rng.normal(0, 3))   # maracas
            if kick and s % 4 == 0:
                sc.add(stem, t, 0.5, 35, vel + 14)


def swell(sc, stem, start_beat, beats, lo=70, hi=110, every=None):
    """CC11 expression arch for pads."""
    every = every or sc.bpb * 2
    b = start_beat
    while b < start_beat + beats:
        for k in range(8):
            x = k / 8
            sc.ctrl(stem, b + x * every, 11, lo + (hi - lo) * np.sin(np.pi * x))
        b += every


# ---------------------------------------------------------------- rendering
class Inst:
    def __init__(self, bank, preset, gain_db=0.0, pan=0.0, rev=0.25, drums=False, vel_scale=1.0, lowpass=None):
        self.bank, self.preset, self.gain, self.pan, self.rev, self.drums = bank, preset, gain_db, pan, rev, drums
        self.vel_scale = vel_scale
        self.lowpass = lowpass


def ensure_sf2():
    if os.path.exists(SF2):
        return
    os.makedirs(os.path.dirname(SF2), exist_ok=True)
    tmp = "/home/claude/audio_cache/gu_repo"
    subprocess.run(["git", "clone", "--depth", "1", "https://github.com/mrbumpy409/GeneralUser-GS", tmp], check=True)
    os.rename(os.path.join(tmp, "GeneralUser-GS.sf2"), SF2)


def render_stem(sc: Score, stem: str, inst: Inst, total_sec: float):
    import tinysoundfont as tsf
    syn = tsf.Synth(samplerate=SR, gain=-6)
    sfid = syn.sfload(SF2)
    ch = 9 if inst.drums else 0
    syn.program_select(ch, sfid, inst.bank if not inst.drums else 0, inst.preset, inst.drums)
    syn.control_change(ch, 7, 110)
    syn.control_change(ch, 11, 100)
    syn.control_change(ch, 10, 64)
    ev = []
    for (b, d, k, v) in sc.notes.get(stem, []):
        t0 = sc.sec(b) + rng.normal(0, 0.006)
        t1 = sc.sec(b + d)
        ev.append((max(0.0, t0), 1, k, int(np.clip(v * inst.vel_scale, 1, 127))))
        ev.append((t1, 0, k, 0))
    for (b, c, v) in sc.cc.get(stem, []):
        ev.append((sc.sec(b), 2, c, v))
    ev.sort(key=lambda e: (e[0], e[1]))
    n_total = int(total_sec * SR)
    out = np.zeros((n_total, 2), np.float32)
    pos = 0
    for t, kind, k, v in ev:
        i = min(int(t * SR), n_total)
        if i > pos:
            buf = syn.generate(i - pos)
            out[pos:i] = np.frombuffer(buf, dtype=np.float32).reshape(-1, 2)
            pos = i
        if kind == 1:
            syn.noteon(ch, k, v)
        elif kind == 0:
            syn.noteoff(ch, k)
        else:
            syn.control_change(ch, k, v)
    if pos < n_total:
        out[pos:] = np.frombuffer(syn.generate(n_total - pos), dtype=np.float32).reshape(-1, 2)
    x = out.astype(np.float64)
    if inst.lowpass:
        x = dsp.lp(x, inst.lowpass, 2)
    # equal-power pan of the (already stereo) stem
    a = (inst.pan + 1) * np.pi / 4
    x = np.stack([x[:, 0] * np.cos(a) * 1.414, x[:, 1] * np.sin(a) * 1.414], axis=1)
    return x * 10 ** (inst.gain / 20)


def render_track(name, sc: Score, insts: dict, loop_beats: float, target_lufs=-20.0, room=2.6, master_lp=None):
    ensure_sf2()
    loop_sec = sc.sec(loop_beats) if not sc.swing else loop_beats * 60 / sc.bpm
    tail = 6.0
    total = loop_sec + tail
    dry = np.zeros((int(total * SR), 2))
    send = np.zeros_like(dry)
    for stem, inst in insts.items():
        if stem not in sc.notes:
            continue
        x = render_stem(sc, stem, inst, total)
        dry += x
        send += x * inst.rev
    ir = dsp.make_ir(room, 0.025, 0.55, stereo=True, seed=11)
    from scipy.signal import fftconvolve
    wet = np.stack([fftconvolve(send[:, c], ir[:, c])[:len(send)] for c in range(2)], axis=1)
    wet = dsp.hp(wet, 180, 2)
    mix = dry + wet * 0.9
    # warm master: gentle low-shelf, tame harsh top, slight glue
    mix = dsp.shelf_lo(mix, 160, 1.5)
    mix = dsp.lp(mix, master_lp or 11000, 2)
    # seamless loop: wrap everything after the loop point back onto the start
    L = int(loop_sec * SR)
    looped = mix[:L].copy()
    rest = mix[L:]
    looped[:len(rest)] += rest
    looped = dsp.normalize_lufs(looped, target_lufs, -1.5)
    path = os.path.join(OUT, f"{name}.ogg")
    dsp.write_ogg(path, looped.astype(np.float32), 4)
    print(f"  {name}: {loop_sec:.1f}s loop -> {path}")
    return looped


# ================================================================== TRACKS
def track_morning():
    """'Dewdrop Morning' — D major, 84 bpm. Nylon guitar, flute, celesta, light strings, pizz bass."""
    sc = Score(84)
    intro = chords_to_bars("D | G/D | D | Asus4 A")
    A1 = chords_to_bars("D | A/C# | Bm | G | D | G | Em | A")
    A2 = chords_to_bars("D | A/C# | Bm | G | D | G | Em A | D")
    B = chords_to_bars("G | A | F#m | Bm | Em | A | D/F# G | Asus4 A")
    tag = chords_to_bars("G | A | Bm G | Asus4 A")
    melA1 = parse_mel("""F#5 1.5, E5 .5, D5 1, A4 1 | C#5 1.5, D5 .5, E5 2 | D5 1, B4 1, F#5 1.5, E5 .5 | D5 3, r 1 |
        F#5 1.5, G5 .5, A5 1, F#5 1 | B5 1.5, A5 .5, G5 1, D5 1 | E5 1, F#5 .5, G5 .5, F#5 1, E5 1 | A4 1, C#5 1, E5 2""")
    melA2 = parse_mel("""F#5 1.5, E5 .5, D5 1, A4 1 | C#5 1.5, D5 .5, E5 1, A5 1 | F#5 1, D5 1, B4 1.5, C#5 .5 | D5 1, B4 1, G4 2 |
        A4 .5, D5 .5, F#5 1, A5 1.5, G5 .5 | G5 1, B5 1, A5 .5, G5 .5, F#5 1 | E5 1, G5 1, C#5 1, E5 1 | D5 3, r 1""")
    melB = parse_mel("""B4 1, D5 1, G5 1.5, F#5 .5 | E5 1, C#5 1, A4 2 | A4 1, C#5 1, F#5 1.5, E5 .5 | D5 3, r 1 |
        G5 1, F#5 .5, E5 .5, B4 1, E5 1 | C#5 1, E5 1, A5 2 | F#5 1, E5 1, D5 1, B4 1 | C#5 2, E5 1, r 1""")
    bar = 0
    pat_fingerpick(sc, "guitar", intro, bar)
    pat_sparkle(sc, "celesta", intro, bar, prob=0.5)
    bar += 4
    for sec, mel, mstem in ((A1, melA1, "flute"), (A2, melA2, "flute"), (B, melB, "flute"), (A2, melA2, "violin")):
        pat_fingerpick(sc, "guitar", sec, bar)
        pat_bass(sc, "bass", sec, bar, 38, 66)
        pat_pad(sc, "strings", sec, bar, 54, 74, 44 if mstem == "flute" else 50)
        pat_sparkle(sc, "celesta", sec, bar, prob=0.25)
        place_melody(sc, mstem, mel, bar * 4, 84)
        if mstem == "violin":
            place_melody(sc, "flute", harmony_line(mel, 2, MAJOR, -2), bar * 4, 70, transpose=12)
        if sec is B:
            pat_counter(sc, "cello", sec, bar, 50, 62, 58)
        bar += len(sec)
    pat_fingerpick(sc, "guitar", tag, bar)
    pat_pad(sc, "strings", tag, bar, 54, 74, 42)
    pat_bass(sc, "bass", tag, bar, 38, 62)
    place_melody(sc, "celesta", parse_mel("B5 2, A5 2 | C#6 2, E6 2 | D6 2, B5 2 | A5 4"), bar * 4, 64)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 70, 105)
    insts = {
        "guitar": Inst(0, 24, -1, -0.25, 0.22), "flute": Inst(0, 73, -1.5, 0.15, 0.35),
        "violin": Inst(0, 40, -3, 0.2, 0.4), "celesta": Inst(0, 8, -7, 0.45, 0.45),
        "strings": Inst(0, 49, -6, 0.0, 0.5), "bass": Inst(0, 45, -4, -0.1, 0.2), "cello": Inst(0, 42, -5, -0.35, 0.35),
    }
    return render_track("morning", sc, insts, bar * 4, -20.5)


def track_day():
    """'Market Square Stroll' — G major, 104 bpm. Ukulele, tin whistle, pizzicato, glockenspiel, brushes."""
    sc = Score(104, swing=0.12)
    intro = chords_to_bars("G | C | G | D")
    A1 = chords_to_bars("G | C | G | D | Em | C | Am7 | D7")
    A2 = chords_to_bars("G | C | G | D | Em | C | Am7 D7 | G")
    B = chords_to_bars("C | D | Bm | Em | Am | D | G/B C | D")
    bridge = chords_to_bars("Em | C | G | D | Em | C | Am7 | D7")
    tag = chords_to_bars("C | D | G | G")
    melA1 = parse_mel("""D5 .5, G5 .5, G5 .5, A5 .5, B5 1, G5 1 | E5 .5, G5 .5, C6 1, B5 .5, A5 .5, G5 1 | B5 1, D6 .5, B5 .5, A5 1, G5 1 | A5 3, r 1 |
        G5 .5, F#5 .5, E5 .5, F#5 .5, G5 1, B5 1 | C6 1, B5 .5, A5 .5, G5 1, E5 1 | A5 .5, G5 .5, E5 .5, G5 .5, A5 1, C6 1 | B5 1, A5 1, F#5 1, D5 1""")
    melA2 = parse_mel("""D5 .5, G5 .5, G5 .5, A5 .5, B5 1, G5 1 | E5 .5, G5 .5, C6 1, B5 .5, A5 .5, G5 1 | B5 1, D6 .5, B5 .5, A5 1, G5 1 | A5 2, B5 .5, A5 .5, F#5 1 |
        G5 .5, F#5 .5, E5 .5, F#5 .5, G5 1, B5 1 | C6 1, B5 .5, A5 .5, G5 1, E5 1 | A5 .5, G5 .5, A5 1, F#5 1, A5 1 | G5 3, r 1""")
    melB = parse_mel("""E5 1.5, G5 .5, C6 1, E5 1 | F#5 1.5, A5 .5, D6 2 | D6 .5, B5 .5, F#5 1, B5 1, A5 1 | G5 3, r 1 |
        A5 .5, B5 .5, C6 1, B5 .5, A5 .5, E5 1 | F#5 1, A5 1, D6 1, C6 1 | B5 1, G5 1, C6 1, E6 1 | D6 2, C6 .5, B5 .5, A5 1""")
    melBr = parse_mel("""B4 2, G4 1, E4 1 | E4 2, G4 1, C5 1 | B4 3, D5 1 | A4 4 |
        B4 2, E5 1, G5 1 | G5 2, E5 1, C5 1 | C5 2, E5 1, A4 1 | D5 2, C5 1, A4 1""")
    bar = 0
    pat_strum(sc, "uke", intro, bar)
    pat_bass(sc, "bass", intro, bar, 36, 70, "walk")
    bar += 4
    plan = [(A1, melA1, "whistle"), (A2, melA2, "whistle"), (B, melB, "whistle"), (bridge, melBr, "clarinet"), (A2, melA2, "pizz")]
    for sec, mel, mstem in plan:
        pat_strum(sc, "uke", sec, bar, vel=56 if mstem != "clarinet" else 46)
        pat_bass(sc, "bass", sec, bar, 36, 70, "walk" if mstem != "clarinet" else "half")
        if mstem != "clarinet":
            pat_shaker(sc, "perc", sec, bar, 30)
        place_melody(sc, mstem, mel, bar * 4, 86 if mstem != "pizz" else 92)
        if mstem == "pizz":
            place_melody(sc, "glock", mel, bar * 4, 50, transpose=12)
            place_melody(sc, "whistle", harmony_line(mel, 7, MAJOR, -2), bar * 4, 64)
        if mstem == "clarinet":
            pat_pad(sc, "strings", sec, bar, 55, 74, 42)
        if sec is B:
            pat_counter(sc, "pizz", sec, bar, 55, 67, 60, note_len=1)
        bar += len(sec)
    pat_strum(sc, "uke", tag, bar)
    pat_bass(sc, "bass", tag, bar, 36, 66, "walk")
    place_melody(sc, "glock", parse_mel("E6 1, C6 1, G5 2 | F#5 1, A5 1, D6 2 | B5 2, G5 2 | D5 4"), bar * 4, 52)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 70, 100)
    insts = {
        "uke": Inst(8, 24, -2, -0.3, 0.18), "whistle": Inst(24, 75, -4, 0.2, 0.3), "bass": Inst(0, 32, -2, 0.0, 0.12),
        "pizz": Inst(0, 45, -2, 0.25, 0.3), "glock": Inst(0, 9, -12, 0.4, 0.4), "perc": Inst(0, 40, -9, 0.1, 0.15, True),
        "clarinet": Inst(0, 71, -2, 0.15, 0.35), "strings": Inst(0, 49, -7, 0.0, 0.5),
    }
    return render_track("day", sc, insts, bar * 4, -20.0)


def track_evening():
    """'Lanterns at Dusk' — F major waltz, 90 bpm. Harp, clarinet, cello, nylon guitar, strings, accordion."""
    sc = Score(90, beats_per_bar=3)
    intro = chords_to_bars("F | Bb | F | C")
    A = chords_to_bars("F | F | Am | Am | Bb | Bb | F | C | F | F | Dm | Dm | Gm | C | F | F")
    B = chords_to_bars("Bb | Bb | C | C | Am | Am | Dm | Dm | Bb | C | Am | Dm | Gm | C | F | C7")
    melA = parse_mel("""C5 2, A4 1 | F5 2, E5 1 | E5 2, C5 1 | A4 3 | D5 2, F5 1 | Bb5 2, A5 1 | A5 1, G5 1, F5 1 | G5 3 |
        C5 2, A4 1 | F5 2, G5 1 | A5 2, F5 1 | D5 3 | Bb4 1, D5 1, G5 1 | E5 1.5, F5 .5, G5 1 | F5 3 | r 2, C5 1""")
    melB = parse_mel("""D5 2, F5 1 | Bb5 3 | A5 2, G5 1 | E5 3 | C5 2, E5 1 | A5 2, G5 1 | F5 2, E5 1 | D5 3 |
        D5 1, F5 1, Bb5 1 | A5 1, G5 1, E5 1 | C5 1, E5 1, A5 1 | F5 3 | G5 1, Bb5 1, D6 1 | C6 1.5, Bb5 .5, G5 1 | A5 3 | G5 1, E5 1, C5 1""")
    bar = 0
    pat_harp(sc, "harp", intro, bar, 53, 77, 56, 0.5)
    pat_bass(sc, "bass", intro, bar, 36, 64, "waltz")
    bar += 4
    plan = [(A, melA, "clarinet", 0), (B, melB, "cello", -12), (A, melA, "flute", 0)]
    for sec, mel, mstem, tr in plan:
        pat_harp(sc, "harp", sec, bar, 53, 79, 52, 0.5)
        pat_waltz(sc, "guitar", sec, bar, 55, 70, 48)
        pat_bass(sc, "bass", sec, bar, 36, 64, "waltz")
        pat_pad(sc, "strings", sec, bar, 53, 72, 42)
        place_melody(sc, mstem, mel, bar * 3, 84, transpose=tr)
        if mstem == "flute":
            place_melody(sc, "clarinet", harmony_line(mel, 5, MAJOR, -2), bar * 3, 64)
            pat_counter(sc, "cello", sec, bar, 45, 57, 52, note_len=3)
        if mstem == "cello":
            pat_counter(sc, "accordion", sec, bar, 60, 70, 40, note_len=3)
        bar += len(sec)
    swell(sc, "strings", 0, bar * 3, 70, 105, every=6)
    insts = {
        "harp": Inst(0, 46, -3, -0.35, 0.4), "clarinet": Inst(0, 71, -1.5, 0.15, 0.35), "cello": Inst(0, 42, -1.5, -0.15, 0.38),
        "flute": Inst(0, 73, -2, 0.2, 0.38), "guitar": Inst(0, 24, -6, 0.3, 0.2), "bass": Inst(0, 32, -4, 0.0, 0.15),
        "strings": Inst(0, 49, -8, 0.0, 0.55), "accordion": Inst(8, 21, -12, 0.35, 0.35, lowpass=4000),
    }
    return render_track("evening", sc, insts, bar * 3, -21.0)


def track_night():
    """'Fireflies & Moonlight' — C lydian-ish, 66 bpm. Soft piano, music box/celesta, slow strings, flute."""
    sc = Score(66)
    intro = chords_to_bars("Cmaj7 | Fmaj7 | Cmaj7 | Fmaj7")
    A = chords_to_bars("Cmaj7 | Fmaj7 | Am7 | Fmaj7 | Cmaj7 | Fmaj7 | Dm7 | Gsus4 G")
    B = chords_to_bars("Am | Em | F | C | Dm | Am | F | G")
    outro = chords_to_bars("Fmaj7 | Em7 | Dm7 | Gsus4")
    melA = parse_mel("""E5 1.5, G5 .5, B5 2 | A5 3, r 1 | G5 1, E5 1, C5 1, E5 1 | D5 3, r 1 |
        E5 1.5, G5 .5, C6 1, B5 1 | A5 1.5, G5 .5, A5 1, B5 1 | C6 2, A5 1, F5 1 | G5 3, r 1""")
    melB = parse_mel("""C5 2, B4 1, A4 1 | G4 3, r 1 | A4 1, C5 1, F5 2 | E5 3, r 1 |
        F5 1.5, E5 .5, D5 1, A4 1 | C5 3, r 1 | A4 1, C5 1, D5 1, E5 1 | D5 4""")
    bar = 0
    pat_piano_broken(sc, "piano", intro, bar, 41, 46, 0.5)
    bar += 4
    plan = [(A, melA, "musicbox", 0), (B, melB, "flute", -12), (A, melA, "piano_rh", 0)]
    for sec, mel, mstem, tr in plan:
        pat_piano_broken(sc, "piano", sec, bar, 41, 46, 0.5)
        pat_pad(sc, "strings", sec, bar, 52, 72, 40)
        place_melody(sc, mstem, mel, bar * 4, 70 if mstem != "piano_rh" else 60, transpose=tr, legato=1.0)
        if mstem == "piano_rh":
            place_melody(sc, "celesta", mel, bar * 4 + 0.5, 40, transpose=12)   # gentle echo
        if mstem == "flute":
            pat_sparkle(sc, "celesta", sec, bar, 79, 91, 40, 0.3)
        bar += len(sec)
    pat_piano_broken(sc, "piano", outro, bar, 41, 44, 0.5)
    pat_pad(sc, "strings", outro, bar, 52, 72, 38)
    place_melody(sc, "musicbox", parse_mel("A5 2, C6 2 | B5 2, G5 2 | F5 2, A5 2 | G5 4"), bar * 4, 60)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 60, 95)
    insts = {
        "piano": Inst(0, 0, -3, -0.15, 0.45, lowpass=5000), "piano_rh": Inst(0, 0, -2, 0.1, 0.45, lowpass=6000),
        "musicbox": Inst(0, 10, -6, 0.2, 0.5), "celesta": Inst(0, 8, -8, 0.35, 0.55), "flute": Inst(0, 73, -3, 0.15, 0.45),
        "strings": Inst(0, 49, -6, 0.0, 0.6),
    }
    return render_track("night", sc, insts, bar * 4, -22.0, room=3.2, master_lp=9000)


def track_rain():
    """'Raindrops on the Roof' — E minor, 72 bpm. Piano, cello, English horn, harp, kalimba drops."""
    sc = Score(72)
    intro = chords_to_bars("Em9 | Cmaj7 | G | D/F#")
    A = chords_to_bars("Em9 | Cmaj7 | G | D/F# | Em | C | Am7 | B7sus4 B7")
    B = chords_to_bars("C | D | Bm | Em | Am | D | G | B7")
    outro = chords_to_bars("Am7 | C | B7sus4 | B7")
    melA = parse_mel("""B3 1.5, D4 .5, E4 2 | G4 1.5, F#4 .5, E4 2 | D4 1, B3 1, D4 1, G4 1 | F#4 3, r 1 |
        E4 1, G4 1, B4 1.5, A4 .5 | G4 1.5, E4 .5, C4 2 | A3 1, C4 1, E4 1, G4 1 | F#4 2, D#4 2""")
    melB = parse_mel("""E4 1, G4 1, C5 1.5, B4 .5 | A4 2, F#4 2 | B4 1.5, A4 .5, F#4 2 | G4 3, r 1 |
        A4 1, C5 1, E5 1.5, D5 .5 | C5 1, A4 1, F#4 2 | G4 1, B4 1, D5 1, B4 1 | B4 2, A4 1, F#4 1""")
    bar = 0
    pat_piano_broken(sc, "piano", intro, bar, 40, 52, 0.5)
    pat_sparkle(sc, "kalimba", intro, bar, 76, 88, 52, 0.45)
    bar += 4
    plan = [(A, melA, "cello", 0), (B, melB, "ehorn", 0), (A, melA, "piano_rh", 12)]
    for sec, mel, mstem, tr in plan:
        pat_piano_broken(sc, "piano", sec, bar, 40, 50, 0.5)
        pat_pad(sc, "strings", sec, bar, 52, 71, 40)
        pat_sparkle(sc, "kalimba", sec, bar, 76, 88, 48, 0.3)
        place_melody(sc, mstem, mel, bar * 4, 80 if mstem != "piano_rh" else 62, transpose=tr, legato=0.99)
        if mstem == "piano_rh":
            pat_counter(sc, "cello", sec, bar, 43, 55, 52, note_len=4)
        if mstem == "ehorn":
            pat_harp(sc, "harp", sec, bar, 55, 76, 40, 1.0, updown=False)
        bar += len(sec)
    pat_piano_broken(sc, "piano", outro, bar, 40, 50, 0.5)
    pat_pad(sc, "strings", outro, bar, 52, 71, 38)
    place_melody(sc, "cello", parse_mel("C4 4 | E4 4 | E4 2, D#4 2 | F#4 4"), bar * 4, 62)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 60, 95)
    insts = {
        "piano": Inst(0, 0, -3, -0.2, 0.42, lowpass=5500), "piano_rh": Inst(0, 0, -2, 0.1, 0.45, lowpass=6500),
        "cello": Inst(0, 42, -1, -0.1, 0.38), "ehorn": Inst(0, 69, -2, 0.15, 0.38), "harp": Inst(0, 46, -6, 0.35, 0.45),
        "kalimba": Inst(0, 108, -9, 0.4, 0.5), "strings": Inst(0, 49, -7, 0.0, 0.55),
    }
    return render_track("rain", sc, insts, bar * 4, -22.0, room=3.0, master_lp=9500)


def track_menu():
    """'Hearthvale' (main theme) — C major, 92 bpm. Strings, harp, flute & oboe, guitar, glockenspiel, horns, timpani."""
    sc = Score(92)
    intro = chords_to_bars("C | F | C | Gsus4 G")
    A1 = chords_to_bars("C | G/B | Am | Em/G | F | C/E | Dm7 | G")
    A2 = chords_to_bars("C | G/B | Am | Em/G | F | C/E | Dm7 G | C")
    B = chords_to_bars("F | G | Em | Am | Dm | G | C/E F | Gsus4 G")
    tag = chords_to_bars("F | G | C | C")
    melA1 = parse_mel("""E5 1, G5 1, C6 1.5, B5 .5 | B5 1, A5 .5, G5 .5, D5 2 | C5 1, E5 1, A5 1.5, G5 .5 | G5 3, r 1 |
        A5 1.5, G5 .5, F5 1, A5 1 | G5 1.5, F5 .5, E5 1, C5 1 | D5 1, F5 1, A5 1, C6 1 | B5 2, G5 2""")
    melA2 = parse_mel("""E5 1, G5 1, C6 1.5, B5 .5 | B5 1, A5 .5, G5 .5, D5 2 | C5 1, E5 1, A5 1.5, G5 .5 | G5 2, E5 1, G5 1 |
        A5 1.5, G5 .5, F5 1, A5 1 | G5 1.5, F5 .5, E5 1, C5 1 | D5 1, F5 1, E5 1, D5 1 | C5 3, r 1""")
    melB = parse_mel("""A5 1.5, G5 .5, F5 1, C5 1 | D5 1, G5 1, B5 2 | B5 1, A5 .5, G5 .5, E5 2 | C6 3, r 1 |
        A5 1, F5 1, D5 1, F5 1 | G5 1.5, A5 .5, B5 1, D6 1 | C6 1, G5 1, A5 1, C6 1 | D6 2, B5 1, G5 1""")
    bar = 0
    pat_harp(sc, "harp", intro, bar, 48, 84, 58, 0.25)
    pat_pad(sc, "strings", intro, bar, 52, 76, 50)
    pat_pad(sc, "horns", intro, bar, 53, 67, 42, 3)
    sc.add("timp", 0, 4, midi("C3"), 50)
    sc.add("timp", 12, 4, midi("G2"), 56)
    bar += 4
    plan = [(A1, melA1, "flute"), (A2, melA2, "flute+oboe"), (B, melB, "violin"), (A2, melA2, "tutti")]
    for sec, mel, mode in plan:
        pat_fingerpick(sc, "guitar", sec, bar, 52, 72, 40, 56)
        pat_bass(sc, "bass", sec, bar, 36, 66, "half")
        pat_pad(sc, "strings", sec, bar, 52, 74, 46 if mode != "tutti" else 54)
        if mode == "flute":
            place_melody(sc, "flute", mel, bar * 4, 84)
            pat_harp(sc, "harp", sec, bar, 55, 79, 46, 0.5)
        elif mode == "flute+oboe":
            place_melody(sc, "flute", mel, bar * 4, 82)
            place_melody(sc, "oboe", harmony_line(mel, 0, MAJOR, -2), bar * 4, 66)
            pat_sparkle(sc, "glock", sec, bar, 79, 91, 44, 0.25)
        elif mode == "violin":
            place_melody(sc, "violin", mel, bar * 4, 86)
            pat_counter(sc, "cello", sec, bar, 45, 57, 60)
            pat_harp(sc, "harp", sec, bar, 55, 79, 44, 0.5)
            pat_pad(sc, "horns", sec, bar, 53, 67, 38, 3)
        else:
            place_melody(sc, "violin", mel, bar * 4, 88)
            place_melody(sc, "flute", mel, bar * 4, 76, transpose=12)
            place_melody(sc, "glock", mel, bar * 4, 40, transpose=12)
            pat_pad(sc, "horns", sec, bar, 53, 67, 44, 3)
            pat_harp(sc, "harp", sec, bar, 55, 84, 48, 0.25)
            pat_counter(sc, "cello", sec, bar, 45, 57, 60)
        bar += len(sec)
    pat_harp(sc, "harp", tag, bar, 55, 84, 50, 0.25)
    pat_pad(sc, "strings", tag, bar, 52, 74, 46)
    pat_bass(sc, "bass", tag, bar, 36, 62, "whole")
    place_melody(sc, "flute", parse_mel("A5 2, C6 2 | B5 2, D6 2 | C6 4 | r 4"), bar * 4, 70)
    sc.add("timp", (bar + 2) * 4, 4, midi("C3"), 48)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 72, 110)
    swell(sc, "horns", 0, bar * 4, 60, 100)
    insts = {
        "harp": Inst(0, 46, -3, -0.35, 0.4), "strings": Inst(0, 49, -4, 0.0, 0.5), "horns": Inst(0, 60, -9, -0.2, 0.5),
        "timp": Inst(0, 47, -6, 0.0, 0.5), "guitar": Inst(0, 24, -5, 0.3, 0.25), "bass": Inst(0, 45, -4, 0.0, 0.25),
        "flute": Inst(0, 73, -1.5, 0.15, 0.38), "oboe": Inst(0, 68, -5, -0.2, 0.38), "glock": Inst(0, 9, -12, 0.4, 0.45),
        "violin": Inst(0, 40, -2, 0.1, 0.42), "cello": Inst(0, 42, -4, -0.3, 0.38),
    }
    return render_track("menu", sc, insts, bar * 4, -19.5)


def pat_handdrums(sc, stem, bars, start_bar, vel=46):
    for bi, b0, length, sym in iter_bars(sc, bars, start_bar):
        for s_ in range(int(length * 2)):
            t = b0 + s_ * 0.5
            beat = s_ % 8
            if beat == 0:
                sc.add(stem, t, 0.5, 64, vel + 10)                 # low conga
            elif beat in (3, 4, 7):
                sc.add(stem, t, 0.3, 63 if beat == 4 else 62, vel + rng.normal(0, 4))   # open / muted conga
            if beat in (2, 6):
                sc.add(stem, t, 0.3, 54, vel - 10 + rng.normal(0, 3))   # tambourine, soft


def track_festival():
    """'Lantern Night' — G major, 96 bpm. The Lantern Song: whistle, dulcimer, harp, hand drums, flute, violin, strings.
    Hook melody fits Marigold's lyric 'Light the way and light the hearth, and bring them home again'."""
    sc = Score(96, swing=0.08)
    intro = chords_to_bars("G | C | G | D")
    A1 = chords_to_bars("G | C | G | D | Em | C | G/D D | G")
    B = chords_to_bars("C | D | Bm | Em | Am | D | G C | D")
    tag = chords_to_bars("C | D | G | G")
    melA = parse_mel("""D5 1, G5 1, A5 .5, B5 .5, D6 1 | E6 1.5, D6 .5, C6 1, B5 1 | B5 1, A5 .5, G5 .5, A5 1, B5 1 | A5 3, r 1 |
        B5 1, G5 .5, B5 .5, E6 1, D6 1 | C6 1.5, B5 .5, A5 1, G5 1 | B5 1, A5 .5, G5 .5, A5 1, F#5 1 | G5 3, r 1""")
    melB = parse_mel("""E5 1.5, G5 .5, C6 2 | D6 1.5, C6 .5, A5 2 | B5 1, A5 .5, F#5 .5, D5 2 | E5 1, G5 1, B5 2 |
        C6 1.5, B5 .5, A5 1, E5 1 | F#5 1, A5 1, D6 2 | B5 1, D6 1, E6 1, C6 1 | D6 2, C6 .5, B5 .5, A5 1""")
    bar = 0
    pat_harp(sc, "dulcimer", intro, bar, 55, 79, 54, 0.5)
    pat_handdrums(sc, "drums", intro, bar, 40)
    pat_bass(sc, "bass", intro, bar, 36, 64, "half")
    bar += 4
    plan = [(A1, melA, "whistle"), (A1, melA, "flute"), (B, melB, "violin"), (A1, melA, "tutti")]
    for sec, mel, mode in plan:
        pat_harp(sc, "dulcimer", sec, bar, 55, 79, 48, 0.5)
        pat_handdrums(sc, "drums", sec, bar, 46)
        pat_bass(sc, "bass", sec, bar, 36, 66, "walk" if mode != "violin" else "half")
        pat_fingerpick(sc, "guitar", sec, bar, 52, 70, 40, 46)
        if mode == "whistle":
            place_melody(sc, "whistle", mel, bar * 4, 84)
        elif mode == "flute":
            place_melody(sc, "flute", mel, bar * 4, 84)
            place_melody(sc, "whistle", harmony_line(mel, 7, MAJOR, -2), bar * 4, 60)
            pat_pad(sc, "strings", sec, bar, 55, 74, 40)
        elif mode == "violin":
            place_melody(sc, "violin", mel, bar * 4, 84)
            pat_counter(sc, "cello", sec, bar, 45, 57, 56)
            pat_pad(sc, "strings", sec, bar, 55, 74, 44)
        else:
            place_melody(sc, "violin", mel, bar * 4, 86)
            place_melody(sc, "whistle", mel, bar * 4, 72)
            place_melody(sc, "glock", mel, bar * 4, 38, transpose=12)
            pat_pad(sc, "strings", sec, bar, 55, 74, 50)
            pat_counter(sc, "cello", sec, bar, 45, 57, 56)
        bar += len(sec)
    pat_harp(sc, "dulcimer", tag, bar, 55, 79, 50, 0.5)
    pat_handdrums(sc, "drums", tag, bar, 40)
    pat_bass(sc, "bass", tag, bar, 36, 62, "half")
    pat_pad(sc, "strings", tag, bar, 55, 74, 42)
    place_melody(sc, "flute", parse_mel("E6 2, C6 2 | D6 2, A5 2 | B5 4 | r 4"), bar * 4, 66)
    bar += 4
    swell(sc, "strings", 0, bar * 4, 70, 105)
    insts = {
        "dulcimer": Inst(0, 15, -5, -0.35, 0.35), "drums": Inst(0, 0, -6, 0.1, 0.2, True), "bass": Inst(0, 32, -3, 0.0, 0.12),
        "guitar": Inst(0, 24, -8, 0.3, 0.2), "whistle": Inst(24, 75, -4, 0.15, 0.32), "flute": Inst(0, 73, -2, 0.2, 0.35),
        "violin": Inst(0, 40, -2, 0.1, 0.4), "cello": Inst(0, 42, -5, -0.3, 0.35), "strings": Inst(0, 49, -7, 0.0, 0.5),
        "glock": Inst(0, 9, -12, 0.4, 0.45),
    }
    return render_track("festival", sc, insts, bar * 4, -20.0)


TRACKS = {"morning": track_morning, "day": track_day, "evening": track_evening, "night": track_night,
          "rain": track_rain, "menu": track_menu, "festival": track_festival}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1:] or TRACKS):
        rng = np.random.default_rng(abs(sum(map(ord, n))) + 3)
        globals()["rng"] = rng
        TRACKS[n]()
