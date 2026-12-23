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
    "green": ("#0E3222", "#2E8049", "#96CC6C"),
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
    pupil = 1 - sstep(0.385, 0.415, r)                               # soft pupil edge
    inner = np.exp(-((r - 0.55) / 0.12) ** 2)                       # lighter inner ring (round the pupil)
    limbal = sstep(0.64, 1.0, r)                                   # dark limbal ring
    collar = np.exp(-((r - 0.62) / 0.035) ** 2)                     # faint collarette
    val = 0.50 + 0.17 * streak * sstep(0.33, 0.45, r) * (1 - 0.6 * limbal) - 0.08 * collar
    val = val * (1 - 0.60 * limbal) + 0.24 * inner
    val += 0.20 * sstep(0.1, -0.7, y) * sstep(0.4, 0.6, r) * (1 - limbal)   # brighter lower crescent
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
        pc = np.array([0.025, 0.018, 0.022], np.float32)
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
    a = (1 - sstep(0.84, 1.0, v)) * sstep(0.0, 0.08, u)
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


def lash_clumps(w, h, n, seed, length=(0.55, 1.0), base=0.055, lean=0.10):
    """Soft CLUMPED lashes (stylised, not single hairs): n tapered wedges, each a merged tuft with a curved pointed tip,
    rooted in a solid band along v = 0 so the lash line reads as one graphic shape."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (x + 0.5) / w
    v = 1 - (y + 0.5) / h
    a = np.zeros_like(u)
    for i in range(n):
        u0 = (i + 0.5 + rng.uniform(-0.15, 0.15)) / n
        L = rng.uniform(*length)
        t = np.clip(v / L, 0, 1)
        cx = u0 + lean * t + 0.06 * t * t
        wid = base * (1 - t) ** 1.25 + 0.002
        s_ = (1 - sstep(0.75, 1.0, np.abs(u - cx) / wid)) * (v <= L) * (1 - sstep(0.9, 1.0, t))
        a = np.maximum(a, s_)
    a = np.maximum(a, 1 - sstep(0.10, 0.22, v))          # solid root band
    return a


def paint_lashes():
    a = lash_clumps(512, 128, 7, 11)
    a = np.array(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255
    img = np.stack([np.full_like(a, 0.09), np.full_like(a, 0.06), np.full_like(a, 0.06), np.clip(a * 1.15, 0, 1)], -1)
    save(img, EYE_T + "/lash_cards.png", "RGBA")
    b = lash_clumps(512, 64, 9, 5, length=(0.35, 0.8), base=0.03, lean=0.04) * 0.7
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
    half = (0.40 * (1 - u) ** 0.55 + 0.09) * (0.35 + 0.65 * sstep(-0.02, 0.2, u) ** 0.6)   # rounded inner end
    centre = 0.5
    d = np.abs(v - centre) / half
    body = 1 - sstep(0.55, 1.0, d)
    body *= sstep(0.0, 0.16, u) * (1 - sstep(0.90, 1.0, u))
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
    a = np.clip(body * (0.86 + 0.14 * strokes) + 0.25 * strokes * sstep(0.7, 1.15, d) * (1 - sstep(1.15, 1.4, d)) * (u > 0.05), 0, 1)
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
    blush_c = hexf("#EC8478")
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
    blush = sum(tblob(sx * 0.057, -0.043, 0.030, 0.019, sx * 10) for sx in (1, -1)) * 0.38   # apples, tilted up/out, feathered
    blush += blob(0.0, -0.051, 0.010, 0.008) * 0.12      # nose tip
    lid = sum(blob(sx * 0.045, 0.021, 0.022, 0.008, 1.2) for sx in (1, -1)) * 0.30
    contour = sum(tblob(sx * 0.072, -0.058, 0.030, 0.012, sx * 28) for sx in (1, -1)) * 0.065
    hi = blob(-0.0015, -0.0485, 0.0035, 0.003) * 0.5 + blob(0.0, -0.016, 0.003, 0.014) * 0.10
    for c, w in ((hexf("#A8705F"), contour), (blush_c, blush), (shadow_c, lid), (hi_c, hi)):
        w = np.clip(w, 0, 1)
        tot = a + w * (1 - a)
        col = (col * a[..., None] * (1 - w[..., None]) + c * w[..., None]) / np.maximum(tot, 1e-6)[..., None]
        a = tot
    img = np.concatenate([col, a[..., None]], -1)
    save(np.clip(img, 0, 1), FACE_T + "/facepaint.png", "RGBA")


LIP_UP, LIP_LO = 5.0, 6.2      # vermilion border in edge rings from the mouth line (must match facekit.FACE lip_up / lip_lo)


def paint_lips(n=512):
    """Lip colour + alpha in CANONICAL lip space (the Lips mesh is the head's own lip rings, so colour always sits on the
    real lip geometry): U = 0.5 + x / (2.5 * mouth half-width)  ->  t = |x| / half-width = |U - 0.5| * 2.5
                        V = 0.5 +- ring / 20 (upper lip above 0.5, lower lip below; ring = edge loops from the mouth line).
    Soft border (fades over ~1 ring), cupid's bow, darker inner line, lighter lower-lip centre."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    U = (x + 0.5) / n
    V = 1 - (y + 0.5) / n
    t = np.abs(U - 0.5) * 2.5
    ring = np.abs(V - 0.5) * 20
    up = V >= 0.5
    tc = np.clip(t, 0, 1)
    b_up = LIP_UP * (1 - tc ** 2.6) ** 0.65 - 0.8 * np.exp(-(t / 0.08) ** 2) + 0.5 * np.exp(-((t - 0.22) / 0.10) ** 2)
    b_lo = LIP_LO * (1 - tc ** 3.2) ** 0.55 + 0.45 * np.exp(-(t / 0.45) ** 2)
    border = np.where(up, b_up, b_lo)
    a = (1 - sstep(border - 0.9, border + 0.5, ring)) * (1 - sstep(0.86, 0.99, t)) * 0.9
    base = hexf("#D4747A")
    dark = hexf("#B45A66")
    light = hexf("#E48E90")
    col = base[None, None, :] * np.ones((n, n, 1), np.float32)
    line = np.exp(-(ring / 1.3) ** 2)
    col = col + (dark - col) * (0.30 * line[..., None])
    col = col + (light - col) * (0.18 * up[..., None])
    lower_c = np.exp(-((t / 0.5) ** 2 + ((ring - 3.0) / 1.3) ** 2) ** 1.3) * (~up)
    col = col + (light - col) * (0.35 * lower_c[..., None])
    img = np.concatenate([col, a[..., None]], -1)
    save(np.clip(img, 0, 1), FACE_T + "/lips.png", "RGBA")
    upper_c = np.exp(-((t / 0.35) ** 2 + ((ring - 3.0) / 1.2) ** 2)) * up
    rough = 0.40 - 0.18 * lower_c - 0.05 * upper_c
    save(np.stack([rough, rough, rough], -1), FACE_T + "/lips_rough.png", "RGB")


