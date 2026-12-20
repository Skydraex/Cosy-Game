"""Roofs: overlapping shingles (clay scallop, slate, mossy green, wooden shakes) and thatch.
Texture-up (V+) = up the roof slope; shingle bottom edges point down the image."""
import numpy as np
from texlib import *
from sets_wood import grain_field

ROOFS = {
    "terracotta": ["#7a3020", "#c0583a", "#dc7c55", "#f6b48a"],
    "slate":      ["#2c3a52", "#4d6283", "#6a82a6", "#a9c0dd"],
    "green":      ["#3e5428", "#5a7440", "#6e8b4a", "#a4bc7c"],
    "shake":      ["#5a3820", "#8c5f39", "#ad7d4f", "#dcb27c"],
    "rose":       ["#7c3a45", "#b2606a", "#cd828a", "#f1bcbc"],
    "teal":       ["#1f4f55", "#3b7e82", "#5ea3a0", "#a5dcd2"],
}


def shingle_layout(n, rows, cols, rng, shape="round", ext=0.35, wjit=0.25):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    rh = n / rows
    r = np.floor(yy / rh).astype(int)
    s = (yy - r * rh) / rh
    cuts = []
    for i in range(rows):
        base = np.arange(cols) / cols + (0.5 / cols if i % 2 else 0) + rng.random() * 0.0
        base = base + (rng.random(cols) - 0.5) * wjit / cols
        cuts.append(np.sort(base % 1.0) * n)
    tongue = [rng.random(cols) for _ in range(rows)]

    def cell(ri, x):
        c = cuts[ri % rows]
        k = len(c)
        idx = np.searchsorted(c, x, side="right") - 1  # -1 => wraps to last
        left = np.where(idx < 0, c[-1] - n, c[idx % k])
        idxn = (idx + 1)
        right = np.where(idxn >= k, c[0] + n, c[idxn % k])
        right = np.where(idx < 0, c[0], right)
        u = (x - left) / (right - left) - 0.5
        return idx % k, u, (right - left)

    def bottom(ri, ci, u):
        t = tongue[ri % rows][ci]
        if shape == "round":
            return 1 + ext * np.sqrt(np.clip(1 - (2 * u) ** 2, 0, 1)) * (0.9 + 0.2 * t)
        if shape == "slate":
            cr = 0.18
            a = np.clip(np.abs(u) - (0.5 - cr), 0, None) / cr
            return 1 + ext * (0.85 + 0.15 * t) - ext * 0.6 * (1 - np.sqrt(np.clip(1 - a * a, 0, 1)))
        if shape == "shake":
            return 1 + ext * (0.6 + 0.5 * t) - ext * 0.25 * np.abs(2 * u) ** 3
        if shape == "pointed":
            return 1 + ext * (1 - np.abs(2 * u) ** 1.2)
        return 1 + ext
    lab = np.zeros((n, n), np.int32)
    S = np.zeros((n, n), np.float32)
    U = np.zeros((n, n), np.float32)
    for ri in range(rows):
        m = r == ri
        x = xx[m]; sv = s[m]
        ci, u, w = cell(ri, x)
        cu, uu, ww = cell(ri - 1, x)
        cover = (sv + 1) < bottom(ri - 1, cu, uu)
        lab[m] = np.where(cover, ((ri - 1) % rows) * 1000 + cu, ri * 1000 + ci)
        S[m] = np.where(cover, sv + 1, sv)
        U[m] = np.where(cover, uu, u)
    return lab, S, U


