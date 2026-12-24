"""Pose a Blender v2 rig from a baked humanoid clip (tools/anim/baked_humanoid/*.json) by joint positions (wardrobe)."""
import json
import math
from mathutils import Quaternion, Matrix, Vector


def joints(arm, path, frame=0, use_rest=False, xyzw=False):
    """World joint positions (Blender coords) of a baked humanoid clip frame: chain of Godot local pos+rot."""
    d = json.load(open(path))
    rest, anim = d["rest"], d["bones"]
    Q = (lambda q: Quaternion((q[3], q[0], q[1], q[2]))) if xyzw else (lambda q: Quaternion(q))
    G = {}

    def glob(bn):
        if bn in G:
            return G[bn]
        par = arm.data.bones[bn].parent
        pos = Vector(rest[bn][0])
        rot = Q(rest[bn][1])
        if not use_rest and bn in anim:
            if "rot" in anim[bn]:
                rot = Q(anim[bn]["rot"][frame])
            for kp in ("pos", "loc"):
                if kp in anim[bn]:
                    pos = Vector(anim[bn][kp][frame])
        L = Matrix.Translation(pos) @ rot.to_matrix().to_4x4()
        G[bn] = (glob(par.name) @ L) if (par is not None and par.name in rest) else L
        return G[bn]
    out = {}
    for b in arm.data.bones:
        if b.name in rest:
            t = glob(b.name).translation
            out[b.name] = Vector((t.x, -t.z, t.y))
    return out


def aim(arm, J, names):
    """Rotate the named bones (parents first) so each points from its joint to its child joint."""
    import bpy
    child = {"Hips": "Spine", "LeftUpperLeg": "LeftLowerLeg", "LeftLowerLeg": "LeftFoot", "LeftFoot": "LeftToes",
             "RightUpperLeg": "RightLowerLeg", "RightLowerLeg": "RightFoot", "RightFoot": "RightToes",
             "Spine": "Chest", "Chest": "UpperChest", "UpperChest": "Neck"}
    root = J["Hips"]
    off = arm.data.bones["Hips"].head_local - root          # keep the hips where the rig has them (the drop is the floor)
    for n in names:
        if n not in child or child[n] not in J:
            continue
        pb = arm.pose.bones[n]
        want = (J[child[n]] - J[n]).normalized()
        cur = (pb.matrix.to_3x3() @ Vector((0, 1, 0))).normalized()
        M = pb.matrix.copy()
        R = cur.rotation_difference(want).to_matrix()
        N = (R @ M.to_3x3()).to_4x4()
        N.translation = M.translation
        pb.matrix = N
        bpy.context.view_layer.update()
    return off


def joints_dump(path):
    """Joint positions dumped from the engine (tests/wardrobe_pose_dump.gd; Godot skeleton space, Y up) -> Blender."""
    d = json.load(open(path))
    return {n: Vector((v[0], -v[2], v[1])) for n, v in d.items()}


C_G2B = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))       # Godot/glTF Y-up -> Blender Z-up


def _basis(v):
    # Godot Basis columns x, y, z
    return Matrix(((v[0], v[3], v[6]), (v[1], v[4], v[7]), (v[2], v[5], v[8])))


def apply_dump_full(arm, path):
    """Pose the rig with the EXACT bone transforms dumped from the engine (tests/wardrobe_pose_dump.tscn --full):
    each bone gets the engine's world delta from its rest (G_pose * G_rest^-1, twist included) at the engine joint
    position. Exact for the hips, spine and legs that skirts skin to (there the engine rest is the GLB bind); the
    retargeted arms' engine rest differs from the bind, so arms in a preview can look odd - they carry no skirt."""
    import bpy
    d = json.load(open(path))
    bones = sorted(arm.data.bones, key=lambda b: len(b.parent_recursive))
    for b in bones:
        e = d.get(b.name)
        if not isinstance(e, dict):
            continue
        D = C_G2B @ (_basis(e["b"]) @ _basis(e["rb"]).inverted()) @ C_G2B.inverted()
        M = (D @ b.matrix_local.to_3x3()).to_4x4()
        M.translation = C_G2B @ Vector(e["o"])
        arm.pose.bones[b.name].matrix = M
        bpy.context.view_layer.update()


def apply_skin_dump(arm, path):
    """Pose the rig so Blender's deform matrix of every bone equals the engine's skinning matrix S (bone pose * bind,
    dumped by tests/wardrobe_pose_dump.tscn --skin): deform = C^-1 S C, pose matrix = deform @ matrix_local. Exact
    regardless of the engine skeleton's rest or bone rolls (deform = C S C^-1, C = Godot->Blender). Bones not in the dump stay at rest."""
    import bpy
    d = json.load(open(path))
    # the wardrobe garments' own binds (every wardrobe GLB is exported from the same Blender rest): Bottom first
    S = {}
    for k in ("__skin__Top", "__skin__Bottom"):
        S.update(d.get(k, {}))
    if not S:
        raise ValueError("no garment skin matrices in " + path)
    Ci = C_G2B.inverted()
    for b in sorted(arm.data.bones, key=lambda b: len(b.parent_recursive)):
        v = S.get(b.name)
        if v is None or b.name.startswith("Cloth_"):
            continue
        G = Matrix(((v[0], v[3], v[6], v[9]), (v[1], v[4], v[7], v[10]), (v[2], v[5], v[8], v[11]), (0, 0, 0, 1)))
        C4 = C_G2B.to_4x4()
        deform = C4 @ G @ C4.inverted()      # Blender -> Godot, engine skin, back to Blender
        arm.pose.bones[b.name].matrix = deform @ b.matrix_local
        bpy.context.view_layer.update()
