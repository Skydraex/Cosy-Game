"""Music/ambience loop check: spectrogram + short-term loudness plot, LUFS, peak and loop-seam jump.
    python3 tools/audio/music_check.py OUT.png a.ogg b.ogg ...
"""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pyloudnorm as pyln
import soundfile as sf

out = sys.argv[1]
files = sys.argv[2:]
fig, axes = plt.subplots(len(files) * 2, 1, figsize=(14, 3.2 * len(files)), squeeze=False)
for i, f in enumerate(files):
    x, sr = sf.read(f, always_2d=True)
    m = x.mean(axis=1)
    lufs = pyln.Meter(sr).integrated_loudness(x)
    pk = 20 * np.log10(np.abs(x).max() + 1e-12)
    d = np.abs(np.diff(m))
    seam = abs(m[0] - m[-1])
    print(f"{f.split('/')[-1]:24s} {len(m)/sr:6.1f}s  LUFS {lufs:6.1f}  peak {pk:5.1f}  seam-jump {seam:.4f} (p99 step {np.percentile(d,99):.4f})")
    w = sr // 2
    st = [20 * np.log10(np.sqrt(np.mean(m[j:j + w] ** 2)) + 1e-9) for j in range(0, len(m) - w, w // 2)]
    ax = axes[i * 2][0]
    ax.plot(np.arange(len(st)) * 0.25, st, lw=0.8)
    ax.set_title(f"{f.split('/')[-1]}  LUFS {lufs:.1f}  peak {pk:.1f}", fontsize=8)
    ax.set_ylim(-60, 0)
    ax2 = axes[i * 2 + 1][0]
    ax2.specgram(m, NFFT=4096, Fs=sr, noverlap=2048, cmap="magma", vmin=-140)
    ax2.set_yscale("symlog", linthresh=200)
    ax2.set_ylim(40, 12000)
plt.tight_layout()
plt.savefig(out, dpi=70)
