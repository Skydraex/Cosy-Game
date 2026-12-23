"""Stables concept sketch (MOUNTS_PITCH §5): barn with stalls, paddock, trough, hay, gift baskets, mounts at home.
python tools/mounts/stables.py <out.png>"""
import math, os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import mount_lib as L
import render_concepts as R


def mat(name, hexcol, rough=0.8, emit=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*L.W.srgb_to_lin(L.hexc(hexcol)), 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*L.W.srgb_to_lin(L.hexc(hexcol)), 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def box(loc, size, m, rot=(0, 0, 0), bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        bv = o.modifiers.new("b", "BEVEL")
        bv.width = bevel
        bv.segments = 2
    o.data.materials.append(m)
    return o


def cyl(loc, r, h, m, rot=(0, 0, 0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, location=loc, rotation=[math.radians(a) for a in rot], vertices=verts)
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def barn(cx, cy):
    plaster, beam, roof, wood, door = mat("plaster", "#F0DFBE"), mat("beam", "#4E2F1E"), mat("roof", "#C9707A", 0.7), mat("wood", "#B9824A"), mat("door", "#3E7E86")
    W, D, H = 12.0, 7.0, 4.2
    box((cx, cy, H / 2 + 0.3), (W, D, H), plaster)
    box((cx, cy, 0.15), (W + 0.4, D + 0.4, 0.4), mat("stone", "#A6957F", 0.9), bevel=0.08)       # plinth
    for x in (-W / 2, -W / 4, 0, W / 4, W / 2):
        box((cx + x, cy - D / 2 - 0.05, H / 2 + 0.3), (0.28, 0.22, H), beam)
    box((cx, cy - D / 2 - 0.06, H + 0.2), (W + 0.3, 0.26, 0.28), beam)
    box((cx, cy - D / 2 - 0.06, 1.9), (W, 0.2, 0.2), beam)
    # steep roof: two slabs, deep eaves, a cupola
    for s in (-1, 1):
        box((cx, cy + s * 2.25, H + 2.05), (W + 1.4, 5.6, 0.32), roof, rot=(s * -48, 0, 0), bevel=0.08)
    box((cx, cy, H + 4.15), (W + 1.4, 0.5, 0.4), mat("ridge", "#A65A62"), bevel=0.1)
    box((cx, cy, H + 4.9), (1.4, 1.4, 1.4), plaster)
    box((cx, cy, H + 5.85), (2.0, 2.0, 0.3), roof, bevel=0.06)
    cyl((cx, cy, H + 6.5), 0.04, 1.0, mat("iron", "#3F434D", 0.4))
    # big open double door (doors swung OPEN against the wall, opening clear) + stall fronts inside
    box((cx, cy - D / 2 + 0.05, 1.75), (3.6, 0.4, 2.9), mat("dark", "#3A2A24", 1.0), bevel=0)
    for s in (-1, 1):
        box((cx + s * 2.6, cy - D / 2 - 0.25, 1.75), (1.7, 0.12, 2.9), door, bevel=0.03)
        box((cx + s * 2.6, cy - D / 2 - 0.32, 1.75), (1.6, 0.05, 0.14), mat("doortrim", "#F0DFBE"), rot=(0, s * 58, 0), bevel=0)
    for k in range(3):
        box((cx - 1.2 + k * 1.2, cy - D / 2 + 0.6, 0.9), (0.08, 0.1, 1.2), wood)
    box((cx, cy - D / 2 + 0.6, 1.4), (3.4, 0.1, 0.12), wood)
    # hay-loft door + hoist beam, windows with flower boxes, warm light inside
    box((cx, cy - D / 2 - 0.05, H + 1.3), (1.6, 0.2, 1.4), door)
    box((cx, cy - D / 2 - 1.0, H + 2.3), (0.2, 2.0, 0.2), beam)
    for x in (-4.3, 4.3):
        box((cx + x, cy - D / 2 - 0.02, 2.3), (1.3, 0.2, 1.1), mat("glass", "#FFC46B", 0.2, 1.5), bevel=0.02)
        box((cx + x, cy - D / 2 - 0.25, 1.62), (1.5, 0.4, 0.3), wood)
        for k in range(6):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.11, location=(cx + x - 0.6 + k * 0.24, cy - D / 2 - 0.3, 1.83))
            bpy.context.active_object.data.materials.append(mat("fl%d" % (k % 3), ["#F1A6B9", "#FFF4E2", "#C9B6D8"][k % 3], 0.7))
    # name plaques by the door
    for s in (-1, 1):
        box((cx + s * 2.2, cy - D / 2 - 0.1, 3.4), (0.8, 0.06, 0.35), mat("plaque", "#C79B43", 0.4))
    light = bpy.data.lights.new("barnlight", "POINT")
    light.energy = 250
    light.color = (1.0, 0.72, 0.42)
    lo = bpy.data.objects.new("barnlight", light)
    lo.location = (cx, cy - D / 2 + 1.0, 2.4)
    bpy.context.scene.collection.objects.link(lo)


def paddock(cx, cy, w, d):
    wood = mat("fence", "#9C6A3E")
    posts = []
    for i in range(int(w / 2.4) + 1):
        posts.append((cx - w / 2 + i * w / int(w / 2.4), cy - d / 2))
        posts.append((cx - w / 2 + i * w / int(w / 2.4), cy + d / 2))
    for j in range(1, int(d / 2.4)):
        posts.append((cx - w / 2, cy - d / 2 + j * d / int(d / 2.4)))
        posts.append((cx + w / 2, cy - d / 2 + j * d / int(d / 2.4)))
    for (x, y) in posts:
        cyl((x, y, 0.6), 0.09, 1.2, wood, verts=10)
    for z in (0.55, 1.0):
        for y in (cy - d / 2, cy + d / 2):
            box((cx, y, z), (w, 0.08, 0.1), wood, bevel=0.02)
        box((cx - w / 2, cy, z), (0.08, d, 0.1), wood, bevel=0.02)
        box((cx + w / 2, cy - d / 4 - 0.8, z), (0.08, d / 2 - 1.6, 0.1), wood, bevel=0.02)   # gate gap on the right
    # trough, hay bales, gift baskets, lantern posts
    box((cx - 2.5, cy + d / 2 - 1.0, 0.4), (2.0, 0.6, 0.5), mat("trough", "#7A4A2B"))
    box((cx - 2.5, cy + d / 2 - 1.0, 0.62), (1.8, 0.45, 0.06), mat("water", "#2E9BAA", 0.1), bevel=0)
    for k, (x, y) in enumerate(((cx + 3.0, cy + d / 2 - 0.9), (cx + 4.1, cy + d / 2 - 0.9), (cx + 3.5, cy + d / 2 - 0.9))):
        box((x, y, 0.35 + (0.7 if k == 2 else 0)), (1.0, 0.6, 0.7), mat("hay", "#E2C06A", 0.95), bevel=0.12)
    for x in (-1.0, 0.0, 1.0):
        cyl((cx + x - 6, cy - d / 2 - 0.8, 0.18), 0.25, 0.36, mat("basket", "#C7A057"), verts=12)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12, location=(cx + x - 6, cy - d / 2 - 0.8, 0.4))
        bpy.context.active_object.data.materials.append(mat("gift", "#F1A6B9", 0.6))
    for x in (cx - w / 2 - 0.6, cx + w / 2 + 0.6):
        cyl((x, cy - d / 2 - 0.6, 2.1), 0.07, 4.2, mat("iron", "#3F434D", 0.4))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(x, cy - d / 2 - 0.6, 4.2))
        bpy.context.active_object.data.materials.append(mat("lamp", "#FFC46B", 0.3, 4.0))


