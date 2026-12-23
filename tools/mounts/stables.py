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


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(a[0])
