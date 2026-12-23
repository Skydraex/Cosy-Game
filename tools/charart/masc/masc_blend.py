"""Masculine cache blends for the Blender tooling (wardrobe.py, hk_build.py, eyekit, fit tests).  bpyenv python:

    source /home/claude/tools/bpyenv/bin/activate
    python tools/charart/masc/masc_blend.py [slim sturdy elder]

Writes tools/charart/cache/v2_body_<b>_m.blend (the feminine cache blend with the masculine field applied to every mesh
vertex and every bone head/tail, Blender space) and v2_<b>_m_extra.pkl (the feminine one: the head is identical).
So `python tools/charart/wardrobe.py slim_m` etc. can build designed garments natively on the masculine body.
"""
import os
import sys
import shutil

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
os.environ["MASC_PINNED"] = "1"          # bpyenv has no scipy: use the field pinned by mascify.py (field_<b>.npz)
import mascify as MS  # noqa: E402
from masc_field import MASC_SUFFIX  # noqa: E402

CACHE = os.path.join(MS.ROOT, "tools", "charart", "cache")


def b2g(P):      # Blender (x, y, z) -> glTF (x, z, -y)
    return np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)


def g2b(P):
    return np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)


def run(build):
    F = MS.field_for(build)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(CACHE, f"v2_body_{build}.blend"))
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        assert (np.array(o.matrix_world) == np.eye(4)).all(), o.name
        me = o.data
        co = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        P = co.reshape(-1, 3)
        me.vertices.foreach_set("co", g2b(F(b2g(P))).reshape(-1))
        me.update()
    arm = bpy.data.objects["Rig"]
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    # same rule as the GLBs: every bone keeps its rest ORIENTATION (and length); only its head moves with the field
    # (keeps garments exported from this blend bind-compatible with body/<b>_m.glb)
    for eb in arm.data.edit_bones:
        eb.use_connect = False
    for eb in arm.data.edit_bones:
        if eb.name in MS.KEEP_JOINTS:
            continue
        vec = eb.tail - eb.head
        roll = eb.roll
        h = g2b(F(b2g(np.array([eb.head[:]]))))[0]
        eb.head = h
        eb.tail = eb.head + vec
        eb.roll = roll
    bpy.ops.object.mode_set(mode="OBJECT")
    out = os.path.join(CACHE, f"v2_body_{build}{MASC_SUFFIX}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
    shutil.copy(os.path.join(CACHE, f"v2_{build}_extra.pkl"), os.path.join(CACHE, f"v2_{build}{MASC_SUFFIX}_extra.pkl"))
    print("masc blend", out)


if __name__ == "__main__":
    for b in [a for a in sys.argv[1:] if not a.startswith("-")] or MS.PLAYER:
        run(b)