def shingles(n=1024, kind="terracotta", shape="round", rows=8, cols=7, seed=5, moss=0.0, ext=0.4):
    rng = RNG(seed)
    k = n / 1024
    pal = ROOFS[kind]
    lab, S, U = shingle_layout(n, rows, cols, rng, shape, ext=ext)
    d = edge_distance(lab)
    gap = 1.5 * k
    bev = (14 if shape != "slate" else 8) * k
    prof = bevel_profile(np.maximum(d - gap, 0), bev)
    tilt = (rand_per_label(lab, rng) - 0.5) * 0.25
    thick = S / (1 + ext)
    # clay tiles are barrel-curved across their width
    barrel = np.sqrt(np.clip(1 - (2 * U) ** 2, 0, 1)) * (0.35 if shape == "round" else 0.08)
    h = prof * (0.3 + thick * 0.7 + barrel + tilt * U)
    h = blur(h, 1.1 * k)
    tone = rand_per_label(lab, rng)
    col = ramp(tone, [(0, pal[1]), (0.5, pal[2]), (1, pal[1])])
    col = shift_hsv(col, dh=(rand_per_label(lab, rng) - 0.5) * 0.035, dv=(rand_per_label(lab, rng) - 0.5) * 0.14)
    # each shingle lighter toward its exposed bottom edge, darker where tucked under the row above
    col = col * (0.8 + 0.28 * smoothstep(0.0, 1.0, thick))[..., None]
    rough = np.full((n, n), 0.75, np.float32)
    if shape == "shake":
        lines, knot = grain_field(n, rng, lab, line_freq=40, knots=0)
        lines = np.rot90(grain_field(n, rng, lab.T, line_freq=60, knots=0)[0])  # vertical grain
        h = h - lines * 0.05 * prof
        col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), lines * 0.6)
        rough += lines * 0.1
    elif shape == "slate":
        lam = fbm(n, 6, rng, 4, aniso=(0.6, 2))  # layered cleft surface
        steps = np.floor(lam * 4) / 4
        h = h + blur(steps, 1.5 * k) * 0.06 * prof
        col = shift_hsv(col, dv=(lam - 0.5) * 0.12)
        rough = 0.6 + lam * 0.15
    else:
        speck = fbm(n, 40, rng, 2)
        col = shift_hsv(col, dv=(speck - 0.5) * 0.06)
        h = h + (fbm(n, 24, rng, 2) - 0.5) * 0.02
    mm = None
    if moss > 0:
        # moss gathers along the tucked top of each shingle and in clumps
        cl = fbm(n, 7, rng, 4)
        mm = smoothstep(0.5, 0.6, cl * 0.8 + (1 - thick) * 0.35 * moss + (1 - prof) * 0.2 + moss * 0.1)
        mtex = fbm(n, 60, rng, 2)
        mcol = ramp(cl * 0.6 + mtex * 0.4, [(0, "#4f7038"), (0.5, "#6e8b4a"), (1, "#94ac62")])
        mm = blur(mm, 2 * k)
        col = mix(col, mcol, mm * 0.85)
        h = h + mm * (0.08 + mtex * 0.05)
        rough = np.where(mm > 0.5, 0.95, rough)
    col, ao = finish(col, h, rng, hl=pal[3], grime=pal[0], hl_amt=0.45, grime_amt=1.1, grime_max=0.6,
                     dir_light=0.22, nstr=5)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=5.0)


def thatch(n=1024, seed=9, rows=6, tone="straw", bundles=14):
    rng = RNG(seed)
    k = n / 1024
    pal = {"straw": ["#6b4a1e", "#b98c45", "#d9b064", "#f5dc98"],
           "old": ["#4e3c22", "#8a7448", "#a8915d", "#d2bf88"]}[tone]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    rh = n / rows
    # simpler explicit construction: pixel belongs to row r unless the row above's bulging edge covers it
    r = np.floor(yy / rh).astype(int)
    s = (yy - r * rh) / rh
    bulges = []
    for ri in range(rows):
        # irregular bundle widths: warp the bundle phase with smooth periodic noise
        x = np.arange(n) / n
        wob = np.zeros(n)
        for f in (1, 2, 3):
            wob += np.sin(2 * np.pi * (f * x + rng.random())) * 0.35 / f
        bx = (x * bundles + rng.random() + wob) % 1.0
        hf = np.zeros(n)
        for f in (37, 61, 97, 151):
            hf += np.sin(2 * np.pi * (f * x + rng.random())) / 4
        tips = np.abs(np.sin(2 * np.pi * (bundles * 9 * x + rng.random()))) ** 3
        bulges.append(0.24 * np.sqrt(np.clip(np.sin(bx * np.pi), 0, 1)) + 0.05 * hf + 0.06 * tips + 0.04)
    bulges = np.array(bulges)
    above = (r - 1) % rows
    cover = (s + 1) < 1 + bulges[above, xx.astype(int)]
    bmax = 1.4
    lab = np.where(cover, above, r)
    S = np.where(cover, s + 1, s)
    t = S / bmax
    # strands: very anisotropic noise (long along V)
    str1 = fbm(n, 64, rng, 3, aniso=(0.12, 1.0))
    str2 = fbm(n, 128, rng, 2, aniso=(0.08, 1.0))
    strands = str1 * 0.65 + str2 * 0.35
    # strand tips at the bundle edge: ragged
    d = edge_distance(lab)
    rag = fbm(n, 90, rng, 2, aniso=(0.3, 1.0))
    edge = smoothstep(0, 22 * k, d + rag * 18 * k)
    bx = ((xx / n) * bundles) % 1.0
    h = (0.25 + 0.75 * t) * edge + strands * 0.25 * edge + 0.06 * np.sin(bx * np.pi)
    h = blur(h, 0.6)
    col = ramp(strands * 0.45 + t * 0.55, [(0, pal[1]), (0.4, pal[1]), (0.75, pal[2]), (1, pal[3])])
    col = col * (0.72 + 0.34 * smoothstep(0, 1, t))[..., None]
    col = shift_hsv(col, dv=(fbm(n, 5, rng, 3) - 0.5) * 0.12, dh=(fbm(n, 4, rng, 2) - 0.5) * 0.03)
    col, ao = finish(col, h, rng, hl=pal[3], grime="#3b2a14", hl_amt=0.45, grime_amt=1.3, grime_max=0.75,
                     dir_light=0.15, paint=0.5, stroke=2.0, brush=0.0, curv_r=1.5)
    rough = 0.85 + strands * 0.1
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=6.0)
