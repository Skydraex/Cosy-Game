"""Wood: planks (natural + painted), timber beams with chisel marks, wood trim sheet."""
import numpy as np
from texlib import *

WOODS = {
    #           dark grain     base           light          highlight
    "light": ["#a8784a", "#d9a86c", "#ecc58a", "#fbe3b4"],
    "honey": ["#6e4424", "#a8743f", "#c0894f", "#e8c48e"],
    "dark":  ["#3a2216", "#4e2f1e", "#6e4329", "#9c7050"],
    "walnut": ["#3e2416", "#5e3822", "#7a4a2b", "#a87650"],
    "grey":  ["#6b5f55", "#9a8b7c", "#b5a594", "#dcccb6"],   # weathered driftwood (docks)
}
PAINTS = {
    "teal": ["#2f7d7a", "#46a39b", "#6cc2b3", "#a8e3d2"],
    "rose": ["#b45a62", "#d47d7f", "#e7a19c", "#f8cfc5"],
    "cream": ["#c9b48a", "#e9d8ad", "#f4e8c4", "#fffaf0"],
    "sage": ["#5e7a4c", "#86a46a", "#a7c088", "#d4e6b5"],
}


def row_planks(n, rows, rng, min_len=0.35, max_len=0.9, row_jitter=0.0):
    """Horizontal plank layout. Returns labels, row index map, v (0..1 across plank)."""
    yy, xx = np.mgrid[0:n, 0:n]
    edges = np.linspace(0, n, rows + 1)
    if row_jitter:
        edges[1:-1] += (rng.random(rows - 1) - 0.5) * row_jitter * n / rows
    row = np.searchsorted(edges, yy[:, 0], side="right") - 1
    row = np.clip(row, 0, rows - 1)
    labels = np.zeros((n, n), np.int32)
    lab = 0
    allcuts = []
    for r in range(rows):
        x0 = rng.random() * n
        cuts, pos = [x0], 0.0
        while True:
            L = (min_len + rng.random() * (max_len - min_len)) * n
            if pos + L > n - min_len * n * 0.5:
                break
            pos += L
            cuts.append((x0 + pos) % n)
        cuts = np.sort(np.array(cuts))
        allcuts.append((edges[r], edges[r + 1], cuts))
        k = len(cuts)
        idx = np.searchsorted(cuts, np.arange(n), side="right") % k
        rows_mask = row == r
        labels[rows_mask] = (lab + idx)[None, :].repeat(rows_mask.sum(), 0)
        lab += k
    top = edges[row][:, None] * np.ones((1, n))
    bot = edges[row + 1][:, None] * np.ones((1, n))
    v = (yy - top) / (bot - top)
    return labels, row[:, None] * np.ones((1, n), int), v.astype(np.float32), allcuts


def nail_map(n, allcuts, inset, radius, rng):
    """Round nail heads near both ends of every plank. Returns 0..1 dome map."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    out = np.zeros((n, n), np.float32)
    for (y0, y1, cuts) in allcuts:
        for c in cuts:
            for side in (-1, 1):
                if rng.random() < 0.15:
                    continue
                cx = (c + side * inset) % n
                for fv in (0.3, 0.7):
                    cy = y0 + (y1 - y0) * fv + (rng.random() - 0.5) * 4
                    dy = (yy - cy + n / 2) % n - n / 2
                    dx = (xx - cx + n / 2) % n - n / 2
                    r = np.sqrt(dx * dx + dy * dy) / radius
                    out = np.maximum(out, np.sqrt(np.clip(1 - r * r, 0, 1)))
    return out


def grain_field(n, rng, labels, line_freq=34, knots=3, waviness=1.0):
    """Stylised grain: returns (lines 0..1 where 1 = grain stroke, knot_mask)."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    off = rand_per_label(labels, rng) * 50.0
    # slow lengthwise waviness
    w1 = (fbm(n, 3, rng, 3, aniso=(2, 1)) - 0.5) * 60 * waviness
    w2 = (fbm(n, 8, rng, 2, aniso=(1, 0.5)) - 0.5) * 14 * waviness
    y = yy + w1 + w2 + off
    knot = np.zeros((n, n), np.float32)
    for _ in range(knots):
        cy, cx = rng.random() * n, rng.random() * n
        dy = (yy - cy + n / 2) % n - n / 2
        dx = (xx - cx + n / 2) % n - n / 2
        r2 = (dx / 3.2) ** 2 + dy ** 2
        sz = 10 + rng.random() * 10
        bump = np.exp(-r2 / (2 * (sz * 2.2) ** 2))
        y = y + np.sign(dy + 1e-3) * bump * sz * 1.6
        knot = np.maximum(knot, np.clip(1.2 - np.sqrt(r2) / sz, 0, 1))
    period = n / line_freq
    ph = (y / period) % 1.0
    # thin-ish asymmetric stroke: sharp dark line fading on one side (painted grain)
    lines = np.exp(-((ph - 0.15) ** 2) / 0.006) + 0.45 * np.exp(-((ph - 0.6) ** 2) / 0.02)
    # break the lines up so they look like painted dashes, not barcode
    breakup = smoothstep(0.3, 0.6, fbm(n, 10, rng, 3, aniso=(3, 0.6)))
    lines = lines * (0.35 + 0.65 * breakup)
    return np.clip(lines, 0, 1).astype(np.float32), knot


