"""Ground: painterly grass, dirt path, sand, rock cliff, forest floor, meadow — matched for terrain splatting."""
import numpy as np
from PIL import Image, ImageDraw
from texlib import *
from sets_masonry import stone_cells


def draw_wrapped(n, items, draw_fn):
    """Call draw_fn(offset_x, offset_y, item) for every wrap offset whose copy touches the canvas."""
    for it in items:
        x, y, r = it[0], it[1], it[2]
        for ox in (-n, 0, n):
            if not (-r <= x + ox <= n + r):
                continue
            for oy in (-n, 0, n):
                if not (-r <= y + oy <= n + r):
                    continue
                draw_fn(ox, oy, it)


def blades_layer(n, rng, count, length, width, pal, bend=0.5, dir_bias=None, seg=6):
    """Rasterise tapered curved blades. Returns (rgb float, height float, coverage)."""
    col = Image.new("RGB", (n, n), (0, 0, 0))
    hei = Image.new("L", (n, n), 0)
    cov = Image.new("L", (n, n), 0)
    dc, dh, dv = ImageDraw.Draw(col), ImageDraw.Draw(hei), ImageDraw.Draw(cov)
    pal = [hex2rgb(c) for c in pal]
    items = []
    for _ in range(count):
        x, y = rng.random() * n, rng.random() * n
        L = length * (0.6 + rng.random() * 0.8)
        a = (dir_bias + (rng.random() - 0.5) * 1.2) if dir_bias is not None else rng.random() * 2 * np.pi
        items.append((x, y, L + width, a, L, width * (0.7 + rng.random() * 0.6), (rng.random() - 0.5) * bend,
                      rng.random(), rng.random()))

    def draw(ox, oy, it):
        x, y, _, a, L, w, b, t1, t2 = it
        pts_l, pts_r = [], []
        for i in range(seg + 1):
            f = i / seg
            ang = a + b * f * f * 2
            px = x + ox + np.cos(a) * L * f + np.cos(ang) * 0 + (np.cos(ang) - np.cos(a)) * L * f * 0.5
            py = y + oy + np.sin(a) * L * f + (np.sin(ang) - np.sin(a)) * L * f * 0.5
            ww = w * (1 - f) ** 0.8 * 0.5
            nx, ny = -np.sin(ang), np.cos(ang)
            pts_l.append((px + nx * ww, py + ny * ww)); pts_r.append((px - nx * ww, py - ny * ww))
        for i in range(seg):
            f = (i + 0.5) / seg
            c = pal[0] * (1 - f) + (pal[1] * (1 - t1) + pal[2] * t1) * f
            if f > 0.7:
                c = c * 0.6 + pal[3] * 0.4 * (t2 > 0.5) + c * 0.4 * (t2 <= 0.5)
            poly = [pts_l[i], pts_l[i + 1], pts_r[i + 1], pts_r[i]]
            dc.polygon(poly, fill=tuple(int(v * 255) for v in np.clip(c, 0, 1)))
            dh.polygon(poly, fill=int(80 + 175 * f))
            dv.polygon(poly, fill=255)
    draw_wrapped(n, items, draw)
    return (np.asarray(col, np.float32) / 255, np.asarray(hei, np.float32) / 255, np.asarray(cov, np.float32) / 255)


