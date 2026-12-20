"""Metals, rope, leather, fabrics (props + characters), bark per species, leaf-cluster atlas, props trim sheet."""
import numpy as np
from PIL import Image, ImageDraw
from texlib import *
from sets_ground import draw_wrapped

METALS = {
    #          dark       base       light      highlight   patina
    "iron":   ["#353840", "#4a4e57", "#5e636d", "#9aa2b0", "#7a5a44"],
    "brass":  ["#6e5020", "#c79b43", "#dcb760", "#fff0b0", "#4f9a84"],
    "copper": ["#6a3018", "#c06e3b", "#d98c58", "#ffd0a8", "#4fa58e"],
    "gold":   ["#7a5a18", "#e6b84a", "#f2cf6a", "#fff4c0", "#a07a30"],
    "starsteel": ["#2c2470", "#7d6cf2", "#9e90ff", "#e4deff", "#5fd8ff"],
}


def metal(n=1024, kind="iron", seed=131, dents=7, patina=0.5):
    rng = RNG(seed)
    k = n / 1024
    P = METALS[kind]
    f1, f2, ids = voronoi(n, dents, rng, 0.9)
    r = n / dents
    dish = (f1 / r) ** 2  # concave hammer dents
    h = np.clip(dish, 0, 1.2) * 0.35
    h = blur(h, 9 * k) + fbm(n, 4, rng, 3) * 0.25  # soft, gentle dents (no faceted disco-ball look)
    # every facet catches the light differently (painted): per-dent value, lighter dent rims
    facet = rand_per_label(ids, rng)
    big = fbm(n, 3, rng, 4)
    # painted: each dent is lit on its lower-right rim, shaded upper-left (concave dish under top light)
    gy = np.roll(h, -2, 0) - np.roll(h, 2, 0)
    dishlight = np.clip(0.5 + gy * 20 / k, 0, 1)
    col = ramp(big * 0.7 + facet * 0.05 + dishlight * 0.25, [(0, P[0]), (0.35, P[1]), (0.75, P[2]), (1, P[3])])
    rim = smoothstep(0.55, 0.95, (f2 - f1) < 3 * k) * 0
    ridge = blur(np.clip(1 - (f2 - f1) / (5 * k), 0, 1), 1.5 * k)
    col = mix(col, np.broadcast_to(hex2rgb(P[3]), col.shape), ridge * 0.12)
    metal_m = np.ones((n, n), np.float32)
    rough = 0.45 + (1 - facet) * 0.05 + big * 0.1
    if patina > 0:
        hn = normalize(h)
        cav = 1 - ao_from_height(hn, gain=1.5)
        pm = smoothstep(0.55, 0.8, fbm(n, 4, rng, 3) * 0.7 + blur(cav, 3 * k) * 0.6 * patina + (1 - big) * 0.15) * patina
        pm = blur(pm, 3 * k)
        ptex = fbm(n, 40, rng, 2)
        pc = ramp(ptex, [(0, hex2rgb(P[4]) * 0.8), (1, hex2rgb(P[4]) * 1.15)])
        col = mix(col, pc, pm * 0.6)
        metal_m = metal_m * (1 - pm)
        rough = rough * (1 - pm) + 0.85 * pm
    col, ao = finish(col, h, rng, hl=P[3], grime=P[0], hl_amt=0.5, grime_amt=0.9, grime_max=0.5, dir_light=0.2,
                     nstr=6.0, paint=0.6, stroke=3, sat=1.1)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=5.0, extra={"metal": metal_m})


