"""Hearthvale materials — core tileable procedural texture toolkit (numpy/scipy/Pillow).

Everything here is PERIODIC: every map wraps seamlessly at the image border, so all outputs tile.
Convention: images are float32 arrays, shape (H, W) for scalar maps or (H, W, 3) for colour, values 0..1.
Height maps are in "pixels-ish" units scaled by `normal_from_height(strength)`.

Normals are OpenGL (Y+ / green-up), which is what Godot and Blender expect.
"""
import numpy as np
from scipy import ndimage
from PIL import Image
import os

RNG = np.random.default_rng
NORMAL_SCALE = 0.7  # library-wide: normals stay subtle


# --------------------------------------------------------------------------------------------- noise
def value_noise(n, freq, rng, order=3):
    """Smooth periodic noise, `freq` cells across (int, or (fy, fx) tuple for anisotropic). Range ~0..1."""
    fy, fx = (freq, freq) if np.isscalar(freq) else freq
    fy, fx = max(1, int(fy)), max(1, int(fx))
    g = rng.random((fy, fx)).astype(np.float32)
    out = ndimage.zoom(g, (n / fy, n / fx), order=order, mode="grid-wrap", grid_mode=True)
    out = out[:n, :n]
    return out


def fbm(n, freq, rng, octaves=4, gain=0.5, lac=2, aniso=(1, 1)):
    """Fractal periodic noise normalised to 0..1. aniso=(ky,kx) multiplies frequency per axis (grain/strokes)."""
    acc = np.zeros((n, n), np.float32)
    amp, tot, f = 1.0, 0.0, freq
    for _ in range(octaves):
        fy, fx = int(round(f * aniso[0])), int(round(f * aniso[1]))
        if max(fy, fx) > n // 2:
            break
        acc += amp * value_noise(n, (fy, fx), rng)
        tot += amp
        amp *= gain
        f *= lac
    acc /= tot
    return normalize(acc)


def normalize(a, lo=None, hi=None):
    lo = a.min() if lo is None else lo
    hi = a.max() if hi is None else hi
    return ((a - lo) / max(1e-6, hi - lo)).astype(np.float32)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def warp(img, dx, dy):
    """Periodic domain warp: sample img at (y+dy, x+dx) (pixel offsets), bilinear, wrapping."""
    n = img.shape[0]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    coords = [yy + dy, xx + dx]
    if img.ndim == 2:
        return ndimage.map_coordinates(img, coords, order=1, mode="grid-wrap")
    return np.stack([ndimage.map_coordinates(img[..., c], coords, order=1, mode="grid-wrap")
                     for c in range(img.shape[2])], -1)


def blur(a, s):
    if s <= 0:
        return a
    if a.ndim == 3:
        return np.stack([ndimage.gaussian_filter(a[..., c], s, mode="wrap") for c in range(a.shape[2])], -1)
    return ndimage.gaussian_filter(a, s, mode="wrap")


def blur_aniso(a, sy, sx):
    if a.ndim == 3:
        return np.stack([ndimage.gaussian_filter(a[..., c], (sy, sx), mode="wrap") for c in range(a.shape[2])], -1)
    return ndimage.gaussian_filter(a, (sy, sx), mode="wrap")


