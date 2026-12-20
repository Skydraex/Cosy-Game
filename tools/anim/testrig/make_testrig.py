"""Builds tools/anim/testrig/humanoid_test.glb: a ~1.85 m adult stand-in with Godot SkeletonProfileHumanoid bone names
(incl. fingers), T-pose, facing -Y in Blender (+Z in Godot), simple capsule meshes rigidly skinned. Only for testing
the re-bake pipeline until Character art publishes the real rig."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "humanoid_test.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
arm_data = bpy.data.armatures.new("Rig")
arm = bpy.data.objects.new("Rig", arm_data)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm_data.edit_bones
B = {}


def bone(name, head, tail, parent=None, r=0.04):
    b = eb.new(name)
    b.head = Vector(head); b.tail = Vector(tail)
    if parent:
        b.parent = eb[parent]; b.use_connect = False
    B[name] = r


bone("Root", (0, 0, 0), (0, 0, 0.1), None, 0)
bone("Hips", (0, 0, 0.95), (0, 0, 1.05), "Root", 0.15)
bone("Spine", (0, 0, 1.05), (0, 0, 1.18), "Hips", 0.14)
bone("Chest", (0, 0, 1.18), (0, 0, 1.30), "Spine", 0.15)
bone("UpperChest", (0, 0, 1.30), (0, 0, 1.44), "Chest", 0.16)
bone("Neck", (0, 0, 1.46), (0, -0.01, 1.54), "UpperChest", 0.05)
bone("Head", (0, -0.01, 1.54), (0, -0.01, 1.70), "Neck", 0.14)
for s, sx in (("Left", 1), ("Right", -1)):
    bone(s + "Shoulder", (sx * 0.03, 0, 1.42), (sx * 0.18, 0, 1.44), "UpperChest", 0.05)
    bone(s + "UpperArm", (sx * 0.19, 0, 1.44), (sx * 0.47, 0.025, 1.44), s + "Shoulder", 0.045)
    bone(s + "LowerArm", (sx * 0.47, 0.025, 1.44), (sx * 0.72, 0, 1.44), s + "UpperArm", 0.037)
    bone(s + "Hand", (sx * 0.72, 0, 1.44), (sx * 0.80, 0, 1.44), s + "LowerArm", 0.03)
    for fi, y in (("Index", -0.025), ("Middle", -0.008), ("Ring", 0.009), ("Little", 0.025)):
        x0 = sx * (0.80 if fi != "Little" else 0.79)
        L = {"Index": 0.03, "Middle": 0.033, "Ring": 0.03, "Little": 0.024}[fi]
        prev = s + "Hand"
        for k, ph in enumerate(("Proximal", "Intermediate", "Distal")):
            n = s + fi + ph
            bone(n, (x0 + sx * L * k, y, 1.44), (x0 + sx * L * (k + 1), y, 1.44), prev, 0.009)
            prev = n
    prev = s + "Hand"
    pts = [(sx * 0.735, -0.025, 1.435), (sx * 0.765, -0.05, 1.43), (sx * 0.79, -0.065, 1.43), (sx * 0.815, -0.075, 1.43)]
    for k, ph in enumerate(("Metacarpal", "Proximal", "Distal")):
        n = s + "Thumb" + ph
        bone(n, pts[k], pts[k + 1], prev, 0.011)
        prev = n
    bone(s + "UpperLeg", (sx * 0.10, 0, 0.92), (sx * 0.10, -0.025, 0.50), "Hips", 0.07)
    bone(s + "LowerLeg", (sx * 0.10, -0.025, 0.50), (sx * 0.10, 0.02, 0.08), s + "UpperLeg", 0.055)
    bone(s + "Foot", (sx * 0.10, 0.02, 0.08), (sx * 0.10, -0.10, 0.02), s + "LowerLeg", 0.045)
    bone(s + "Toes", (sx * 0.10, -0.10, 0.02), (sx * 0.10, -0.16, 0.02), s + "Foot", 0.035)
bpy.ops.object.mode_set(mode='OBJECT')

# rigid capsule meshes
bm = bmesh.new()
groups = []
for b in arm_data.bones:
    r = B[b.name]
    if r <= 0:
        continue
    h, t = b.head_local, b.tail_local
    d = t - h
    n = d.length
    if b.name == "Head":
        mat = Matrix.Translation(h + Vector((0, -0.02, 0.13)))
        res = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.15, matrix=mat)
    else:
        rot = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        mat = Matrix.Translation((h + t) / 2) @ rot
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=r, radius2=r * 0.85, depth=max(n, 0.01), matrix=mat)
    groups.append((b.name, [v.index for v in res["verts"]] if False else res["verts"]))
mesh = bpy.data.meshes.new("Body")
idx = {}
bm.verts.index_update()
for name, vs in groups:
    idx[name] = [v.index for v in vs]
bm.to_mesh(mesh)
bm.free()
ob = bpy.data.objects.new("Body", mesh)
bpy.context.scene.collection.objects.link(ob)
for name, ids in idx.items():
    vg = ob.vertex_groups.new(name=name)
    vg.add(ids, 1.0, 'REPLACE')
ob.parent = arm
mod = ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
m = bpy.data.materials.new("skin"); m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.95, 0.75, 0.62, 1)
mesh.materials.append(m)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=False)
print("WROTE", OUT)
