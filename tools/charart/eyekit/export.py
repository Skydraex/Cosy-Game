"""Export the fitted Eye & Face kit as GLBs on Character art's v2 skeleton (+ sockets JSON).

kits/eyes/eyes_<build>.glb : Rig + EyeLeft/Right, CorneaL/R, CatchlightsL/R (rigid LeftEye/RightEye)
                             + LidUpper*/LidLower*, LidShadow*, Liner*, Lashes*, LashLower* (rigid Head)
kits/face/face_<build>.glb : Rig + Head (stylised head region, expression keys, skinned like the body),
                             FacePaint + Lips overlays (same skin weights + keys), BrowLeft/Right (rigid Head)
kits/face/sockets_<build>.json : eye centres/radius, mouth line, key list — what Character art needs to integrate.
"""
import os
import json
import numpy as np
import bpy
import facekit as FK

KITS = FK.KITS


def copy_weights(src, dst, src_idx):
    """dst vertex i gets src vertex src_idx[i]'s weights."""
    names = {g.index: g.name for g in src.vertex_groups}
    for vg_name in [g.name for g in src.vertex_groups]:
        if vg_name not in dst.vertex_groups:
            dst.vertex_groups.new(name=vg_name)
    for i, si in enumerate(src_idx):
        for e in src.data.vertices[si].groups:
            if e.weight > 0.002:
                dst.vertex_groups[names[e.group]].add([i], e.weight, "REPLACE")


def parent_skinned(o, arm):
    o.parent = arm
    o.matrix_parent_inverse = arm.matrix_world.inverted()
    if not any(m.type == "ARMATURE" for m in o.modifiers):
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = arm


