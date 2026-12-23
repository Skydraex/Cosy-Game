"""Starfall ruin arch (QA sweep v1 S1: the old decor arch was a stack of separate boulders with air between them) ->
assets/custom/environment/ruin/starfall_arch.glb
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_ruin.py

A weathered standing arch in the cliff-kit material language (stone_cream_cliff, moss_tuft, vine_green; Lookdev "nature"):
two pillars of three fitted blocks each, a round arch of nine wedge voussoirs that touch along their joints, a proud keystone,
moss on the upward faces and a trail of ivy. Godot space, metres, origin at the base centre, the passage runs along Z
(front -Z). Outer width 2.7 m, clear opening 1.6 m wide x 2.8 m high, top 3.4 m. Collision is added in code per pillar
(world_village.gd `_starfall_ruin`), so the passage stays open.
"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
import hkit
from hkit import *  # noqa
import build_cliffs as bc

R = random.Random
OUT = os.path.join(ROOT, "assets", "custom", "environment", "ruin")
DEPTH = 0.7          # arch thickness along Z
PW = 0.55            # pillar width
SPAN = 1.6           # clear opening
SPRING = 2.0         # where the arch starts
RI, RO = SPAN / 2, SPAN / 2 + PW


def hull(points):
    bm = bmesh.new()
    vs = [bm.verts.new(q) for q in points]
    res = bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=list(set(res.get("geom_interior", []) + res.get("geom_unused", []))), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def block(p, x0, x1, y0, y1, rnd, tone_t):
    """A fitted squared block: corners pulled in a little and chamfered so neighbours meet along a soft joint, not a gap."""
    pts = []
    for x in (x0, x1):
        for y in (y0, y1):
            for z in (-DEPTH / 2, DEPTH / 2):
                c = rnd.uniform(0.03, 0.09)
                sx = 1 if x == x0 else -1
                sy = 1 if y == y0 else -1
                sz = 1 if z < 0 else -1
                pts += [(x + sx * c, y + rnd.uniform(-0.01, 0.01), z + rnd.uniform(-0.03, 0.03)),
                        (x + rnd.uniform(-0.01, 0.01), y + sy * c, z + rnd.uniform(-0.03, 0.03)),
                        (x, y + rnd.uniform(-0.01, 0.01), z + sz * c)]
    bm = hull(pts)
    bevel(bm, 0.03, 1)
    p.add(bm, bc.slab_tone(rnd, tone_t), mat=bc.ROCK, jitter=0.0, sharp=35.0)


def voussoir(p, a0, a1, rnd, outer=RO, tone_t=0.7):
    """One wedge of the arch between angles a0 and a1 (radians, measured from +X, counter-clockwise)."""
    cx, cy = 0.0, SPRING
    pts = []
    for a in (a0, a1):
        for r in (RI, outer):
            for z in (-DEPTH / 2 - 0.02, DEPTH / 2 + 0.02):
                c = 0.04
                pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r, z * (1 - 0.06 * (r == outer)) + rnd.uniform(-0.02, 0.02)))
    # chamfer the outer corners
    am = (a0 + a1) / 2
    pts.append((cx + math.cos(am) * (outer + 0.02), cy + math.sin(am) * (outer + 0.02), 0.0))
    bm = hull(pts)
    bevel(bm, 0.025, 1)
    p.add(bm, bc.slab_tone(rnd, tone_t), mat=bc.ROCK, jitter=0.0, sharp=35.0)


def build():
    rnd = R(77)
    p = Piece("starfall_arch")
    root = p
    # QA v2: separate meshes per pillar / crown / fallen block, so per-part overlap boxes stay tight round the stone
    # (one concave mesh gave a 3.9 m box that swallowed the neighbouring rune columns)
    for s in (-1, 1):
        p = root.child("PillarL" if s < 0 else "PillarR")
        x0, x1 = s * RI, s * RO
        lo, hi = min(x0, x1), max(x0, x1)
        block(p, lo - 0.08, hi + 0.08, -0.25, 0.3, rnd, 0.2)          # plinth, buried 0.25 m
        ys = [0.3, 0.88 + rnd.uniform(-0.05, 0.05), 1.45 + rnd.uniform(-0.05, 0.05), SPRING]
        for k in range(3):
            block(p, lo + rnd.uniform(-0.03, 0.02), hi + rnd.uniform(-0.02, 0.03), ys[k] - 0.01, ys[k + 1] + 0.01, rnd, 0.3 + 0.15 * k)
        # impost (springer) course, a little proud
        block(p, lo - 0.05, hi + 0.05, SPRING - 0.12, SPRING + 0.02, rnd, 0.8)
    p = root
    # the arch: 9 voussoirs over 180 deg, joints touching; the keystone stands proud
    n = 9
    for k in range(n):
        a0 = math.pi * k / n
        a1 = math.pi * (k + 1) / n
        key = k == n // 2
        voussoir(p, a0 - 0.004, a1 + 0.004, rnd, outer=RO + (0.16 if key else rnd.uniform(-0.03, 0.05)), tone_t=0.9 if key else 0.7)
    # a star carved into the keystone, both faces (pale, reads as a cut)
    for z in (-DEPTH / 2 - 0.03, DEPTH / 2 + 0.03):
        cy = SPRING + RI + (RO - RI) * 0.55
        for k in range(5):
            a = math.pi / 2 + 2 * math.pi * k / 5
            p.add(rbox((0.035, 0.16, 0.012), (math.cos(a) * 0.07, cy + math.sin(a) * 0.07, z), 0.004, 1, rot=(0, 0, math.degrees(a) - 90)),
                  lin("#e8f0ff") + [0.0], mat="flower_dot", jitter=0.0)
    # moss: soft caps on the arch crown and the impost tops, a few clumps at the pillar feet
    for k in range(7):
        a = math.pi * (0.2 + 0.6 * k / 6)
        r = RO - 0.03
        p.add(blob((math.cos(a) * r, SPRING + math.sin(a) * r, rnd.uniform(-0.15, 0.15)), (0.22, 0.07, 0.3), 1, 0.25, rnd.randint(0, 999)),
              lin(rnd.choice(["#7fa84a", "#8fb556", "#6f9a40"])) + [0.0], mat="moss_tuft", jitter=0.05)
    for s in (-1, 1):
        p.add(blob((s * (RI + PW / 2), SPRING + 0.03, 0.0), (0.24, 0.05, 0.3), 1, 0.25, rnd.randint(0, 999)), lin("#7fa84a") + [0.0], mat="moss_tuft", jitter=0.05)
        for z in (-0.45, 0.45):
            p.add(blob((s * (RI + PW / 2) + rnd.uniform(-0.2, 0.2), 0.05, z), (0.25, 0.12, 0.18), 1, 0.3, rnd.randint(0, 999)), lin("#6f9a40") + [0.0],
                  mat="moss_tuft", jitter=0.05)
    # ivy trailing down the left side of the arch face
    front = lambda x_, y_: -DEPTH / 2 - 0.02
    bc.ivy(p, -RI - PW * 0.4, SPRING + 0.9, 2.4, rnd, front, free=1)
    bc.ivy(p, RI + PW * 0.6, SPRING + 0.4, 1.3, rnd, lambda x_, y_: DEPTH / 2 + 0.06, free=0)
    # one fallen voussoir half-buried at the foot, on the passage side (inside the ring, clear of the columns)
    p = root.child("Fallen")
    bm = hull([(0, 0, 0), (0.5, 0, 0), (0.45, 0.32, 0), (0.05, 0.32, 0), (0, 0, 0.55), (0.5, 0, 0.55), (0.45, 0.32, 0.55), (0.05, 0.32, 0.55)])
    bevel(bm, 0.03, 1)
    tx(bm, loc=(RO - 0.2, -0.12, 0.75), rot=(8, 35, -12))
    p.add(bm, bc.slab_tone(rnd, 0.5), mat=bc.ROCK, jitter=0.0, sharp=35.0)
    return root


if __name__ == "__main__":
    p = build()
    bc.shade(p)
    for c in p.children:
        bc.shade(c)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = hkit._to_object(p)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "starfall_arch.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_normals=True, export_apply=True, export_yup=True, export_materials="EXPORT", use_selection=False)
    print("[ruin] wrote %s tris=%d" % (path, sum(sum(len(pl.vertices) - 2 for pl in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")))
