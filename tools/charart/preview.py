"""Contact-sheet previews of assembled characters.

  python tools/charart/preview.py out.png "pose[:frame]" "glb1,glb2,..." "glb1,..." ...
Each comma-separated group is one character (paths relative to assets/custom/characters/, '.glb' optional).
Pose: rest | <KayKit clip name>[:frame]   e.g. Walking_A:6, 1H_Melee_Attack_Chop:14, Sit_Chair_Idle:1
Options via env: VIEW=front|three|side|back, RES=WxH, SAMPLES=n, SPACING=m
"""
import sys
import os
import math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import render as R

PREVIEW_COLORS = [
    dict(primary=(0.56, 0.70, 0.48), secondary=(0.95, 0.88, 0.70), hair=(0.47, 0.27, 0.15), skin=(0.97, 0.78, 0.64)),
    dict(primary=(0.85, 0.46, 0.50), secondary=(0.98, 0.94, 0.86), hair=(0.20, 0.14, 0.12), skin=(0.78, 0.53, 0.37)),
    dict(primary=(0.40, 0.56, 0.80), secondary=(0.93, 0.80, 0.45), hair=(0.90, 0.72, 0.40), skin=(0.99, 0.86, 0.74)),
    dict(primary=(0.62, 0.52, 0.80), secondary=(0.40, 0.33, 0.28), hair=(0.70, 0.30, 0.18), skin=(0.55, 0.36, 0.24)),
    dict(primary=(0.93, 0.70, 0.30), secondary=(0.33, 0.45, 0.35), hair=(0.36, 0.40, 0.70), skin=(0.92, 0.70, 0.55)),
    dict(primary=(0.30, 0.55, 0.55), secondary=(0.85, 0.55, 0.40), hair=(0.95, 0.60, 0.70), skin=(0.85, 0.62, 0.46)),
]


def colorize(obs, cols):
    for o in obs:
        for i, m in enumerate(o.data.materials):
            slot = m.name.split(".")[0]
            o.data.materials[i] = cc.material(slot, tuple(cols[slot]) if slot in cols else None)
        ca = o.data.color_attributes
        if len(ca):
            ca[0].name = "Col"


def assemble(arm_main, paths, offset, cols):
    """Import glbs, bind their meshes to a fresh copy of the main rig at offset."""
    arm = arm_main.copy()
    arm.data = arm_main.data
    bpy.context.scene.collection.objects.link(arm)
    arm.location = offset
    if arm_main.animation_data:
        arm.animation_data_create()
    obs = []
    for p in paths:
        fp = p if p.startswith("/") else os.path.join(cc.OUT, p)
        if not fp.endswith(".glb"):
            fp += ".glb"
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=fp)
        new = [o for o in bpy.data.objects if o not in before]
        keep = []
        for o in new:
            if o.type == "MESH" and not any(m.type == "ARMATURE" for m in o.modifiers) and o.parent_type != "BONE":
                bpy.data.objects.remove(o, do_unlink=True)   # importer's bone-shape Icosphere
            else:
                keep.append(o)
        new = keep
        for o in new:
            if o.type == "MESH":
                for m in o.modifiers:
                    if m.type == "ARMATURE":
                        m.object = arm
                mw = o.matrix_world.copy()
                o.parent = arm
                o.matrix_parent_inverse.identity()
                obs.append(o)
        for o in new:
            if o.type == "ARMATURE" or o.type == "EMPTY":
                bpy.data.objects.remove(o, do_unlink=True)
    colorize(obs, cols)
    return arm, obs


def main():
    out = sys.argv[1]
    pose = sys.argv[2]
    groups = [g.split(",") for g in sys.argv[3:]]
    view = os.environ.get("VIEW", "three")
    res = tuple(int(v) for v in os.environ.get("RES", "1400x700").split("x"))
    spacing = float(os.environ.get("SPACING", "1.0"))
    main_arm = cc.new_scene(keep_actions=True)
    main_arm.hide_render = True
    R.setup(res=res, samples=int(os.environ.get("SAMPLES", "20")))
    n = len(groups)
    rigs = []
    for i, g in enumerate(groups):
        x = (i - (n - 1) / 2) * spacing
        arm, obs = assemble(main_arm, [p for p in g if p], (x, 0, 0), PREVIEW_COLORS[i % len(PREVIEW_COLORS)])
        rigs.append(arm)
    if pose != "rest":
        nm, _, fr = pose.partition(":")
        for arm in rigs:
            R.pose(arm, nm, float(fr or 1))
    asp = res[0] / res[1]
    width = n * spacing + 0.5
    ortho = max(width, 2.4 * asp)
    h = 1.0
    if view == "front":
        R.camera((0, -12, h), (0, 0, h), ortho=ortho)
    elif view == "side":
        R.camera((12, 0, h), (0, 0, h), ortho=ortho)
    elif view == "back":
        R.camera((0, 12, h), (0, 0, h), ortho=ortho)
    elif view.startswith("zoom"):
        # zoom:x,y,z,size  (camera from front-left)
        x, y, z, size = (float(v) for v in view.split(":")[1].split(","))
        R.camera((x - 2.0, y - 5.0, z + 1.0), (x, y, z), ortho=size)
    elif view == "face":
        R.camera((0.0, -6, 1.5), (0, 0, 1.5), ortho=max(n * spacing * 0.9, 0.8 * asp))
    else:
        R.camera((-4.5, -10.5, 3.2), (0, 0, 1.0), ortho=ortho)
    R.render(out)


if __name__ == "__main__":
    main()
    cc.finish()
