"""Hearthvale emote art v2 (P70 overhaul): illustrated BADGES for quick-emote stickers and emote-wheel icons.

    python3 tools/emotes/make_badges.py [ids...] [--preview=/tmp/badges.png]
      -> assets/custom/emotes/stickers/<id>.png (256 px)   assets/custom/emotes/icons/<id>.png (256 px)
Needs rsvg-convert. Original Hearthvale designs only. Replaces make_stickers.py (v1).

One consistent style, built to read at 48 px:
  * a round badge: soft drop shadow, thick cream die-cut rim, a warm ink line, a radial-gradient fill in the badge's
    own hue (light top-left -> deep bottom-right), an inner rim light and a glossy sheen across the top
  * ONE bold glyph per badge, drawn as a single silhouette: ink outline, a dark base, the light gradient body offset
    up-left inside it (so every glyph has the same soft shading on its lower-right edge), then a crisp highlight
  * hues: stickers are bright and saturated (they float in the world); icons share the same art on the same badges
"""
import math, os, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT_ST = os.path.join(ROOT, "assets/custom/emotes/stickers")
OUT_IC = os.path.join(ROOT, "assets/custom/emotes/icons")

INK = "#4a3020"
CREAM = "#fff8ec"
# badge hues: (light, mid, deep)
HUE = {
    "rose": ("#ffc2c8", "#f2848f", "#c9505e"), "sun": ("#ffe9a6", "#ffc94d", "#e39a1c"),
    "leaf": ("#d7f0b2", "#8fcb63", "#4f9a35"), "sky": ("#cfe9fb", "#79bde8", "#3d86bf"),
    "tangerine": ("#ffd6a8", "#ffa552", "#e0702a"), "lilac": ("#e6dafb", "#b69ae8", "#7d5fc0"),
    "mint": ("#d4f5e6", "#7fd3ad", "#3c9c78"), "peach": ("#ffe1d2", "#ffb69a", "#e8805e"),
    "teal": ("#cdeff0", "#6cc6c9", "#2f8d93"), "berry": ("#f9cde3", "#e488b8", "#b44f86"),
}
# glyph materials: (light, base, dark)
MAT = {
    "skin": ("#fff1e3", "#ffd5b5", "#e3a57f"), "white": ("#ffffff", "#fff6ea", "#dcc9ae"),
    "red": ("#ff9aa3", "#ef5466", "#b82f45"), "gold": ("#fff3b0", "#ffcf3f", "#d9951a"),
    "green": ("#c7f0a0", "#6cbf45", "#3d8a2b"), "blue": ("#bfe4ff", "#4fa4e6", "#2a6fad"),
    "pink": ("#ffd3e0", "#ff9cba", "#d86a90"), "purple": ("#ddd0ff", "#9f86ea", "#6550b8"),
    "orange": ("#ffd7a6", "#ff9b3d", "#d26a1e"), "ink": ("#6b4a35", "#4a3020", "#2c1a10"),
}


class Glyph:
    """Primitives that form one silhouette: ('cap', x1,y1,x2,y2,w) | ('circ', x,y,r) | ('ell', x,y,rx,ry,rot) | ('path', d)."""
    def __init__(self, mat="white"):
        self.mat = mat
        self.prims = []
        self.after = []        # svg drawn on top (eyes, details, sheens)

    def cap(self, x1, y1, x2, y2, w):
        self.prims.append(("cap", x1, y1, x2, y2, w)); return self

    def circ(self, x, y, r):
        self.prims.append(("circ", x, y, r)); return self

    def ell(self, x, y, rx, ry, rot=0.0):
        self.prims.append(("ell", x, y, rx, ry, rot)); return self

    def path(self, d):
        self.prims.append(("path", d)); return self

    def top(self, svg):
        self.after.append(svg); return self


