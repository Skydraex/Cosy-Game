"""Generates every Hearthvale critter as a GLB in assets/custom/wildlife/.
Run:  source /home/claude/tools/bpyenv/bin/activate && python tools/wildlife/gen_wildlife.py [name ...]

Node names the game animates (see src/wildlife/README.md):
  Body (root mesh) > Head > EarL/EarR, EyeL/EyeR (blink), Throat (frog croak sac)
  Body > LegFL/LegFR/LegBL/LegBR (or FootL/FootR), Tail, WingL/WingR
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from wl_lib import *

EYE = "#2a2230"
HI = "#ffffff"
BLUSH = "#ff9fae"


def mirror_x(loc, s):
    return (loc[0] * s, loc[1], loc[2])


def add_eyes(c, group, cx, y, z, r, sx=0.85, sy=0.6, sz=1.1, iris=None, blink_nodes=True, tilt=0.0):
    """Glossy dark eyes with a white catch-light. If blink_nodes, each eye is its own node EyeL/EyeR
    (pivot at eye centre) so code can squash it for blinks."""
    for s, nm in ((-1, "EyeL"), (1, "EyeR")):
        loc = (cx * s, y, z)
        g = group
        if blink_nodes:
            g = c.node(nm, loc, parent=group)
        if iris:
            c.add(g, ball(r * 1.05, loc=loc, scale=(sx, sy, sz)), iris, mat="gloss")
            c.add(g, ball(r * 0.6, loc=(loc[0] + s * r * 0.05, loc[1] + r * 0.32, loc[2]), scale=(sx, sy, sz)), EYE, mat="gloss")
        else:
            c.add(g, ball(r, loc=loc, scale=(sx, sy, sz)), EYE, mat="gloss")
        c.add(g, ball(r * 0.32, loc=(loc[0] - s * r * 0.25 * 0 + s * r * 0.15, loc[1] + r * 0.5, loc[2] + r * 0.42)), HI, mat="gloss")
        c.add(g, ball(r * 0.14, loc=(loc[0] - s * r * 0.2, loc[1] + r * 0.55, loc[2] - r * 0.35)), HI, mat="gloss")


def blush(c, group, x, y, z, r, rot_z=50):
    """Soft pink cheek patches facing side-front (rot_z: how far round to the side, degrees)."""
    for s in (-1, 1):
        a = math.radians(rot_z)
        center = (x * s - s * math.sin(a), y - math.cos(a), z)
        c.add(group, patch(r * 1.15, (x * s, y, z), center, flat=0.28), BLUSH, mat="soft")


# =====================================================================================  RABBIT
def rabbit(name, top, bot, bel, inner="#f6b3bc"):
    c = Critter(name)
    belly_fn = belly(top, bot, bel, 0.02, 0.26, lambda co: max(0.035 - co.y, co.z - 0.21), soft=0.05)
    c.add("Body", egg(0.125, 0.155, 0.125, loc=(0, -0.03, 0.135), fat_bottom=0.22, rot=(-12, 0, 0)), belly_fn)
    # head
    c.node("Head", (0, 0.07, 0.235))
    hf = belly(top, bot, bel, 0.25, 0.43, lambda co: max(co.z - 0.315, 0.16 - co.y), soft=0.04)
    c.add("Head", egg(0.118, 0.105, 0.1, loc=(0, 0.11, 0.335), fat_bottom=0.15), hf)
    for s in (-1, 1):
        c.add("Head", ball(0.043, loc=(0.028 * s, 0.19, 0.3), scale=(1, 0.9, 0.85)), bel)
    c.add("Head", ball(0.017, loc=(0, 0.222, 0.326), scale=(1.2, 0.8, 0.8)), "#f07a96", mat="gloss")
    add_eyes(c, "Head", 0.058, 0.188, 0.36, 0.025)
    blush(c, "Head", 0.082, 0.172, 0.312, 0.02)
    # ears (long, puffy, slightly drooping tips)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.042 * s, 0.085, 0.41)
        c.node(nm, pv, parent="Head")
        outer = egg(0.034, 0.017, 0.105, loc=(0, 0, 0.095))
        inn = egg(0.021, 0.008, 0.078, loc=(0, 0.012, 0.095))
        for bm, col in ((outer, grad(top, bot, 0.0, 0.2)), (inn, inner)):
            xf(bm, rot=(-12, s * 14, 0))
            xf(bm, loc=pv)
            c.add(nm, bm, col, mat="soft" if col == inner else "fur")
    # tail puff
    c.node("Tail", (0, -0.17, 0.11))
    c.add("Tail", ball(0.045, loc=(0, -0.19, 0.12)), "#fbf6ee")
    # hind legs (big feet) + front paws
    for s, nm in ((-1, "LegBL"), (1, "LegBR")):
        pv = (0.082 * s, -0.06, 0.08)
        c.node(nm, pv)
        c.add(nm, egg(0.05, 0.075, 0.062, loc=(0.085 * s, -0.05, 0.075)), grad(top, bot, 0.0, 0.15))
        c.add(nm, egg(0.032, 0.072, 0.022, loc=(0.088 * s, 0.01, 0.022)), bel)
    for s, nm in ((-1, "LegFL"), (1, "LegFR")):
        pv = (0.045 * s, 0.075, 0.13)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.046 * s, 0.095, 0.06), (0.047 * s, 0.105, 0.025)], [0.024, 0.021, 0.02]), grad(top, bot, 0.0, 0.13))
        c.add(nm, ball(0.025, loc=(0.047 * s, 0.112, 0.02), scale=(1, 1.2, 0.8)), bel)
    return c


# =====================================================================================  SQUIRREL
def squirrel():
    top, bot, bel = "#de8a4c", "#b8602f", "#fbe9d0"
    c = Critter("squirrel")
    c.add("Body", egg(0.075, 0.1, 0.09, loc=(0, -0.015, 0.095), fat_bottom=0.25, rot=(-20, 0, 0)),
          belly(top, bot, bel, 0.02, 0.18, lambda co: max(0.02 - co.y, co.z - 0.15), soft=0.04))
    c.node("Head", (0, 0.05, 0.16))
    c.add("Head", egg(0.078, 0.075, 0.068, loc=(0, 0.08, 0.215)),
          belly(top, bot, bel, 0.16, 0.28, lambda co: max(co.z - 0.2, 0.11 - co.y), soft=0.035))
    c.add("Head", egg(0.035, 0.04, 0.03, loc=(0, 0.14, 0.198)), bel)
    c.add("Head", ball(0.012, loc=(0, 0.177, 0.205)), "#4a3030", mat="gloss")
    add_eyes(c, "Head", 0.04, 0.133, 0.232, 0.02)
    blush(c, "Head", 0.055, 0.125, 0.2, 0.014)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.04 * s, 0.07, 0.27)
        c.node(nm, pv, parent="Head")
        e = lathe([(0.022, 0), (0.02, 0.025), (0.008, 0.055), (0.0, 0.075)], 10, scale=(1, 0.55, 1))
        t = lathe([(0.008, 0.05), (0.012, 0.07), (0.0, 0.1)], 8)   # tuft
        for bm, col in ((e, top), (t, "#9a4a24")):
            xf(bm, rot=(-8, s * 12, 0))
            xf(bm, loc=pv)
            c.add(nm, bm, col)
    # giant fluffy S-tail: one smooth tapered tube plus a few soft tufts along its back
    c.node("Tail", (0, -0.09, 0.07))
    pts = [(0, -0.1, 0.07), (0, -0.18, 0.11), (0, -0.225, 0.2), (0, -0.215, 0.3), (0, -0.17, 0.37), (0, -0.11, 0.385), (0, -0.075, 0.36)]
    rad = [0.03, 0.055, 0.068, 0.07, 0.064, 0.05, 0.03]
    tcol = grad("#f2a464", "#c0662f", 0.05, 0.42)
    c.add("Tail", tube(pts, rad, segs=14, smooth=5), tcol)
    for p_, r_ in (((0, -0.25, 0.24), 0.045), ((0, -0.235, 0.32), 0.042), ((0, -0.19, 0.385), 0.038)):
        c.add("Tail", ball(r_, loc=p_, scale=(0.8, 1, 1)), tcol)
    for s, nm in ((-1, "LegBL"), (1, "LegBR")):
        c.node(nm, (0.055 * s, -0.04, 0.05))
        c.add(nm, egg(0.035, 0.05, 0.045, loc=(0.058 * s, -0.03, 0.05)), top)
        c.add(nm, egg(0.022, 0.05, 0.015, loc=(0.06 * s, 0.01, 0.015)), bot)
    for s, nm in ((-1, "LegFL"), (1, "LegFR")):
        pv = (0.03 * s, 0.05, 0.11)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.03 * s, 0.075, 0.08), (0.028 * s, 0.085, 0.06)], [0.015, 0.013, 0.012]), top)
        c.add(nm, ball(0.016, loc=(0.028 * s, 0.09, 0.055)), bel)
    return c


# =====================================================================================  HEDGEHOG
def hedgehog():
    c = Critter("hedgehog")
    face = "#e9cfa8"
    cen = (0, -0.01, 0.085)
    c.add("Body", egg(0.115, 0.14, 0.085, loc=cen, fat_bottom=0.15), face)
    dark, light = hexc("#86603f"), hexc("#f4e2c4")
    sp = spikes(cen, 0.105, 0.13, 0.08, 95, 0.05, 0.02, seed=3, zmin=-0.05, yfront=0.62)

    def spike_col(co, n):
        d = (co - Vector(cen))
        dd = Vector((d.x / 0.105, d.y / 0.13, d.z / 0.08)).length
        return mix(dark, light, smooth01((dd - 1.25) / 0.55))
    c.add("Body", sp, spike_col)
    c.add("Body", egg(0.1, 0.125, 0.075, loc=(0, -0.02, 0.095)), grad("#7a5a40", "#5e4430", 0.05, 0.16))
    c.node("Head", (0, 0.09, 0.07))
    c.add("Head", egg(0.07, 0.07, 0.058, loc=(0, 0.13, 0.075)), face)
    c.add("Head", egg(0.028, 0.06, 0.026, loc=(0, 0.19, 0.06), rot=(8, 0, 0)), face)
    c.add("Head", ball(0.016, loc=(0, 0.248, 0.058)), "#2a2228", mat="gloss")
    add_eyes(c, "Head", 0.034, 0.178, 0.093, 0.014, sy=0.7)
    blush(c, "Head", 0.048, 0.165, 0.07, 0.013)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.05 * s, 0.12, 0.115)
        c.node(nm, pv, parent="Head")
        c.add(nm, ball(0.016, loc=pv, scale=(1, 0.5, 1)), "#d8b48a")
    for nm, x, y in (("LegFL", -0.06, 0.07), ("LegFR", 0.06, 0.07), ("LegBL", -0.065, -0.08), ("LegBR", 0.065, -0.08)):
        c.node(nm, (x, y, 0.035))
        c.add(nm, egg(0.022, 0.03, 0.02, loc=(x, y + 0.012, 0.018)), "#b88e66")
    return c


# =====================================================================================  FROG
def frog():
    top, bot, bel = "#90d45c", "#5ea83d", "#f4f0b4"
    c = Critter("frog")
    c.add("Body", egg(0.088, 0.1, 0.062, loc=(0, -0.005, 0.062), fat_bottom=0.25, rot=(-14, 0, 0)),
          belly(top, bot, bel, 0.01, 0.11, lambda co: co.z - 0.045, soft=0.03))
    c.node("Head", (0, 0.04, 0.07))
    c.add("Head", egg(0.085, 0.07, 0.05, loc=(0, 0.06, 0.08)),
          belly(top, bot, bel, 0.03, 0.12, lambda co: co.z - 0.06, soft=0.025))
    # eye bumps with big eyes
    for s, nm in ((-1, "EyeL"), (1, "EyeR")):
        loc = (0.045 * s, 0.07, 0.122)
        c.add("Head", ball(0.034, loc=(0.045 * s, 0.065, 0.117)), grad(top, bot, 0.09, 0.15))
        c.node(nm, loc, parent="Head")
        c.add(nm, ball(0.027, loc=(0.047 * s, 0.083, 0.124), scale=(0.9, 0.7, 1)), EYE, mat="gloss")
        c.add(nm, ball(0.009, loc=(0.05 * s, 0.101, 0.135)), HI, mat="gloss")
    # smile
    c.add("Head", tube([(-0.04, 0.115, 0.067), (-0.015, 0.128, 0.06), (0.015, 0.128, 0.06), (0.04, 0.115, 0.067)], [0.004] * 4, segs=6),
          "#3a6a2a")
    blush(c, "Head", 0.06, 0.1, 0.07, 0.016, rot_z=40)
    c.node("Throat", (0, 0.09, 0.04), parent="Head")
    c.add("Throat", ball(0.04, loc=(0, 0.095, 0.042), scale=(1, 0.8, 0.75)), "#fff6c8", mat="soft")
    for s, nm in ((-1, "LegBL"), (1, "LegBR")):
        pv = (0.065 * s, -0.04, 0.04)
        c.node(nm, pv)
        c.add(nm, egg(0.035, 0.06, 0.032, loc=(0.075 * s, -0.035, 0.035), rot=(0, 0, s * 20)), grad(top, bot, 0.0, 0.07))
        c.add(nm, egg(0.025, 0.055, 0.012, loc=(0.09 * s, 0.025, 0.01), rot=(0, 0, s * -15)), bot)
        for k in (-1, 0, 1):
            c.add(nm, ball(0.009, loc=(0.09 * s + k * 0.014, 0.075, 0.008)), bot)
    for s, nm in ((-1, "LegFL"), (1, "LegFR")):
        pv = (0.045 * s, 0.05, 0.05)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.05 * s, 0.075, 0.02)], [0.014, 0.012]), top)
        c.add(nm, egg(0.016, 0.018, 0.007, loc=(0.052 * s, 0.085, 0.008)), bot)
    return c


# =====================================================================================  DUCKS
def duck(name, back_top, back_bot, belly_c, head_top, head_bot, ring=None, speculum="#3a7ad8", tail_c=None):
    c = Critter(name)
    c.add("Body", egg(0.12, 0.18, 0.095, loc=(0, -0.02, 0.11), fat_bottom=0.2),
          belly(back_top, back_bot, belly_c, 0.06, 0.2, lambda co: co.z - 0.085, soft=0.04))
    c.node("Tail", (0, -0.17, 0.13))
    c.add("Tail", lathe([(0.045, 0), (0.035, 0.04), (0.0, 0.08)], 10, rot=(-115, 0, 0), loc=(0, -0.17, 0.13), scale=(1, 0.6, 1)),
          tail_c or back_bot)
    c.node("Head", (0, 0.12, 0.17))
    hc = grad(head_top, head_bot, 0.2, 0.4)
    c.add("Head", tube([(0, 0.11, 0.15), (0, 0.135, 0.21), (0, 0.145, 0.25)], [0.055, 0.045, 0.045], segs=14, smooth=3), hc)
    c.add("Head", egg(0.072, 0.078, 0.068, loc=(0, 0.155, 0.29)), hc)
    if ring:
        c.add("Head", lathe([(0.045, -0.007), (0.049, 0), (0.045, 0.007)], 16, loc=(0, 0.132, 0.215), rot=(-14, 0, 0)), ring)
    c.add("Head", egg(0.036, 0.058, 0.018, loc=(0, 0.232, 0.272), rot=(-8, 0, 0)), "#f8bf3e", mat="gloss")
    add_eyes(c, "Head", 0.047, 0.2, 0.307, 0.017, sy=0.7)
    blush(c, "Head", 0.058, 0.198, 0.277, 0.013, rot_z=40)
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        pv = (0.098 * s, 0.07, 0.15)
        c.node(nm, pv)
        w = egg(0.028, 0.13, 0.058, loc=(0, -0.09, -0.012), rot=(8, 0, 0))
        xf(w, loc=pv)
        a, b, sp = hexc(back_top), hexc(back_bot), hexc(speculum)
        c.add(nm, w, lambda co, n, a=a, b=b, sp=sp: sp if -0.08 < co.y < -0.035 and co.z < 0.135 else mix(b, a, smooth01((co.z - 0.1) / 0.1)))
    for s, nm in ((-1, "FootL"), (1, "FootR")):
        pv = (0.05 * s, 0.0, 0.05)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.05 * s, 0.01, 0.015)], [0.012, 0.011]), "#f39a3a")
        c.add(nm, egg(0.03, 0.035, 0.008, loc=(0.05 * s, 0.035, 0.008)), "#f39a3a")
    return c


def duckling():
    c = Critter("duckling")
    y_top, y_bot = "#ffe46a", "#f6c23e"
    c.add("Body", egg(0.06, 0.075, 0.055, loc=(0, -0.01, 0.06), fat_bottom=0.2), grad(y_top, y_bot, 0.02, 0.1))
    c.node("Tail", (0, -0.075, 0.07))
    c.add("Tail", ball(0.02, loc=(0, -0.085, 0.08), scale=(1, 1, 0.7)), y_top)
    c.node("Head", (0, 0.04, 0.1))
    c.add("Head", ball(0.05, loc=(0, 0.05, 0.14)), grad("#fff08a", y_bot, 0.1, 0.19))
    c.add("Head", ball(0.014, loc=(0, 0.04, 0.193), scale=(0.7, 1.4, 0.8), rot=(-30, 0, 0)), "#fff08a")  # fluff tuft
    c.add("Head", egg(0.022, 0.03, 0.01, loc=(0, 0.096, 0.13)), "#ff9a3a", mat="gloss")
    add_eyes(c, "Head", 0.03, 0.083, 0.152, 0.012, sy=0.7)
    blush(c, "Head", 0.038, 0.078, 0.128, 0.01, rot_z=40)
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        pv = (0.052 * s, 0.01, 0.075)
        c.node(nm, pv)
        c.add(nm, egg(0.015, 0.035, 0.025, loc=(0.054 * s, -0.015, 0.068)), y_bot)
    for s, nm in ((-1, "FootL"), (1, "FootR")):
        pv = (0.025 * s, 0.0, 0.02)
        c.node(nm, pv)
        c.add(nm, egg(0.016, 0.02, 0.006, loc=(0.025 * s, 0.015, 0.005)), "#ff9a3a")
    return c


# =====================================================================================  SONGBIRDS
def songbird(name, back, back_dark, breast, wing, beak="#f0b040", cap=None, tail_c=None):
    c = Critter(name)
    c.add("Body", egg(0.058, 0.07, 0.056, loc=(0, -0.005, 0.068), fat_bottom=0.15),
          belly(back, back_dark, breast, 0.03, 0.11, lambda co: max(0.0 - co.y, co.z - 0.09), soft=0.03))
    c.node("Head", (0, 0.035, 0.1))
    hcol = belly(back, back_dark, breast, 0.09, 0.17, lambda co: max(0.07 - co.y, co.z - 0.12), soft=0.025)
    c.add("Head", ball(0.044, loc=(0, 0.05, 0.13)), hcol)
    if cap:
        c.add("Head", ball(0.041, loc=(0, 0.045, 0.142), scale=(1, 1, 0.75)), cap)
    c.add("Head", lathe([(0.013, 0), (0.007, 0.014), (0, 0.026)], 8, rot=(-90, 0, 0), loc=(0, 0.088, 0.128), scale=(1, 0.75, 1)), beak, mat="gloss")
    add_eyes(c, "Head", 0.028, 0.08, 0.14, 0.011, sy=0.7)
    c.node("Tail", (0, -0.06, 0.08))
    c.add("Tail", egg(0.028, 0.055, 0.008, loc=(0, -0.105, 0.1), rot=(18, 0, 0)), tail_c or back_dark)
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        pv = (0.05 * s, 0.02, 0.095)
        c.node(nm, pv)
        w = egg(0.012, 0.062, 0.036, loc=(0, -0.035, -0.012), rot=(10, 0, 0))
        xf(w, loc=pv)
        c.add(nm, w, grad(wing, back_dark, 0.05, 0.11))
    for s, nm in ((-1, "FootL"), (1, "FootR")):
        pv = (0.018 * s, 0.0, 0.03)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.018 * s, 0.005, 0.004)], [0.005, 0.005], segs=6), "#c98a4a")
        c.add(nm, egg(0.008, 0.016, 0.004, loc=(0.018 * s, 0.01, 0.003)), "#c98a4a")
    return c


def magpie():
    c = Critter("magpie")
    blk, blk2, wht = "#343244", "#22202c", "#f6f4ef"
    c.add("Body", egg(0.07, 0.1, 0.07, loc=(0, -0.01, 0.1), fat_bottom=0.1, rot=(-10, 0, 0)),
          belly(blk, blk2, wht, 0.05, 0.16, lambda co: max(-0.01 - co.y, co.z - 0.095), soft=0.02))
    c.node("Head", (0, 0.06, 0.14))
    c.add("Head", ball(0.05, loc=(0, 0.08, 0.18)), grad(blk, blk2, 0.13, 0.23))
    c.add("Head", lathe([(0.014, 0), (0.008, 0.025), (0, 0.045)], 8, rot=(-95, 0, 0), loc=(0, 0.122, 0.175), scale=(1, 0.75, 1)), "#2a2a30", mat="gloss")
    add_eyes(c, "Head", 0.032, 0.115, 0.19, 0.012, sy=0.7)
    c.node("Tail", (0, -0.09, 0.11))
    c.add("Tail", egg(0.024, 0.12, 0.008, loc=(0, -0.2, 0.135), rot=(14, 0, 0)), grad("#3a6aa0", "#2a3c64", 0.1, 0.16), mat="gloss")
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        pv = (0.06 * s, 0.03, 0.13)
        c.node(nm, pv)
        w = egg(0.014, 0.085, 0.045, loc=(0, -0.05, -0.015), rot=(10, 0, 0))
        xf(w, loc=pv)
        a, b = hexc("#3a5e96"), hexc(wht)
        c.add(nm, w, lambda co, n, a=a, b=b: b if co.y > 0.0 and co.z < 0.13 else a, mat="gloss")
    for s, nm in ((-1, "FootL"), (1, "FootR")):
        pv = (0.022 * s, 0.0, 0.05)
        c.node(nm, pv)
        c.add(nm, tube([pv, (0.022 * s, 0.005, 0.005)], [0.006, 0.006], segs=6), "#2a2a30")
        c.add(nm, egg(0.01, 0.02, 0.004, loc=(0.022 * s, 0.012, 0.004)), "#2a2a30")
    return c


# =====================================================================================  OWL
def owl():
    c = Critter("owl")
    top, bot, cream = "#b98a5a", "#8a5e3a", "#f4e4c6"
    rnd = random.Random(7)
    specks = [Vector((rnd.uniform(-0.08, 0.08), 0.1, rnd.uniform(0.06, 0.22))) for _ in range(26)]

    def body_col(co, n):
        base = mix(hexc(bot), hexc(top), smooth01((co.z - 0.02) / 0.25))
        if co.y > 0.02 and co.z < 0.24:
            k = smooth01((co.y - 0.02) / 0.04)
            base = mix(base, hexc(cream), k)
            for p in specks:
                if abs(co.x - p.x) < 0.01 and abs(co.z - p.z) < 0.008 and co.y > 0.05:
                    base = hexc("#a87a52")
        return base
    c.add("Body", egg(0.1, 0.095, 0.13, loc=(0, 0, 0.135), fat_bottom=0.15), body_col)
    c.node("Head", (0, 0.0, 0.24))
    c.add("Head", egg(0.105, 0.09, 0.085, loc=(0, 0.005, 0.305)), grad(top, bot, 0.24, 0.39))
    for s in (-1, 1):
        c.add("Head", disc(0.045, 0.02, loc=(0.042 * s, 0.07, 0.305), rot=(90, 0, s * -12)), cream)
    for s, nm in ((-1, "EyeL"), (1, "EyeR")):
        loc = (0.042 * s, 0.085, 0.31)
        c.node(nm, loc, parent="Head")
        c.add(nm, ball(0.03, loc=(0.042 * s, 0.083, 0.31), scale=(1, 0.55, 1)), "#f6b33a", mat="gloss")
        c.add(nm, ball(0.019, loc=(0.042 * s, 0.096, 0.31), scale=(1, 0.5, 1)), EYE, mat="gloss")
        c.add(nm, ball(0.007, loc=(0.047 * s, 0.104, 0.32)), HI, mat="gloss")
    c.add("Head", lathe([(0.011, 0), (0.0, 0.026)], 8, rot=(-150, 0, 0), loc=(0, 0.1, 0.29), scale=(1, 0.7, 1)), "#e0a040", mat="gloss")
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.062 * s, 0.0, 0.365)
        c.node(nm, pv, parent="Head")
        e = lathe([(0.022, 0), (0.012, 0.03), (0.0, 0.05)], 8, scale=(1, 0.5, 1))
        xf(e, rot=(-10, s * 28, 0))
        xf(e, loc=pv)
        c.add(nm, e, top)
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        pv = (0.095 * s, 0.0, 0.215)
        c.node(nm, pv)
        w = egg(0.024, 0.075, 0.11, loc=(0, -0.012, -0.07))
        xf(w, loc=pv)
        c.add(nm, w, grad(top, bot, 0.05, 0.22))
    for s, nm in ((-1, "FootL"), (1, "FootR")):
        pv = (0.035 * s, 0.04, 0.02)
        c.node(nm, pv)
        for k in (-1, 0, 1):
            c.add(nm, egg(0.008, 0.02, 0.008, loc=(0.035 * s + k * 0.012, 0.065, 0.01)), "#e8b85a")
    return c


# =====================================================================================  FOX
def fox():
    c = Critter("fox")
    top, bot, wht, sock = "#ee8a40", "#cc6226", "#fbf3e6", "#6a4a3e"
    c.add("Body", egg(0.12, 0.21, 0.115, loc=(0, 0, 0.27), fat_front=0.15),
          belly(top, bot, wht, 0.16, 0.38, lambda co: co.z - 0.23, soft=0.04))
    c.node("Head", (0, 0.19, 0.33))
    hc = belly(top, bot, wht, 0.35, 0.52, lambda co: max(co.z - 0.4, 0.3 - co.y), soft=0.04)
    c.add("Head", egg(0.105, 0.095, 0.09, loc=(0, 0.25, 0.4), fat_bottom=0.1), hc)
    for s in (-1, 1):  # cheek fluff
        c.add("Head", ball(0.045, loc=(0.075 * s, 0.25, 0.365), scale=(1, 0.8, 0.8)), wht)
    c.add("Head", egg(0.045, 0.085, 0.04, loc=(0, 0.34, 0.375), rot=(6, 0, 0)),
          belly(top, bot, wht, 0.33, 0.42, lambda co: co.z - 0.38, soft=0.02))
    c.add("Head", ball(0.02, loc=(0, 0.42, 0.383), scale=(1.1, 0.8, 0.8)), "#2a2228", mat="gloss")
    add_eyes(c, "Head", 0.05, 0.325, 0.42, 0.021, sy=0.65)
    blush(c, "Head", 0.075, 0.305, 0.38, 0.017)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.06 * s, 0.24, 0.47)
        c.node(nm, pv, parent="Head")
        e = lathe([(0.045, 0), (0.032, 0.05), (0.012, 0.1), (0.0, 0.12)], 10, scale=(1, 0.45, 1))
        xf(e, rot=(-6, s * 20, 0))
        xf(e, loc=pv)
        c.add(nm, e, lambda co, n: hexc(sock) if co.z > 0.555 else hexc(top))
        ie = lathe([(0.027, 0), (0.015, 0.05), (0.0, 0.085)], 8, scale=(1, 0.2, 1))
        xf(ie, rot=(-6, s * 20, 0))
        xf(ie, loc=(pv[0], pv[1] + 0.017, pv[2] + 0.005))
        c.add(nm, ie, "#f6c6c0", mat="soft")
    for nm, x, y in (("LegFL", -0.065, 0.13), ("LegFR", 0.065, 0.13), ("LegBL", -0.07, -0.13), ("LegBR", 0.07, -0.13)):
        pv = (x, y, 0.24)
        c.node(nm, pv)
        c.add(nm, tube([pv, (x, y + 0.005, 0.13), (x, y + 0.01, 0.04)], [0.045, 0.034, 0.03], segs=12, smooth=3),
              lambda co, n: mix(hexc(bot), hexc(sock), smooth01((0.15 - co.z) / 0.05)))
        c.add(nm, egg(0.033, 0.045, 0.024, loc=(x, y + 0.025, 0.024)), sock)
    c.node("Tail", (0, -0.19, 0.31))
    pts = [(0, -0.2, 0.31), (0, -0.3, 0.29), (0, -0.41, 0.24), (0, -0.5, 0.2), (0, -0.57, 0.19), (0, -0.62, 0.195)]
    rad = [0.04, 0.075, 0.088, 0.08, 0.06, 0.02]
    c.add("Tail", tube(pts, rad, segs=14, smooth=5), lambda co, n: hexc(wht) if co.y < -0.5 else mix(hexc(bot), hexc(top), smooth01((co.z - 0.18) / 0.15)))
    return c


# =====================================================================================  DEER (spotted fawn)
def deer():
    c = Critter("deer")
    top, bot, bel, dark = "#cf9058", "#aa6c3c", "#f6e6cc", "#4a3630"
    rnd = random.Random(11)
    spots = [Vector((s * rnd.uniform(0.05, 0.13), rnd.uniform(-0.3, 0.25), rnd.uniform(0.82, 0.9))) for s in (-1, 1) for _ in range(9)]

    def body_col(co, n):
        base = mix(hexc(bot), hexc(top), smooth01((co.z - 0.46) / 0.25))
        base = mix(base, hexc(bel), smooth01((0.5 - co.z) / 0.06))
        for p in spots:
            if (Vector((co.x, co.y, co.z - 0.16)) - p).length < 0.03 and co.z > 0.6:
                return hexc("#fff4e2")
        return base
    c.add("Body", egg(0.17, 0.32, 0.18, loc=(0, 0, 0.6), fat_front=0.1), body_col)
    D = -0.16   # everything above the body sits this much lower than the first sketch (fawn proportions)
    c.node("Head", (0, 0.28, 0.84 + D))
    hc = grad(top, bot, 0.9 + D, 1.25 + D)
    c.add("Head", tube([(0, 0.26, 0.82 + D), (0, 0.33, 0.98 + D), (0, 0.37, 1.08 + D)], [0.09, 0.068, 0.062], segs=14, smooth=4),
          lambda co, n: hexc(bel) if co.y > 0.3 + (co.z - 0.82 - D) * 0.4 and abs(co.x) < 0.045 else mix(hexc(bot), hexc(top), smooth01((co.z - 0.8 - D) / 0.3)))
    c.add("Head", egg(0.105, 0.12, 0.1, loc=(0, 0.4, 1.15 + D)), hc)
    c.add("Head", egg(0.062, 0.085, 0.056, loc=(0, 0.5, 1.115 + D), rot=(10, 0, 0)), lambda co, n: hexc(bel) if co.z < 1.1 + D else hexc(top))
    c.add("Head", ball(0.026, loc=(0, 0.582, 1.125 + D), scale=(1.2, 0.8, 0.8)), "#2a2228", mat="gloss")
    add_eyes(c, "Head", 0.062, 0.473, 1.18 + D, 0.03, sy=0.6)
    blush(c, "Head", 0.082, 0.46, 1.13 + D, 0.02)
    for s, nm in ((-1, "EarL"), (1, "EarR")):
        pv = (0.075 * s, 0.38, 1.22 + D)
        c.node(nm, pv, parent="Head")
        e = egg(0.058, 0.022, 0.105, loc=(0, 0, 0.088))
        ie = egg(0.038, 0.01, 0.072, loc=(0, 0.014, 0.088))
        for bm, col, mt in ((e, top, "fur"), (ie, "#f6d0c0", "soft")):
            xf(bm, rot=(-5, s * 62, 0))
            xf(bm, loc=pv)
            c.add(nm, bm, col, mat=mt)
    for nm, x, y in (("LegFL", -0.085, 0.19), ("LegFR", 0.085, 0.19), ("LegBL", -0.09, -0.19), ("LegBR", 0.09, -0.19)):
        pv = (x, y, 0.55)
        c.node(nm, pv)
        c.add(nm, tube([pv, (x, y - 0.012, 0.32), (x, y + 0.004, 0.06)], [0.062, 0.038, 0.032], segs=12, smooth=4), grad(top, bot, 0.0, 0.55))
        c.add(nm, egg(0.034, 0.038, 0.035, loc=(x, y + 0.008, 0.032)), dark)
    c.node("Tail", (0, -0.31, 0.7))
    c.add("Tail", egg(0.048, 0.042, 0.062, loc=(0, -0.335, 0.7), rot=(-30, 0, 0)), lambda co, n: hexc(top) if co.y > -0.325 and co.z > 0.72 else hexc("#fbf6ee"))
    return c


# =====================================================================================  LILY PAD (frog habitat)
def lily_pad():
    c = Critter("lily_pad")
    pad = lathe([(0, -0.012), (0.3, -0.012), (0.32, 0.0), (0.3, 0.012), (0, 0.016)], 24)
    # notch: pull verts of a wedge toward the centre
    for v in pad.verts:
        a = math.atan2(v.co.y, v.co.x)
        if abs(a - 0.6) < 0.22 and v.co.xy.length > 0.02:
            v.co.x *= 0.15
            v.co.y *= 0.15
    c.add("Body", pad, lambda co, n: mix(hexc("#4f9a45"), hexc("#86c95a"), smooth01(co.xy.length / 0.3)))
    c.node("Flower", (-0.12, -0.08, 0.01))
    for i in range(7):
        a = i / 7 * 360
        pet = egg(0.03, 0.06, 0.016, loc=(0, 0.045, 0.02), rot=(35, 0, 0))
        xf(pet, rot=(0, 0, a))
        xf(pet, loc=(-0.12, -0.08, 0.01))
        c.add("Flower", pet, grad("#ffe0f0", "#f49ac4", 0.01, 0.06), mat="soft")
    c.add("Flower", ball(0.022, loc=(-0.12, -0.08, 0.035)), "#ffd84a")
    return c


ALL = {
    "rabbit": lambda: rabbit("rabbit", "#c99a6e", "#a7764e", "#f7ead3"),
    "rabbit_grey": lambda: rabbit("rabbit_grey", "#bdb3ad", "#958a83", "#f6f1ea"),
    "rabbit_cream": lambda: rabbit("rabbit_cream", "#f4e4cc", "#dcc4a2", "#fffaf2", inner="#ffb8c4"),
    "squirrel": squirrel,
    "hedgehog": hedgehog,
    "frog": frog,
    "duck_male": lambda: duck("duck_male", "#cfb08a", "#a8865e", "#ece0cc", "#4fb07a", "#2e7a50", ring="#ffffff", tail_c="#3a3a44"),
    "duck_female": lambda: duck("duck_female", "#c59a6c", "#9a7048", "#e6d2b4", "#b88a5e", "#9a6e46", speculum="#4a7ae0"),
    "duckling": duckling,
    "bird_robin": lambda: songbird("bird_robin", "#a8805e", "#87634a", "#f6894a", "#9a7458"),
    "bird_blue": lambda: songbird("bird_blue", "#5d9ce6", "#3e72c2", "#f8dcb6", "#4a84d8", beak="#3a3a44"),
    "bird_yellow": lambda: songbird("bird_yellow", "#f7d548", "#e2b42c", "#fff2a8", "#5a5a48", beak="#f09a4a", cap="#3a3a44", tail_c="#4a4a40"),
    "magpie": magpie,
    "owl": owl,
    "fox": fox,
    "deer": deer,
    "lily_pad": lily_pad,
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(ALL.keys())
    for n in names:
        export(ALL[n](), n)
