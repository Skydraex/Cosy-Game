"""Hearthvale emote art (SPEC v30), drawn from code: quick-emote stickers and emote-wheel icons.

    python3 tools/emotes/make_stickers.py          # -> assets/custom/emotes/stickers/<id>.png (256 px)
                                                    #    assets/custom/emotes/icons/<id>.png    (128 px)
Needs rsvg-convert (librsvg). Original Hearthvale designs only.

Style: die-cut stickers. Every glyph is built from simple primitives (round-capped capsules, circles, SVG paths) and
drawn in four passes so overlapping parts melt into one silhouette:
    soft shadow -> thick cream die-cut border -> warm ink outline -> fills -> highlights / details
Colours are the UiStyle palette (cream, wood ink, berry, gold, leaf, sky, plum).
"""
import math, os, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT_ST = os.path.join(ROOT, "assets/custom/emotes/stickers")
OUT_IC = os.path.join(ROOT, "assets/custom/emotes/icons")

CREAM = "#fbf4e6"
INK = "#5e3f27"          # WOOD_DARK: outlines
INK_SOFT = "#74604f"
BERRY = "#d9675a"
BERRY_D = "#b54d40"
PINK = "#f19aa6"
GOLD = "#f0b443"
GOLD_D = "#c98a24"
LEAF = "#6aa84a"
LEAF_D = "#467a2f"
SKY = "#6aa9d4"
SKY_D = "#3a7aa6"
PLUM = "#9b7cc6"
HAND = "#ffd9b8"          # a soft warm peach that reads as "a hand" on any skin tone choice
HAND_D = "#e9b48f"
WHITE = "#ffffff"


class G:
    """A glyph: a list of shapes. Each shape is (kind, params, fill). Outline/border passes use the same geometry."""
    def __init__(self):
        self.shapes = []      # silhouette shapes (get outline + border)
        self.details = []     # raw svg drawn on top (no outline)

    def cap(self, x1, y1, x2, y2, w, fill):
        self.shapes.append(("cap", (x1, y1, x2, y2, w), fill))
        return self

    def circ(self, x, y, r, fill):
        self.shapes.append(("circ", (x, y, r), fill))
        return self

    def ell(self, x, y, rx, ry, fill, rot=0.0):
        self.shapes.append(("ell", (x, y, rx, ry, rot), fill))
        return self

    def path(self, d, fill):
        self.shapes.append(("path", d, fill))
        return self

    def detail(self, svg):
        self.details.append(svg)
        return self


def _shape_svg(kind, p, fill, extra):
    """extra = extra stroke width around the shape (0 = plain fill)."""
    if kind == "cap":
        x1, y1, x2, y2, w = p
        return ('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>'
                % (x1, y1, x2, y2, fill, w + 2 * extra))
    if kind == "circ":
        x, y, r = p
        return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>' % (x, y, r + extra, fill)
    if kind == "ell":
        x, y, rx, ry, rot = p
        return ('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" transform="rotate(%.1f %.1f %.1f)"/>'
                % (x, y, rx + extra, ry + extra, fill, rot, x, y))
    if kind == "path":
        if extra <= 0:
            return '<path d="%s" fill="%s"/>' % (p, fill)
        return ('<path d="%s" fill="%s" stroke="%s" stroke-width="%.1f" stroke-linejoin="round" stroke-linecap="round"/>'
                % (p, fill, fill, 2 * extra))
    return ""


def render_svg(g, size=256, border=13, outline=4.5, shadow=True, disc=None):
    """g is authored in a 256x256 box. disc = backing circle colour for icons (None = die-cut sticker)."""
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 256 256">' % (size, size),
             '<defs><filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="5"/></filter></defs>']
    if disc:
        parts.append('<circle cx="128" cy="132" r="118" fill="#3f2d21" opacity="0.18" filter="url(#sh)"/>')
        parts.append('<circle cx="128" cy="128" r="118" fill="%s" stroke="%s" stroke-width="5"/>' % (disc, INK))
        parts.append('<circle cx="128" cy="128" r="106" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="4"/>')
    if shadow and not disc:
        parts.append('<g transform="translate(0,7)" opacity="0.28" filter="url(#sh)">')
        parts += [_shape_svg(k, p, "#3f2d21", border) for k, p, _ in g.shapes]
        parts.append('</g>')
    if not disc:
        parts += [_shape_svg(k, p, CREAM, border) for k, p, _ in g.shapes]
    parts += [_shape_svg(k, p, INK, outline) for k, p, _ in g.shapes]
    parts += [_shape_svg(k, p, f, 0) for k, p, f in g.shapes]
    parts += g.details
    parts.append('</svg>')
    return "\n".join(parts)