def _prim(p, fill, grow=0.0, extra=""):
    k = p[0]
    if k == "cap":
        _, x1, y1, x2, y2, w = p
        return '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round" %s/>' % (
            x1, y1, x2, y2, fill, w + 2 * grow, extra)
    if k == "circ":
        _, x, y, r = p
        return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" %s/>' % (x, y, r + grow, fill, extra)
    if k == "ell":
        _, x, y, rx, ry, rot = p
        return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" transform="rotate(%.1f %.1f %.1f)" %s/>' % (
            x, y, rx + grow, ry + grow, fill, rot, x, y, extra)
    d = p[1]
    if grow <= 0:
        return '<path d="%s" fill="%s" %s/>' % (d, fill, extra)
    return '<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round" %s/>' % (d, fill, fill, 2 * grow, extra)


_uid = [0]


def glyph_svg(g, outline=7.0, shade=(-6, -7)):
    """One glyph: outline, dark base, light body offset up-left (masked to the glyph), all as a single silhouette."""
    _uid[0] += 1
    u = _uid[0]
    lt, base, dk = MAT[g.mat]
    ys = []
    for p in g.prims:
        if p[0] == "cap": ys += [p[2] - p[5], p[4] + p[5]]
        elif p[0] in ("circ", "ell"): ys += [p[2] - p[3], p[2] + p[3]]
    y0, y1 = (min(ys), max(ys)) if ys else (40, 220)
    out = ['<defs><linearGradient id="gl%d" gradientUnits="userSpaceOnUse" x1="0" y1="%.0f" x2="0" y2="%.0f">'
           '<stop offset="0" stop-color="%s"/><stop offset="0.55" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
           '<mask id="gm%d">%s</mask></defs>' % (u, y0, y1, lt, base, base, u, "".join(_prim(p, "#fff") for p in g.prims))]
    out += [_prim(p, INK, outline) for p in g.prims]                       # ink outline (one silhouette)
    out += [_prim(p, dk) for p in g.prims]                                 # dark base
    out.append('<g mask="url(#gm%d)"><g transform="translate(%d %d)">%s</g></g>' % (
        u, shade[0], shade[1], "".join(_prim(p, "url(#gl%d)" % u) for p in g.prims)))   # light body, shaded rim
    out += g.after
    return "\n".join(out)


def badge_svg(hue, glyphs, size=256, ring=True):
    lt, mid, dk = HUE[hue]
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 256 256">' % (size, size),
             '<defs><radialGradient id="bg" cx="0.36" cy="0.30" r="0.85"><stop offset="0" stop-color="%s"/>'
             '<stop offset="0.55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>'
             '<filter id="blur" x="-30%%" y="-30%%" width="160%%" height="160%%"><feGaussianBlur stdDeviation="6"/></filter>'
             '<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.75"/>'
             '<stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>' % (lt, mid, dk),
             '<ellipse cx="128" cy="236" rx="92" ry="12" fill="#2c1a10" opacity="0.28" filter="url(#blur)"/>',
             '<circle cx="128" cy="124" r="115" fill="%s"/>' % CREAM,
             '<circle cx="128" cy="124" r="115" fill="none" stroke="%s" stroke-width="6"/>' % INK,
             '<circle cx="128" cy="124" r="100" fill="url(#bg)" stroke="%s" stroke-width="4"/>' % INK,
             '<path d="M 44 132 A 85 85 0 0 1 212 132" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="5" stroke-linecap="round"/>']
    for g in glyphs:
        parts.append(glyph_svg(g) if isinstance(g, Glyph) else g)
    parts.append('<path d="M 52 96 Q 70 40 128 32 Q 178 30 202 72 Q 140 56 52 96 Z" fill="url(#gloss)" opacity="0.55"/>')
    parts.append('</svg>')
    return "\n".join(parts)