def head_region(body, arm):
    """Keep the faces whose verts are mostly Head/Neck/Jaw/Eye weighted (same rule as mhbody.split_regions)."""
    import bmesh
    W = {}
    n = len(body.data.vertices)
    for g in body.vertex_groups:
        W[g.name] = np.zeros(n)
    gi = {g.index: g.name for g in body.vertex_groups}
    for v in body.data.vertices:
        for e in v.groups:
            W[gi[e.group]][v.index] = e.weight
    names = list(W)
    dom = np.array(names)[np.argmax(np.stack([W[k] for k in names], 1), 1)]
    head_v = np.isin(dom, ["Head", "Neck", "Jaw", "LeftEye", "RightEye"])
    try:      # border normals = the full body's (no shading seam where HeadKit meets Body_Torso)
        body.data.normals_split_custom_set_from_vertices([v.normal[:] for v in body.data.vertices])
    except Exception as e:
        print("custom normals skipped", e)
    dup = body.copy()
    dup.data = body.data.copy()
    dup.name = dup.data.name = "HeadKit"     # not "Head": a mesh node of that name makes the glTF bone import as Head_2
    bpy.context.scene.collection.objects.link(dup)
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    bm.faces.ensure_lookup_table()
    kill = [f for f in bm.faces if sum(head_v[v.index] for v in f.verts) * 2 < len(f.verts)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(dup.data)
    bm.free()
    return dup


def move_eye_bones(arm, frames):
    """The kit's eyeballs rotate about their own centres: put LeftEye/RightEye heads there (tails 6 cm forward)."""
    bpy.context.view_layer.objects.active = arm
    for o in bpy.context.selected_objects:
        o.select_set(False)
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for F in frames:
        e = arm.data.edit_bones[F.side + "Eye"]
        e.head = tuple(F.C)
        e.tail = tuple(F.C + np.array([0, -0.06, 0]))
        e.roll = 0
    bpy.ops.object.mode_set(mode="OBJECT")


def add_uvs_if_missing(o):
    me = o.data
    if me.uv_layers:
        return
    uv = me.uv_layers.new(name="UVMap")
    li = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    co = FK.vco(o)[li]
    uvs = np.stack([co[:, 0] * 0.5 + 0.5, co[:, 2] * 0.5], 1).astype(np.float32)
    uv.data.foreach_set("uv", uvs.reshape(-1))


def export(path, arm, obs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in obs:
        add_uvs_if_missing(o)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for o in obs:
        o.hide_render = False
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=path, use_selection=True, export_animations=False, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_morph=True,
        export_morph_normal=False, export_influence_nb=4, export_yup=True, export_apply=False,
        export_materials="EXPORT", export_image_format="AUTO")


def export_all(build, arm, body, obs, L, frames):
    # remove any preview expression weights
    for o in obs.values():
        if o.data.shape_keys:
            for kb in o.data.shape_keys.key_blocks:
                kb.value = 0.0
    # eyeballs are rigid to Head (the body skeleton's eye bones sit elsewhere; skins bind by bone name in the loader)
    # glTF has no transmission in Godot's importer path: ship the cornea as a faint glossy alpha shell
    cm = bpy.data.materials.get("kit_cornea")
    if cm:
        b = cm.node_tree.nodes["Principled BSDF"]
        b.inputs["Transmission Weight"].default_value = 0.0
        b.inputs["Alpha"].default_value = 0.06
        b.inputs["Roughness"].default_value = 0.02
        cm.blend_method = "BLEND"
        try:
            cm.surface_render_method = "BLENDED"
        except Exception:
            pass
    eyes = []
    for name, o in obs.items():
        if name.startswith(("Eye", "Cornea", "Catchlights")):
            FK.rigid_to(o, arm, "Head")
            eyes.append(o)
        elif name.startswith(("Lid", "Liner", "Lashes", "LashLower")):
            FK.rigid_to(o, arm, "Head")
            eyes.append(o)
    export(f"{KITS}/eyes/eyes_{build}.glb", arm, eyes)
    face = []
    head = head_region(body, arm)
    parent_skinned(head, arm)
    face.append(head)
    for name in ("FacePaint", "Lips"):
        o = obs[name]
        copy_weights(body, o, list(o["src_verts"]))
        parent_skinned(o, arm)
        face.append(o)
    for name, o in obs.items():
        if name.startswith("Brow") or name == "Teeth":
            FK.rigid_to(o, arm, "Head")
            face.append(o)
    body.hide_set(True)
    body.hide_render = True
    export(f"{KITS}/face/face_{build}.glb", arm, face)
    # facecustom (v0.2.1): lay the kit neck over the body torso at the neck opening (no see-through slit, no tone step).
    # Changes the kit neck only; idempotent. See tools/charart/facestyle/neck_seam.py.
    import subprocess as _sp, sys as _sys, os as _os
    _sp.run([_sys.executable, _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "..", "facestyle", "neck_seam.py"),
             "--build", build], check=True)
    keys = {}
    for o in eyes + face:
        if o.data.shape_keys:
            keys[o.name] = [k.name for k in o.data.shape_keys.key_blocks[1:]]
    sockets = dict(
        build=build, face_src=os.environ.get("FACE_SRC_USED", ""),
        coords="Blender (Z up, -Y forward); glTF/Godot: x, z, -y",
        eye_radius_m=round(float(frames[0].R), 5), norm_scale=round(float(L.get("scale", 1.0)), 4),
        eye_centres={F.side: [round(float(x), 5) for x in F.C] for F in frames},
        eye_bone_heads_moved_to_centres=False, mouth_half_width=round(float(L["mouth_hw"]), 5),
        measure={k: float(v) for k, v in L.get("measure", {}).items()}, canon=L.get("canon"),
        mouth_line=[round(float(x), 5) for x in L["mouth"]],
        eye_params=FK.EYE, face_params=FK.FACE, brow_params=FK.BROW,
        shape_keys=keys,
    )
    with open(f"{KITS}/face/sockets_{build}.json", "w") as fh:
        json.dump(sockets, fh, indent=1)
    print("exported kit for", build)
