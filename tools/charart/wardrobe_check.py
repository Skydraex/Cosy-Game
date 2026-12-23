"""Pose + poke-through check and preview renders for wardrobe.py garments.

python tools/charart/wardrobe_check.py <build> <out.png | - (numbers only)> <id>[+<id>...] [pose ...]   (ids = meta3 names, e.g. top_apron_dress+bottom_trousers)
Applies the garments' body masks to the body (like the game), poses the rig in synthetic extremes (run, jump, sit, swing,
idle arms-down), counts skin vertices that end up outside the cloth that covers them at rest, and renders front + back.
"""
import sys
import os
import json
import math
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
import cc
import fit2
import render as R
import wardrobe as W

POSES = {
    "idle": [("LeftUpperArm", "y", 68), ("RightUpperArm", "y", -68), ("LeftLowerArm", "y", 8), ("RightLowerArm", "y", -8)],
    "run": [("Spine", "x", -8), ("LeftUpperLeg", "x", -48), ("LeftLowerLeg", "x", 75), ("RightUpperLeg", "x", 24), ("RightLowerLeg", "x", 35),
            ("LeftUpperArm", "y", 70), ("RightUpperArm", "y", -70), ("LeftUpperArm", "x", 35), ("RightUpperArm", "x", -40),
            ("LeftLowerArm", "x", -60), ("RightLowerArm", "x", -70)],
    "jump": [("LeftUpperLeg", "x", -35), ("LeftLowerLeg", "x", 70), ("RightUpperLeg", "x", -10), ("RightLowerLeg", "x", 45),
             ("LeftUpperArm", "y", -25), ("RightUpperArm", "y", 25), ("Spine", "x", 6)],
    "sit": [("LeftUpperLeg", "x", -85), ("LeftLowerLeg", "x", 88), ("RightUpperLeg", "x", -85), ("RightLowerLeg", "x", 88),
            ("LeftUpperArm", "y", 60), ("RightUpperArm", "y", -60)],
    "swing": [("Spine", "z", 22), ("Chest", "x", -14), ("LeftUpperArm", "z", -70), ("RightUpperArm", "z", 70),
              ("LeftUpperArm", "x", -45), ("RightUpperArm", "x", -45), ("LeftLowerArm", "x", -35), ("RightLowerArm", "x", -35),
              ("LeftUpperLeg", "x", -22), ("LeftLowerLeg", "x", 30), ("RightUpperLeg", "x", 12)],
}


def set_pose(arm, steps):
    cc.rest_pose(arm)
    for bone, axis, deg in steps:
        pb = arm.pose.bones[bone]
        bpy.context.view_layer.update()
        piv = pb.matrix.to_translation()
        rot = Matrix.Translation(piv) @ Matrix.Rotation(math.radians(deg), 4, axis.upper()) @ Matrix.Translation(-piv)
        pb.matrix = rot @ pb.matrix
        bpy.context.view_layer.update()