def rasterize(svg, out, size):
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as f:
        f.write(svg)
        tmp = f.name
    subprocess.check_call(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", out, tmp])
    os.unlink(tmp)


# ------------------------------------------------------------------ helpers
def heart_d(cx, cy, s):
    return ("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f "
            "C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z") % (
        cx, cy + s * 0.92,
        cx - s * 0.4, cy + s * 0.62, cx - s * 1.05, cy + s * 0.2, cx - s * 1.0, cy - s * 0.32,
        cx - s * 0.95, cy - s * 0.98, cx - s * 0.18, cy - s * 1.02, cx, cy - s * 0.48,
        cx + s * 0.18, cy - s * 1.02, cx + s * 0.95, cy - s * 0.98, cx + s * 1.0, cy - s * 0.32,
        cx + s * 1.05, cy + s * 0.2, cx + s * 0.4, cy + s * 0.62, cx, cy + s * 0.92)


def star_d(cx, cy, ro, ri, n=4, rot=-90):
    pts = []
    for i in range(n * 2):
        r = ro if i % 2 == 0 else ri
        a = math.radians(rot + i * 180.0 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    d = "M %.1f %.1f " % pts[0]
    for i in range(1, len(pts) + 1, 2):
        q, e = pts[i % len(pts)], pts[(i + 1) % len(pts)]
        d += "Q %.1f %.1f %.1f %.1f " % (q[0] + (cx - q[0]) * 0.2, q[1] + (cy - q[1]) * 0.2, e[0], e[1])
    return d + "Z"


def sheen(cx, cy, rx, ry, rot=-30, op=0.85):
    return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#fff" opacity="%.2f" transform="rotate(%.1f %.1f %.1f)"/>' % (
        cx, cy, rx, ry, op, rot, cx, cy)


def line(d, w=7, col=INK, op=1.0):
    return '<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round" opacity="%.2f"/>' % (d, col, w, op)


def dot(x, y, r, col=INK, op=1.0):
    return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" opacity="%.2f"/>' % (x, y, r, col, op)


def open_hand(cx, cy, s=1.0, tilt=0.0, mat="skin"):
    """A friendly open palm (fingers up, slightly spread), rotated by tilt degrees around (cx, cy)."""
    g = Glyph(mat)
    def R(x, y):
        a = math.radians(tilt)
        dx, dy = x * s, y * s
        return cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)
    px, py = R(0, 18)
    g.ell(px, py, 40 * s, 42 * s, tilt)
    for fx, ty, w in ((-27, -60, 19), (-9, -72, 20), (10, -70, 20), (28, -54, 18)):
        a, b = R(fx * 0.95, -4)
        c, d = R(fx * 1.12, ty)
        g.cap(a, b, c, d, w * s)
    a, b = R(-30, 26)
    c, d = R(-60, -2)
    g.cap(a, b, c, d, 21 * s)
    hx, hy = R(-12, -40)
    g.top(sheen(hx, hy, 6 * s, 14 * s, tilt - 8, 0.8))
    g.top(line("M %.1f %.1f Q %.1f %.1f %.1f %.1f" % (R(-18, 30) + R(0, 38) + R(18, 28)), 4 * s, "#d99a72", 0.7))
    return g


def face(cx, cy, r, mat="gold"):
    return Glyph(mat).circ(cx, cy, r)


def happy_eyes(cx, cy, dx, w=8):
    return line("M %.1f %.1f q 11 -14 22 0" % (cx - dx - 11, cy), w) + line("M %.1f %.1f q 11 -14 22 0" % (cx + dx - 11, cy), w)


def blush(x, y, r=11):
    return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#ff7f8f" opacity="0.55"/>' % (x, y, r, r * 0.6)


# ------------------------------------------------------------------ stickers (quick emotes)
def st_heart():
    g = Glyph("red").path(heart_d(128, 128, 70))
    g.top(sheen(96, 94, 16, 9, -35)).top(sheen(114, 84, 5, 3, -35, 0.9))
    return badge_svg("rose", [g])