def rasterize(svg, out, size):
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as f:
        f.write(svg)
        tmp = f.name
    subprocess.check_call(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", out, tmp])
    os.unlink(tmp)


# ------------------------------------------------------------------ building blocks
def heart_path(cx, cy, s):
    """A plump heart centred at (cx, cy), s = half width."""
    return ("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f "
            "C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f Z") % (
        cx, cy + s * 0.95,
        cx - s * 0.35, cy + s * 0.65, cx - s * 1.05, cy + s * 0.25, cx - s * 1.0, cy - s * 0.3,
        cx - s * 0.95, cy - s * 0.95, cx - s * 0.2, cy - s * 1.0, cx, cy - s * 0.45,
        cx + s * 0.2, cy - s * 1.0, cx + s * 0.95, cy - s * 0.95, cx + s * 1.0, cy - s * 0.3,
        cx + s * 1.05, cy + s * 0.25, cx + s * 0.35, cy + s * 0.65, cx, cy + s * 0.95)


def star_path(cx, cy, r_out, r_in, n=4, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot + i * 180.0 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    # soft star: quadratic curves through the inner points
    d = "M %.1f %.1f " % pts[0]
    for i in range(1, len(pts) + 1, 2):
        q = pts[i % len(pts)]
        e = pts[(i + 1) % len(pts)]
        d += "Q %.1f %.1f %.1f %.1f " % (q[0] + (cx - q[0]) * 0.15, q[1] + (cy - q[1]) * 0.15, e[0], e[1])
    return d + "Z"


def hand_open(g, cx, cy, s=1.0, tilt=0.0, fill=HAND):
    """An open palm, fingers up (a wave). tilt in degrees."""
    def rot(x, y):
        a = math.radians(tilt)
        dx, dy = (x - cx), (y - cy)
        return cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)
    g.ell(*rot(cx, cy + 18 * s), 40 * s, 44 * s, fill, tilt)
    for fx, top, w in ((-30, -62, 19), (-10, -76, 20), (11, -74, 20), (30, -58, 18)):
        x1, y1 = rot(cx + fx * s, cy - 2 * s)
        x2, y2 = rot(cx + fx * s * 1.12, cy + top * s)
        g.cap(x1, y1, x2, y2, w * s, fill)
    x1, y1 = rot(cx - 34 * s, cy + 26 * s)
    x2, y2 = rot(cx - 64 * s, cy - 4 * s)
    g.cap(x1, y1, x2, y2, 20 * s, fill)
    return g


def fist(g, cx, cy, s=1.0, fill=HAND):
    """A rounded fist seen from the side, knuckles to the right."""
    g.path("M %.1f %.1f q %.1f %.1f %.1f %.1f l %.1f %.1f q %.1f %.1f %.1f %.1f l %.1f %.1f q %.1f %.1f %.1f %.1f Z" % (
        cx - 42 * s, cy - 30 * s, 0, -14 * s, 16 * s, -14 * s, 56 * s, 0, 26 * s, 0, 26 * s, 26 * s, 0, 40 * s,
        0, 26 * s, -26 * s, 26 * s), fill)
    return g


def finger_lines(cx, cy, s, n=3):
    out = ""
    for i in range(n):
        y = cy - 8 * s + i * 16 * s
        out += '<path d="M %.1f %.1f q %.1f %.1f %.1f %.1f" stroke="%s" stroke-width="%.1f" fill="none" stroke-linecap="round" opacity="0.55"/>' % (
            cx + 8 * s, y, 10 * s, 0, 18 * s, 4 * s, HAND_D, 4 * s)
    return out


def face(g, cx, cy, r, fill=GOLD):
    g.circ(cx, cy, r, fill)
    return g


def shine(cx, cy, rx, ry, rot=-30, op=0.55):
    return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#ffffff" opacity="%.2f" transform="rotate(%.1f %.1f %.1f)"/>' % (
        cx, cy, rx, ry, op, rot, cx, cy)