def evaluated(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    e = ob.evaluated_get(dg)
    me = e.to_mesh()
    co = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    nn = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("normal", nn)
    polys = [tuple(p.vertices) for p in me.polygons]
    e.to_mesh_clear()
    return co.reshape(-1, 3), nn.reshape(-1, 3), polys


def apply_mask(body, zones_blender):
    co = cc.vcoords(body)
    inside = np.zeros(len(co), bool)
    for zone in zones_blender:
        m = np.ones(len(co), bool)
        for nx, ny, nz, d in zone:
            m &= (co @ np.array([nx, ny, nz], np.float32) + d) < 0
        inside |= m
    bm = bmesh.new()
    bm.from_mesh(body.data)
    dead = [f for f in bm.faces if all(inside[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    return int(inside.sum())


def covered(body, garments, reach=0.06):
    bco, bnn, _ = evaluated(body)
    hit = np.zeros(len(bco), bool)
    used = np.zeros(len(bco), bool)
    for p in body.data.polygons:
        used[list(p.vertices)] = True
    for g in garments:
        co, _, polys = evaluated(g)
        bvh = BVHTree.FromPolygons([Vector(c) for c in co], polys)
        for i in np.nonzero(used & ~hit)[0]:
            if bvh.ray_cast(Vector(bco[i]) + Vector(bnn[i]) * 0.0005, Vector(bnn[i]), reach)[0] is not None:
                hit[i] = True
    return hit, used, bco


def main():
    build, out, ids = sys.argv[1], sys.argv[2], sys.argv[3].split("+")
    poses = sys.argv[4:] or list(POSES)
    arm, body = fit2.open_body(build)
    bpy.ops.wm.open_mainfile(filepath=f"{cc.ROOT}/tools/charart/cache/v2_body_{build}.blend")
    cc._MAT_CACHE.clear()
    arm = bpy.data.objects["Rig"]
    body = bpy.data.objects["Body"]
    zones = []
    garments = []
    cols = {"primary": (0.42, 0.62, 0.40), "secondary": (0.93, 0.88, 0.76)}
    for n, gid in enumerate(ids):
        meta = json.load(open(f"{W.META}/{build}_{gid}.json"))
        for zone in meta["mask"]:
            zones.append([[p[0], -p[2], p[1], p[3]] for p in zone])
        pid = meta["id"]
        with bpy.data.libraries.load(f"{cc.ROOT}/tools/charart/cache/w3_{build}_{pid}.blend") as (src, dst):
            dst.objects = [o for o in src.objects if o not in ("Rig", "Body", "Brows", "EyeLeft", "EyeRight", "Liner")]
        for o in dst.objects:
            if o is None or o.type != "MESH":
                continue
            bpy.context.scene.collection.objects.link(o)
            o.parent = arm
            for m in o.modifiers:
                if m.type == "ARMATURE":
                    m.object = arm
            for i, m in enumerate(o.data.materials):
                role = m.name.split(".")[0]
                c = cols.get(role, (1, 1, 1))
                if n == 1 and role == "primary":
                    c = (0.45, 0.33, 0.25)
                o.data.materials[i] = cc.material(role, c)
            garments.append(o)
    hk = float(cc.vcoords(body)[:, 2].max()) / 1.8686
    nm = apply_mask(body, zones)
    cc.rest_pose(arm)
    cov0, used, _ = covered(body, garments)
    print(f"mask: {nm} body verts in zones; {int((cov0 & used).sum())} visible skin verts lie under cloth at rest")
    R.setup(res=(300, 440), samples=6)
    tiles = []
    for pn in poses:
        set_pose(arm, POSES[pn])
        cov, _, bco = covered(body, garments, reach=0.12)
        poke = cov0 & used & ~cov
        print(f"POSE {pn}: {int(poke.sum())} skin verts poke out of the cloth" + (f" (z {bco[poke][:, 2].min():.2f}-{bco[poke][:, 2].max():.2f})" if poke.any() else "") + (f" [below 0.9: {int((poke & (bco[:, 2] < 0.9)).sum())}]" if poke.any() else ""))
        if out == "-":
            continue
        for view, loc in (("front", (0.9, -3.6, 1.25)), ("back", (-1.2, 3.5, 1.3))):
            R.camera(loc, (0, -0.05, 0.92 * hk), lens=58 / hk)
            f = f"/tmp/wr/chk_{build}_{pn}_{view}.png"
            R.render(f)
            tiles.append((f"{pn} {view}", f))
    tiles = tiles[0::2] + tiles[1::2]
    import subprocess
    sys.stdout.flush()
    if out == "-":
        cc.finish()
    subprocess.run(["/usr/bin/python3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "wardrobe_sheet.py"), out, str(len(tiles) // 2)] + [f for _, f in tiles])
    cc.finish()


if __name__ == "__main__":
    main()