def main(out):
    L.scene(res=(1200, 700), samples=20)
    barn(0, 6)
    paddock(0, -6, 16, 9)
    # mounts at home: pony in the paddock, ram resting, badger by the baskets, a player grooming
    R.place_mount("bramblehoof", at=(-2.5, -6.5, 0), yaw=200, prefix="p_")
    R.place_mount("cloudfleece", at=(3.5, -5.0, 0), yaw=120, prefix="r_")
    R.place_mount("settwick", at=(-8.6, -9.0, 0), yaw=60, prefix="b_")
    root, arms = L.load_player()
    L.pose(arms, "stand")
    root.location = (-1.6, -8.3, 0)
    root.rotation_euler = (0, 0, math.radians(150))
    L.camera((14, -26, 7.5), (0, -1.5, 2.6), lens=38)
    L.render(out)




# ====================================================================================== v2 (AD round 74): village timber-frame stable
import bmesh as _bm


def _blocks(name, items, m, bevel=0.03):
    """One mesh from many boxes: items = [(loc, size, rot_deg_xyz)]."""
    bm = _bm.new()
    for loc, size, rot in items:
        g = _bm.ops.create_cube(bm, size=1.0)
        vs = g["verts"]
        M = (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
             @ Matrix.Diagonal((size[0], size[1], size[2], 1)))
        _bm.ops.transform(bm, matrix=M, verts=vs)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        bv = o.modifiers.new("b", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bv.limit_method = "ANGLE"
    o.data.materials.append(m)
    return o


from mathutils import Matrix, Euler  # noqa: E402


def barn_v2(cx, cy):
    rnd = random.Random(12)
    plaster, beam, wood = mat("plaster2", "#F0DFBE", 0.92), mat("beam2", "#5A3622", 0.8), mat("wood2", "#B9824A")
    stone = mat("stone2", "#A6957F", 0.9)
    W, D, H, P = 14.0, 7.5, 3.6, 0.7          # width, depth, wall height above plinth, plinth height
    fy = cy - D / 2                             # front wall plane
    # stone plinth: irregular blocks
    items = []
    for row in range(2):
        x = -W / 2 - 0.2 + (0.3 if row else 0)
        while x < W / 2 + 0.2:
            w = rnd.uniform(0.45, 0.8)
            for side_y in (fy - 0.12, cy + D / 2 + 0.12):
                items.append(((cx + x + w / 2, side_y, 0.18 + row * 0.35), (w - 0.04, 0.3, 0.33), (0, 0, rnd.uniform(-2, 2))))
            x += w
        y = -D / 2
        while y < D / 2:
            w = rnd.uniform(0.45, 0.8)
            for side_x in (-W / 2 - 0.12, W / 2 + 0.12):
                items.append(((cx + side_x, cy + y + w / 2, 0.18 + row * 0.35), (0.3, w - 0.04, 0.33), (0, 0, rnd.uniform(-2, 2))))
            y += w
    _blocks("plinth", items, stone, 0.05)
    box((cx, cy, P + H / 2), (W, D, H), plaster, bevel=0.03)
    # timber frame on the front: posts, sill, rail, wall plate, diagonal braces
    tf = []
    posts = [-W / 2, -W / 2 + 3.5, -1.0, 1.0, W / 2 - 3.5, W / 2]
    for x in posts:
        tf.append(((cx + x, fy - 0.08, P + H / 2), (0.26, 0.2, H), (0, 0, 0)))
    for z in (P + 0.1, P + H - 0.1):
        tf.append(((cx, fy - 0.09, z), (W + 0.2, 0.22, 0.24), (0, 0, 0)))
    for x0, x1 in ((-W / 2, -W / 2 + 3.5), (W / 2 - 3.5, W / 2)):
        tf.append(((cx + (x0 + x1) / 2, fy - 0.09, P + H * 0.5), (3.6, 0.18, 0.2), (0, 28 * (1 if x0 < 0 else -1), 0)))
    for s in (-1, 1):   # gable ends: posts + braces
        for y in (-D / 2, 0, D / 2):
            tf.append(((cx + s * (W / 2 + 0.08), cy + y, P + H / 2), (0.2, 0.26, H), (0, 0, 0)))
    _blocks("frame", tf, beam, 0.03)
    # stalls: four half-doors (lower leaf closed, upper leaf swung open), name plaques, lanterns on brackets
    door_xs = [-W / 2 + 1.75, -W / 2 + 4.9, W / 2 - 4.9, W / 2 - 1.75]
    for i, x in enumerate(door_xs):
        box((cx + x, fy + 0.02, P + 1.25), (1.5, 0.3, 2.5), mat("dark2", "#3A2A24", 1.0), bevel=0)
        box((cx + x, fy - 0.1, P + 0.62), (1.4, 0.1, 1.2), mat("door2", "#3E7E86"), bevel=0.03)
        box((cx + x, fy - 0.17, P + 0.62), (1.3, 0.04, 0.12), mat("doortrim", "#F0DFBE"), rot=(0, 38, 0), bevel=0)
        box((cx + x - 0.72, fy - 0.68, P + 1.85), (0.08, 1.2, 1.15), mat("door2", "#3E7E86"), bevel=0.02)   # upper leaf, open
        box((cx + x, fy - 0.14, P + 2.75), (0.9, 0.06, 0.32), mat("plaque", "#C79B43", 0.4))
        box((cx + x, fy - 0.2, P + 1.25), (1.62, 0.08, 0.08), beam)   # door head
    # the big central doorway (open double door swung flat against the wall: nothing in the opening)
    box((cx, fy + 0.02, P + 1.5), (1.8, 0.3, 3.0), mat("dark2", "#3A2A24", 1.0), bevel=0)
    # stall occupant: a pony head looking out of stall 2
    # hay-loft door + hoist beam with rope and a hay bale on the gable
    box((cx + W / 2 + 0.1, cy, P + H + 1.2), (0.14, 1.4, 1.5), mat("door2", "#3E7E86"))
    box((cx + W / 2 + 1.0, cy, P + H + 2.2), (2.0, 0.22, 0.22), beam)
    cyl((cx + W / 2 + 1.85, cy, P + H + 1.6), 0.015, 1.2, mat("rope", "#C7A057"))
    box((cx + W / 2 + 1.85, cy, P + H + 0.85), (0.9, 0.55, 0.5), mat("hay", "#E2C06A", 0.95), bevel=0.1)
    # shingle roof with wobble: rows of individual shingles on two pitches, sagging ridge
    roof_mat = mat("shingle", "#8A5A4A", 0.75)
    pitch = math.radians(46)
    run = D / 2 + 0.7
    slope_len = run / math.cos(pitch)
    for s in (-1, 1):
        items = []
        rows = int(slope_len / 0.3)
        for r in range(rows):
            d = r * 0.3
            z = P + H + 0.15 + (slope_len - d) * math.sin(pitch) - 0.7 * math.tan(pitch)
            yy = cy + s * (run - (slope_len - d) * math.cos(pitch))
            x = -W / 2 - 0.7 + (0.2 if r % 2 else 0)
            while x < W / 2 + 0.7:
                w = rnd.uniform(0.34, 0.48)
                sag = -0.12 * math.sin(math.pi * (x + W / 2 + 0.7) / (W + 1.4)) * (1 - d / slope_len)
                items.append(((cx + x + w / 2, yy, z + sag + rnd.uniform(-0.015, 0.015)), (w - 0.03, 0.42, 0.05),
                              (s * -math.degrees(pitch) + rnd.uniform(-2.5, 2.5), rnd.uniform(-2, 2), rnd.uniform(-2, 2))))
                x += w
        o = _blocks("roof%d" % s, items, roof_mat, 0.01)
        # per-shingle tint jitter via a second material slot would cost more; one tone + AO is fine for a sketch
    box((cx, cy, P + H + 0.12 + (D / 2) * math.tan(pitch)), (W + 1.5, 0.45, 0.32), mat("ridge2", "#6E4438"), bevel=0.08)
    # gable triangles (plaster) with a timber king post
    for s in (-1, 1):
        bm = _bm.new()
        zt = P + H + (D / 2) * math.tan(pitch) - 0.1
        v = [bm.verts.new((cx + s * W / 2, cy - D / 2, P + H)), bm.verts.new((cx + s * W / 2, cy + D / 2, P + H)), bm.verts.new((cx + s * W / 2, cy, zt))]
        bm.faces.new(v)
        me = bpy.data.meshes.new("gable")
        bm.to_mesh(me)
        bm.free()
        g = bpy.data.objects.new("gable", me)
        bpy.context.scene.collection.objects.link(g)
        sol = g.modifiers.new("s", "SOLIDIFY")
        sol.thickness = 0.3
        g.data.materials.append(plaster)
        box((cx + s * (W / 2 + 0.1), cy, (P + H + zt) / 2), (0.2, 0.24, zt - P - H), beam)
    # cupola with louvres and a horse weathervane
    zr = P + H + (D / 2) * math.tan(pitch) - 0.2
    box((cx, cy, zr + 0.55), (1.3, 1.3, 1.1), plaster)
    for s in (-1, 1):
        for k in range(4):
            box((cx, cy + s * 0.66, zr + 0.3 + k * 0.18), (1.0, 0.06, 0.08), beam, rot=(s * 30, 0, 0), bevel=0)
    _blocks("cupola_roof", [((cx, cy + s * 0.45, zr + 1.4), (1.8, 1.1, 0.12), (s * -40, 0, 0)) for s in (-1, 1)], roof_mat, 0.02)
    iron = mat("iron", "#3F434D", 0.4)
    cyl((cx, cy, zr + 2.2), 0.03, 1.4, iron)
    vane = [((cx, cy, zr + 2.7), (0.08, 0.6, 0.22), (0, 0, 0)), ((cx, cy + 0.32, zr + 2.86), (0.07, 0.2, 0.28), (25, 0, 0)),
            ((cx, cy + 0.42, zr + 2.96), (0.07, 0.22, 0.13), (-10, 0, 0))]
    for k in range(4):
        vane.append(((cx, cy - 0.22 + k * 0.17 - (0.0 if k > 1 else 0.05), zr + 2.5), (0.05, 0.05, 0.3), (0, 0, 0)))
    vane.append(((cx, cy - 0.36, zr + 2.62), (0.05, 0.25, 0.06), (-30, 0, 0)))
    _blocks("vane", vane, mat("copper", "#5F9E8A", 0.45), 0.0)
    # windows with flower boxes between the stalls, warm light inside
    for x in (-1.0 - 1.2, 1.0 + 1.2):
        box((cx + x, fy - 0.02, P + 2.0), (1.0, 0.2, 0.9), mat("glass", "#FFC46B", 0.2, 1.5), bevel=0.02)
        box((cx + x, fy - 0.25, P + 1.45), (1.2, 0.35, 0.26), wood)
        for k in range(5):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.1, location=(cx + x - 0.45 + k * 0.22, fy - 0.3, P + 1.63))
            bpy.context.active_object.data.materials.append(mat("fl%d" % (k % 3), ["#F1A6B9", "#FFF4E2", "#C9B6D8"][k % 3], 0.7))
    for x in door_xs[1:3]:
        cyl((cx + x + 0.95, fy - 0.35, P + 2.5), 0.12, 0.3, mat("lamp", "#FFC46B", 0.3, 4.0))
        box((cx + x + 0.95, fy - 0.2, P + 2.72), (0.06, 0.35, 0.06), iron, bevel=0)
    light = bpy.data.lights.new("barnlight", "POINT")
    light.energy = 200
    light.color = (1.0, 0.72, 0.42)
    lo = bpy.data.objects.new("barnlight", light)
    lo.location = (cx, fy + 1.2, P + 2.0)
    bpy.context.scene.collection.objects.link(lo)
    return fy, P


def main_v2(out):
    import render_concepts as RC
    L.scene(res=(1300, 760), samples=20)
    fy, P = barn_v2(0, 7)
    # a ramp/step up to the plinth in front of the doors
    box((0, fy - 0.9, P / 2 - 0.1), (14.4, 1.8, P - 0.2), mat("cobble", "#B9A88C", 0.9), bevel=0.06)
    paddock(0, -6.5, 16, 8)
    RC.place_mount("bramblehoof", at=(-2.0, -6.5, 0), yaw=205, prefix="p_")
    RC.place_mount("cloudfleece", at=(3.8, -5.0, 0), yaw=120, prefix="r_")
    RC.place_mount("settwick", at=(-6.0, -12.2, 0), yaw=30, prefix="b_")
    root, arms = L.load_player()
    L.pose(arms, "stand")
    root.location = (-1.0, -8.0, 0)
    root.rotation_euler = (0, 0, math.radians(150))
    L.camera((15, -27, 8.5), (0, -0.5, 3.0), lens=36)
    L.render(out)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    (main_v2 if os.environ.get("MV") == "2" else main)(a[0])