def blush(cx, cy, r=11):
    return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity="0.7"/>' % (cx, cy, r, r * 0.62, PINK)


def stroke(d, w=7, col=INK, extra=""):
    return '<path d="%s" stroke="%s" stroke-width="%.1f" fill="none" stroke-linecap="round" stroke-linejoin="round" %s/>' % (d, col, w, extra)


def text(t, x, y, size, col=INK, weight=800):
    return ('<text x="%.1f" y="%.1f" font-family="Nunito, Fredoka, sans-serif" font-size="%d" font-weight="%d" '
            'fill="%s" text-anchor="middle">%s</text>' % (x, y, size, weight, col, t))


# ------------------------------------------------------------------ stickers (quick emotes)
def st_heart():
    g = G().path(heart_path(128, 132, 84), BERRY)
    g.detail(shine(92, 92, 20, 12, -35, 0.6)).detail(shine(112, 80, 6, 4, -35, 0.7))
    g.detail('<path d="%s" fill="%s" opacity="0.35"/>' % (heart_path(140, 150, 40), BERRY_D))
    return g


def st_wave():
    g = hand_open(G(), 138, 150, 1.05, 14)
    g.detail(stroke("M 46 70 q -16 26 0 52", 8, GOLD_D)).detail(stroke("M 214 96 q 16 26 0 52", 8, GOLD_D))
    g.detail(stroke("M 30 58 q -24 38 0 78", 6, GOLD, 'opacity="0.8"'))
    return g


def st_beckon():
    # AD rounds 78 + 81: an upright palm facing you, all four fingers folding forward toward you (seen as short rounded
    # stubs with fingertips showing), with "come" motion arcs curling in toward the palm. Reads as beckoning, not a hand
    # lying on its back.
    g = G()
    g.ell(128, 160, 50, 54, HAND)                          # palm, upright, facing the viewer
    g.cap(80, 176, 56, 140, 22, HAND)                      # thumb out to the side, up
    for x, h in ((96, 18), (120, 22), (144, 22), (166, 16)):   # fingers folded toward the viewer: short stubs on top
        g.cap(x, 118, x + 2, 118 - h, 22, HAND)
    for x, h in ((96, 18), (120, 22), (144, 22), (166, 16)):   # fingertips / nails facing us
        g.detail('<ellipse cx="%d" cy="%d" rx="7" ry="5" fill="#ffffff" opacity="0.55"/>' % (x + 2, 118 - h + 4))
    g.detail(stroke("M 92 122 Q 132 134 172 122", 4, HAND_D, 'opacity="0.7"'))      # the fold line of the fingers
    g.detail(stroke("M 104 176 q 24 10 48 0", 4, HAND_D, 'opacity="0.55"'))
    # motion: two arcs above the fingers curling down toward the palm, with an arrow head
    g.detail(stroke("M 96 70 Q 128 40 160 70", 8, LEAF_D))
    g.detail(stroke("M 150 60 L 162 72 L 146 78", 8, LEAF_D))
    g.detail(stroke("M 80 52 Q 128 10 176 52", 6, LEAF, 'opacity="0.85"'))
    return g


def st_exclaim():
    g = G()
    g.path("M 128 26 C 186 26 226 62 226 112 C 226 160 188 194 136 196 L 112 232 L 106 194 "
           "C 60 188 30 156 30 112 C 30 62 70 26 128 26 Z", CREAM)
    g.detail('<rect x="113" y="52" width="30" height="90" rx="15" fill="%s"/>' % GOLD_D)
    g.detail('<rect x="113" y="50" width="30" height="86" rx="15" fill="%s"/>' % GOLD)
    g.detail('<circle cx="128" cy="168" r="17" fill="%s"/>' % GOLD_D)
    g.detail('<circle cx="128" cy="166" r="16" fill="%s"/>' % GOLD)
    g.detail(shine(121, 70, 4, 12, 0, 0.6))
    return g