def grass(n=1024, seed=91, palette="meadow", flowers=0.0):
    rng = RNG(seed)
    k = n / 1024
    P = {"meadow": ["#4a7e34", "#5e9a3a", "#6fa844", "#9cc46a", "#457a32"],
         "lush":   ["#3a7038", "#4f8e3c", "#62a046", "#94c066", "#386a34"],
         "dry":    ["#6a7a32", "#9aa848", "#b9c05c", "#e6dc8c", "#4e5a26"]}[palette]
    clumps = fbm(n, 3, rng, 3)
    base = ramp(clumps, [(0, P[4]), (0.5, P[0]), (1, P[1])])
    col = base.copy()
    h = clumps * 0.2
    for i, (cnt, ln, wd) in enumerate([(2600, 44, 9), (2000, 56, 10), (1200, 68, 12)]):
        c, hh, cv = blades_layer(n, rng, int(cnt * k * k), ln * k, wd * k, P[:4], bend=1.0)
        cv = blur(cv, 0.6)[..., None]
        shade = 0.92 + 0.06 * i
        c = c * 0.45 + base * 0.55  # blades stay close in value to the ground: calm, ±6 %
        col = col * (1 - cv) + c * shade * cv
        h = np.maximum(h, (hh * (0.5 + 0.25 * i)) * cv[..., 0])
    # big painted light/shadow clumps on top for readability at distance
    col = col * (0.94 + 0.12 * clumps)[..., None]
    if flowers > 0:
        fl = smoothstep(0.72, 0.76, fbm(n, 6, rng, 3)) * 0
        cnt = int(220 * flowers * k * k)
        fc = Image.new("RGB", (n, n)); fa = Image.new("L", (n, n))
        dcol, dal = ImageDraw.Draw(fc), ImageDraw.Draw(fa)
        cols = ["#fff6e0", "#ffd45a", "#f59ab0", "#b9a6ff", "#ffffff"]
        items = [(rng.random() * n, rng.random() * n, 8 * k, cols[rng.integers(0, len(cols))]) for _ in range(cnt)]

        def dflower(ox, oy, it):
            x, y, r, c = it
            for p in range(5):
                a = p / 5 * 2 * np.pi
                px, py = x + ox + np.cos(a) * r * 0.6, y + oy + np.sin(a) * r * 0.6
                dcol.ellipse([px - r * 0.5, py - r * 0.5, px + r * 0.5, py + r * 0.5], fill=c)
                dal.ellipse([px - r * 0.5, py - r * 0.5, px + r * 0.5, py + r * 0.5], fill=255)
            dcol.ellipse([x + ox - r * 0.3, y + oy - r * 0.3, x + ox + r * 0.3, y + oy + r * 0.3], fill="#f0a830")
        draw_wrapped(n, items, dflower)
        fa_ = blur(np.asarray(fa, np.float32) / 255, 0.6)
        col = mix(col, np.asarray(fc, np.float32) / 255, fa_)
        h = np.maximum(h, fa_ * 1.0)
    h = blur(h, 0.8 * k)
    col, ao = finish(col, h, rng, hl=P[3], grime="#1f3a18", hl_amt=0.3, grime_amt=0.9, grime_max=0.5,
                     dir_light=0.06, nstr=3.0, paint=0.5, stroke=3, brush=0.0, sat=1.0)
    rough = 0.9 - h * 0.1
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=3.0)


def pebbles(n, rng, count, rmin, rmax, cols):
    """Scattered round pebbles. Returns (rgb, height dome, coverage)."""
    k = n / 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    H = np.zeros((n, n), np.float32)
    C = np.zeros((n, n, 3), np.float32)
    for _ in range(count):
        cx, cy = rng.random() * n, rng.random() * n
        r = (rmin + rng.random() * (rmax - rmin)) * k
        el = 0.6 + rng.random() * 0.4
        ang = rng.random() * np.pi
        x0, x1 = int(cx - r - 2), int(cx + r + 3)
        y0, y1 = int(cy - r - 2), int(cy + r + 3)
        ys = np.arange(y0, y1) % n
        xs = np.arange(x0, x1) % n
        dy = (np.arange(y0, y1) - cy)[:, None]
        dx = (np.arange(x0, x1) - cx)[None, :]
        u = (dx * np.cos(ang) + dy * np.sin(ang)) / r
        v = (-dx * np.sin(ang) + dy * np.cos(ang)) / (r * el)
        dome = np.sqrt(np.clip(1 - u * u - v * v, 0, 1))
        sub = H[np.ix_(ys, xs)]
        upd = dome * (0.6 + 0.4 * rng.random()) > sub
        c = hex2rgb(cols[rng.integers(0, len(cols))]) * (0.85 + rng.random() * 0.3)
        H[np.ix_(ys, xs)] = np.where(upd, dome, sub)
        Cs = C[np.ix_(ys, xs)]
        C[np.ix_(ys, xs)] = np.where(upd[..., None] & (dome[..., None] > 0), c, Cs)
    return C, H, (H > 0.02).astype(np.float32)


