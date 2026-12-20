"""Masonry: plaster/wattle-and-daub, fieldstone wall, cobblestone, brick, mossy stone foundation."""
import numpy as np
from texlib import *
from scipy import ndimage

PLASTER = {
    "cream":    ["#b59c78", "#e8d6b3", "#f3e6c8", "#fff8e6"],
    "white":    ["#b7aa9a", "#ece3d4", "#f7f0e4", "#fffdf6"],
    "pink":     ["#b88a86", "#ecc4bb", "#f5d6cc", "#fff0ea"],
    "butter":   ["#bfa266", "#f1dc9c", "#f8e9b8", "#fffbe2"],
    "mint":     ["#8aa892", "#c4e0c8", "#d8ecd8", "#f2fff2"],
    "lavender": ["#9893b0", "#cfcbe6", "#e0dcf0", "#f8f6ff"],
}
STONE_COLS = ["#b4aa9c", "#c2b6a2", "#aeaab0", "#c4b8a6", "#a8a6b6", "#cbbfa8", "#b8a894", "#aab0b6"]


def cracks(n, rng, density=6, width=1.2, amount=0.5):
    """Hairline cracks: voronoi edges, broken up by noise, thin."""
    f1, f2, _ = voronoi(n, density, rng, 1.0)
    e = f2 - f1
    wob = fbm(n, 12, rng, 3)
    line = np.clip(1 - e / (width * n / 1024 * (0.6 + wob)), 0, 1)
    keep = smoothstep(1 - amount, 1 - amount + 0.08, fbm(n, 5, rng, 3))
    return line * keep


def plaster(n=1024, color="cream", seed=51, chips=0.35, reveal="brick"):
    rng = RNG(seed)
    k = n / 1024
    pal = PLASTER[color]
    # trowel strokes: broad, soft, overlapping swirls
    sw = fbm(n, 4, rng, 5, gain=0.55)
    tr = fbm(n, 10, rng, 3, aniso=(0.7, 1.6))
    h = sw * 0.35 + tr * 0.05
    # value mottling: big soft patches + damp/sun bleaching
    mott = fbm(n, 3, rng, 4)
    small = fbm(n, 12, rng, 3)
    col = ramp(mott * 0.85 + small * 0.15, [(0, pal[1]), (0.5, pal[2]), (1, pal[3])])
    col = mix(np.broadcast_to(hex2rgb(pal[2]), col.shape), col, np.full(col.shape[:2], 0.55, np.float32))
    col = shift_hsv(col, dh=(fbm(n, 2, rng, 2) - 0.5) * 0.04, dv=(fbm(n, 6, rng, 3) - 0.5) * 0.03, smul=1.1)
    # trowel patches: big soft cells, each a slightly different value with a swipe gradient
    f1, f2, tid = voronoi(n, 5, rng, 1.0, aspect=(1.0, 0.7))
    tv = rand_per_label(tid, rng) - 0.5
    swipe = blur((tv + (f1 / (n / 5)) * 0.3).astype(np.float32), 24 * n / 1024)
    col = col * (1 + swipe * 0.05)[..., None]
    h = h + swipe * 0.15
    cr = cracks(n, rng, 6, 1.4, 0.15)
    h = h - cr * 0.12
    col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), cr * 0.35)
    rough = 0.88 - mott * 0.06
    # chipped patches revealing brick underneath
    cm = fbm(n, 2, rng, 5, gain=0.45)
    thr = 1 - chips * 0.55
    patch = smoothstep(thr, thr + 0.01, cm)
    rim = smoothstep(thr - 0.035, thr, cm) - patch
    if chips > 0:
        if reveal == "brick":
            b = brick(n, seed=seed + 1, raw=True)
        else:
            b = wattle(n, seed=seed + 1, raw=True)
        col = mix(col, b["albedo"], patch)
        h = np.where(patch > 0.5, b["height"] * 0.3 - 0.25, h) + rim * 0.05
        rough = np.where(patch > 0.5, b["rough"], rough)
        col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), np.clip(rim, 0, 1) * 0.6)
    # grime gathers low on the wall (texture bottom) in soft drips
    drip = fbm(n, 12, rng, 3, aniso=(0.25, 1.5))
    h = blur(h, 1.0 * k)
    col, ao = finish(col, h, rng, hl=pal[3], grime=pal[0], hl_amt=0.2, grime_amt=1.0, grime_max=0.55,
                     dir_light=0.12, nstr=3.0, brush=0.02, paint=0.6, stroke=2)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=3.0)