# ------------------------------------------------------------------------------------------------ masculine set (SPEC v25)
# Face Artist, AD round 77 (FACE_BRIEF 2.1 male column / 4.4): written to eyes/textures_m + face/textures_m with the SAME file
# names (facekit.kit_materials picks the folder with FACE["tex"] = "_m"), used by kits/*/*_<b>_m.glb only.
EYE_TM = EYE_T + "_m"
FACE_TM = FACE_T + "_m"
M_LIP_UP, M_LIP_LO = 4.3, 5.4      # thinner vermilion (matches facekit PRESETS["masc"] lip_up / lip_lo)


def blur(a, r):
    return np.array(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255


def paint_masc():
    # liner: a soft tightline only (dense at the margin, gone by mid-strip); the strip has no wing in the masculine kit
    y, x = np.mgrid[0:64, 0:512].astype(np.float32)
    u = (x + 0.5) / 512
    v = 1 - (y + 0.5) / 64
    a = (1 - sstep(0.30, 0.70, v)) * sstep(0.0, 0.12, u) * (1 - sstep(0.93, 1.0, u)) * 0.85
    save(np.stack([np.full_like(a, 0.20), np.full_like(a, 0.14), np.full_like(a, 0.12), a], -1), EYE_TM + "/liner.png", "RGBA")
    # upper lashes: short, sparse, thin tufts on a light root line (reads as a defined lash line, not a lash fan)
    a = lash_clumps(512, 128, 10, 23, length=(0.30, 0.50), base=0.030, lean=0.05)
    a = blur(a, 1.0) * 0.85
    save(np.stack([np.full_like(a, 0.12), np.full_like(a, 0.08), np.full_like(a, 0.07), a], -1), EYE_TM + "/lash_cards.png", "RGBA")
    # lower lashes: none (keep the card so keys / slots are unchanged; alpha ~0)
    b = lash_clumps(512, 64, 9, 5, length=(0.2, 0.4), base=0.02, lean=0.04) * 0.08
    save(np.stack([np.full_like(b, 0.14), np.full_like(b, 0.10), np.full_like(b, 0.09), b], -1), EYE_TM + "/lash_lower.png", "RGBA")
    # brow: fuller and straighter, thick from head to a blunt tail (male: 0.28 E -> 0.10 E), denser hair strokes
    rng = np.random.default_rng(31)
    y, x = np.mgrid[0:128, 0:512].astype(np.float32)
    u = (x + 0.5) / 512
    v = 1 - (y + 0.5) / 128
    half = (0.36 * (1 - u) ** 0.45 + 0.16) * (0.45 + 0.55 * sstep(-0.02, 0.16, u) ** 0.5)
    d = np.abs(v - 0.5) / half
    body = (1 - sstep(0.60, 1.0, d)) * sstep(0.0, 0.12, u) * (1 - sstep(0.88, 1.0, u))
    strokes = np.zeros_like(u)
    for i in range(240):
        u0 = rng.uniform(0.0, 1.0)
        v0 = 0.5 + rng.uniform(-1, 1) * (0.36 * (1 - u0) ** 0.6 + 0.12) * 0.9
        ang = np.radians(70 - 55 * u0 + rng.uniform(-12, 12))
        L = rng.uniform(0.06, 0.13)
        dx, dy = np.cos(ang) * L * 0.25, np.sin(ang) * L
        t = np.clip(((u - u0) * dx + (v - v0) * dy) / (dx * dx + dy * dy), 0, 1)
        dist = np.sqrt(((u - u0 - t * dx) * 4) ** 2 + (v - v0 - t * dy) ** 2)
        strokes = np.maximum(strokes, np.exp(-(dist / 0.024) ** 2) * (1 - t * 0.5))
    a = np.clip(body * (0.88 + 0.12 * strokes) + 0.3 * strokes * sstep(0.7, 1.15, d) * (1 - sstep(1.15, 1.45, d)) * (u > 0.04), 0, 1)
    a = blur(a, 1.2)
    val = 0.74 + 0.22 * strokes - 0.12 * (1 - u)
    save(np.clip(np.stack([val, val, val, a], -1), 0, 1), FACE_TM + "/brow.png", "RGBA")
    # face paint: weak low blush (male: weaker apples), barely-there lid tone (warm brown, not rose), a little more contour
    n = 1024
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    X = ((x + 0.5) / n) * 0.22 - 0.11
    Z = (1 - (y + 0.5) / n) * 0.22 - 0.13
    col = np.zeros((n, n, 3), np.float32)
    acc = np.zeros((n, n), np.float32)

    def blob(cx, cz, rx, rz, power=1.0):
        return np.exp(-(((X - cx) / rx) ** 2 + ((Z - cz) / rz) ** 2) ** power)

    def tblob(cx, cz, rx, rz, ang):
        a_ = np.radians(ang)
        uu = (X - cx) * np.cos(a_) + (Z - cz) * np.sin(a_)
        vv = -(X - cx) * np.sin(a_) + (Z - cz) * np.cos(a_)
        return np.exp(-((uu / rx) ** 2 + (vv / rz) ** 2))
    blush = sum(tblob(sx * 0.060, -0.050, 0.034, 0.020, sx * 6) for sx in (1, -1)) * 0.16
    blush += blob(0.0, -0.051, 0.011, 0.008) * 0.07
    lid = sum(blob(sx * 0.045, 0.021, 0.022, 0.008, 1.2) for sx in (1, -1)) * 0.10
    contour = sum(tblob(sx * 0.072, -0.062, 0.032, 0.013, sx * 24) for sx in (1, -1)) * 0.09
    hi = blob(-0.0015, -0.0485, 0.0035, 0.003) * 0.35 + blob(0.0, -0.016, 0.003, 0.014) * 0.08
    for c, w in ((hexf("#9C6A58"), contour), (hexf("#D9826F"), blush), (hexf("#A27464"), lid), (hexf("#FFE6D6"), hi)):
        w = np.clip(w, 0, 1)
        tot = acc + w * (1 - acc)
        col = (col * acc[..., None] * (1 - w[..., None]) + c * w[..., None]) / np.maximum(tot, 1e-6)[..., None]
        acc = tot
    save(np.clip(np.concatenate([col, acc[..., None]], -1), 0, 1), FACE_TM + "/facepaint.png", "RGBA")
    # lips: natural, matte, low contrast (a muted warm skin-rose, soft border, faint mouth line; no gloss oval)
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    U = (x + 0.5) / n
    V = 1 - (y + 0.5) / n
    t = np.abs(U - 0.5) * 2.5
    ring = np.abs(V - 0.5) * 20
    up = V >= 0.5
    tc = np.clip(t, 0, 1)
    b_up = M_LIP_UP * (1 - tc ** 2.4) ** 0.6 - 0.4 * np.exp(-(t / 0.08) ** 2) + 0.25 * np.exp(-((t - 0.24) / 0.10) ** 2)
    b_lo = M_LIP_LO * (1 - tc ** 3.0) ** 0.55 + 0.3 * np.exp(-(t / 0.45) ** 2)
    border = np.where(up, b_up, b_lo)
    a = (1 - sstep(border - 1.6, border + 0.6, ring)) * (1 - sstep(0.80, 0.98, t)) * 0.72
    base = hexf("#C47C72")
    col = base[None, None, :] * np.ones((n, n, 1), np.float32)
    line = np.exp(-(ring / 1.2) ** 2)
    col = col + (hexf("#A86C64") - col) * (0.22 * line[..., None])
    save(np.clip(np.concatenate([col, a[..., None]], -1), 0, 1), FACE_TM + "/lips.png", "RGBA")
    rough = np.full((n, n), 0.72, np.float32)
    save(np.stack([rough, rough, rough], -1), FACE_TM + "/lips_rough.png", "RGB")



if __name__ == "__main__":
    import sys
    if "--masc" in sys.argv:
        paint_masc()
        print("masculine textures written")
        raise SystemExit(0)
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