def rope(n=1024, seed=141, strands=3, twists=4, tone="hemp"):
    """Twisted 3-strand rope; the rope runs along U, V wraps once around its circumference."""
    rng = RNG(seed)
    k = n / 1024
    P = {"hemp": ["#6e5530", "#b28e58", "#ccab70", "#f0d79a"], "red": ["#6a2420", "#b8473a", "#d0624e", "#f4a088"]}[tone]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    u, v = xx / n, yy / n
    ph = (u * twists * strands + v * strands) % 1.0  # diagonal strands, integer slopes -> tiles
    strand = np.sin(ph * np.pi)  # round bump per strand
    fib = (u * twists * strands * 9 - v * strands * 9) % 1.0  # fibres twisted the other way
    fibres = np.sin(fib * np.pi) ** 2
    h = strand ** 0.6 + fibres * 0.12 * strand
    sid = np.floor((u * twists * strands + v * strands)).astype(int) % strands
    col = ramp(strand * 0.7 + fibres * 0.3, [(0, P[0]), (0.4, P[1]), (0.8, P[2]), (1, P[3])])
    col = col * (0.92 + 0.08 * sid / strands)[..., None]
    fuzz = fbm(n, 60, rng, 2)
    col = shift_hsv(col, dv=(fuzz - 0.5) * 0.08)
    col, ao = finish(col, h, rng, hl=P[3], grime="#3a2a18", hl_amt=0.3, grime_amt=1.4, grime_max=0.7,
                     dir_light=0.0, nstr=8.0, paint=0.4, stroke=2, brush=0.0)
    return dict(albedo=col, height=h, rough=np.full((n, n), 0.9, np.float32), ao=ao, nstr=8.0)


def leather(n=1024, seed=151, tone="brown"):
    rng = RNG(seed)
    k = n / 1024
    P = {"brown": ["#4a2a18", "#8a5530", "#a86c3e", "#d8a070"], "tan": ["#6a4a28", "#b88a52", "#cfa268", "#f0cc94"],
         "dark": ["#2a1a14", "#4f3226", "#6a4532", "#9c7458"]}[tone]
    f1, f2, ids = voronoi(n, 40, rng, 1.0)
    pores = blur(np.clip((f2 - f1) / (n / 40) * 2.5, 0, 1), 1.2 * k)  # pebbled grain
    crease = fbm(n, 6, rng, 4)
    cr = np.exp(-((crease - 0.5) ** 2) / 0.0015)  # soft creases
    h = pores * 0.25 - cr * 0.3 + fbm(n, 3, rng, 3) * 0.3
    big = fbm(n, 3, rng, 4)
    col = ramp(big * 0.85 + pores * 0.15, [(0, P[0]), (0.35, P[1]), (0.75, P[2]), (1, P[3])])
    col = mix(col, np.broadcast_to(hex2rgb(P[0]), col.shape), cr * 0.2)
    col, ao = finish(col, h, rng, hl=P[3], grime=P[0], hl_amt=0.4, grime_amt=1.0, grime_max=0.5,
                     dir_light=0.12, nstr=4.0, paint=0.7)
    rough = 0.55 + (1 - pores) * 0.15 + cr * 0.1
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=4.0)