def stone_cells(n, rng, cells, aspect, jitter, mortar, bevel, chip=0.5):
    f1, f2, ids = voronoi(n, cells, rng, jitter, aspect=aspect)
    k = n / 1024
    # wobbly organic outlines: domain-warp the cell ids (nearest sampling)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    a = fbm(n, 5, rng, 3) * 2 * np.pi
    m = 14 * k * (0.5 + fbm(n, 9, rng, 2))
    ids = ndimage.map_coordinates(ids, [yy + np.sin(a) * m, xx + np.cos(a) * m], order=0, mode="grid-wrap")
    d = edge_distance(ids)
    d = blur(d, 7 * k)  # rounds the corners of every stone
    d = d + (fbm(n, 24, rng, 3) - 0.5) * chip * 8 * k  # irregular, chipped edges
    inside = d > mortar * k
    prof = bevel_profile(np.maximum(d - mortar * k, 0), bevel * k)
    return ids, d, inside, prof


def stones(n=1024, seed=61, cells=(7, 4), aspect=(1.0, 0.55), jitter=0.8, mortar=8, bevel=40, palette=None,
           mortar_col=("#a8988a", "#c4b6a2"), mortar_depth=0.0, moss=0.0, grass_gaps=0.0, top_moss=0.0,
           pillow=0.9, hl="#fff3da", facet=0.25):
    rng = RNG(seed)
    k = n / 1024
    pal = palette or STONE_COLS
    ids, d, inside, prof = stone_cells(n, rng, cells, aspect, jitter, mortar, bevel)
    off = rand_per_label(ids, rng) * 0.2
    fac = fbm(n, 9, rng, 3)
    fac = np.floor(fac * 5) / 5  # stylised chunky facets
    fac = blur(fac, 3 * k)
    h = np.where(inside, prof * pillow + off * prof + fac * facet * prof, mortar_depth)
    mt = fbm(n, 40, rng, 2)
    h = h + (1 - inside) * mt * 0.04
    cols = np.array([hex2rgb(c) for c in pal])
    base = cols[rng.integers(0, len(cols), ids.max() + 1)][ids]
    base = shift_hsv(base, dh=(rand_per_label(ids, rng) - 0.5) * 0.04, dv=(rand_per_label(ids, rng) - 0.5) * 0.12)
    # stone surface: soft value blotches + a few light speckles, lighter toward the stone's top
    blot = fbm(n, 8, rng, 4)
    base = shift_hsv(base, dv=(blot - 0.5) * 0.14 + (fac - 0.5) * 0.08)
    mcol = ramp(mt, [(0, mortar_col[0]), (1, mortar_col[1])])
    col = mix(mcol, base, inside.astype(np.float32))
    rough = np.where(inside, 0.72 + blot * 0.12, 0.92)
    if grass_gaps > 0:
        g = smoothstep(0.45, 0.6, fbm(n, 10, rng, 3)) * (1 - inside) * grass_gaps
        gc = ramp(fbm(n, 80, rng, 2), [(0, "#3d6b2a"), (1, "#8fbf4a")])
        col = mix(col, gc, np.clip(g * 1.5, 0, 1))
        h = h + g * 0.15
    if moss > 0 or top_moss > 0:
        nrm = normal_from_height(normalize(h), 6 * k)
        upface = smoothstep(0.05, 0.4, (nrm[..., 1] - 0.5) * 2)
        cl = fbm(n, 6, rng, 4)
        mm = smoothstep(0.6, 0.64, cl * 0.75 + upface * 0.35 * top_moss + (1 - inside) * 0.3 * moss + moss * 0.12)
        mtex = fbm(n, 70, rng, 2)
        mcolr = ramp(mtex * 0.7 + cl * 0.3, [(0, "#2f5228"), (0.45, "#557f34"), (0.8, "#86a842"), (1, "#b9cf66")])
        col = mix(col, mcolr, mm)
        h = h + mm * (0.06 + mtex * 0.06)
        rough = np.where(mm > 0.5, 0.95, rough)
    h = blur(h, 0.8 * k)
    # painted form shading per stone: lit crown, darker underside, dark outline into the mortar
    crown = smoothstep(0.2, 1.0, prof) * inside
    col = col * (0.88 + 0.18 * crown)[..., None]
    col, ao = finish(col, h, rng, hl=hl, grime="#5a4a44", hl_amt=0.45, grime_amt=1.0, grime_max=0.5,
                     dir_light=0.22, nstr=11.0, stroke=5)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=10.0)