def planks(n=1024, wood="honey", paint=None, rows=6, seed=1, gap=2.5, bevel=16.0, worn=0.15):
    rng = RNG(seed)
    pal = WOODS[wood]
    k = n / 1024.0
    gap, bevel = gap * k, bevel * k
    labels, row, v, allcuts = row_planks(n, rows, rng, min_len=0.5, max_len=1.0)
    d = edge_distance(labels)
    nails = nail_map(n, allcuts, 20 * k, 5.5 * k, rng)
    # --- height
    prof = bevel_profile(np.maximum(d - gap, 0), bevel)
    prof = np.where(d < gap, 0, prof)
    tilt = (rand_per_label(labels, rng) - 0.5) * 0.25
    bulge = rand_per_label(labels, rng) * 0.15
    lowwarp = fbm(n, 4, rng, 3) * 0.25
    lines, knot = grain_field(n, rng, labels)
    dents = 1 - smoothstep(0.62, 0.8, fbm(n, 18, rng, 3))
    h = prof * (0.75 + bulge + tilt * (v - 0.5) + lowwarp) - lines * 0.06 * prof - knot * 0.08 + dents * 0.0
    h = h - (1 - dents) * 0.04 * prof
    h = h + nails * 0.12
    h = blur(h, 0.7)
    hn = normalize(h)
    ao = ao_from_height(hn, gain=1.2)
    curv = curvature(hn, 2.5, 8)
    # --- albedo (wood)
    tone = rand_per_label(labels, rng)
    base = ramp(tone * 0.6 + 0.2, [(0, pal[1]), (0.5, pal[2]), (1, pal[1])])
    huej = (rand_per_label(labels, rng) - 0.5) * 0.03
    valj = (rand_per_label(labels, rng) - 0.5) * 0.16
    streak = fbm(n, 6, rng, 4, aniso=(5, 0.4))
    base = shift_hsv(base, dh=huej, dv=valj + (streak - 0.5) * 0.14)
    cool = (rand_per_label(labels, rng) < 0.2).astype(np.float32) * (1.0 if wood in ("honey", "light") else 0.0)
    drift = ramp(tone * 0.6 + 0.2, [(0, "#8a7a66"), (0.5, "#9c8b76"), (1, "#8a7a66")])
    base = mix(base, drift, cool * 0.55)
    dark = hex2rgb(pal[0])
    col = mix(base, np.broadcast_to(dark, base.shape), lines * 0.38)
    ring = np.exp(-((knot - 0.45) ** 2) / 0.004)
    col = mix(col, np.broadcast_to(dark, base.shape), np.clip(ring * 0.5 + smoothstep(0.75, 1.0, knot) * 0.45, 0, 1))
    col = mix(col, np.broadcast_to(hex2rgb(pal[2]) * 1.05, base.shape), smoothstep(0.5, 0.7, knot) * (1 - smoothstep(0.75, 1.0, knot)) * 0.5)
    # across-plank painted gradient: light upper edge, darker lower edge (stylised top light)
    col = col * (1.06 - 0.12 * v[..., None])
    # foot/sun wear: lighter, slightly desaturated plank centres
    centre = smoothstep(gap + bevel, gap + bevel * 3, d) * smoothstep(0.35, 0.75, fbm(n, 4, rng, 3))
    col = mix(col, shift_hsv(col, smul=0.85, vmul=1.1), centre * (0.6 if wood != "dark" else 0.2))
    wood_col = col
    rough = 0.72 + lines * 0.1 - curv.clip(0, 1) * 0.12
    if paint:
        pp = PAINTS[paint]
        ptone = rand_per_label(labels, rng)
        pcol = ramp(0.35 + ptone * 0.3, [(0, pp[1]), (0.5, pp[2]), (1, pp[1])])
        strokes = fbm(n, 20, rng, 3, aniso=(4, 0.5))
        pcol = shift_hsv(pcol, dv=(strokes - 0.5) * 0.06 + (rand_per_label(labels, rng) - 0.5) * 0.06)
        pcol = mix(pcol, np.broadcast_to(hex2rgb(pp[0]), pcol.shape), lines * 0.18)  # grain ghosting through paint
        pcol = pcol * (1.05 - 0.1 * v[..., None])
        # chipped paint: near edges + noise
        wear_n = fbm(n, 14, rng, 4)
        edge_near = 1 - smoothstep(gap, gap + bevel * 1.3, d)
        chip = smoothstep(0.62, 0.66, wear_n * 0.7 + edge_near * 0.55 * worn + (fbm(n, 5, rng, 2) - 0.5) * 0.2)
        col = mix(pcol, wood_col, chip)
        # paint rim (slightly darker line around chips = paint thickness)
        rim = np.clip(smoothstep(0.45, 0.55, wear_n * 0.7 + edge_near * 0.55 * worn) - chip, 0, 1)
        col = col * (1 - rim[..., None] * 0.18)
        h = h + (1 - chip) * 0.03
        rough = np.where(chip > 0.5, rough, 0.55 + strokes * 0.1)
        hl = hex2rgb(pp[3])
    else:
        hl = hex2rgb(pal[3])
    # crisp edge highlight on convex edges, warm grime in crevices
    edge = smoothstep(0.08, 0.5, curv)
    col = mix(col, np.broadcast_to(hl, col.shape), edge * 0.55)
    grime = 1 - ao
    col = mix(col, np.broadcast_to(hex2rgb("#4e2f1e") if not paint else hex2rgb(PAINTS[paint][0]) * 0.6, col.shape), np.clip(grime * 1.1, 0, 0.6))
    # soft recessed seams: 6-10 px warm-brown gradient instead of an ink line
    seam = 1 - smoothstep(0, gap + 8 * k, d)
    col = mix(col, np.broadcast_to(hex2rgb("#6a5068"), col.shape), seam * 0.4)  # AD: warm-violet soft groove
    # crisp lighter highlight along the top edge of each plank (2-4 px)
    topedge = (1 - smoothstep(gap + 1 * k, gap + 4 * k, d)) * (d >= gap) * (v < 0.3)
    col = mix(col, np.broadcast_to(hl * 1.0, col.shape), topedge * 0.55)
    nrm = normal_from_height(normalize(h), 5.0 * k)
    up = (nrm[..., 1] - 0.5) * 2
    col = col * (1 + np.clip(up, -1, 1)[..., None] * 0.22)
    col = mix(col, np.broadcast_to(hex2rgb("#5e4450"), col.shape), (d < gap * 0.6).astype(np.float32) * 0.6)
    nailc = ramp(nails, [(0, "#4a4440"), (0.6, "#6d665f"), (1, "#c9c2b5")])
    col = mix(col, nailc, smoothstep(0.02, 0.15, nails))
    rough = np.where(nails > 0.05, 0.45, rough)
    col = col * brush_texture(n, rng, 30, (4, 1), 0.04)[..., None]
    col = painterly(col, rng, 0.8, 4 * k)
    col = soften(col, n, 0.5, 6)
    col = grade(col, sat=1.05, contrast=1.0)
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=4.0)