def dirt(n=1024, seed=101, kind="path"):
    rng = RNG(seed)
    k = n / 1024
    P = {"path": ["#6b4a30", "#9a7048", "#b58a5c", "#d6b484"],
         "soil": ["#4a3022", "#6d4a32", "#85603f", "#a57e58"],
         "forest": ["#3e3020", "#5f4a30", "#7a6340", "#9c8658"]}[kind]
    big = fbm(n, 4, rng, 5)
    lumps = fbm(n, 22, rng, 3)
    col = ramp(big * 0.6 + lumps * 0.4, [(0, P[0]), (0.4, P[1]), (0.75, P[2]), (1, P[3])])
    h = big * 0.3 + lumps * 0.25
    # dried mud cracks (soft)
    f1, f2, _ = voronoi(n, 10, rng, 1.0)
    cr = np.clip(1 - (f2 - f1) / (2.2 * k), 0, 1) * smoothstep(0.62, 0.7, fbm(n, 4, rng, 3))
    cr = blur(cr, 0.8 * k)
    h = h - cr * 0.1
    col = mix(col, np.broadcast_to(hex2rgb(P[0]) * 0.8, col.shape), cr * 0.6)
    pc, ph, pcv = pebbles(n, rng, int(90 * k * k * (1.0 if kind == "path" else 0.6)), 9, 22,
                          ["#a8927a", "#b49e84", "#9a8a7c", "#b8a286", "#a08a74"])
    pcv = blur(pcv, 1.5 * k)
    col = mix(col, pc * 0.5 + col * 0.5, pcv * 0.8)
    worn = smoothstep(0.55, 0.8, fbm(n, 3, rng, 3))
    col = mix(col, shift_hsv(col, vmul=1.08, smul=0.9), worn * 0.6)
    h = np.maximum(h, 0.45 + ph * 0.4) * pcv + h * (1 - pcv)
    if kind == "forest":
        # leaf litter: small elliptical leaves in autumn tones
        lc = Image.new("RGB", (n, n)); la = Image.new("L", (n, n)); dl, da = ImageDraw.Draw(lc), ImageDraw.Draw(la)
        cols = ["#b5652e", "#d08a3a", "#8a4a2a", "#c9a24a", "#7a6a30"]
        items = [(rng.random() * n, rng.random() * n, 14 * k, rng.random() * np.pi, cols[rng.integers(0, 5)])
                 for _ in range(int(900 * k * k))]

        def dleaf(ox, oy, it):
            x, y, r, a, c = it
            pts = [(x + ox + np.cos(a + t) * r * (0.35 + 0.65 * abs(np.cos(t))) * (1 if abs(np.cos(t)) > 0 else 1),
                    y + oy + np.sin(a + t) * r * 0.45 * abs(np.sin(t)) + np.sin(a) * 0) for t in np.linspace(0, 2 * np.pi, 12)]
            pts = []
            for t in np.linspace(0, 2 * np.pi, 14):
                lx, ly = np.cos(t) * r, np.sin(t) * r * 0.42 * (1 - 0.3 * np.cos(t))
                pts.append((x + ox + lx * np.cos(a) - ly * np.sin(a), y + oy + lx * np.sin(a) + ly * np.cos(a)))
            dl.polygon(pts, fill=c); da.polygon(pts, fill=255)
            dl.line([pts[0], pts[7]], fill="#5a3418", width=max(1, int(r / 10)))
        draw_wrapped(n, items, dleaf)
        la_ = blur(np.asarray(la, np.float32) / 255, 0.5)
        col = mix(col, np.asarray(lc, np.float32) / 255, la_ * 0.95)
        h = h + la_ * 0.15
    h = blur(h, 0.8 * k)
    col, ao = finish(col, h, rng, hl=P[3], grime="#2a1a10", hl_amt=0.4, grime_amt=1.2, grime_max=0.6,
                     dir_light=0.18, nstr=5.0, sat=1.05)
    rough = 0.9 - pcv * 0.15
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=5.0)