def brick(n=1024, seed=71, rows=12, per_row=4, raw=False, palette=None, mortar_col=("#c2b49c", "#dccfb6")):
    rng = RNG(seed)
    k = n / 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    rh = n / rows
    r = np.floor(yy / rh).astype(int)
    bw = n / per_row
    xo = xx + np.where(r % 2 == 1, bw / 2, 0) + (rng.random(rows) * 0.0)[r]
    c = np.floor((xo % n) / bw).astype(int)
    ids = r * 100 + c
    d = edge_distance(ids)
    d = d + (fbm(n, 30, rng, 3) - 0.5) * 7 * k
    mortar = 4 * k
    inside = d > mortar
    d = blur(d, 3 * k)
    prof = bevel_profile(np.maximum(d - mortar, 0), 16 * k)
    pal = palette or ["#a8503a", "#bd6447", "#c97353", "#9a4a3a", "#b86a4e", "#cf8a62"]
    cols = np.array([hex2rgb(x) for x in pal])
    base = cols[rng.integers(0, len(cols), ids.max() + 1)][ids]
    base = shift_hsv(base, dv=(rand_per_label(ids, rng) - 0.5) * 0.14)
    blot = fbm(n, 14, rng, 3)
    base = shift_hsv(base, dv=(blot - 0.5) * 0.12)
    # fired-clay darker ends / burnt patches
    burn = smoothstep(0.65, 0.8, fbm(n, 14, rng, 3))
    base = mix(base, base * 0.78, burn * 0.5)
    mt = fbm(n, 50, rng, 2)
    mcol = ramp(mt, [(0, mortar_col[0]), (1, mortar_col[1])])
    col = mix(mcol, base, inside.astype(np.float32))
    h = np.where(inside, prof * (0.85 + rand_per_label(ids, rng) * 0.15) + (blot - 0.5) * 0.05, 0.05 + mt * 0.03)
    h = blur(h, 0.8 * k)
    rough = np.where(inside, 0.78, 0.92)
    if raw:
        return dict(albedo=col, height=h, rough=rough)
    col = col * (0.85 + 0.2 * smoothstep(0.2, 1, prof) * inside)[..., None]
    col, ao = finish(col, h, rng, hl="#ffd5b0", grime="#6a3a2a", hl_amt=0.4, grime_amt=1.0, grime_max=0.5,
                     dir_light=0.25, nstr=8.0)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=7.0)


def wattle(n=1024, seed=81, raw=False):
    """Woven hazel sticks (exposed wattle) — horizontal weavers over vertical stakes."""
    rng = RNG(seed)
    k = n / 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    rows, stakes = 14, 6
    rh = n / rows
    r = np.floor(yy / rh)
    v = (yy - r * rh) / rh
    sx = (xx / n * stakes) % 1.0
    weave = np.sin(sx * np.pi * 2 + r * np.pi) * 0.5 + 0.5  # over/under
    round_ = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1))
    h = round_ * (0.5 + 0.4 * weave)
    lab = r.astype(int)
    pal = ["#5c3d22", "#8a6238", "#a77c4a", "#d0a670"]
    tone = rand_per_label(lab, rng)
    col = ramp(tone * 0.6 + fbm(n, 10, rng, 3, aniso=(3, 0.3)) * 0.4, [(0, pal[1]), (0.6, pal[2]), (1, pal[1])])
    bark = fbm(n, 60, rng, 2, aniso=(2, 0.3))
    col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), smoothstep(0.6, 0.8, bark) * 0.6)
    col = col * (0.6 + 0.4 * weave)[..., None]
    rough = np.full((n, n), 0.8, np.float32)
    if raw:
        return dict(albedo=col, height=h, rough=rough)
    col, ao = finish(col, h, rng, hl=pal[3], grime="#2e1d10", nstr=6.0)
    return dict(albedo=col, height=h, rough=rough, ao=ao, nstr=6.0)