def st_wave():
    # "Hello!": a waving hand tilted mid-wave, motion lines on both sides, a little "hi!" bubble
    g = open_hand(140, 142, 0.98, 18)
    lines = (line("M 62 96 q -14 24 0 48", 7, INK, 0.9) + line("M 46 86 q -20 34 0 68", 6, INK, 0.55) +
             line("M 212 116 q 12 20 0 40", 7, INK, 0.9))
    bubble = ('<path d="M 156 30 h 58 a 16 16 0 0 1 16 16 v 14 a 16 16 0 0 1 -16 16 h -30 l -12 12 l 2 -12 h -18 '
              'a 16 16 0 0 1 -16 -16 v -14 a 16 16 0 0 1 16 -16 z" fill="#fff" stroke="%s" stroke-width="5"/>' % INK +
              '<text x="185" y="64" font-family="Nunito, Fredoka, sans-serif" font-size="30" font-weight="900" fill="%s" '
              'text-anchor="middle">hi!</text>' % INK)
    return badge_svg("sun", [g, lines, bubble])


def st_over_here():
    # P70: the "come here" finger is replaced by an "over here!" badge: a chunky arrow bouncing down onto a spot,
    # with motion ticks either side
    ring = ('<ellipse cx="128" cy="190" rx="46" ry="14" fill="#2c1a10" opacity="0.18"/>'
            '<ellipse cx="128" cy="186" rx="46" ry="14" fill="none" stroke="#fff" stroke-width="7" opacity="0.95"/>')
    g = Glyph("white")
    g.path("M 106 44 L 150 44 L 150 104 L 182 104 L 128 166 L 74 104 L 106 104 Z")
    g.top(sheen(120, 70, 5, 18, 0, 0.9))
    ticks = line("M 58 96 l -18 -6 M 60 126 l -20 2 M 198 96 l 18 -6 M 196 126 l 20 2", 7, "#fff", 0.95)
    return badge_svg("leaf", [ring, g, ticks])


def st_exclaim():
    g = Glyph("white").cap(128, 62, 128, 138, 34).circ(128, 182, 20)
    g.top(sheen(120, 78, 5, 14, 0, 0.9))
    return badge_svg("tangerine", [g])


def st_question():
    q = Glyph("white").path("M 94 96 C 92 56 164 48 166 92 C 168 120 140 124 136 146 L 112 146 C 112 116 142 112 140 92 "
                            "C 138 76 116 76 116 96 Z").circ(124, 182, 19)
    q.top(sheen(110, 70, 12, 5, -25, 0.9))
    return badge_svg("sky", [q])


def st_sparkle():
    a = Glyph("gold").path(star_d(118, 132, 74, 22))
    b = Glyph("white").path(star_d(186, 70, 26, 8))
    c = Glyph("white").path(star_d(188, 176, 16, 5))
    a.top(sheen(100, 104, 8, 16, -35, 0.85))
    return badge_svg("lilac", [a, b, c])


def st_laugh():
    g = face(128, 128, 78, "gold")
    g.top(happy_eyes(128, 112, 30, 9))
    g.top('<path d="M 84 136 Q 128 140 172 136 Q 166 192 128 194 Q 90 192 84 136 Z" fill="#a83a3a" stroke="%s" stroke-width="6" stroke-linejoin="round"/>' % INK)
    g.top('<path d="M 104 176 Q 128 164 152 176 Q 142 192 128 192 Q 114 192 104 176 Z" fill="#ff8f9d"/>')
    g.top('<path d="M 90 140 L 166 140 L 162 150 L 94 150 Z" fill="#fff"/>')
    g.top(blush(78, 146)).top(blush(178, 146))
    g.top('<path d="M 196 96 q 18 20 6 36 q -16 -10 -6 -36 Z" fill="#9fdcff" stroke="%s" stroke-width="4"/>' % INK)
    g.top(sheen(98, 82, 20, 9, -25, 0.6))
    return badge_svg("sun", [g])


def thumb_glyph(cx=128, cy=134, s=1.0):
    g = Glyph("skin")
    g.cap(cx - 20 * s, cy + 6 * s, cx + 30 * s, cy + 6 * s, 74 * s)      # fist
    g.cap(cx - 32 * s, cy - 22 * s, cx - 38 * s, cy - 78 * s, 30 * s)    # thumb up
    g.top(line("M %.1f %.1f q 14 2 22 -2 M %.1f %.1f q 14 2 22 -2 M %.1f %.1f q 14 2 22 -2" % (
        cx + 22 * s, cy - 12 * s, cx + 22 * s, cy + 8 * s, cx + 22 * s, cy + 28 * s), 4.5 * s, "#d99a72", 0.8))
    g.top(sheen(cx - 42 * s, cy - 62 * s, 5 * s, 12 * s, -6, 0.85))
    cuff = Glyph("blue").cap(cx - 66 * s, cy - 22 * s, cx - 66 * s, cy + 36 * s, 26 * s)
    return [cuff, g]