# --------------------------------------------------------------------------------------------- voronoi
def voronoi(n, cells, rng, jitter=0.85, aspect=(1.0, 1.0), relax=0):
    """Periodic voronoi with `cells` x `cells` sites (or (cy, cx)). Returns (F1, F2, id) with F in pixels.
    aspect scales distances (e.g. (1.6,1) = cells stretched horizontally)."""
    cy, cx = (cells, cells) if np.isscalar(cells) else cells
    pts_y = (np.arange(cy)[:, None] + 0.5 + (rng.random((cy, cx)) - 0.5) * jitter)
    pts_x = (np.arange(cx)[None, :] + 0.5 + (rng.random((cy, cx)) - 0.5) * jitter)
    for _ in range(relax):
        pass
    sy, sx = n / cy, n / cx
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    gy = (yy / sy).astype(int)
    gx = (xx / sx).astype(int)
    f1 = np.full((n, n), 1e9, np.float32)
    f2 = np.full((n, n), 1e9, np.float32)
    ids = np.zeros((n, n), np.int32)
    # stretched metrics need a wider neighbour search or cells get cut off (visible seams)
    ry = int(min(4, 1 + np.ceil(max(0.0, (sx * aspect[1]) / (sy * aspect[0]) - 1))))
    rx = int(min(4, 1 + np.ceil(max(0.0, (sy * aspect[0]) / (sx * aspect[1]) - 1))))
    for oy in range(-ry, ry + 1):
        for ox in range(-rx, rx + 1):
            ny_ = gy + oy
            nx_ = gx + ox
            wy, wx = ny_ % cy, nx_ % cx
            py = (pts_y[wy, wx] + (ny_ - wy)) * sy
            px = (pts_x[wy, wx] + (nx_ - wx)) * sx
            d = np.sqrt(((py - yy) * aspect[0]) ** 2 + ((px - xx) * aspect[1]) ** 2)
            cid = wy * cx + wx
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            ids = np.where(closer, cid, ids)
            f1 = np.where(closer, d, f1)
    return f1, f2, ids


def edge_distance(labels, pad=96, max_d=None):
    """Distance (px) from each pixel to the nearest pixel of a different label, periodic."""
    n = labels.shape[0]
    p = np.pad(labels, pad, mode="wrap")
    b = np.zeros_like(p, bool)
    b[:-1, :] |= p[:-1, :] != p[1:, :]
    b[1:, :] |= p[:-1, :] != p[1:, :]
    b[:, :-1] |= p[:, :-1] != p[:, 1:]
    b[:, 1:] |= p[:, :-1] != p[:, 1:]
    d = ndimage.distance_transform_edt(~b)
    d = d[pad:pad + n, pad:pad + n].astype(np.float32)
    return d if max_d is None else np.minimum(d, max_d)


def per_label(labels, values):
    """Map label ids to per-label values (values array indexed by id, wraps if short)."""
    return values[labels % len(values)]


def rand_per_label(labels, rng, k=1):
    m = int(labels.max()) + 1
    v = rng.random((m, k)).astype(np.float32) if k > 1 else rng.random(m).astype(np.float32)
    return v[labels]


def label_centroid_gradient(labels, n):
    """Per-pixel vertical position within its element (0 top .. 1 bottom), computed from label bbox. Periodic-safe
    approximation: uses local (y - mean_y) with wrapped coordinates around the label's first pixel."""
    yy = np.mgrid[0:n, 0:n][0].astype(np.float32)
    m = labels.max() + 1
    # circular mean of y per label
    ang = yy / n * 2 * np.pi
    s = ndimage.sum(np.sin(ang), labels, np.arange(m))
    c = ndimage.sum(np.cos(ang), labels, np.arange(m))
    mean_y = (np.arctan2(s, c) % (2 * np.pi)) / (2 * np.pi) * n
    dy = yy - mean_y[labels]
    dy = (dy + n / 2) % n - n / 2
    return dy


# --------------------------------------------------------------------------------------------- shape helpers
def bevel_profile(dist, width, round_=True):
    """Height 0 at the element edge rising to 1 at `width` px inside. Rounded (pillowy) by default."""
    t = np.clip(dist / max(1e-3, width), 0, 1)
    return np.sqrt(1 - (1 - t) ** 2) if round_ else smoothstep(0, 1, t)


