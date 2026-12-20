"""Sway preview: long hair spring variant on the v2 head, head turning, chains lagging with overshoot/settle.
python tools/charart/hairkit/hk_sway.py <style> <outdir>   (frames -> <outdir>/sway_####.png)"""
import sys
import os
import math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Quaternion, Vector
import hk_render as R

HERE = os.path.dirname(os.path.abspath(__file__))
style, outdir = sys.argv[1], sys.argv[2]
os.makedirs(outdir, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=f"{HERE}/cache/slim_{style}.blend")
body_rig = bpy.data.objects["Rig"]
for o in list(bpy.data.objects):
    if o.name.startswith("Locks"):
        bpy.data.objects.remove(o, do_unlink=True)
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=f"/home/claude/hearthvale/assets/custom/characters/v2/kits/hair/{style}_spring.glb")
new = [o for o in bpy.data.objects if o not in before]
hrig = [o for o in new if o.type == "ARMATURE"][0]
R.skin_mats()
for o in new:
    if o.type == "MESH":
        for i, m in enumerate(o.data.materials):
            if m and m.name.startswith("hair"):
                o.data.materials[i] = R.bpy.data.materials.get("hair") or m
        if o.data.color_attributes:
            o.data.color_attributes[0].name = "Col"
R.add_part(f"{R.V2}/top/sweater.glb", "top")
pivot = R.setup((240, 320), 12)
pivot.rotation_euler = (0, 0, math.radians(30))
sc = bpy.context.scene


def set_world_rot(rig, bone, axis, ang):
    pb = rig.pose.bones[bone]
    Rm = pb.bone.matrix_local.to_3x3().to_quaternion()
    q = Quaternion(axis, ang)
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = Rm.inverted() @ q @ Rm


chains = {}
for b in hrig.pose.bones:
    if b.name.startswith("Hair"):
        chains.setdefault(b.name.split("_")[0], []).append(b.name)
N = int(os.environ.get("FRAMES", "24"))
# head motion: quick turn to one side, hold, turn back (yaw) + small nod; chains = damped springs driven by head motion
yaw = lambda t: math.radians(28) * math.sin(2 * math.pi * t / N)
nod = lambda t: math.radians(6) * math.sin(4 * math.pi * t / N)
# simple per-segment spring sim (stiffness/drag from the kit tuning), sub-stepped
import json
tun = {}
for s in json.load(open("/home/claude/hearthvale/assets/custom/characters/v2/kits/hair/hair_kit.json"))["styles"]:
    if s["id"] == style:
        tun = s.get("spring_tuning", {})
k, c = tun.get("stiffness", 1.3) * 60, tun.get("drag", 0.4) * 12
state = {n: [0.0, 0.0, 0.0, 0.0] for ch in chains.values() for n in ch}   # yaw offset, yaw vel, pitch offset, pitch vel
dt = 1 / 24.0
prev = (yaw(-1), nod(-1))
for pre in range(N * 2 + 1):          # warm-up one cycle, render the second
    f = pre % N
    hy, hn = yaw(f), nod(f)
    ay, an = (hy - prev[0]), (hn - prev[1])
    prev = (hy, hn)
    for ch in chains.values():
        drive_y, drive_p = -ay, -an
        for i, n in enumerate(ch):
            st = state[n]
            for _ in range(4):
                h = dt / 4
                st[1] += (-k * st[0] - c * st[1]) * h + drive_y * (1.0 + 0.6 * i) / dt * h * 9
                st[0] += st[1] * h
                st[3] += (-k * st[2] - c * st[3]) * h + drive_p * (1.0 + 0.6 * i) / dt * h * 9
                st[2] += st[3] * h
    if pre < N:
        continue
    for rig in (body_rig, hrig):
        pb = rig.pose.bones["Head"]
        Rm = pb.bone.matrix_local.to_3x3().to_quaternion()
        q = Quaternion((0, 0, 1), hy) @ Quaternion((1, 0, 0), hn)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Rm.inverted() @ q @ Rm
    for ch in chains.values():
        for n in ch:
            pb = hrig.pose.bones[n]
            Rm = pb.bone.matrix_local.to_3x3().to_quaternion()
            q = Quaternion((0, 0, 1), state[n][0] * 0.5) @ Quaternion((1, 0, 0), state[n][2] * 0.5)
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = Rm.inverted() @ q @ Rm
    bpy.context.view_layer.update()
    sc.render.filepath = f"{outdir}/sway_{f:04d}.png"
    bpy.ops.render.render(write_still=True)
sys.stdout.flush()
os._exit(0)