def st_thumbsup():
    return badge_svg("mint", thumb_glyph())


def st_follow():
    g = Glyph("white").path("M 52 112 L 140 112 L 140 80 L 206 128 L 140 176 L 140 144 L 52 144 Z")
    g.top(sheen(96, 120, 34, 5, 0, 0.9))
    steps = "".join(dot(x, y, 7, "#fff", 0.8) for x, y in ((64, 196), (92, 204), (120, 196)))
    return badge_svg("teal", [g, steps])


def st_thanks():
    stem = Glyph("green").cap(128, 150, 124, 214, 13).ell(102, 192, 26, 13, -28)
    pet = Glyph("pink")
    for i in range(5):
        a = math.radians(-90 + i * 72)
        pet.ell(128 + 38 * math.cos(a), 112 + 38 * math.sin(a), 28, 25, math.degrees(a))
    core = Glyph("gold").circ(128, 112, 24)
    core.top(sheen(120, 104, 8, 5, -30, 0.85))
    return badge_svg("peach", [stem, pet, core])


STICKERS = {
    "heart": st_heart, "wave": st_wave, "come_here": st_over_here, "exclaim": st_exclaim, "question": st_question,
    "sparkle": st_sparkle, "laugh": st_laugh, "thumbs_up": st_thumbsup, "follow_me": st_follow, "thank_you": st_thanks,
}


# ------------------------------------------------------------------ emote icons (same badges)
def ic_wave():
    return badge_svg("sun", [open_hand(134, 134, 1.0, 16), line("M 56 88 q -14 24 0 48", 7, INK, 0.85)])


def ic_point():
    g = Glyph("skin")
    g.ell(96, 142, 44, 40)
    g.cap(116, 122, 206, 112, 25)
    g.cap(78, 112, 64, 80, 21)
    g.top(line("M 100 140 q 18 3 30 -2 M 100 160 q 18 3 30 -2", 4.5, "#d99a72", 0.8))
    g.top(sheen(150, 110, 22, 4, -6, 0.85))
    return badge_svg("tangerine", [g])


def ic_laugh():
    return st_laugh()


def ic_clap():
    l = open_hand(104, 140, 0.78, -22)
    r = open_hand(152, 136, 0.78, 22)
    burst = line("M 128 40 l 0 -14 M 96 50 l -10 -12 M 160 50 l 10 -12", 7, "#fff", 0.95)
    return badge_svg("sun", [l, r, burst])


def ic_peace():
    # P85: PALM toward the viewer - index + middle up in a V, ring and little finger folded down over the palm with
    # the thumb holding them (we see the finger pads and the palm crease, never the back of the hand)
    g = Glyph("skin")
    g.ell(128, 170, 42, 40)
    g.cap(110, 146, 92, 60, 22).cap(146, 146, 166, 60, 22)
    g.cap(84, 182, 74, 152, 20)
    fold = Glyph("skin").cap(116, 150, 150, 156, 18).cap(118, 172, 150, 174, 17)        # folded ring + little fingers
    thumb = Glyph("skin").cap(86, 178, 128, 164, 18)                                      # thumb across them
    lines = (line("M 102 200 q 26 10 52 0", 4, "#d99a72", 0.75) + dot(150, 154, 4, "#ffb3a0", 0.8) + dot(150, 174, 4, "#ffb3a0", 0.8)
             + sheen(96, 80, 5, 12, -10, 0.85))
    return badge_svg("lilac", [g, fold, thumb, lines])