def normal_from_height(h, strength=1.0):
    """OpenGL tangent-space normal map (Y+) from a periodic height map. Returns (n,n,3) 0..1."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy_up = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 0.5 * strength  # row-1 is "up" in texture space
    nz = np.ones_like(h)
    nrm = np.stack([-dx, -dy_up, nz], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    return nrm * 0.5 + 0.5


def ao_from_height(h, radii=(2, 6, 16, 40), weights=(0.35, 0.3, 0.2, 0.15), gain=1.0):
    """Cavity AO: how far below the local average each pixel sits, over several radii. h ~ 0..1 range."""
    occ = np.zeros_like(h)
    for r, w in zip(radii, weights):
        d = blur(h, r) - h
        occ += w * np.clip(d * gain * (8.0 / max(1.0, r ** 0.5)), 0, 1)
    return np.clip(1 - occ, 0, 1)


def curvature(h, r=2.0, gain=6.0):
    """Signed curvature: >0 on convex edges (highlight), <0 in creases."""
    return np.clip((h - blur(h, r)) * gain, -1, 1)


# --------------------------------------------------------------------------------------------- colour
def hex2rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def ramp(t, stops):
    """Colour ramp: stops = [(pos, '#hex'), ...] -> (n,n,3)."""
    pos = np.array([s[0] for s in stops], np.float32)
    cols = np.array([hex2rgb(s[1]) if isinstance(s[1], str) else s[1] for s in stops], np.float32)
    out = np.empty(t.shape + (3,), np.float32)
    for c in range(3):
        out[..., c] = np.interp(t, pos, cols[:, c])
    return out


def rgb2hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.max(rgb, -1); mn = np.min(rgb, -1); d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.where(m, d, 1), 0)
    gc = np.where(m, (mx - g) / np.where(m, d, 1), 0)
    bc = np.where(m, (mx - b) / np.where(m, d, 1), 0)
    h = np.where(r == mx, bc - gc, np.where(g == mx, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    h = np.where(m, h, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return np.stack([h, s, mx], -1)


def hsv2rgb(hsv):
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    out = np.empty(hsv.shape, np.float32)
    for c, k in enumerate((5.0, 3.0, 1.0)):  # standard closed form: v - v*s*max(0, min(k', 4-k', 1))
        kk = (k + h * 6.0) % 6.0
        out[..., c] = v - v * s * np.clip(np.minimum(kk, 4.0 - kk), 0.0, 1.0)
    return out


def shift_hsv(rgb, dh=0.0, ds=0.0, dv=0.0, smul=1.0, vmul=1.0):
    """dh/ds/dv may be scalars or (n,n) maps."""
    hsv = rgb2hsv(np.clip(rgb, 0, 1))
    hsv[..., 0] = (hsv[..., 0] + dh) % 1.0
    hsv[..., 1] = np.clip(hsv[..., 1] * smul + ds, 0, 1)
    hsv[..., 2] = np.clip(hsv[..., 2] * vmul + dv, 0, 1)
    return hsv2rgb(hsv)


def mix(a, b, t):
    t = t[..., None] if (np.ndim(t) == 2 and a.ndim == 3) else t
    return a * (1 - t) + b * t


def lerp_col(c, t):
    return c


def painterly(rgb, rng, strength=1.0, stroke=6):
    """Soft hand-painted feel: smear colour along random short directional strokes (domain warp by smooth noise),
    then a gentle edge-preserving smoothing. Keeps big shapes, kills photo noise."""
    n = rgb.shape[0]
    a = fbm(n, 8, rng, 3) * 2 * np.pi
    mag = fbm(n, 16, rng, 2) * stroke * strength
    out = warp(rgb, np.sin(a) * mag, np.cos(a) * mag)
    # mild edge-preserving: blend toward a small blur where local contrast is low
    b = blur(out, 1.2)
    diff = np.abs(out - b).sum(-1, keepdims=True)
    k = np.clip(1 - diff * 12, 0, 1) * 0.6 * strength
    return out * (1 - k) + b * k


def brush_texture(n, rng, freq=24, aniso=(1, 3), strength=0.06):
    """Faint visible brush-stroke value modulation (multiplicative ~1 +/- strength)."""
    s = fbm(n, freq, rng, 3, aniso=aniso)
    return 1 + (s - 0.5) * 2 * strength


def grade(rgb, sat=1.0, contrast=1.0, lift=0.0, warm=0.0):
    """Final colour grade: saturation, contrast around mid, lift, warm/cool shift."""
    lum = (rgb * np.array([0.3, 0.59, 0.11], np.float32)).sum(-1, keepdims=True)
    out = lum + (rgb - lum) * sat
    out = (out - 0.5) * contrast + 0.5 + lift
    out = out + np.array([warm, warm * 0.4, -warm], np.float32)
    return np.clip(out, 0, 1)


# --------------------------------------------------------------------------------------------- io
def to8(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


def save_set(outdir, name, albedo, height, normal_strength=4.0, rough=None, ao=None, extra=None, size=None,
             normal=None):
    """Write <name>_albedo.png (sRGB), _normal.png (OpenGL), _rough.png, _ao.png (+ _height.png) into outdir."""
    os.makedirs(outdir, exist_ok=True)
    k_ = height.shape[0] / 1024.0
    nrm = normal if normal is not None else normal_from_height(blur(height, 1.6 * k_), normal_strength * NORMAL_SCALE)
    if ao is None:
        ao = ao_from_height(normalize(height))
    if rough is None:
        rough = np.full(height.shape, 0.8, np.float32)
    albedo = np.clip(albedo, 35 / 255, 235 / 255)  # style guide: albedo stays within sRGB 35..235
    maps = {"albedo": to8(albedo), "normal": to8(nrm), "rough": to8(rough), "ao": to8(ao),
            "height": to8(normalize(height))}
    if extra:
        maps.update({k: to8(v) for k, v in extra.items()})
    for k, v in maps.items():
        im = Image.fromarray(v)
        if size and size != v.shape[0]:
            im = im.resize((size, size), Image.LANCZOS)
        im.save(os.path.join(outdir, f"{name}_{k}.png"), optimize=True)
    return maps


# --------------------------------------------------------------------------------------------- shared finishing
SOFT = dict(detail=0.55, detail_r=5.0, hl_blur=2.0, grime_scale=0.7, grime_lift=0.35)


def soften(col, n, detail=0.55, r=5.0):
    """Cozy pass: keep broad painted value shapes, damp micro-contrast (detail above ~r px scaled by `detail`)."""
    k = n / 1024.0
    base = blur(col, r * k)
    return base + (col - base) * detail


def finish(col, h, rng, hl="#fff1d0", grime="#3a2418", nstr=5.0, hl_amt=0.5, grime_amt=1.2, grime_max=0.7,
           dir_light=0.2, paint=0.8, stroke=4.0, sat=1.08, contrast=1.04, brush=0.04, ao_gain=1.2, curv_r=2.5,
           detail=None):
    """Stylised hand-painted finishing pass shared by every set:
    crisp highlight on convex edges, warm grime in crevices, painted top-light (faces tilted toward texture-up
    are lighter), brush strokes, painterly smear, grade. Returns (albedo, ao)."""
    n = h.shape[0]
    k = n / 1024.0
    hn = normalize(h)
    ao = ao_from_height(hn, gain=ao_gain)
    curv = curvature(hn, curv_r * k, 8)
    edge_hl = blur(smoothstep(0.05, 0.6, curv), SOFT["hl_blur"] * k)  # soft, not crisp
    col = mix(col, np.broadcast_to(hex2rgb(hl), col.shape), edge_hl * hl_amt * 0.8)
    gcol = hex2rgb(grime) * (1 - SOFT["grime_lift"]) + col.reshape(-1, 3).mean(0) * SOFT["grime_lift"]
    col = mix(col, np.broadcast_to(gcol, col.shape), np.clip((1 - ao) * grime_amt * SOFT["grime_scale"], 0, grime_max * 0.8))
    if dir_light:
        nrm = normal_from_height(hn, nstr * k)
        up = (nrm[..., 1] - 0.5) * 2
        col = col * (1 + np.clip(up * 1.4, -1, 1)[..., None] * dir_light)
    if brush:
        col = col * brush_texture(n, rng, 18, (1, 1), brush)[..., None]
    if paint:
        col = painterly(col, rng, paint, stroke * k)
    col = soften(col, n, SOFT["detail"] if detail is None else detail, SOFT["detail_r"])
    col = grade(col, sat=sat, contrast=contrast * 0.97, lift=0.01)
    return col, ao


def neutral(col, sat=0.3, mean=0.8):
    """Tint-ready variant: remove the overall hue, keep painted value + a little hue variation."""
    m = col.reshape(-1, 3).mean(0)
    out = col / np.maximum(m, 1e-3) * mean
    lum = (out * np.array([0.3, 0.59, 0.11], np.float32)).sum(-1, keepdims=True)
    out = lum + (out - lum) * sat
    return np.clip(out, 0, 1)
