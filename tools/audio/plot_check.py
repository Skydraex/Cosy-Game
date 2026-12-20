"""Level/clipping sanity check: renders waveform + spectrogram contact sheets and prints peak/RMS/DC stats.

    python3 tools/audio/plot_check.py OUT.png file1.ogg file2.ogg ...   (or a directory / glob)
"""
import glob
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402


def stats(path):
    x, sr = sf.read(path, always_2d=True)
    m = x.mean(axis=1)
    pk = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
    rms = 20 * np.log10(np.sqrt(np.mean(m ** 2)) + 1e-12)
    clip = int(np.sum(np.abs(x) >= 0.999))
    dc = float(np.mean(m))
    return x, sr, pk, rms, clip, dc


def main():
    out = sys.argv[1]
    files = []
    for a in sys.argv[2:]:
        if os.path.isdir(a):
            files += sorted(glob.glob(os.path.join(a, "*.ogg")))
        else:
            files += sorted(glob.glob(a))
    n = len(files)
    cols = 4
    rows = (n + cols - 1) // cols
    fig, axes = plt.subplots(rows * 2, cols, figsize=(cols * 4.2, rows * 3.0), squeeze=False)
    bad = 0
    for i, f in enumerate(files):
        x, sr, pk, rms, clip, dc = stats(f)
        r, c = (i // cols) * 2, i % cols
        m = x.mean(axis=1)
        t = np.arange(len(m)) / sr
        ax = axes[r][c]
        ax.plot(t, m, lw=0.4, color="#4a7")
        ax.set_ylim(-1, 1)
        ax.axhline(0.891, color="r", lw=0.4)
        ax.axhline(-0.891, color="r", lw=0.4)
        flag = " CLIP" if clip else ""
        ax.set_title(f"{os.path.basename(f)}  pk {pk:.1f} rms {rms:.1f}{flag}", fontsize=7)
        ax.tick_params(labelsize=5)
        ax2 = axes[r + 1][c]
        ax2.specgram(m, NFFT=1024, Fs=sr, noverlap=768, cmap="magma", vmin=-130)
        ax2.set_ylim(0, 12000)
        ax2.tick_params(labelsize=5)
        line = f"{os.path.basename(f):32s} {len(m) / sr:6.2f}s  peak {pk:6.1f} dBFS  rms {rms:6.1f}  clip {clip}  dc {dc:+.4f}"
        if clip or pk > -0.5 or abs(dc) > 0.01:
            line += "   <-- CHECK"
            bad += 1
        print(line)
    for j in range(n, rows * cols):
        axes[(j // cols) * 2][j % cols].axis("off")
        axes[(j // cols) * 2 + 1][j % cols].axis("off")
    plt.tight_layout()
    plt.savefig(out, dpi=80)
    print(f"{n} files, {bad} flagged -> {out}")


if __name__ == "__main__":
    main()