def beam(n=1024, wood="dark", seed=3):
    """AD: darker/cooler than planks (walnut -> dark beam), broad adze facets, 2-3 soft checks."""
    """Single big hand-hewn timber face filling the tile (tiles along X): chisel facets, deep checks (cracks)."""
    rng = RNG(seed)
    pal = WOODS[wood]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    labels = np.zeros((n, n), np.int32)
    # adze facets: voronoi strongly stretched along X, scooped
    f1, f2, ids = voronoi(n, (7, 5), rng, 0.8, aspect=(1.0, 0.45))
    cell = n / 6.0
    scoop = np.clip(f1 / cell, 0, 1) ** 2
    facet = blur(1 - scoop, 3 * n / 1024)  # broad shallow adze scallops, centres high/lighter
    # checks: a few long dark cracks along the grain
    cracks = np.zeros((n, n), np.float32)
    for _ in range(3):
        cy = rng.random() * n
        wob = (fbm(n, 4, rng, 3, aniso=(1, 1)) - 0.5) * 40
        dy = np.abs(((yy - cy - wob) + n / 2) % n - n / 2)
        along = smoothstep(0.35, 0.65, fbm(n, 3, rng, 2, aniso=(0.5, 1)))
        w = (3.0 + 5 * along) * n / 1024
        cracks = np.maximum(cracks, np.clip(1 - dy / w, 0, 1) * along)
    lines, knot = grain_field(n, rng, labels, line_freq=14, knots=2, waviness=1.5)
    lines = lines * 0.7
    cracks = blur(cracks, 2 * n / 1024)
    h = 0.6 + facet * 0.5 - lines * 0.04 - cracks * 0.5 - knot * 0.06 + fbm(n, 3, rng, 3) * 0.12
    h = blur(h, 0.8)
    hn = normalize(h)
    ao = ao_from_height(hn, gain=1.4)
    curv = curvature(hn, 3, 8)
    tone = fbm(n, 5, rng, 4, aniso=(4, 0.5))
    col = ramp(tone, [(0, pal[1]), (0.55, pal[2]), (1, pal[1])])
    col = shift_hsv(col, dv=(facet - 0.5) * 0.22 + (rand_per_label(ids, rng) - 0.5) * 0.1)
    col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), lines * 0.4)
    col = mix(col, np.broadcast_to(hex2rgb("#3a2418"), col.shape), np.clip(cracks * 1.0, 0, 0.6))
    col = col * (0.9 + 0.2 * facet)[..., None]
    col = mix(col, np.broadcast_to(hex2rgb(pal[3]), col.shape), smoothstep(0.1, 0.5, curv) * 0.5)
    col = mix(col, np.broadcast_to(hex2rgb("#2c180e"), col.shape), np.clip((1 - ao) * 1.2, 0, 0.7))
    col = painterly(col, rng, 0.9, 5)
    col = soften(col, n, 0.5, 6)
    col = grade(col, sat=1.0, contrast=1.0)
    col = shift_hsv(col, smul=0.88, vmul=0.8)
    rough = 0.78 + lines * 0.08 + cracks * 0.1
    return dict(albedo=col, height=h, rough=np.clip(rough, 0, 1), ao=ao, nstr=5.0)