def ic_heart():
    # P86: finger-heart hands - two curved hands whose fingertips meet at the top centre (the lobes) and whose thumbs
    # touch at the bottom (the point), an open heart-shaped gap in the middle
    l = Glyph("skin")
    l.path("M 126 92 C 112 60 64 58 56 92 C 50 120 70 152 98 172 C 108 180 118 190 124 204 L 112 206 "
           "C 104 192 92 184 80 176 C 46 154 26 120 36 86 C 48 42 112 40 134 84 Z")
    r = Glyph("skin")
    r.path("M 130 92 C 144 60 192 58 200 92 C 206 120 186 152 158 172 C 148 180 138 190 132 204 L 144 206 "
           "C 152 192 164 184 176 176 C 210 154 230 120 220 86 C 208 42 144 40 122 84 Z")
    inner = '<path d="%s" fill="#ff8f9d" opacity="0.55"/>' % heart_d(128, 128, 40)
    nails = dot(124, 88, 5, "#fff", 0.7) + dot(132, 88, 5, "#fff", 0.7)
    return badge_svg("rose", [inner, l, r, nails])


def ic_cute():
    g = face(128, 132, 74, "pink")
    g.top(happy_eyes(128, 124, 28, 8)).top(blush(84, 150, 13)).top(blush(172, 150, 13))
    g.top('<ellipse cx="128" cy="164" rx="12" ry="14" fill="#a83a3a" stroke="%s" stroke-width="5"/>' % INK)
    h = Glyph("red").path(heart_d(198, 62, 20))
    return badge_svg("berry", [g, h])


def ic_cool():
    g = face(128, 132, 74, "gold")
    g.top('<path d="M 66 112 L 190 112 L 184 136 Q 174 150 154 148 Q 138 146 134 128 L 122 128 Q 118 146 102 148 Q 82 150 72 136 Z" fill="%s"/>' % INK)
    g.top(sheen(98, 122, 12, 4, -12, 0.7))
    g.top(line("M 104 168 q 30 14 52 -6", 8))
    return badge_svg("sky", [g])


def ic_shrug():
    g = face(128, 128, 62, "gold")
    g.top(dot(106, 122, 8)).top(dot(150, 122, 8)).top(line("M 92 100 l 22 -8 M 142 92 l 22 8", 7)).top(line("M 110 156 q 18 -8 36 0", 7))
    l = Glyph("skin").cap(56, 164, 34, 118, 22)
    r = Glyph("skin").cap(200, 164, 222, 118, 22)
    return badge_svg("tangerine", [l, r, g])


def ic_cheer():
    g = face(128, 150, 56, "gold")
    g.top(happy_eyes(128, 142, 20, 7))
    g.top('<path d="M 106 160 Q 128 162 150 160 Q 146 188 128 188 Q 110 188 106 160 Z" fill="#a83a3a" stroke="%s" stroke-width="5"/>' % INK)
    arms = Glyph("skin").cap(82, 150, 58, 78, 20).cap(174, 150, 198, 78, 20).circ(56, 70, 20).circ(200, 70, 20)
    conf = "".join('<rect x="%d" y="%d" width="16" height="9" rx="3" fill="%s" stroke="%s" stroke-width="2.5" transform="rotate(25 %d %d)"/>' % (
        x, y, c, INK, x, y) for x, y, c in ((122, 46, "#ff6f8a"), (96, 74, "#6cc6ff"), (152, 70, "#ffe066")))
    return badge_svg("leaf", [arms, g, conf])


def ic_bow():
    g = Glyph("purple")
    g.cap(92, 206, 96, 140, 30)
    g.cap(96, 132, 160, 112, 40)
    g.circ(190, 128, 26)
    g.cap(158, 122, 156, 172, 15)
    return badge_svg("peach", [g, '<rect x="52" y="214" width="152" height="9" rx="4.5" fill="#fff" opacity="0.7"/>'])


def ic_dance():
    n = Glyph("purple").circ(94, 180, 27).circ(172, 160, 27).cap(116, 176, 118, 72, 14).cap(194, 156, 196, 52, 14)
    n.path("M 112 66 L 202 46 L 202 78 L 112 98 Z")
    return badge_svg("berry", [n])


