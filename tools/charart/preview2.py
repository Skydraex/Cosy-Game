"""v2 contact sheets (humanoid rig).  python tools/charart/preview2.py out.png "glb,glb" "glb,..." ...
paths relative to assets/custom/characters/v2/. env: VIEW=three|front|face|back|side, POSE=relaxed|tpose|walk, RES, SAMPLES, SPACING
"""
import sys
import os
import math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Euler, Quaternion
import cc
import render as R
from preview import PREVIEW_COLORS

V2 = cc.OUT + "/v2"


DEFAULT_OBJ = {"Bottom": {"primary": (0.36, 0.27, 0.22), "secondary": (0.82, 0.70, 0.45)},
               "Shoes": {"primary": (0.45, 0.29, 0.18), "secondary": (0.22, 0.17, 0.15)}}


def hexcol(h):
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


def colorize(obs, cols, over=None):
    over = over or {}
    for o in obs:
        base = o.name.split(".")[0]
        for i, m in enumerate(o.data.materials):
            slot = m.name.split(".")[0]
            c = over.get(base + "." + slot) or over.get(slot) or DEFAULT_OBJ.get(base, {}).get(slot) or cols.get(slot)
            o.data.materials[i] = cc.material(slot, tuple(c) if c is not None else None)
        ca = o.data.color_attributes
        if len(ca):
            ca[0].name = "Col"


def assemble(paths, offset, cols, scale=1.0, over=None):
    arm = None
    obs = []
    for p in paths:
        fp = p if p.startswith("/") else os.path.join(V2, p)
        if not fp.endswith(".glb"):
            fp += ".glb"
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=fp)
        new = [o for o in bpy.data.objects if o not in before]
        rig = [o for o in new if o.type == "ARMATURE"]
        if arm is None and rig:
            arm = rig[0]
        removed = set()
        for o in new:
            if o.type == "MESH":
                mods = [m for m in o.modifiers if m.type == "ARMATURE"]
                if not mods and o.parent_type != "BONE":
                    removed.add(id(o))
                    bpy.data.objects.remove(o, do_unlink=True)
                    continue
                for m in mods:
                    m.object = arm
                o.parent = arm
                o.matrix_parent_inverse.identity()
                obs.append(o)
        for o in new:
            if id(o) in removed:
                continue
            if o.type in ("ARMATURE", "EMPTY") and o != arm:
                bpy.data.objects.remove(o, do_unlink=True)
    arm.location = offset
    arm.scale = (scale,) * 3
    colorize(obs, cols, over)
    return arm, obs


def relaxed(arm, walk=0.0):
    pb = arm.pose.bones
    for p in pb:
        p.rotation_mode = "XYZ"

    def rot_world(name, axis, deg):
        p = pb.get(name)
        if not p:
            return
        bpy.context.view_layer.update()
        q = Quaternion(axis, math.radians(deg))
        m = p.matrix.copy()
        loc = m.to_translation()
        from mathutils import Matrix
        p.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
    bpy.context.view_layer.update()
    rot_world("LeftUpperArm", (0, 1, 0), 68)
    rot_world("RightUpperArm", (0, 1, 0), -68)
    rot_world("LeftUpperArm", (1, 0, 0), -8)
    rot_world("RightUpperArm", (1, 0, 0), -8)
    rot_world("LeftLowerArm", (1, 0, 0), -18)
    rot_world("RightLowerArm", (1, 0, 0), -18)
    if walk:
        rot_world("LeftUpperLeg", (1, 0, 0), 22 * walk)
        rot_world("RightUpperLeg", (1, 0, 0), -18 * walk)
        rot_world("RightLowerLeg", (1, 0, 0), -25 * walk)
    bpy.context.view_layer.update()


def main():
    out = sys.argv[1]
    groups = [g.split(",") for g in sys.argv[2:]]
    view = os.environ.get("VIEW", "three")
    res = tuple(int(v) for v in os.environ.get("RES", "1400x800").split("x"))
    spacing = float(os.environ.get("SPACING", "0.9"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cc._MAT_CACHE.clear()
    R.setup(res=res, samples=int(os.environ.get("SAMPLES", "20")))
    n = len(groups)
    for i, g in enumerate(groups):
        scale = 1.0
        parts = []
        over = {}
        for p in g:
            if p.startswith("scale="):
                scale = float(p[6:])
            elif p.startswith("c:"):
                k, _, v = p[2:].partition("=")
                over[k] = hexcol(v)
            elif p:
                parts.append(p)
        x = (i - (n - 1) / 2) * spacing
        arm, obs = assemble(parts, (x, 0, 0), PREVIEW_COLORS[i % len(PREVIEW_COLORS)], scale, over)
        if os.environ.get("POSE", "relaxed") != "tpose":
            relaxed(arm, 1.0 if os.environ.get("POSE") == "walk" else 0.0)
    asp = res[0] / res[1]
    width = n * spacing + 0.5
    ortho = max(width, 2.0 * asp)
    h = 0.92
    if view == "front":
        R.camera((0, -12, h), (0, 0, h), ortho=ortho)
    elif view == "back":
        R.camera((0, 12, h), (0, 0, h), ortho=ortho)
    elif view == "side":
        R.camera((12, 0, h), (0, 0, h), ortho=ortho)
    elif view == "face":
        R.camera((0, -6, 1.5), (0, 0, 1.5), ortho=max(n * spacing * 0.95, 0.55 * asp))
    else:
        R.camera((-3.5, -10.5, 2.4), (0, 0, 0.9), ortho=ortho)
    R.render(out)


if __name__ == "__main__":
    main()
    cc.finish()