# --------------------------------------------------------------------------------------------- fabrics
def weave(n, threads, rng, kind="plain", irregular=0.15):
    """Woven cloth height + which-thread map (0 = warp/vertical on top, 1 = weft/horizontal on top)."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    cw = n / threads
    # per-thread thickness / position jitter (slubs)
    jx = (value_noise(n, (threads * 4, threads), rng) - 0.5) * irregular
    jy = (value_noise(n, (threads, threads * 4), rng) - 0.5) * irregular
    i = np.floor(xx / cw).astype(int)
    j = np.floor(yy / cw).astype(int)
    fx = (xx / cw) % 1.0 + jx
    fy = (yy / cw) % 1.0 + jy
    if kind == "plain":
        top = (i + j) % 2
    elif kind == "twill":  # 3/1 twill: diagonal
        top = ((i + j) % 4 != 0).astype(int)
    elif kind == "basket":
        top = ((i // 2 + j // 2) % 2)
    prof_v = np.sin(np.clip(fx, 0, 1) * np.pi)  # vertical thread cross-section
    prof_h = np.sin(np.clip(fy, 0, 1) * np.pi)
    along_h = np.sin(np.clip(fx, 0, 1) * np.pi) * 0.35 + 0.65  # horizontal thread bulges mid-float
    along_v = np.sin(np.clip(fy, 0, 1) * np.pi) * 0.35 + 0.65
    h_top_h = prof_h * along_h
    h_top_v = prof_v * along_v
    h = np.where(top == 1, 0.5 + 0.5 * h_top_h, 0.5 + 0.5 * h_top_v)
    h = np.maximum(h, np.where(top == 1, prof_v * 0.45, prof_h * 0.45))
    return h.astype(np.float32), top, i, j


def fabric(n=1024, seed=161, kind="canvas", base="#efe2c6", stripes=None, stripe_w=0.125):
    rng = RNG(seed)
    k = n / 1024
    threads = {"canvas": 64, "linen": 96, "burlap": 40, "cotton": 128, "denim": 96}[kind]
    wk = "twill" if kind == "denim" else ("basket" if kind == "burlap" else "plain")
    h, top, i, j = weave(n, threads, rng, wk, irregular=0.3 if kind in ("linen", "burlap") else 0.12)
    if kind == "burlap":  # loose weave: holes between threads
        h = h * smoothstep(0.15, 0.4, h)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    bc = hex2rgb(base)
    col = np.broadcast_to(bc, (n, n, 3)).copy()
    if stripes:
        sc = [hex2rgb(c) for c in stripes]
        sidx = np.floor((xx / n) / stripe_w).astype(int) % len(sc)
        col = np.stack([np.choose(sidx, [c[ch] for c in sc]) for ch in range(3)], -1).astype(np.float32)
    if kind == "denim":
        warp_c, weft_c = hex2rgb("#3d5f9e"), hex2rgb("#d8dce6")
        col = np.where((top == 0)[..., None], warp_c, mix(np.broadcast_to(warp_c, (n, n, 3)), np.broadcast_to(weft_c, (n, n, 3)), np.full((n, n), 0.5, np.float32)))
        fade = fbm(n, 4, rng, 4)
        col = mix(col, np.broadcast_to(hex2rgb("#8fa8d0"), col.shape), smoothstep(0.55, 0.85, fade) * 0.6)
    # per-thread value jitter (the weave reads at distance as a soft texture, not noise)
    tj = np.where(top == 1, (np.sin(j * 12.9898) * 43758.5453) % 1.0, (np.sin(i * 78.233) * 43758.5453) % 1.0)
    col = col * (0.94 + 0.08 * tj)[..., None]
    # faded folds / soft wear (low frequency)
    folds = fbm(n, 3, rng, 4)
    col = col * (0.94 + 0.09 * folds)[..., None]
    col = col * (0.82 + 0.22 * h)[..., None]
    col, ao = finish(col, h, rng, hl="#fff6e4", grime="#5a4632", hl_amt=0.15, grime_amt=0.8, grime_max=0.35,
                     dir_light=0.0, nstr=3.0, paint=0.0, brush=0.0, sat=1.05, curv_r=1.0)
    rough = np.full((n, n), 0.92, np.float32)
    return dict(albedo=col, height=h, rough=rough, ao=ao, nstr=2.5)


def knit(n=1024, seed=171, stitches=32, base="#ece4d6", rows=None, rib=False):
    """Chunky stockinette: rows of V stitches (two slanted loops per stitch)."""
    rng = RNG(seed)
    rows = rows or int(stitches * 1.25)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    cw, ch = n / stitches, n / rows
    fx = (xx / cw) % 1.0
    fy = (yy / ch) % 1.0
    j = np.floor(yy / ch).astype(int)
    h = np.zeros((n, n), np.float32)
    for side in (-1, 1):
        cx = 0.5 + side * 0.24
        # loop: ellipse tilted toward the centre, extends 1.3 rows down
        dx = fx - cx
        dy = fy - 0.5
        a = side * 0.55
        u = dx * np.cos(a) - dy * np.sin(a) * (ch / cw)
        v = dx * np.sin(a) + dy * np.cos(a) * (ch / cw)
        e = (u / 0.2) ** 2 + (v / 0.62) ** 2
        loop = np.sqrt(np.clip(1 - e, 0, 1))
        h = np.maximum(h, loop)
    # yarn ply twist on top
    ply = np.sin((xx + yy * 0.6) / n * 2 * np.pi * stitches * 5) * 0.5 + 0.5
    h = h * (0.95 + 0.05 * ply)
    if rib:  # 2x2 rib: every other pair of columns recessed (purl)
        col_i = np.floor(xx / cw).astype(int)
        h = np.where((col_i // 2) % 2 == 1, h * 0.55, h)
    col = np.broadcast_to(hex2rgb(base), (n, n, 3)).copy()
    col = col * (0.8 + 0.22 * h)[..., None]
    col = col * (0.975 + 0.05 * ((np.sin(j * 7.13) * 4375.85) % 1.0))[..., None]
    col, ao = finish(col, h, rng, hl="#ffffff", grime="#4a3a2a", hl_amt=0.15, grime_amt=0.7, grime_max=0.3,
                     dir_light=0.0, nstr=5.0, paint=0.0, brush=0.0, curv_r=1.5, detail=0.9)
    return dict(albedo=col, height=h, rough=np.full((n, n), 0.95, np.float32), ao=ao, nstr=5.0)


def felt(n=1024, seed=181, base="#e9e1d4"):
    rng = RNG(seed)
    f = blur(fbm(n, 24, rng, 4) * 0.7 + fbm(n, 90, rng, 2) * 0.3, 1.5)
    h = f * 0.4 + fbm(n, 4, rng, 3) * 0.2
    col = np.broadcast_to(hex2rgb(base), (n, n, 3)) * (0.9 + 0.12 * f)[..., None]
    col, ao = finish(col, h, rng, hl="#ffffff", grime="#4a3a2a", hl_amt=0.1, grime_amt=0.5, grime_max=0.2,
                     dir_light=0.0, nstr=2.0, paint=0.6, stroke=3, brush=0.0)
    return dict(albedo=col, height=h, rough=np.full((n, n), 0.97, np.float32), ao=ao, nstr=2.0)


def corduroy(n=1024, seed=191, wales=24, base="#e6dccb"):
    rng = RNG(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    ph = (xx / n * wales) % 1.0
    wale = np.sin(ph * np.pi) ** 0.7
    pile = fbm(n, 64, rng, 2, aniso=(0.3, 1.0))
    h = wale * (0.85 + 0.15 * pile)
    col = np.broadcast_to(hex2rgb(base), (n, n, 3)) * (0.68 + 0.36 * h)[..., None]
    col = col * (0.92 + 0.14 * fbm(n, 4, rng, 3))[..., None]
    col, ao = finish(col, h, rng, hl="#ffffff", grime="#4a3a2a", hl_amt=0.2, grime_amt=0.8, grime_max=0.35,
                     dir_light=0.0, nstr=6.0, paint=0.0, brush=0.0, curv_r=1.5)
    return dict(albedo=col, height=h, rough=np.full((n, n), 0.9, np.float32), ao=ao, nstr=6.0)


# --------------------------------------------------------------------------------------------- bark
def bark(n=1024, species="oak", seed=201):
    """Tiles around the trunk in U, up the trunk in V (furrows run vertically)."""
    rng = RNG(seed)
    k = n / 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    extra = None
    if species == "birch":
        P = ["#4a3f38", "#e6e0d2", "#f4efe4", "#fffaf0"]
        base = fbm(n, 4, rng, 4)
        col = ramp(base, [(0, "#d8d0c0"), (0.5, P[1]), (1, P[2])])
        # horizontal lenticels: short dark dashes
        f1, f2, ids = voronoi(n, (22, 6), rng, 0.9, aspect=(1.0, 0.18))
        dash = np.clip(1 - f1 / (5 * k), 0, 1) * (rand_per_label(ids, rng) > 0.35)
        # dark diamond/knot patches
        f1b, _, idb = voronoi(n, (4, 3), rng, 0.9, aspect=(1.0, 0.7))
        patch = smoothstep(0.32, 0.26, f1b / (n / 4)) * (rand_per_label(idb, rng) > 0.6)
        patch = patch * smoothstep(0.35, 0.55, fbm(n, 12, rng, 3))
        dk = hex2rgb("#5e5450")
        col = mix(col, np.broadcast_to(dk, col.shape), np.clip(dash * 0.6 + patch * 0.0, 0, 1))
        # peeling curls: lighter bands with a shadow under
        peel = smoothstep(0.7, 0.75, fbm(n, 8, rng, 3, aniso=(2.5, 0.6)))
        col = mix(col, np.broadcast_to(hex2rgb("#fff6e8"), col.shape), peel * 0.6)
        h = base * 0.2 - dash * 0.25 - patch * 0.2 + peel * 0.2
        rough = np.full((n, n), 0.75, np.float32)
    elif species in ("oak", "elder", "maple"):
        cfg = {"oak": dict(cells=(4, 10), asp=(0.13, 1.0), pal=["#4a382c", "#6a5040", "#7e624c", "#a08468"], depth=0.6),
               "elder": dict(cells=(7, 14), asp=(0.35, 1.0), pal=["#3a3226", "#6e6450", "#8a7f66", "#b8ad90"], depth=0.6),
               "maple": dict(cells=(8, 14), asp=(0.4, 1.0), pal=["#3a2e28", "#6e6058", "#8a7a70", "#b8a89a"], depth=0.45)}[species]
        P = cfg["pal"]
        f1, f2, ids = voronoi(n, cfg["cells"], rng, 0.9, aspect=cfg["asp"])
        # bark plates separated by furrows; vertical warp for flowing ridges
        a = fbm(n, 3, rng, 3)
        ids_w = ids
        e = (f2 - f1)
        wob = fbm(n, 8, rng, 3)
        plate = smoothstep(0, (14 + 14 * wob) * k, e)
        plate = 0.25 + 0.75 * plate if species == "oak" else plate
        ridge = fbm(n, 10, rng, 3, aniso=(0.25, 1.5))
        h = plate * (0.6 + 0.4 * rand_per_label(ids, rng)) * cfg["depth"] + ridge * 0.25 * plate
        h = blur(h, 1.0 * k)
        tone = rand_per_label(ids, rng)
        col = ramp(tone * 0.5 + ridge * 0.5, [(0, P[1]), (0.6, P[2]), (1, P[3])])
        col = mix(np.broadcast_to(hex2rgb(P[0]) * 0.5 + hex2rgb(P[1]) * 0.5, col.shape), col, plate)
        if species == "elder":
            mm = smoothstep(0.55, 0.62, fbm(n, 5, rng, 4) * 0.7 + (1 - plate) * 0.3)
            col = mix(col, ramp(fbm(n, 60, rng, 2), [(0, "#4f7038"), (1, "#86a456")]), mm * 0.85)
            lich = smoothstep(0.7, 0.74, fbm(n, 14, rng, 3)) * plate
            col = mix(col, np.broadcast_to(hex2rgb("#b8c8a0"), col.shape), lich * 0.7)
            h = h + mm * 0.1
        rough = np.full((n, n), 0.9, np.float32)
    elif species == "starwood":
        P = ["#1e1838", "#3e3466", "#564a88", "#8c7cf0"]
        f1, f2, ids = voronoi(n, (6, 12), rng, 0.9, aspect=(0.3, 1.0))
        e = f2 - f1
        plate = smoothstep(0, 12 * k, e)
        ridge = fbm(n, 10, rng, 3, aniso=(0.25, 1.5))
        h = plate * 0.7 + ridge * 0.2 * plate
        col = ramp(rand_per_label(ids, rng) * 0.5 + ridge * 0.5, [(0, P[1]), (0.6, P[2]), (1, P[3])])
        col = mix(np.broadcast_to(hex2rgb(P[0]), col.shape), col, plate)
        # glowing veins in the furrows + little star flecks
        vein = (1 - plate) * smoothstep(0.35, 0.6, fbm(n, 6, rng, 3))
        flecks = smoothstep(0.86, 0.9, fbm(n, 70, rng, 1)) * plate
        glow = np.clip(vein + flecks, 0, 1)
        gc = ramp(fbm(n, 5, rng, 2), [(0, "#6fe7ff"), (1, "#c8a6ff")])
        col = mix(col, gc, glow * 0.85)
        extra = {"emission": gc * glow[..., None]}
        rough = np.full((n, n), 0.8, np.float32)
    col, ao = finish(col, h, rng, hl=P[3], grime=P[0], hl_amt=0.4, grime_amt=1.0, grime_max=0.5,
                     dir_light=0.15, nstr=6.0, stroke=4)
    if species == "starwood":
        col = mix(col, extra["emission"] * 1.2, np.clip(extra["emission"].max(-1) * 0.7, 0, 1))
    return dict(albedo=col, height=h, rough=rough, ao=ao, nstr=7.0, extra=extra)


# --------------------------------------------------------------------------------------------- leaves atlas
LEAF_SPECIES = [
    ("oak", ["#2e5a3a", "#5c9c3a", "#a5c955"], "lobed"),
    ("maple", ["#8a2e22", "#c85a2e", "#f0a040"], "star"),
    ("birch", ["#3e6a2a", "#7ab040", "#c8e070"], "oval"),
    ("elder", ["#2a4a2e", "#4e7a3a", "#88a84a"], "lance"),
    ("starwood", ["#3a2e8a", "#8c7cf0", "#c8f0ff"], "star5"),
    ("blossom", ["#c86a88", "#f1a6b9", "#ffe0ea"], "petal"),
    ("generic", ["#2e5a3a", "#5c9c3a", "#a5c955"], "round"),
    ("autumn", ["#8a4a1e", "#d9822f", "#f2c050"], "oval"),
]


def leaf_shape(kind, r, t):
    """Polar radius multiplier for leaf outline at angle t (0 = tip direction)."""
    c = np.cos(t)
    if kind == "oval":
        return 1.0 / np.sqrt(np.cos(t) ** 2 + (np.sin(t) / 0.55) ** 2)
    if kind == "lance":
        return 1.0 / np.sqrt(np.cos(t) ** 2 + (np.sin(t) / 0.32) ** 2)
    if kind == "round":
        return 1.0 / np.sqrt(np.cos(t) ** 2 + (np.sin(t) / 0.75) ** 2)
    if kind == "lobed":
        base = 1.0 / np.sqrt(np.cos(t) ** 2 + (np.sin(t) / 0.55) ** 2)
        return base * (0.8 + 0.2 * np.abs(np.cos(t * 3.5)))
    if kind == "star":
        return 0.45 + 0.55 * np.abs(np.cos(t * 2.5)) ** 1.5
    if kind == "star5":
        return 0.5 + 0.5 * np.abs(np.cos(t * 2.5)) ** 3
    if kind == "petal":
        return (0.6 + 0.4 * np.abs(np.cos(t * 2.5))) * 0.9
    return 1.0


def leaf_atlas(n=2048, seed=211):
    """4x2 atlas of leaf clusters, RGBA. Row-major order = LEAF_SPECIES."""
    rng = RNG(seed)
    cols_, rows_ = 4, 2
    W_, H_ = n, n // 2
    cw, chh = W_ // cols_, H_ // rows_
    rgb = Image.new("RGB", (W_, H_), (90, 120, 60))
    hei = Image.new("L", (W_, H_), 0)
    alp = Image.new("L", (W_, H_), 0)
    dr, dh, da = ImageDraw.Draw(rgb), ImageDraw.Draw(hei), ImageDraw.Draw(alp)
    for idx, (name, pal, kind) in enumerate(LEAF_SPECIES):
        ox, oy = (idx % cols_) * cw, (idx // cols_) * chh
        cx, cy = ox + cw / 2, oy + chh / 2
        leaves = []
        count = 46 if kind not in ("star", "star5") else 30
        for li in range(count):
            # cluster: leaves radiate from the centre, back ones first
            ang = rng.random() * 2 * np.pi
            dist = (rng.random() ** 0.6) * cw * 0.3
            depth = rng.random()
            leaves.append((depth, ang, dist))
        leaves.sort()
        size = cw * (0.16 if kind not in ("star", "star5") else 0.17)
        for depth, ang, dist in leaves:
            px, py = cx + np.cos(ang) * dist, cy + np.sin(ang) * dist * 0.95
            # leaves point outward from the cluster centre
            ang = ang
            r = size * (0.75 + rng.random() * 0.4)
            a = ang + (rng.random() - 0.5) * 0.8
            shade = 0.55 + 0.45 * depth
            # leaf drawn in 3 concentric bands for a painted gradient (dark rim -> light centre-top)
            for band, (scale, ci) in enumerate(((1.0, 0), (0.9, 1), (0.55, 2))):
                pts = []
                for t in np.linspace(0, 2 * np.pi, 40, endpoint=False):
                    rr = r * scale * leaf_shape(kind, r, t)
                    lx, ly = np.cos(t) * rr, np.sin(t) * rr
                    lx += r * 0.25 * (1 - scale) if band == 2 else 0  # highlight sits toward the tip
                    pts.append((px + lx * np.cos(a) - ly * np.sin(a), py + lx * np.sin(a) + ly * np.cos(a)))
                c = np.array(hex2rgb(pal[ci])) * shade
                if ci == 0:  # soft rim: a slightly darker shade of the leaf colour, not an ink outline
                    c = np.array(hex2rgb(pal[1])) * shade * 0.82 + np.array(hex2rgb(pal[0])) * shade * 0.18
                if ci == 2:
                    c = c * 0.85 + np.array(hex2rgb(pal[1])) * shade * 0.15
                c = tuple(int(v * 255) for v in np.clip(c, 0, 1))
                dr.polygon(pts, fill=c)
                dh.polygon(pts, fill=int(255 * (0.3 + 0.5 * depth + 0.2 * band / 2)))
                if band == 0:
                    da.polygon(pts, fill=255)
            # midrib vein
            if kind not in ("star", "star5", "petal"):
                tipx, tipy = px + np.cos(a) * r * 0.95, py + np.sin(a) * r * 0.95
                bx, by = px - np.cos(a) * r * 0.8, py - np.sin(a) * r * 0.8
                vc = tuple(int(v * 255) for v in np.clip(np.array(hex2rgb(pal[0])) * shade * 1.1, 0, 1))
                dr.line([(bx, by), (tipx, tipy)], fill=vc, width=max(2, int(r * 0.06)))
            else:
                for s in range(5):
                    t = a + s * 2 * np.pi / 5
                    vc = tuple(int(v * 255) for v in np.clip(np.array(hex2rgb(pal[0])) * shade * 1.2, 0, 1))
                    dr.line([(px, py), (px + np.cos(t) * r * 0.7, py + np.sin(t) * r * 0.7)], fill=vc, width=max(2, int(r * 0.04)))
    col = np.asarray(rgb, np.float32) / 255
    h = np.asarray(hei, np.float32) / 255
    al = np.asarray(alp, np.float32) / 255
    # dilate colour under transparent areas so mip-maps don't fringe dark
    m = al > 0.5
    from scipy import ndimage as nd
    idx = nd.distance_transform_edt(~m, return_distances=False, return_indices=True)
    col = col[idx[0], idx[1]]
    h = blur(h, 1.5)
    ao = ao_from_height(h, gain=1.5)
    col = col * (0.75 + 0.25 * ao)[..., None]
    rough = np.full(h.shape, 0.7, np.float32)
    return dict(albedo=col, height=h, rough=rough, ao=ao, nstr=4.0, alpha=al)


# --------------------------------------------------------------------------------------------- props trim
def props_trim(n=2048, seed=221):
    """Horizontal strips (v ranges top=1), each tiles along U:
       iron_strap_rivets [0.875,1.0], brass_band [0.8125,0.875], leather_strap_stitched [0.6875,0.8125],
       rope [0.5625,0.6875], canvas_stripe [0.4375,0.5625], wood_board [0.3125,0.4375],
       painted_sign_board [0.1875,0.3125], stone_coping [0.0625,0.1875], copper_band [0.0,0.0625]"""
    from sets_masonry import stones
    from sets_wood import wood_trim, planks
    rng = RNG(seed)
    h_ = n // 1024
    src = {}

    def get(key, fn, **kw):
        if key not in src:
            r = fn(n=1024, **kw)
            if "ao" not in r:
                r["ao"] = ao_from_height(normalize(r["height"]))
            r["normal"] = normal_from_height(r["height"], r.get("nstr", 4))
            r.setdefault("extra", None)
            src[key] = r
        return src[key]
    A = np.zeros((n, n, 3), np.float32); N = np.zeros((n, n, 3), np.float32)
    R = np.zeros((n, n), np.float32); O = np.ones((n, n), np.float32); M_ = np.zeros((n, n), np.float32)
    H = np.zeros((n, n), np.float32)
    strips = [("iron_strap_rivets", 0.875, 1.0, "iron"), ("brass_band", 0.8125, 0.875, "brass"),
              ("leather_strap_stitched", 0.6875, 0.8125, "leather"), ("rope", 0.5625, 0.6875, "rope"),
              ("canvas_stripe", 0.4375, 0.5625, "canvas"), ("wood_board", 0.3125, 0.4375, "wood"),
              ("painted_sign_board", 0.1875, 0.3125, "board"), ("stone_coping", 0.0625, 0.1875, "stone"),
              ("copper_band", 0.0, 0.0625, "copper")]
    for name, v0, v1, kind in strips:
        y0 = int((1 - v1) * n); y1 = int((1 - v0) * n); hh = y1 - y0
        if kind in ("iron", "brass", "copper"):
            r = get(kind, metal, kind=kind, seed=231, patina=0.35)
        elif kind == "leather":
            r = get(kind, leather, tone="brown")
        elif kind == "rope":
            r = get(kind, rope, twists=6)
        elif kind == "canvas":
            r = get(kind, fabric, kind="canvas", base="#f3e6cc", stripes=["#f3e6cc", "#d9534a"], stripe_w=0.0625)
        elif kind == "wood":
            r = get(kind, planks, wood="honey", rows=1, seed=233)
        elif kind == "board":
            r = get(kind, planks, wood="honey", paint="teal", rows=1, seed=234, worn=0.2)
        elif kind == "stone":
            r = get(kind, stones, seed=235, cells=(2, 8), aspect=(1.0, 1.0), jitter=0.3, mortar=6, bevel=40,
                    palette=["#b9ab95", "#c7b8a0", "#aaa49a"])
        # take a horizontal band: tile source twice horizontally, resample rows to the strip height
        def band(img):
            t = np.concatenate([img, img], 1) if img.shape[1] * 2 == n else img
            rows_idx = np.linspace(0, 1023, hh).astype(int) if kind in ("rope", "wood", "board", "canvas") else \
                (np.arange(hh) % 1024)
            return t[rows_idx]
        a, nn, rr, oo = band(r["albedo"]), band(r["normal"]), band(r["rough"]), band(r["ao"])
        hgt = band(normalize(r["height"]))
        v = np.linspace(0, 1, hh)[:, None]
        edge = np.minimum(v, 1 - v) * hh
        prof = bevel_profile(edge, 10 * h_)
        # strip edge bevel folded into normal + ao
        hb = prof * 0.6 + hgt * 0.4
        if kind in ("iron", "brass", "copper", "leather"):
            xx = np.arange(n)[None, :]
            yy = np.arange(hh)[:, None]
            if kind == "iron":
                per = hh * 1.6
                dx = (xx % per) - per / 2
                dy = yy - hh / 2
                rv = np.sqrt(np.clip(1 - (dx * dx + dy * dy) / (hh * 0.18) ** 2, 0, 1))
                hb = np.maximum(hb, 0.6 + rv * 0.5)
                a = mix(a, ramp(rv, [(0, "#3a3e48"), (0.7, "#6a7280"), (1, "#c8d0dc")]), (rv > 0).astype(np.float32))
            if kind == "leather":
                for sy in (0.18, 0.82):
                    st = ((xx % (24 * h_)) < 14 * h_) & (np.abs(yy - sy * hh) < 2.2 * h_)
                    a = np.where(st[..., None], hex2rgb("#f0dcb0"), a)
                    hb = np.where(st, hb + 0.15, hb)
        nb = normal_from_height(hb, 6 * h_)
        A[y0:y1] = a; R[y0:y1] = rr; O[y0:y1] = oo * (0.6 + 0.4 * prof); H[y0:y1] = hb
        # combine source normal detail with strip bevel normal
        n1 = nn * 2 - 1; n2 = nb * 2 - 1
        comb = np.stack([n1[..., 0] + n2[..., 0], n1[..., 1] + n2[..., 1], n1[..., 2] * n2[..., 2]], -1)
        comb /= np.linalg.norm(comb, axis=-1, keepdims=True)
        N[y0:y1] = comb * 0.5 + 0.5
        if r.get("extra") and "metal" in r["extra"]:
            M_[y0:y1] = band(r["extra"]["metal"])
    A = A * (0.75 + 0.25 * O)[..., None]
    return dict(albedo=A, height=H, rough=R, ao=O, normal=N, extra={"metal": M_},
                strips={nm: [v0, v1] for nm, v0, v1, _ in strips})
