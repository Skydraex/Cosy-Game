"""Procedural hand-painted detail textures for the Art team's props (tileable, 512 px).
Each surface gets   <surf>_albedo.png  (light, near-white painted value variation: the model's vertex colour tints it),
                    <surf>_normal.png  (tangent-space, OpenGL +Y),
                    <surf>_orm.png     (R = AO, G = roughness, B = metallic  — glTF occlusion + metallicRoughness).
Run with plain python3 (numpy only):  python3 tools/art/gen_textures.py
"""
import numpy as np, zlib, struct, os, math

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "custom", "textures")
rng = np.random.default_rng(7)
Y, X = np.mgrid[0:N, 0:N] / N  # 0..1, X = u (along grain), Y = v


def png(path, arr):
    """arr: HxWx{1,3,4} float 0..1 -> PNG."""
    a = np.clip(arr, 0, 1)
    if a.ndim == 2:
        a = a[..., None]
    h, w, c = a.shape
    mode = {1: 0, 3: 2, 4: 6}[c]
    raw = (a * 255 + 0.5).astype(np.uint8)
    data = b"".join(b"\x00" + raw[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    out = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, mode, 0, 0, 0)) + \
        chunk(b"IDAT", zlib.compress(data, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(out)


def band_noise(f_lo, f_hi, aniso=(1.0, 1.0), seed=None):
    """Tileable noise: white noise filtered to a frequency band (cycles per tile). aniso stretches (u, v)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((N, N))
    F = np.fft.fft2(w)
    fy = np.fft.fftfreq(N)[:, None] * N * aniso[1]
    fx = np.fft.fftfreq(N)[None, :] * N * aniso[0]
    f = np.sqrt(fx ** 2 + fy ** 2)
    mask = np.exp(-((np.log(f + 1e-6) - np.log((f_lo + f_hi) / 2)) ** 2) / (2 * (np.log(f_hi / max(f_lo, 0.5)) / 2 + 0.3) ** 2))
    mask[0, 0] = 0
    n = np.real(np.fft.ifft2(F * mask))
    return (n - n.mean()) / (n.std() + 1e-9)


def fbm(base=4, octaves=4, aniso=(1, 1), seed=None):
    s = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        f = base * 2 ** o
        s += amp * band_noise(f * 0.7, f * 1.4, aniso, None if seed is None else seed + o)
        amp *= 0.5
    return s / 1.9


def warp(arr, dx, dy):
    """Sample arr at (X+dx, Y+dy) with wrap (nearest)."""
    xi = ((X + dx) * N).astype(int) % N
    yi = ((Y + dy) * N).astype(int) % N
    return arr[yi, xi]


def voronoi(n_pts, seed=1):
    r = np.random.default_rng(seed)
    pts = r.random((n_pts, 2))
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(X - px); dx = np.minimum(dx, 1 - dx)
        dy = np.abs(Y - py); dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx ** 2 + dy ** 2)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        idx = np.where(closer, i, idx)
        d1 = np.where(closer, d, d1)
    return d1, d2, idx


def normal_from_height(h, strength=2.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(h)])  # OpenGL convention (+Y up in texture space)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def ao_from_height(h):
    blur = h.copy()
    for s in (2, 4, 8):
        blur = (np.roll(blur, s, 0) + np.roll(blur, -s, 0) + np.roll(blur, s, 1) + np.roll(blur, -s, 1) + blur * 2) / 6
    ao = 1.0 - np.clip((blur - h) * 2.5, 0, 0.45)
    return ao


def save(name, albedo, height, rough, metal=0.0, nstrength=2.0):
    if albedo.ndim == 2:
        albedo = np.dstack([albedo] * 3)
    ao = ao_from_height(height)
    albedo = albedo * (0.75 + 0.25 * ao[..., None])
    png(os.path.join(OUT, f"{name}_albedo.png"), albedo)
    png(os.path.join(OUT, f"{name}_normal.png"), normal_from_height(height, nstrength))
    rough = np.broadcast_to(np.asarray(rough, float), (N, N))
    orm = np.dstack([ao, np.clip(rough, 0, 1), np.full((N, N), metal)])
    png(os.path.join(OUT, f"{name}_orm.png"), orm)
    print("  ", name)


def norm01(a):
    return (a - a.min()) / (a.max() - a.min() + 1e-9)


def tint(gray, warm=(1.0, 0.97, 0.92), cool=(0.94, 0.96, 1.0)):
    """Painterly: highs a touch warm, lows a touch cool."""
    g = gray[..., None]
    return g * (np.array(warm) * g + np.array(cool) * (1 - g))


# ------------------------------------------------------------------------------- surfaces
def wood():
    w = fbm(2, 3, (4.0, 1.0), 11)                       # long streaks along u
    rings = np.sin((Y * 9 + w * 0.5 + fbm(1, 2, (5, 1), 12) * 0.3) * 2 * math.pi)
    grain = 0.5 + 0.5 * rings
    lines = grain ** 6                                       # dark late-wood lines
    fine = fbm(24, 2, (10.0, 1.0), 13)
    h = grain * 0.4 - lines * 0.5 + fine * 0.12
    # a couple of knots
    for (kx, ky, r) in ((0.3, 0.35, 0.05), (0.78, 0.72, 0.035)):
        dx = np.minimum(np.abs(X - kx), 1 - np.abs(X - kx)) * 0.5
        dy = np.minimum(np.abs(Y - ky), 1 - np.abs(Y - ky))
        d = np.sqrt(dx ** 2 + dy ** 2)
        h -= np.exp(-(d / r) ** 2) * (0.6 + 0.4 * np.sin(d * 120))
    alb = 0.7 + 0.28 * norm01(h) + 0.04 * fine
    save("wood", tint(alb), h * 0.6, 0.78 - 0.1 * norm01(h), nstrength=3.0)


def endgrain():
    cx, cy = 0.5, 0.5
    r = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2) + fbm(3, 2, seed=21) * 0.012
    rings = 0.5 + 0.5 * np.sin(r * 2 * math.pi * 16)
    cracks = np.exp(-((np.angle((X - cx) + 1j * (Y - cy)) - 0.7) ** 2) * 400) * (r < 0.4)
    h = rings * 0.5 - cracks
    alb = 0.84 + 0.12 * rings - 0.3 * cracks
    save("endgrain", tint(alb), h * 0.4, 0.8, nstrength=2.0)


def bark():
    ridges = np.abs(band_noise(6, 10, (6.0, 1.0), 31))   # fissures running along u
    h = 1 - np.clip(ridges, 0, 2) / 2
    h += fbm(16, 2, (2.5, 1), 32) * 0.15
    alb = 0.68 + 0.3 * norm01(h)
    save("bark", tint(alb), h, 0.92, nstrength=5.0)


def metal():
    d1, d2, _ = voronoi(70, 41)
    dent = np.clip(d1 * 18, 0, 1) ** 0.6                     # hammered dimples
    scratches = np.zeros((N, N))
    r = np.random.default_rng(42)
    for i in range(40):
        a = r.uniform(0, math.pi)
        off = r.uniform(0, 1)
        line = np.abs(((X * math.cos(a) + Y * math.sin(a)) - off) % 1.0 - 0.5)
        seg = band_noise(2, 3, seed=100 + i) > 0.8
        scratches += (line < 0.0015) * seg
    h = dent * 0.5 - scratches * 0.2 + fbm(30, 2, seed=43) * 0.04
    alb = 0.84 + 0.14 * dent + 0.1 * scratches + fbm(3, 2, seed=44) * 0.03
    rough = 0.42 + 0.18 * (1 - dent) - 0.15 * scratches + fbm(5, 2, seed=45) * 0.05
    save("metal", tint(alb), h, rough, metal=1.0, nstrength=2.5)


def metal_soft():
    """Cast ingots: the hammered dimples of `metal` at ~70 % contrast, larger and softer, no scratches."""
    d1, d2, _ = voronoi(34, 47)
    dent = np.clip(d1 * 9, 0, 1) ** 0.8
    h = dent * 0.34 + fbm(20, 2, seed=48) * 0.03
    alb = 0.87 + 0.09 * dent + fbm(3, 2, seed=49) * 0.03
    rough = 0.36 + 0.14 * (1 - dent) + fbm(5, 2, seed=50) * 0.04
    save("metal_soft", tint(alb), h, rough, metal=1.0, nstrength=1.7)


def leather():
    d1, d2, _ = voronoi(160, 51)
    cracks = np.clip((d2 - d1) * 40, 0, 1)
    h = cracks * 0.4 + fbm(8, 3, seed=52) * 0.15
    alb = 0.8 + 0.15 * cracks + fbm(3, 2, seed=53) * 0.05
    save("leather", tint(alb), h, 0.62 - 0.12 * cracks, nstrength=2.5)


def rope():
    t = (X * 6 + Y * 3) % 1.0                                 # diagonal twisted strands
    strand = np.sin(t * math.pi) ** 0.6
    fib = fbm(40, 2, (1.0, 5.0), 61) * 0.15
    h = strand + fib
    alb = 0.72 + 0.26 * strand + fib * 0.4
    save("rope", tint(alb), h * 0.6, 0.9, nstrength=4.0)


def cloth():
    wx = 0.5 + 0.5 * np.sin(X * 2 * math.pi * 64)
    wy = 0.5 + 0.5 * np.sin(Y * 2 * math.pi * 64)
    weave = np.where((np.floor(X * 64) + np.floor(Y * 64)) % 2 == 0, wx, wy)
    h = weave * 0.5 + fbm(6, 3, seed=71) * 0.25
    alb = 0.82 + 0.1 * weave + fbm(4, 3, seed=72) * 0.06
    save("cloth", tint(alb), h, 0.95, nstrength=2.0)


def burlap():
    wx = 0.5 + 0.5 * np.sin((X + fbm(8, 2, seed=81) * 0.004) * 2 * math.pi * 40)
    wy = 0.5 + 0.5 * np.sin((Y + fbm(8, 2, seed=82) * 0.004) * 2 * math.pi * 40)
    weave = np.where((np.floor(X * 40) + np.floor(Y * 40)) % 2 == 0, wx, wy)
    h = weave * 0.7 + fbm(5, 3, seed=83) * 0.2
    alb = 0.74 + 0.22 * weave + fbm(3, 2, seed=84) * 0.06
    save("burlap", tint(alb), h, 0.97, nstrength=3.0)


def leaf():
    """Unit-mapped (one leaf = 0..1): u along the leaf, v across. Midrib + side veins + soft edges."""
    v = Y - 0.5
    mid = np.exp(-(v / 0.012) ** 2)
    side = 0.5 + 0.5 * np.cos((X * 9 - np.abs(v) * 7) * 2 * math.pi)
    side = np.clip((side - 0.85) * 8, 0, 1) * (np.abs(v) > 0.02)
    side = np.clip(side, 0, 1) * (1 - np.abs(v) * 1.6)
    edge = np.clip(np.abs(v) * 2, 0, 1) ** 3
    h = -mid * 0.6 - side * 0.35 + fbm(10, 3, seed=91) * 0.06
    alb = 0.8 + mid * 0.25 + side * 0.18 - edge * 0.15 + fbm(4, 3, seed=92) * 0.05
    save("leaf", tint(alb, (1.0, 1.0, 0.9)), h, 0.6, nstrength=3.0)


def foliage():
    """Tiled leafy clumps for blob canopies / bushes."""
    d1, d2, idx = voronoi(90, 101)
    leafy = np.clip(1 - d1 * 22, 0, 1)
    edge = np.clip((d2 - d1) * 30, 0, 1)
    shade = np.random.default_rng(102).random(90)[idx]
    h = leafy * 0.6 + edge * 0.2
    alb = 0.74 + 0.16 * shade + 0.1 * leafy
    save("foliage", tint(alb, (1.0, 1.0, 0.88)), h, 0.7, nstrength=3.0)


def skin():
    speck = (band_noise(60, 90, seed=111) > 2.2) * 1.0
    mott = fbm(3, 3, seed=112)
    h = mott * 0.1 - speck * 0.2
    alb = 0.9 + mott * 0.05 - speck * 0.06
    save("skin", tint(alb), h, 0.55 + mott * 0.05, nstrength=1.5)


def scales():
    """Soft overlapping scales: gentle rim shading, no bright dot per scale (AD r65: not bubble wrap)."""
    rows = 16
    yy = Y * rows
    row = np.floor(yy)
    xx = X * rows * 0.75 + (row % 2) * 0.5
    fx = xx % 1.0 - 0.5
    fy = yy % 1.0
    d = np.sqrt(fx ** 2 + (fy - 0.2) ** 2)
    rim = np.exp(-((d - 0.58) / 0.1) ** 2)
    sc = np.clip(1 - d * 1.3, 0, 1) ** 2
    h = sc * 0.12 - rim * 0.06 + fbm(6, 2, seed=122) * 0.02
    alb = 0.95 + sc * 0.02 - rim * 0.025 + fbm(4, 2, seed=121) * 0.025
    save("scales", tint(alb, (1.0, 1.0, 1.0), (0.97, 0.99, 1.0)), h, 0.4, nstrength=0.7)


def fin():
    rays = 0.5 + 0.5 * np.cos(Y * 2 * math.pi * 14)
    rays = rays ** 6
    h = rays * 0.5 + fbm(12, 2, seed=131) * 0.05
    alb = 0.86 + rays * 0.14 - (1 - X) * 0.06
    save("fin", tint(alb), h, 0.45, nstrength=2.0)


def stone():
    d1, d2, idx = voronoi(30, 141)
    facet = np.random.default_rng(142).random(30)[idx]
    crack = np.exp(-((d2 - d1) / 0.006) ** 2)
    speck = (band_noise(80, 120, seed=143) > 2.0) * 1.0
    h = facet * 0.2 + fbm(6, 4, seed=144) * 0.35 - crack * 0.4 - speck * 0.05
    alb = 0.78 + facet * 0.14 + fbm(5, 3, seed=145) * 0.06 - crack * 0.2 + speck * 0.08
    save("stone", tint(alb), h, 0.88, nstrength=3.0)


def soil():
    d1, d2, idx = voronoi(110, 151)
    clod = np.clip(1 - d1 * 18, 0, 1)
    peb = (band_noise(40, 60, seed=152) > 2.3) * 1.0
    h = clod * 0.6 + fbm(10, 3, seed=153) * 0.3 + peb * 0.3
    alb = 0.78 + clod * 0.14 + peb * 0.15 + fbm(4, 2, seed=154) * 0.05
    save("soil", tint(alb), h, 0.95, nstrength=4.0)


def paper():
    fib = fbm(30, 3, (1.0, 2.5), 161)
    blot = fbm(2, 3, seed=162)
    h = fib * 0.08
    alb = 0.95 + fib * 0.02 - np.clip(blot, 0, 9) * 0.03
    save("paper", tint(alb), h, 0.85, nstrength=1.0)


def straw():
    str_ = 0.5 + 0.5 * np.sin((Y * 60 + fbm(3, 2, (5, 1), 171) * 2) * 2 * math.pi)
    var = np.random.default_rng(172).random(60)[(np.floor(Y * 60).astype(int)) % 60]
    h = str_ * 0.5
    alb = 0.74 + str_ * 0.14 + var * 0.12
    save("straw", tint(alb, (1.0, 0.98, 0.88)), h, 0.8, nstrength=3.0)


def smooth():
    m = fbm(2, 3, seed=181)
    save("smooth", tint(0.96 + m * 0.03), m * 0.01, 0.35, nstrength=0.5)


def ceramic():
    speck = (band_noise(70, 100, seed=191) > 2.4) * 1.0
    m = fbm(3, 3, seed=192)
    save("ceramic", tint(0.95 + m * 0.03 - speck * 0.08), m * 0.03, 0.25, nstrength=0.8)


def crust():
    d1, d2, idx = voronoi(60, 201)
    bump = np.clip(1 - d1 * 14, 0, 1)
    pores = (band_noise(50, 80, seed=202) > 2.0) * 1.0
    h = bump * 0.5 - pores * 0.2
    alb = 0.78 + bump * 0.2 - pores * 0.12 + fbm(3, 2, seed=203) * 0.05
    save("crust", tint(alb, (1.0, 0.95, 0.85)), h, 0.75, nstrength=3.0)


def shell():
    pits = (band_noise(50, 80, seed=211) > 1.8) * 1.0
    grooves = 0.5 + 0.5 * np.cos(Y * 2 * math.pi * 10)
    h = -pits * 0.1 + grooves ** 8 * -0.2
    alb = 0.92 + fbm(3, 2, seed=212) * 0.04 - pits * 0.04
    save("shell", tint(alb), h, 0.3, nstrength=1.5)


def wing():
    """Unit-mapped butterfly/moth wing, painted: soft veins fanning from the middle, a pale heart, a darker scalloped
    edge band with light dots. Radially symmetric so it reads the same whichever way the wing is mapped."""
    dx, dy = X - 0.5, Y - 0.5
    r = np.sqrt(dx * dx + dy * dy)
    a = np.arctan2(dy, dx)
    veins = np.exp(-((np.abs(((a * 9 / math.pi) % 1.0) - 0.5)) / 0.06) ** 2) * np.clip(r * 3.0, 0, 1) * np.clip((0.4 - r) * 6, 0, 1)
    edge_r = 0.36 + 0.018 * np.cos(a * 18)
    band = 1 / (1 + np.exp(-(r - edge_r) / 0.012))
    dots = np.exp(-(((a * 9 / math.pi) % 1.0 - 0.5) ** 2) / 0.02) * np.exp(-((r - 0.43) / 0.018) ** 2)
    heart = np.exp(-(r / 0.2) ** 2)
    alb = 0.86 + heart * 0.1 - veins * 0.1 - band * 0.3 + dots * 0.4 + fbm(3, 2, seed=222) * 0.02
    h = -veins * 0.12 - band * 0.05
    save("wing", tint(alb), h, 0.45, nstrength=0.8)


SURFACES = [wood, endgrain, bark, metal, metal_soft, leather, rope, cloth, burlap, leaf, foliage, skin, scales, fin, stone, soil,
            paper, straw, smooth, ceramic, crust, shell, wing]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    import sys
    only = sys.argv[1:]
    for f in SURFACES:
        if not only or f.__name__ in only:
            f()