def st_question():
    g = G()
    g.path("M 128 26 C 186 26 226 62 226 112 C 226 160 188 194 136 196 L 112 232 L 106 194 "
           "C 60 188 30 156 30 112 C 30 62 70 26 128 26 Z", CREAM)
    g.detail(stroke("M 96 82 C 96 48 160 46 160 84 C 160 110 128 108 128 136", 28, SKY_D))
    g.detail(stroke("M 96 80 C 96 46 160 44 160 82 C 160 108 128 106 128 134", 26, SKY))
    g.detail('<circle cx="128" cy="170" r="16" fill="%s"/>' % SKY_D)
    g.detail('<circle cx="128" cy="168" r="15" fill="%s"/>' % SKY)
    return g


def st_sparkle():
    g = G().path(star_path(118, 134, 92, 26), GOLD)
    g.path(star_path(196, 62, 34, 10), GOLD)
    g.path(star_path(204, 196, 22, 7), PINK)
    g.detail(shine(96, 108, 10, 18, -40, 0.55))
    return g


def st_laugh():
    g = face(G(), 128, 132, 92)
    g.detail(stroke("M 72 112 q 16 -22 32 0", 9)).detail(stroke("M 152 112 q 16 -22 32 0", 9))
    g.detail('<path d="M 80 140 Q 128 144 176 140 Q 170 200 128 202 Q 86 200 80 140 Z" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/>' % (BERRY_D, INK))
    g.detail('<path d="M 100 178 Q 128 168 156 178 Q 146 198 128 198 Q 110 198 100 178 Z" fill="%s"/>' % PINK)
    g.detail(blush(66, 146)).detail(blush(190, 146))
    g.detail('<path d="M 204 92 q 18 22 4 38 q -14 -12 -4 -38 Z" fill="%s" stroke="%s" stroke-width="4"/>' % ("#bfe3f5", SKY_D))
    g.detail(shine(96, 74, 22, 10, -25, 0.45))
    return g


def st_thumbsup():
    g = G()
    g.cap(66, 136, 66, 196, 34, LEAF)                      # sleeve cuff
    g.cap(116, 164, 166, 164, 74, HAND)                    # the fist, knuckles to the right
    g.cap(104, 132, 96, 54, 30, HAND)                      # thumb up
    g.detail(finger_lines(160, 160, 1.0, 3))
    g.detail(shine(92, 76, 5, 13, -8, 0.6))
    g.detail(stroke("M 150 66 l 14 -16 M 172 90 l 22 -6 M 128 46 l 2 -22", 7, GOLD_D))
    return g


def st_follow():
    g = G()
    g.path("M 40 168 C 70 108 120 96 160 112 L 168 82 L 226 140 L 152 172 L 160 142 "
           "C 128 130 94 140 72 188 Z", LEAF)
    g.detail(shine(108, 120, 26, 6, -18, 0.45))
    for i, (x, y) in enumerate(((44, 214), (76, 222), (110, 222))):
        g.detail('<circle cx="%d" cy="%d" r="%d" fill="%s" opacity="0.85"/>' % (x, y, 8 - i, LEAF_D))
    return g


def st_thanks():
    g = G()
    g.cap(128, 150, 120, 232, 12, LEAF)                    # stem
    g.ell(98, 206, 30, 14, LEAF, -30)                      # leaf
    for i in range(5):
        a = math.radians(-90 + i * 72)
        g.ell(128 + 46 * math.cos(a), 108 + 46 * math.sin(a), 34, 30, PINK, math.degrees(a))
    g.circ(128, 108, 30, GOLD)
    g.detail(shine(118, 98, 10, 6, -30, 0.6))
    g.detail('<path d="%s" fill="%s"/>' % (heart_path(206, 200, 22), BERRY))
    return g


STICKERS = {
    "heart": st_heart, "wave": st_wave, "come_here": st_beckon, "exclaim": st_exclaim, "question": st_question,
    "sparkle": st_sparkle, "laugh": st_laugh, "thumbs_up": st_thumbsup, "follow_me": st_follow, "thank_you": st_thanks,
}