def wood_trim(n=2048, seed=11):
    """Trim sheet, horizontal strips (top -> bottom, in fractions of the sheet height):
       0.000-0.250 wide plank honey (one board, rounded edges)
       0.250-0.375 beam face dark (chisel facets)
       0.375-0.500 rounded moulding (half-round) light
       0.500-0.5625 thin batten honey
       0.5625-0.625 thin batten dark
       0.625-0.750 carved scallop trim (painted cream)  — eaves / bargeboards
       0.750-0.875 painted teal board with chipped edges
       0.875-1.000 rope-twist moulding honey
    Strips tile horizontally (U)."""
    rng = RNG(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    bands = [(0.0, 0.25, "plank", "honey"), (0.25, 0.375, "beam", "dark"), (0.375, 0.5, "round", "light"),
             (0.5, 0.5625, "plank", "honey"), (0.5625, 0.625, "plank", "dark"), (0.625, 0.75, "scallop", "cream"),
             (0.75, 0.875, "painted", "teal"), (0.875, 1.0, "twist", "honey")]
    H = np.zeros((n, n), np.float32)
    COL = np.zeros((n, n, 3), np.float32)
    R = np.zeros((n, n), np.float32)
    lines, knot = grain_field(n, rng, np.zeros((n, n), np.int32), line_freq=70, knots=5)
    streak = fbm(n, 8, rng, 4, aniso=(6, 0.4))
    for (a, b, kind, w) in bands:
        y0, y1 = a * n, b * n
        m = (yy >= y0) & (yy < y1)
        v = (yy - y0) / (y1 - y0)
        dist_edge = np.minimum(yy - y0, y1 - 1 - yy)
        if kind in ("plank", "beam", "painted"):
            prof = bevel_profile(np.maximum(dist_edge - 2, 0), 18)
        elif kind == "round":
            prof = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1))
        elif kind == "scallop":
            per = (y1 - y0) * 0.9
            cx = (xx % per) / per - 0.5
            edge_y = 0.55 + 0.35 * np.sqrt(np.clip(1 - (2 * cx) ** 2, 0, 1))  # scallop bottom edge
            inside = v < edge_y
            prof = np.where(inside, bevel_profile(np.minimum(dist_edge, (edge_y - v) * (y1 - y0)), 14), 0)
        elif kind == "twist":
            per = (y1 - y0) * 0.8
            ph = ((xx + v * per * 0.8) % per) / per
            groove = np.sin(ph * np.pi) ** 0.7
            prof = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)) * (0.35 + 0.65 * groove)
        pal = WOODS.get(w, WOODS["honey"])
        tone = streak
        col = ramp(tone, [(0, pal[1]), (0.55, pal[2]), (1, pal[1])])
        col = mix(col, np.broadcast_to(hex2rgb(pal[0]), col.shape), lines * 0.4)
        rr = 0.72 + lines * 0.08
        if kind in ("scallop", "painted"):
            pp = PAINTS[w]
            pcol = ramp(fbm(n, 12, rng, 3, aniso=(3, 0.6)) * 0.5 + 0.25, [(0, pp[1]), (0.5, pp[2]), (1, pp[1])])
            wear = smoothstep(0.58, 0.62, fbm(n, 14, rng, 4) * 0.75 + (1 - smoothstep(0, 22, dist_edge)) * 0.45)
            if kind == "scallop":
                wear = wear * 0.4
            col = mix(pcol, ramp(tone, [(0, WOODS["honey"][1]), (1, WOODS["honey"][2])]), wear)
            rr = np.where(wear > 0.5, rr, 0.55)
            prof = prof + (1 - wear) * 0.02
        col = col * (1.05 - 0.1 * v[..., None])
        H = np.where(m, prof * (0.8 + (0.2 if kind == "beam" else 0) * fbm(n, 6, rng, 2)) - lines * 0.04 * prof, H)
        COL = np.where(m[..., None], col, COL)
        R = np.where(m, rr, R)
    H = blur(H, 0.8)
    hn = normalize(H)
    ao = ao_from_height(hn, gain=1.2)
    curv = curvature(hn, 2.5, 8)
    COL = mix(COL, np.broadcast_to(hex2rgb("#fbe3b4"), COL.shape), smoothstep(0.1, 0.5, curv) * 0.45)
    COL = mix(COL, np.broadcast_to(hex2rgb("#3a2216"), COL.shape), np.clip((1 - ao) * 1.3, 0, 0.75))
    COL = painterly(COL, rng, 0.7, 4)
    COL = soften(COL, n, 0.5, 6)
    COL = grade(COL, sat=1.05, contrast=1.0)
    return dict(albedo=COL, height=H, rough=np.clip(R, 0, 1), ao=ao, nstr=6.0)
