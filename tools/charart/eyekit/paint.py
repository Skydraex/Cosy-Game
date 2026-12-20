"""Eye & Face kit textures (procedural, original). Run with system python3 (numpy + PIL):
    python3 tools/charart/eyekit/paint.py
Writes into assets/custom/characters/v2/kits/eyes/textures and kits/face/textures.
All maps are soft-edged (STYLE_GUIDE §0: soft wins over busy) and sRGB albedo stays inside 35..235 except the
pure-white catch-light / near-black pupil which are tiny accents.
"""
import os
import numpy as np
from PIL import Image, ImageFilter

ROOT = "/home/claude/hearthvale/assets/custom/characters/v2/kits"
EYE_T = ROOT + "/eyes/textures"
FACE_T = ROOT + "/face/textures"

# iris colour slots: (limbal/outer, mid, inner-ring light) sRGB hex. Own palette, warm and saturated, never grey-black.
IRIS = {
    "brown": ("#3A2216", "#7A4A26", "#C88A4A"),
    "hazel": ("#3B3118", "#7C6A2E", "#C9A24E"),
    "green": ("#183A26", "#3F8A4E", "#9CCB6A"),
    "blue":  ("#1A2C5A", "#3D72B8", "#8EC4EE"),
    "grey":  ("#2E3644", "#6E7E94", "#B8C6D6"),
    "amber": ("#4A2A0E", "#B8701E", "#F2B850"),
}