# ------------------------------------------------------------------ emote-wheel icons (on a disc)
def ic_glyph_face(mouth="smile", eyes="dot", extra=None, fill=GOLD):
    g = face(G(), 128, 132, 74, fill)
    if eyes == "dot":
        g.detail('<circle cx="100" cy="120" r="9" fill="%s"/><circle cx="156" cy="120" r="9" fill="%s"/>' % (INK, INK))
    elif eyes == "happy":
        g.detail(stroke("M 88 122 q 12 -16 24 0", 8)).detail(stroke("M 144 122 q 12 -16 24 0", 8))
    elif eyes == "sleepy":
        g.detail(stroke("M 88 120 q 12 10 24 0", 7)).detail(stroke("M 144 120 q 12 10 24 0", 7))
    elif eyes == "shades":
        g.detail('<path d="M 70 108 L 186 108 L 180 132 Q 170 146 152 144 Q 136 142 132 124 L 124 124 Q 120 142 104 144 Q 86 146 76 132 Z" fill="%s"/>' % INK)
        g.detail(shine(96, 118, 10, 4, -15, 0.5))
    if mouth == "smile":
        g.detail(stroke("M 100 160 q 28 22 56 0", 8))
    elif mouth == "open":
        g.detail('<path d="M 96 152 Q 128 154 160 152 Q 156 192 128 192 Q 100 192 96 152 Z" fill="%s" stroke="%s" stroke-width="5"/>' % (BERRY_D, INK))
    elif mouth == "o":
        g.detail('<ellipse cx="128" cy="168" rx="16" ry="20" fill="%s" stroke="%s" stroke-width="5"/>' % (BERRY_D, INK))
    elif mouth == "flat":
        g.detail(stroke("M 108 166 q 20 -6 40 0", 7))
    if extra:
        g.detail(extra)
    return g


def ic_person(pose):
    """Tiny round person silhouettes for sit and bow."""
    g = G()
    c = PLUM
    if pose == "sit":
        g.circ(112, 70, 28, c)
        g.cap(112, 104, 118, 160, 40, c)
        g.cap(118, 170, 186, 176, 26, c)
        g.cap(186, 176, 196, 214, 22, c)
        g.cap(108, 120, 150, 150, 18, c)
        g.detail('<rect x="40" y="200" width="176" height="10" rx="5" fill="%s" opacity="0.6"/>' % LEAF_D)
    else:   # a polite bow from the hips, seen from the side
        g.cap(92, 214, 96, 140, 30, c)                     # legs
        g.cap(96, 132, 164, 112, 42, c)                    # torso, bent forward
        g.circ(196, 132, 28, c)                            # head, bowed
        g.cap(160, 124, 158, 178, 16, c)                   # arm hanging
        g.detail('<rect x="40" y="222" width="176" height="10" rx="5" fill="%s" opacity="0.6"/>' % LEAF_D)
    return g


def ic_hands_clap():
    g = G()
    hand_open(g, 104, 144, 0.72, -24)
    hand_open(g, 156, 144, 0.72, 24)
    g.detail(stroke("M 128 44 l 0 -18 M 92 54 l -10 -14 M 164 54 l 10 -14", 7, GOLD_D))
    return g


def ic_point():
    g = G()
    g.ell(98, 150, 46, 40, HAND, 0)
    g.cap(120, 128, 214, 118, 24, HAND)                    # index pointing right
    g.cap(82, 120, 66, 92, 20, HAND)                       # thumb up
    g.detail(finger_lines(112, 150, 1.0, 3))
    return g


def ic_peace():
    g = G()
    g.ell(128, 172, 44, 40, HAND)
    g.cap(110, 150, 92, 60, 22, HAND)
    g.cap(144, 150, 166, 60, 22, HAND)
    g.cap(90, 178, 78, 150, 20, HAND)
    return g


def ic_heart_hands():
    g = G().path(heart_path(128, 112, 62), BERRY)
    g.cap(70, 200, 104, 156, 26, HAND).cap(186, 200, 152, 156, 26, HAND)
    g.detail(shine(102, 84, 14, 8, -35, 0.6))
    return g


def ic_cute():
    return ic_glyph_face("o", "happy", blush(90, 150, 13) + blush(166, 150, 13) +
                         '<path d="%s" fill="%s"/>' % (heart_path(196, 62, 20), BERRY), PINK)


def ic_shrug():
    g = ic_glyph_face("flat", "dot")
    g.detail(stroke("M 86 96 l 22 -6 M 148 90 l 22 6", 7))
    g.cap(40, 120, 30, 90, 20, HAND).cap(216, 120, 226, 90, 20, HAND)
    return g