def sand(n=1024, seed=111, wet=False):
    rng = RNG(seed)
    k = n / 1024
    P = ["#b99a6a", "#dcc08a", "#ead3a0", "#fbecc4"] if not wet else ["#8a7050", "#ad9168", "#c2a77c", "#ddc49a"]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    w = fbm(n, 3, rng, 3) * 60 * k
    ph = (yy + w + (fbm(n, 6, rng, 2) - 0.5) * 30 * k) / n * 9 * 2 * np.pi
    rip = (np.sin(ph) * 0.5 + 0.5) ** 1.5
    big = fbm(n, 4, rng, 4)
    h = rip * 0.25 + big * 0.3
    col = ramp(big * 0.5 + rip * 0.5, [(0, P[0]), (0.45, P[1]), (0.8, P[2]), (1, P[3])])
    speck = smoothstep(0.75, 0.8, fbm(n, 120, rng, 1))
    col = mix(col, np.broadcast_to(hex2rgb("#9a7a58"), col.shape), speck * 0.4)
    pc, ph_, pcv = pebbles(n, rng, int(40 * k * k), 3, 8, ["#f4e6d8", "#e8c6b8", "#c9b8a8", "#f7d8c8"])  # shell bits
    col = mix(col, pc, pcv)
    h = h + ph_ * 0.25
    h = blur(h, 1.0 * k)
    col, ao = finish(col, h, rng, hl=P[3], grime="#6a4a30", hl_amt=0.35, grime_amt=0.8, grime_max=0.35,
                     dir_light=0.15, nstr=4.0, sat=1.05)
    rough = np.full((n, n), 0.55 if wet else 0.92, np.float32)
    return dict(albedo=col, height=h, rough=rough, ao=ao, nstr=4.0)


def rock(n=1024, seed=121, tone="warm"):
    """Stylised cliff rock: horizontal strata, chunky planar facets, deep cracks, lit top ledges."""
    rng = RNG(seed)
    k = n / 1024
    P = {"warm": ["#5e4e44", "#8f7d6c", "#ab9984", "#dacab0"],
         "cool": ["#4a5260", "#727e8e", "#95a0ac", "#cbd4dc"]}[tone]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    ids, d, inside, prof = stone_cells(n, rng, (6, 3), (1.0, 0.35), 0.8, 2, 70, chip=0.6)
    # planar facets: each block gets a random tilted plane -> chunky low-poly-ish read
    m = ids.max() + 1
    gx, gy = (rng.random(m) - 0.5) * 0.9, (rng.random(m) - 0.2) * 0.9
    f1, f2, sub = voronoi(n, (10, 6), rng, 1.0, aspect=(1, 0.6))
    gx2, gy2 = (rng.random(sub.max() + 1) - 0.5) * 0.6, (rng.random(sub.max() + 1) - 0.5) * 0.6
    loc_y = label_centroid_gradient(ids, n) / n
    plane = gy[ids] * loc_y * 4 + gx2[sub] * (xx / n) * 2 + gy2[sub] * (yy / n) * 2
    plane = plane - blur(plane, 30 * k)
    strata = np.sin((yy + fbm(n, 3, rng, 3) * 80 * k) / n * 2 * np.pi * 7) * 0.5 + 0.5
    h = prof * (0.7 + plane * 0.6) + strata * 0.08 * prof + rand_per_label(ids, rng) * 0.2 * prof
    h = blur(h, 1.0 * k)
    big = fbm(n, 4, rng, 4)
    col = ramp(big * 0.6 + strata * 0.4, [(0, P[0]), (0.35, P[1]), (0.75, P[2]), (1, P[3])])
    col = shift_hsv(col, dv=(rand_per_label(ids, rng) - 0.5) * 0.12, dh=(rand_per_label(ids, rng) - 0.5) * 0.03)
    col = np.where(inside[..., None], col, hex2rgb(P[0]) * 0.9)
    # moss/grass on upward ledges
    nrm = normal_from_height(normalize(h), 10 * k)
    up = smoothstep(0.25, 0.6, (nrm[..., 1] - 0.5) * 2)
    mm = smoothstep(0.55, 0.62, up * 0.6 + fbm(n, 8, rng, 3) * 0.5)
    mc = ramp(fbm(n, 60, rng, 2), [(0, "#3f6a2a"), (1, "#8db84a")])
    col = mix(col, mc, mm * 0.9)
    col = col * (0.82 + 0.28 * smoothstep(0.2, 1, prof))[..., None]
    col, ao = finish(col, h, rng, hl=P[3], grime="#3a3030", hl_amt=0.55, grime_amt=1.0, grime_max=0.55,
                     dir_light=0.3, nstr=10.0, stroke=5)
    rough = 0.8 + big * 0.1
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=9.0)
