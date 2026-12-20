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


import json
META2 = cc.ROOT + "/tools/charart/cache/meta2"


def fabric_for(path, objname, slot):
    if slot in ("skin", "lips"):
        return "skin"
    if slot == "hair" and objname.startswith("Hair"):
        return None   # v3 hair: smooth painted clumps, no strand texture
    parts = path.replace(".glb", "").split("/")
    if len(parts) >= 2:
        mp = f"{META2}/{parts[0]}_{parts[-1]}.json"
        if os.path.exists(mp):
            return json.load(open(mp)).get("fabric", {}).get(slot)
    return None


def colorize(obs, cols, over=None, srcs=None):
    over = over or {}
    for o in obs:
        base = o.name.split(".")[0]
        for i, m in enumerate(o.data.materials):
            slot = m.name.split(".")[0]
            key = "skin" if slot == "lips" else slot
            c = over.get(base + "." + slot) or over.get(key) or DEFAULT_OBJ.get(base, {}).get(slot) or cols.get(key)
            fab = fabric_for((srcs or {}).get(o.name, ""), base, slot)
            if fab and os.environ.get("TEX", "1") == "1":
                o.data.materials[i] = cc.fabric_material(slot, tuple(c) if c is not None else None, fab,
                                                         (0.25 if slot == "lips" else 0.55) if fab == "skin" else 0.8)
            else:
                o.data.materials[i] = cc.material(slot, tuple(c) if c is not None else None)
        ca = o.data.color_attributes
        if len(ca):
            ca[0].name = "Col"


def assemble(paths, offset, cols, scale=1.0, over=None):
    arm = None
    obs = []
    srcs = {}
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
                srcs[o.name] = p
        for o in new:
            if id(o) in removed:
                continue
            if o.type in ("ARMATURE", "EMPTY") and o != arm:
                bpy.data.objects.remove(o, do_unlink=True)
    # honour catalogue hides (Body_* regions, HairTop under hats)
    hides = set()
    for p in paths:
        parts_ = p.replace(".glb", "").split("/")
        mp = f"{META2}/{parts_[0]}_{parts_[-1]}.json"
        if os.path.exists(mp):
            hides.update(json.load(open(mp)).get("hides", []))
    for o in list(obs):
        nm = o.name.split(".")[0]
        if any(nm == h or nm.startswith(h) for h in hides):
            o.hide_render = True
    arm.location = offset
    arm.scale = (scale,) * 3
    colorize(obs, cols, over, srcs)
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
    turn = os.environ.get("TURN")
    if turn:
        groups = [g for g in groups for _ in range(3)]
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
        arm, obs = assemble(parts, (x, 0, 0), PREVIEW_COLORS[(i // 3 if turn else i) % len(PREVIEW_COLORS)], scale, over)
        if os.environ.get("POSE", "relaxed") != "tpose":
            relaxed(arm, 1.0 if os.environ.get("POSE") == "walk" else 0.0)
        if turn:
            arm.rotation_mode = "XYZ"
            arm.rotation_euler = (0, 0, math.radians((0, -35, -90)[i % 3]))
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
        fz = float(os.environ.get("FACEZ", "1.66"))
        R.camera((-1.6 * float(os.environ.get("FACE34", "0")), -6, fz), (0, 0, fz),
                 ortho=float(os.environ.get("ORTHO", "0")) or max(n * spacing * 0.95, 0.5 * asp))
    else:
        R.camera((-3.5, -10.5, 2.4), (0, 0, 0.9), ortho=ortho)
    R.render(out)


if __name__ == "__main__":
    main()
    cc.finish()