def ic_cheer():
    g = face(G(), 128, 156, 58, GOLD)
    g.cap(70, 150, 52, 74, 18, HAND).cap(186, 150, 204, 74, 18, HAND)
    g.circ(52, 66, 20, HAND).circ(204, 66, 20, HAND)
    g.detail(stroke("M 102 150 q 10 -12 20 0", 7)).detail(stroke("M 136 150 q 10 -12 20 0", 7))
    g.detail('<path d="M 106 170 Q 128 172 150 170 Q 146 198 128 198 Q 110 198 106 170 Z" fill="%s" stroke="%s" stroke-width="4"/>' % (BERRY_D, INK))
    for x, y, col in ((128, 46, BERRY), (96, 70, SKY), (160, 72, PLUM), (128, 92, GOLD_D)):
        g.detail('<rect x="%d" y="%d" width="16" height="9" rx="3" fill="%s" transform="rotate(25 %d %d)"/>' % (x, y, col, x, y))
    return g


def ic_dance():
    g = G()
    g.circ(92, 182, 30, PLUM).circ(176, 160, 30, PLUM)
    g.cap(116, 176, 118, 70, 14, PLUM).cap(200, 154, 202, 50, 14, PLUM)
    g.path("M 112 64 L 208 44 L 208 76 L 112 96 Z", PLUM)
    return g


def ic_think():
    g = G()
    g.path("M 70 140 C 40 140 30 104 56 92 C 52 60 92 44 112 64 C 128 36 176 40 180 74 C 214 76 222 120 192 132 "
           "C 196 160 160 172 144 156 C 128 174 88 172 70 140 Z", CREAM)
    g.circ(66, 186, 14, CREAM).circ(42, 218, 9, CREAM)
    g.detail('<circle cx="100" cy="108" r="8" fill="%s"/><circle cx="130" cy="108" r="8" fill="%s"/><circle cx="160" cy="108" r="8" fill="%s"/>' % (INK_SOFT, INK_SOFT, INK_SOFT))
    return g


def ic_yawn():
    return ic_glyph_face("o", "sleepy", text("z", 196, 84, 44, SKY_D) + text("z", 216, 52, 30, SKY_D), GOLD)


ICONS = {
    "wave": lambda: hand_open(G(), 132, 150, 0.95, 14),
    "point": ic_point, "laugh": lambda: ic_glyph_face("open", "happy"),
    "clap": ic_hands_clap, "peace": ic_peace, "heart": ic_heart_hands, "cute": ic_cute,
    "cool": lambda: ic_glyph_face("smile", "shades"), "shrug": ic_shrug, "cheer": ic_cheer,
    "bow": lambda: ic_person("bow"), "dance": ic_dance, "think": ic_think, "yawn": ic_yawn,
    "thumbs_up": st_thumbsup, "sit": lambda: ic_person("sit"),
}


def main(argv):
    only = [a for a in argv if not a.startswith("-")]
    os.makedirs(OUT_ST, exist_ok=True)
    os.makedirs(OUT_IC, exist_ok=True)
    for k, fn in STICKERS.items():
        if only and k not in only: continue
        rasterize(render_svg(fn()), os.path.join(OUT_ST, k + ".png"), 256)
        print("sticker", k)
    for k, fn in ICONS.items():
        if only and k not in only: continue
        g = fn()
        rasterize(_icon_svg(g), os.path.join(OUT_IC, k + ".png"), 128)
        print("icon", k)


def _icon_svg(g):
    """The glyph scaled to 78 % inside a cream disc with an ink rim (wheel slots, editor, codex)."""
    inner = render_svg(g, 256, border=0, outline=5.5, shadow=False)
    body = inner.split("</defs>", 1)[1].rsplit("</svg>", 1)[0]
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256">'
            '<circle cx="128" cy="128" r="122" fill="%s" stroke="%s" stroke-width="6"/>'
            '<circle cx="128" cy="128" r="110" fill="none" stroke="#ffffff" stroke-opacity="0.45" stroke-width="4"/>'
            '<g transform="translate(128 132) scale(0.74) translate(-128 -128)">%s</g></svg>') % (CREAM, "#b98a5c", body)


if __name__ == "__main__":
    main(sys.argv[1:])