def ic_think():
    b = Glyph("white").path("M 72 142 C 42 142 34 106 58 94 C 54 62 94 46 114 66 C 130 38 178 42 182 76 C 216 78 224 122 194 134 "
                            "C 198 162 162 174 146 158 C 130 176 90 174 72 142 Z").circ(66, 190, 14).circ(44, 218, 9)
    dots = "".join(dot(x, 108, 9, "#7a6658") for x in (100, 130, 160))
    return badge_svg("teal", [b, dots])


def ic_yawn():
    g = face(128, 134, 72, "gold")
    g.top(line("M 88 124 q 12 10 24 0", 7)).top(line("M 144 124 q 12 10 24 0", 7))
    g.top('<ellipse cx="128" cy="168" rx="16" ry="20" fill="#a83a3a" stroke="%s" stroke-width="5"/>' % INK)
    z = '<text x="186" y="80" font-family="Nunito, sans-serif" font-size="46" font-weight="900" fill="#fff" stroke="%s" stroke-width="4">z</text>' % INK
    return badge_svg("lilac", [g, z])


def ic_thumbs_up():
    return badge_svg("mint", thumb_glyph())


def ic_sit():
    g = Glyph("purple")
    g.circ(110, 76, 26)                         # head
    g.cap(104, 108, 98, 168, 40)                # back, leaning in
    g.cap(104, 172, 160, 132, 24)               # thigh, knee up
    g.cap(160, 132, 168, 196, 22)               # shin down to the ground
    g.cap(112, 120, 156, 142, 15)               # arms hugging the knees
    return badge_svg("sky", [g, '<rect x="52" y="200" width="152" height="9" rx="4.5" fill="#fff" opacity="0.7"/>'])


ICONS = {
    "wave": ic_wave, "point": ic_point, "laugh": ic_laugh, "clap": ic_clap, "peace": ic_peace, "heart": ic_heart,
    "cute": ic_cute, "cool": ic_cool, "shrug": ic_shrug, "cheer": ic_cheer, "bow": ic_bow, "dance": ic_dance,
    "think": ic_think, "yawn": ic_yawn, "thumbs_up": ic_thumbs_up, "sit": ic_sit,
}


def main(argv):
    only = [a for a in argv if not a.startswith("-")]
    prev = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
    os.makedirs(OUT_ST, exist_ok=True)
    os.makedirs(OUT_IC, exist_ok=True)
    done = []
    for k, fn in STICKERS.items():
        if only and k not in only: continue
        rasterize(fn(), os.path.join(OUT_ST, k + ".png"), 256)
        done.append(os.path.join(OUT_ST, k + ".png"))
    for k, fn in ICONS.items():
        if only and k not in only: continue
        rasterize(fn(), os.path.join(OUT_IC, k + ".png"), 256)
        done.append(os.path.join(OUT_IC, k + ".png"))
    print("badges:", len(done))
    if prev:
        _preview(done, prev)


def _preview(files, out):
    """Contact sheet at 128 px and at 48 px (the readability check)."""
    from PIL import Image
    big = [Image.open(f).convert("RGBA").resize((128, 128), Image.LANCZOS) for f in files]
    small = [Image.open(f).convert("RGBA").resize((48, 48), Image.LANCZOS) for f in files]
    cols = 13
    rows = (len(files) + cols - 1) // cols
    W = cols * 136 + 8
    sheet = Image.new("RGB", (W, rows * 136 + rows * 56 + 16), (128, 156, 104))
    for i, im in enumerate(big):
        sheet.paste(im, (8 + (i % cols) * 136, 8 + (i // cols) * 136), im)
    y0 = rows * 136 + 12
    for i, im in enumerate(small):
        sheet.paste(im, (8 + (i % cols) * 136 + 40, y0 + (i // cols) * 56), im)
    sheet.save(out)


if __name__ == "__main__":
    main(sys.argv[1:])