def hexf(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def save(arr, path, mode=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = np.clip(arr * 255 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a, mode).save(path)


def polar(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x = (x + 0.5) / n * 2 - 1
    y = 1 - (y + 0.5) / n * 2
    return np.sqrt(x * x + y * y), np.arctan2(y, x), x, y


def iris_masks(n=512, seed=7):
    """Returns value (0..1 detail), inner-ring mask, pupil mask, limbal mask; iris edge at r=1 (texture covers r<=1.08)."""
    rng = np.random.default_rng(seed)
    r, th, x, y = polar(n)
    r = r * 1.08
    # radial streaks: a sum of angular waves, stretched radially -> fibres from the pupil out to the limbus
    streak = np.zeros_like(r)
    for k in range(9):
        f = rng.integers(18, 70)
        ph = rng.uniform(0, 2 * np.pi)
        wob = rng.uniform(0.5, 2.5)
        streak += np.sin(th * f + ph + np.sin(r * wob * 6) * 0.4) * rng.uniform(0.4, 1.0)
    streak = streak / 9
    streak = np.tanh(streak * 2.2)                                  # soft-ish fibres
    pupil = 1 - sstep(0.37, 0.43, r)                               # soft pupil edge
    inner = np.exp(-((r - 0.55) / 0.12) ** 2)                       # lighter inner ring (round the pupil)
    limbal = sstep(0.82, 1.0, r)                                   # dark limbal ring
    collar = np.exp(-((r - 0.62) / 0.035) ** 2)                     # faint collarette
    val = 0.62 + 0.10 * streak * sstep(0.33, 0.45, r) * (1 - 0.6 * limbal) - 0.08 * collar
    val = val * (1 - 0.42 * limbal) + 0.22 * inner
    val += 0.12 * sstep(0.1, -0.7, y) * sstep(0.4, 0.6, r) * (1 - limbal)   # brighter lower crescent
    # gentle top darkening (reads like the lid shadow even in flat viewers)
    val *= 1 - 0.10 * sstep(0.0, 0.9, y)
    return np.clip(val, 0, 1), np.clip(inner, 0, 1), pupil, limbal, r


def paint_iris(n=512):
    val, inner, pupil, limbal, r = iris_masks(n)
    # mask texture for the Godot tint shader: R = value detail, G = inner ring, B = pupil, A = iris coverage
    cover = 1 - sstep(0.985, 1.04, r)
    mask = np.stack([val, inner, pupil, cover], -1)
    save(mask, EYE_T + "/iris_mask.png", "RGBA")
    for name, (c0, c1, c2) in IRIS.items():
        c0, c1, c2 = hexf(c0), hexf(c1), hexf(c2)
        t = np.clip(val, 0, 1)[..., None]
        col = np.where(t < 0.55, c0 + (c1 - c0) * (t / 0.55), c1 + (c2 - c1) * ((t - 0.55) / 0.45).clip(0, 1))
        col = col * (1 - 0.15 * limbal[..., None]) + (c2 - col) * (0.35 * inner[..., None])
        pc = np.array([0.06, 0.045, 0.05], np.float32)
        col = col * (1 - pupil[..., None]) + pc * pupil[..., None]
        # outside the iris: sclera colour so bilinear filtering never shows a seam
        scl = hexf("#F3ECE4")
        col = col * cover[..., None] + scl * (1 - cover[..., None])
        save(col, EYE_T + f"/iris_{name}.png", "RGB")


def paint_sclera(n=256):
    """Sclera: warm off-white with soft pink-lavender corner shading (U = horizontal angle, V = vertical)."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    u = (x + 0.5) / n * 2 - 1
    v = 1 - (y + 0.5) / n * 2
    base = hexf("#F3ECE4")
    corner = hexf("#D2A4AC")
    top = hexf("#A9A2CC")
    w = sstep(0.25, 0.85, np.abs(u))[..., None] * 0.7
    wt = sstep(0.0, 0.7, v)[..., None] * 0.45
    col = base * (1 - w) + corner * w
    col = col * (1 - wt) + top * wt
    save(col, EYE_T + "/sclera.png", "RGB")


def paint_catchlights(n=128):
    """Two soft catch-light decals (white, alpha): a big rounded-square one and a small round one."""
    r, th, x, y = polar(n)
    sq = np.maximum(np.abs(x) ** 3 + np.abs(y) ** 3, 0) ** (1 / 3)
    big = 1 - sstep(0.62, 0.92, sq)
    small = 1 - sstep(0.55, 0.95, r)
    for nm, a in (("catchlight_big", big), ("catchlight_small", small)):
        img = np.stack([np.ones_like(a), np.ones_like(a), np.ones_like(a), a], -1)
        save(img, EYE_T + f"/{nm}.png", "RGBA")


def paint_liner(w=512, h=64):
    """Upper lash-line (liner) strip. U along the lid (inner->outer), V across (0 = lid margin, 1 = top edge).
    Soft top edge, dense core at the margin. Colour = dark warm brown-black, alpha carries the shape."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (x + 0.5) / w
    v = 1 - (y + 0.5) / h
    a = (1 - sstep(0.62, 1.0, v)) * sstep(0.0, 0.12, u)
    a = np.clip(a * 1.15, 0, 1)
    col = np.stack([np.full_like(a, 0.17), np.full_like(a, 0.114), np.full_like(a, 0.11), a], -1)
    save(col, EYE_T + "/liner.png", "RGBA")


def lash_strands(w, h, n, seed, curl=0.18, thick=0.012, length=(0.6, 1.0), cluster=False):
    """Alpha of tapered, slightly curling strands rooted along v=0 (bottom), tips towards v=1."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (x + 0.5) / w
    v = 1 - (y + 0.5) / h
    a = np.zeros_like(u)
    for i in range(n):
        u0 = (i + rng.uniform(0.2, 0.8)) / n
        L = rng.uniform(*length)
        tilt = rng.uniform(0.02, 0.10) + curl * 0.3
        t = np.clip(v / L, 0, 1)
        cx = u0 + tilt * t + curl * t * t * 0.5
        wid = thick * (1 - t) ** 0.9 + 0.0015
        s = np.exp(-((u - cx) / wid) ** 2) * (v <= L) * (1 - sstep(0.85, 1.0, t))
        a = np.maximum(a, s)
    return a


def paint_lashes():
    a = lash_strands(512, 128, 30, 11, curl=0.22, thick=0.022, length=(0.55, 1.0))
    a = np.maximum(a, lash_strands(512, 128, 22, 12, curl=0.18, thick=0.016, length=(0.4, 0.8)))
    a = np.clip(a * 1.4, 0, 1)
    img = np.stack([np.full_like(a, 0.09), np.full_like(a, 0.06), np.full_like(a, 0.06), a], -1)
    save(img, EYE_T + "/lash_cards.png", "RGBA")
    b = lash_strands(512, 64, 26, 5, curl=0.05, thick=0.008, length=(0.35, 0.9)) * 0.75
    img = np.stack([np.full_like(b, 0.12), np.full_like(b, 0.08), np.full_like(b, 0.08), b], -1)
    save(img, EYE_T + "/lash_lower.png", "RGBA")


def paint_lid_shadow(w=256, h=64):
    """Soft shadow card under the upper lid (multiplied over the eyeball): dark at the margin (v=1), fading down."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (x + 0.5) / w
    v = 1 - (y + 0.5) / h
    a = sstep(0.0, 1.0, v) ** 1.6 * sstep(0.0, 0.12, u) * (1 - sstep(0.88, 1.0, u)) * 0.55
    col = np.stack([np.full_like(a, 0.30), np.full_like(a, 0.22), np.full_like(a, 0.34), a], -1)
    save(col, EYE_T + "/lid_shadow.png", "RGBA")


def paint_brow(w=512, h=128):
    """Tapered brow: U inner(0)->tail(1), V bottom(0)->top(1). Thick rounded inner end, arched taper to a fine tail,
    soft hair-stroke edge. Greyscale (multiply by the hair colour); alpha = shape."""
    rng = np.random.default_rng(3)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (x + 0.5) / w
    v = 1 - (y + 0.5) / h
    half = 0.40 * (1 - u) ** 0.75 + 0.07          # half-thickness in V units (strip is 0..1, centre 0.5)
    centre = 0.5
    d = np.abs(v - centre) / half
    body = 1 - sstep(0.55, 1.0, d)
    body *= sstep(0.0, 0.06, u) * (1 - sstep(0.93, 1.0, u))
    # hair strokes: short slanted strands (inner end more vertical, tail along the brow)
    strokes = np.zeros_like(u)
    for i in range(160):
        u0 = rng.uniform(0.0, 1.0)
        v0 = centre + rng.uniform(-1, 1) * (0.40 * (1 - u0) ** 0.75 + 0.07) * 0.9
        ang = np.radians(75 - 60 * u0 + rng.uniform(-10, 10))
        L = rng.uniform(0.05, 0.12)
        dx, dy = np.cos(ang) * L * 0.25, np.sin(ang) * L
        t = np.clip(((u - u0) * dx + (v - v0) * dy) / (dx * dx + dy * dy), 0, 1)
        dist = np.sqrt(((u - u0 - t * dx) * 4) ** 2 + (v - v0 - t * dy) ** 2)
        strokes = np.maximum(strokes, np.exp(-(dist / 0.022) ** 2) * (1 - t * 0.6))
    a = np.clip(body * (0.72 + 0.28 * strokes) + 0.25 * strokes * sstep(0.7, 1.15, d) * (1 - sstep(1.15, 1.4, d)) * (u > 0.05), 0, 1)
    a = np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
    val = 0.78 + 0.22 * strokes - 0.18 * (1 - u)   # inner end a touch darker/denser
    img = np.stack([val, val, val, a], -1)
    save(np.clip(img, 0, 1), FACE_T + "/brow.png", "RGBA")


def paint_facepaint(n=1024):
    """Face paint overlay (front planar projection, see facekit.FACEPAINT_FRAME): blush on the cheek apples + nose tip,
    a warm lid tint (soft eyeshadow) and a soft nose-bridge/tip highlight. RGB = tint colour, A = strength.
    Coordinates: U = x in [-0.11, 0.11] m, V = z relative to the eye line in [-0.13, 0.09] m (head-local, see facekit)."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    X = ((x + 0.5) / n) * 0.22 - 0.11
    Z = (1 - (y + 0.5) / n) * 0.22 - 0.13
    blush_c = hexf("#E8898A")
    shadow_c = hexf("#B86A7A")
    hi_c = hexf("#FFE6D6")
    col = np.zeros((n, n, 3), np.float32)
    a = np.zeros((n, n), np.float32)

    def blob(cx, cz, rx, rz, power=1.0):
        return np.exp(-(((X - cx) / rx) ** 2 + ((Z - cz) / rz) ** 2) ** power)
    def tblob(cx, cz, rx, rz, ang):
        a = np.radians(ang)
        u = (X - cx) * np.cos(a) + (Z - cz) * np.sin(a)
        v = -(X - cx) * np.sin(a) + (Z - cz) * np.cos(a)
        return np.exp(-((u / rx) ** 2 + (v / rz) ** 2))
    blush = sum(tblob(sx * 0.054, -0.032, 0.024, 0.016, sx * 10) for sx in (1, -1)) * 0.28   # apples, tilted up/out, feathered
    blush += blob(0.0, -0.046, 0.009, 0.007) * 0.12      # nose tip
    lid = sum(blob(sx * 0.042, 0.020, 0.022, 0.008, 1.2) for sx in (1, -1)) * 0.12
    hi = blob(0.0, -0.040 + 0.004, 0.004, 0.004) * 0.55 + blob(0.0, -0.012, 0.0025, 0.018) * 0.22
    for c, w in ((blush_c, blush), (shadow_c, lid), (hi_c, hi)):
        w = np.clip(w, 0, 1)
        tot = a + w * (1 - a)
        col = (col * a[..., None] * (1 - w[..., None]) + c * w[..., None]) / np.maximum(tot, 1e-6)[..., None]
        a = tot
    img = np.concatenate([col, a[..., None]], -1)
    save(np.clip(img, 0, 1), FACE_T + "/facepaint.png", "RGBA")


def paint_lips(n=512):
    """Lip shell colour + alpha (front planar, U = x in [-0.035, 0.035], V = z rel. mouth line in [-0.035, 0.035]).
    The alpha carries the lip SHAPE: defined cupid's bow, full lower lip, soft outer edge; inner gloss highlight band."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    X = ((x + 0.5) / n) * 0.09 - 0.045
    Z = (1 - (y + 0.5) / n) * 0.09 - 0.045
    W = 0.035                               # half-width (corner): under the inner half of the iris
    t = np.clip(np.abs(X) / W, 0, 1)
    # upper lip outline: two peaks (cupid's bow) at |x| ~ 0.0055 with a dip at the centre, falling to the corner
    up = 0.0098 * (1 - t ** 2.2) ** 0.75 + 0.0016 * np.exp(-((np.abs(X) - 0.0085) / 0.0045) ** 2) - 0.0016 * np.exp(-(X / 0.0032) ** 2)
    lo = -0.0135 * (1 - t ** 2.0) ** 0.7
    lo = lo - 0.0012 * np.exp(-(X / 0.009) ** 2)
    smile = 0.0032 * t ** 2.2                        # the rest mouth line rises to the lifted corners
    up = up + smile
    lo = lo + smile
    Zl = Z - smile
    inside = np.minimum(up - Z, Z - lo)
    a = sstep(-0.0010, 0.0012, inside) * 0.92 * (np.abs(X) < W * 1.02)
    base = hexf("#CC6670")
    dark = hexf("#A8485A")
    col = base[None, None, :] * np.ones((n, n, 1), np.float32)
    # slightly deeper colour at the mouth line and upper lip, lighter centre of the lower lip
    line = np.exp(-(Zl / 0.0018) ** 2)
    col = col * (1 - 0.45 * line[..., None]) + dark * 0.45 * line[..., None]
    col = col * (1 - 0.18 * (Z > 0)[..., None]) + dark * 0.18 * (Z > 0)[..., None]
    lower_c = np.exp(-((X / 0.012) ** 2 + ((Z + 0.0075) / 0.0035) ** 2))
    col = col + (hexf("#E88A90") - col) * (0.30 * lower_c[..., None])
    img = np.concatenate([col, a[..., None]], -1)
    save(np.clip(img, 0, 1), FACE_T + "/lips.png", "RGBA")
    # roughness map for the gloss (R channel): 0.22 on the lower-lip highlight band, 0.38 elsewhere
    rough = 0.36 - 0.10 * lower_c - 0.04 * np.exp(-((X / 0.010) ** 2 + ((Z - 0.005) / 0.0025) ** 2))
    save(np.stack([rough, rough, rough], -1), FACE_T + "/lips_rough.png", "RGB")


if __name__ == "__main__":
    paint_iris()
    paint_sclera()
    paint_catchlights()
    paint_liner()
    paint_lashes()
    paint_lid_shadow()
    paint_brow()
    paint_facepaint()
    paint_lips()
    print("textures written")
