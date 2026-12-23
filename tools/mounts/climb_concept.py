"""Climbing concept frame (SPEC v32, design only): player on a cliff face with a resting ledge above.
python tools/mounts/climb_concept.py <out.png>"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Matrix
import mount_lib as L
from stables import mat, _blocks

X, Y, Z = L.X, L.Y, L.Z


def climb_pose(arms):
    for a in arms:
        for pb in a.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
    seq = [("LeftUpperArm", Y, -55), ("LeftUpperArm", X, -20), ("LeftLowerArm", Y, -30),        # left hand reaching high
           ("RightUpperArm", Y, 20), ("RightUpperArm", X, -55), ("RightLowerArm", X, -60),      # right hand at shoulder height
           ("LeftUpperLeg", X, -55), ("LeftUpperLeg", Y, -12), ("LeftLowerLeg", X, 95),         # left knee up on a hold
           ("RightUpperLeg", X, -10), ("RightUpperLeg", Y, 10), ("RightLowerLeg", X, 35),
           ("Spine", X, -8), ("Neck", X, 18)]
    for a in arms:
        for b, ax, d in seq:
            L._rot(a, b, ax, d)
    bpy.context.view_layer.update()


def main(out):
    L.scene(res=(900, 640), samples=20)
    rnd = random.Random(4)
    rock, rock_l, moss = mat("rock", "#A6957F", 0.9), mat("rockl", "#C9B18A", 0.9), mat("moss", "#6C8C36", 0.95)
    # cliff: stacked chunky faceted slabs (stylised planes), face at y = -0.55 (the player faces -Y)
    items, items_l = [], []
    z = 0.0
    while z < 13:
        hgt = rnd.uniform(0.8, 2.0)
        x = -6.5 + rnd.uniform(-0.8, 0)
        while x < 6.5:
            w = rnd.uniform(1.0, 3.2)
            d = rnd.uniform(-0.1, 0.35)
            (items if rnd.random() < 0.7 else items_l).append(((x + w / 2, -1.6 - d, z + hgt / 2), (w + 0.25, 2.0, hgt + 0.2),
                                                              (rnd.uniform(-9, 9), rnd.uniform(-10, 10), rnd.uniform(-7, 7))))
            x += w * rnd.uniform(0.75, 1.0)
        z += hgt * rnd.uniform(0.7, 0.95)
    _blocks("cliff", items, rock, 0.12)
    _blocks("cliffl", items_l, rock_l, 0.12)
    # resting ledge above with a flower tuft, moss caps on holds, vines
    _blocks("ledge", [((0.6, -0.4, 6.4), (3.2, 1.3, 0.35), (0, 0, 2))], rock_l, 0.1)
    _blocks("mosscap", [((0.6, -0.4, 6.6), (3.0, 1.2, 0.08), (0, 0, 2))] + [((rnd.uniform(-4, 4), -0.62, rnd.uniform(0.5, 11)), (0.6, 0.3, 0.08), (0, 0, 0)) for _ in range(10)], moss, 0.03)
    for k in range(5):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.1, location=(0.2 + k * 0.18, -0.2, 6.72))
        bpy.context.active_object.data.materials.append(mat("fl%d" % (k % 3), ["#F1A6B9", "#FFF4E2", "#C9B6D8"][k % 3], 0.7))
    for vx in (-2.6, 3.4):
        pts = [Vector((vx + 0.25 * math.sin(t * 1.3), -0.62, 10.5 - t)) for t in range(10)]
        for a_, b_ in zip(pts[:-1], pts[1:]):
            bpy.ops.mesh.primitive_cylinder_add(radius=0.03, depth=(b_ - a_).length, location=(a_ + b_) / 2)
            o = bpy.context.active_object
            o.rotation_euler = (b_ - a_).to_track_quat("Z", "Y").to_euler()
            o.data.materials.append(moss)
    # the player on the wall
    root, arms = L.load_player()
    climb_pose(arms)
    root.location = (0.4, -0.2, 3.1)
    # camera: behind and to the side, slightly below, so the face, the climber and the ledge read
    L.camera((4.6, 6.4, 3.2), (0.3, -0.4, 4.6), lens=36)
    L.render(out)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(a[0])
