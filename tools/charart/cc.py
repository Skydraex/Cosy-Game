"""Hearthvale character-art Blender helpers (bpy 4.2 headless).

Pipeline: SDF shapes -> marching cubes -> Blender mesh -> decimate -> vertex-colour shading ->
skin to the KayKit Rig (auto weights or weight transfer from the body) -> export GLB with the rig.

Colour convention (see assets/custom/characters/MANIFEST.md):
  material name = colour slot: skin, hair, eye, primary, secondary, fixed_<name>
  final colour  = slot colour (white for fixed_*) x vertex colour COLOR_0 (baked shading / fixed colour)
"""
import sys
import os
import math

sys.path.insert(0, "/home/claude/tools/charart_pylib")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix
from skimage.measure import marching_cubes

ROOT = "/home/claude/hearthvale"
KAYKIT = ROOT + "/assets/kaykit/characters/Knight.glb"
OUT = ROOT + "/assets/custom/characters"

NON_DEFORM_KEYS = ("IK", "control", "handslot")

# Bone landmarks of the KayKit Rig (Blender coords: Z up, character faces -Y).
SHOULDER_X = 0.212
ELBOW = (0.454, 0.014, 1.107)
WRIST = (0.713, 0.0, 1.107)
HAND_END = (0.899, 0.0, 1.107)
GRIP = (0.883, 0.0, 1.049)
HIP_X = 0.171
KNEE = (0.171, -0.008, 0.292)
ANKLE = (0.171, 0.019, 0.145)
TOE = (0.171, -0.262, 0.026)
NECK_Z = 1.241


# ------------------------------------------------------------------ scene
def new_scene(keep_actions=False):
    _MAT_CACHE.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=KAYKIT)
    arm = bpy.data.objects["Rig"]
    for o in list(bpy.data.objects):
        if o.type != "ARMATURE":
            bpy.data.objects.remove(o, do_unlink=True)
    for b in arm.data.bones:
        b.use_deform = not (any(k in b.name for k in NON_DEFORM_KEYS) or b.name == "root")
    if not keep_actions:
        arm.animation_data_clear()
        for a in list(bpy.data.actions):
            bpy.data.actions.remove(a)
    rest_pose(arm)
    return arm


def rest_pose(arm):
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def finish():
    """bpy sometimes segfaults on interpreter exit; leave cleanly."""
    sys.stdout.flush()
    os._exit(0)


# ------------------------------------------------------------------ SDF -> mesh
def sdf_to_mesh(name, fn, lo, hi, voxel=0.008, target_faces=None, smooth=0):
    lo = np.asarray(lo, np.float32)
    hi = np.asarray(hi, np.float32)
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    xs = lo[0] + np.arange(n[0], dtype=np.float32) * voxel
    ys = lo[1] + np.arange(n[1], dtype=np.float32) * voxel
    zs = lo[2] + np.arange(n[2], dtype=np.float32) * voxel
    P = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), axis=-1)
    vol = fn(P).astype(np.float32)
    del P
    # pad so the surface is closed
    vol = np.pad(vol, 1, mode="constant", constant_values=1.0)
    verts, faces, _n, _v = marching_cubes(vol, 0.0, spacing=(voxel, voxel, voxel))
    verts = verts + lo - voxel
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], faces[:, ::-1].tolist())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=voxel * 0.05)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        m = ob.modifiers.new("sm", "SMOOTH")
        m.factor = 0.5
        m.iterations = smooth
        apply_mods(ob)
    if target_faces and len(me.polygons) > target_faces:
        m = ob.modifiers.new("dec", "DECIMATE")
        m.ratio = target_faces / len(me.polygons)
        m.use_collapse_triangulate = True
        apply_mods(ob)
    shade_smooth(ob)
    return ob


def apply_mods(ob):
    select_only(ob)
    for m in list(ob.modifiers):
        if m.type == "ARMATURE":
            continue
        bpy.ops.object.modifier_apply(modifier=m.name)


def select_only(*obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def shade_smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True


def join(obs, name=None):
    obs = [o for o in obs if o is not None]
    select_only(*obs)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    if name:
        ob.name = name
        ob.data.name = name
    return ob


def vcoords(ob):
    co = np.zeros(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def vnormals(ob):
    nn = np.zeros(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("normal", nn)
    return nn.reshape(-1, 3)


def set_vcoords(ob, co):
    ob.data.vertices.foreach_set("co", np.asarray(co, np.float32).reshape(-1))
    ob.data.update()


def deform(ob, fn):
    """fn(co (N,3), normals (N,3)) -> new co"""
    set_vcoords(ob, fn(vcoords(ob), vnormals(ob)))


# ------------------------------------------------------------------ materials / colours
_MAT_CACHE = {}

SLOT_PREVIEW = {  # preview colours for renders (the game recolours these)
    "skin": (0.96, 0.76, 0.62), "lips": (0.96, 0.76, 0.62), "hair": (0.45, 0.27, 0.16), "eye": (0.30, 0.55, 0.42),
    "primary": (0.55, 0.69, 0.48), "secondary": (0.93, 0.86, 0.70),
}


def material(name, preview=None):
    """Material whose name is the colour slot. Node setup = colour x vertex colour (for renders)."""
    key = (name, preview)
    if key in _MAT_CACHE:
        return _MAT_CACHE[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    col = preview or SLOT_PREVIEW.get(name, (1, 1, 1))
    if name.startswith("fixed"):
        col = (1, 1, 1)
    rgb = nt.nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = (*col, 1)
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(rgb.outputs[0], mix.inputs[6])
    nt.links.new(vc.outputs[0], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.75
    bsdf.inputs["Specular IOR Level"].default_value = 0.25
    if name == "eye_shine" or name == "fixed_shine":
        bsdf.inputs["Emission Color"].default_value = (1, 1, 1, 1)
        bsdf.inputs["Emission Strength"].default_value = 0.6
    m["slot"] = name
    _MAT_CACHE[key] = m
    return m


def set_material(ob, name):
    ob.data.materials.clear()
    ob.data.materials.append(material(name))
    for p in ob.data.polygons:
        p.material_index = 0


def add_material_by(ob, name, face_pred):
    """Assign faces whose centre satisfies face_pred(centre (N,3), normal (N,3)) -> bool array to slot `name`."""
    mats = [m.name for m in ob.data.materials]
    base = name
    if base not in mats:
        ob.data.materials.append(material(base))
        mats.append(base)
    idx = mats.index(base)
    n = len(ob.data.polygons)
    c = np.zeros(n * 3, np.float32)
    ob.data.polygons.foreach_get("center", c)
    nn = np.zeros(n * 3, np.float32)
    ob.data.polygons.foreach_get("normal", nn)
    sel = face_pred(c.reshape(-1, 3), nn.reshape(-1, 3))
    mi = np.zeros(n, np.int32)
    ob.data.polygons.foreach_get("material_index", mi)
    mi[sel] = idx
    ob.data.polygons.foreach_set("material_index", mi)
    ob.data.update()


def shade_colors(ob, fixed=None, ao=0.35, grad=(0.82, 1.0), zr=(0.0, 1.9), extra=None):
    """Bake soft shading into the 'Col' point colour attribute.
    fixed: {material_name: (r,g,b)} -> those faces' verts get that colour multiplied in.
    extra(co, normals) -> (N,3) multiplier, e.g. blush."""
    me = ob.data
    co = vcoords(ob)
    nn = vnormals(ob)
    n = len(co)
    # cavity term from neighbours
    cav = np.zeros(n, np.float32)
    cnt = np.zeros(n, np.float32)
    ev = np.zeros(len(me.edges) * 2, np.int32)
    me.edges.foreach_get("vertices", ev)
    ev = ev.reshape(-1, 2)
    for a, b in ((0, 1), (1, 0)):
        d = co[ev[:, b]] - co[ev[:, a]]
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        dot = np.sum(d * nn[ev[:, a]], axis=1)
        np.add.at(cav, ev[:, a], dot)
        np.add.at(cnt, ev[:, a], 1)
    cav = cav / np.maximum(cnt, 1)
    occl = 1.0 - ao * np.clip(cav * 3.0, 0, 1)
    t = np.clip((co[:, 2] - zr[0]) / (zr[1] - zr[0]), 0, 1)
    g = grad[0] + (grad[1] - grad[0]) * t
    # slight darkening on downward faces (soft fake bounce)
    down = 1.0 - 0.12 * np.clip(-nn[:, 2], 0, 1)
    col = np.repeat((occl * g * down)[:, None], 3, axis=1)
    if extra is not None:
        col *= extra(co, nn)
    if fixed:
        mats = [m.name for m in me.materials]
        pv = np.zeros(len(me.polygons), np.int32)
        me.polygons.foreach_get("material_index", pv)
        tint = np.ones((n, 3), np.float32)
        for p in me.polygons:
            mname = mats[p.material_index] if mats else ""
            if mname in fixed:
                for v in p.vertices:
                    tint[v] = fixed[mname]
        col *= tint
    col = np.clip(col, 0, 1)
    if "Col" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["Col"])
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    rgba = np.concatenate([col, np.ones((n, 1), np.float32)], axis=1)
    attr.data.foreach_set("color", rgba.reshape(-1))
    me.color_attributes.active_color = attr
    me.color_attributes.render_color_index = me.color_attributes.find("Col")


def split_fixed_by_vertex(ob):
    """Fixed colours are per vertex: make sure faces of different materials don't share verts."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.link_faces[0].material_index != e.link_faces[1].material_index]
    bmesh.ops.split_edges(bm, edges=edges)
    bm.to_mesh(ob.data)
    bm.free()


# ------------------------------------------------------------------ skinning
def parent_auto(ob, arm):
    select_only(arm)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    tidy_weights(ob)


def parent_empty(ob, arm):
    ob.parent = arm
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    for b in arm.data.bones:
        if b.use_deform and b.name not in ob.vertex_groups:
            ob.vertex_groups.new(name=b.name)


def rigid(ob, arm, bone):
    """Weight everything 100% to one bone."""
    parent_empty(ob, arm)
    vg = ob.vertex_groups[bone]
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")


def set_weights(ob, arm, weights):
    """weights: {bone: (N,) array}. Normalised here."""
    if ob.parent != arm:
        parent_empty(ob, arm)
    tot = np.zeros(len(ob.data.vertices), np.float32)
    for w in weights.values():
        tot += w
    tot = np.maximum(tot, 1e-6)
    for vg in ob.vertex_groups:
        vg.remove(list(range(len(ob.data.vertices))))
    for bone, w in weights.items():
        vg = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
        w = w / tot
        for i in np.nonzero(w > 0.002)[0]:
            vg.add([int(i)], float(w[i]), "REPLACE")


def get_weights(ob):
    n = len(ob.data.vertices)
    out = {}
    for vg in ob.vertex_groups:
        out[vg.name] = np.zeros(n, np.float32)
    names = {vg.index: vg.name for vg in ob.vertex_groups}
    for v in ob.data.vertices:
        for g in v.groups:
            out[names[g.group]][v.index] = g.weight
    return out


def tidy_weights(ob, limit=4):
    select_only(ob)
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.01)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=limit)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def smooth_weights(ob, groups, factor=0.5, repeat=3):
    select_only(ob)
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    for g in groups:
        if g in ob.vertex_groups:
            ob.vertex_groups.active_index = ob.vertex_groups[g].index
            bpy.ops.object.vertex_group_smooth(group_select_mode="ACTIVE", factor=factor, repeat=repeat)
    bpy.ops.object.mode_set(mode="OBJECT")


def transfer_weights(src, ob, arm, mode="POLYINTERP_NEAREST"):
    parent_empty(ob, arm)
    for vg in src.vertex_groups:
        if vg.name not in ob.vertex_groups:
            ob.vertex_groups.new(name=vg.name)
    m = ob.modifiers.new("dt", "DATA_TRANSFER")
    m.object = src
    m.use_vert_data = True
    m.data_types_verts = {"VGROUP_WEIGHTS"}
    m.vert_mapping = mode
    m.layers_vgroup_select_src = "ALL"
    m.layers_vgroup_select_dst = "NAME"
    select_only(ob)
    bpy.ops.object.modifier_move_to_index(modifier="dt", index=0)
    bpy.ops.object.modifier_apply(modifier="dt")
    tidy_weights(ob)


# ------------------------------------------------------------------ export
def add_uvs(ob):
    """Planar front UVs (x, z) so engines can build tangents; parts are vertex-coloured, not textured."""
    me = ob.data
    if me.uv_layers:
        return
    uv = me.uv_layers.new(name="UVMap")
    li = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    co = vcoords(ob)[li]
    uvs = np.stack([co[:, 0] * 0.5 + 0.5, co[:, 2] * 0.5], 1).astype(np.float32)
    uv.data.foreach_set("uv", uvs.reshape(-1))


def export_glb(path, arm, obs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in obs:
        add_uvs(o)
    rest_pose(arm)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=path, use_selection=True, export_animations=False, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_morph=True,
        export_morph_normal=False, export_influence_nb=4, export_yup=True, export_apply=False,
        export_materials="EXPORT", export_image_format="NONE")


def mesh_stats(obs):
    tris = 0
    for o in obs:
        for p in o.data.polygons:
            tris += len(p.vertices) - 2
    return tris


def grid_to_mesh(name, G, target_faces=None, smooth=0):
    vol = np.pad(G.d, 1, mode="constant", constant_values=1.0)
    verts, faces, _n, _v = marching_cubes(vol, 0.0, spacing=(G.v, G.v, G.v))
    verts = verts + G.lo - G.v
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], faces[:, ::-1].tolist())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=G.v * 0.05)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        m = ob.modifiers.new("sm", "SMOOTH")
        m.factor = 0.5
        m.iterations = smooth
        apply_mods(ob)
    if target_faces and len(me.polygons) > target_faces:
        m = ob.modifiers.new("dec", "DECIMATE")
        m.ratio = target_faces / len(me.polygons)
        m.use_collapse_triangulate = True
        apply_mods(ob)
    shade_smooth(ob)
    return ob


def delete_faces(ob, pred):
    """Delete faces whose centre satisfies pred(centres (N,3)) -> bool array."""
    n = len(ob.data.polygons)
    c = np.zeros(n * 3, np.float32)
    ob.data.polygons.foreach_get("center", c)
    kill = pred(c.reshape(-1, 3))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(kill)[0]], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


FABRIC_SCALE = {"knit": 12.0, "linen": 18.0, "denim": 15.0, "felt": 8.0, "leather": 8.0, "skin": 6.0, "hair": 7.0}


def fabric_material(slot, preview, fabric, rough=0.75):
    """Preview material: role colour x vertex colour x tiling fabric albedo, with the fabric normal map (box-projected)."""
    m = material(slot, preview).copy()
    m.name = f"{slot}__{fabric}"
    nt = m.node_tree
    tdir = OUT + "/v2/textures/"
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (FABRIC_SCALE.get(fabric, 10.0),) * 3
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = bpy.data.images.load(tdir + fabric + "_albedo.png", check_existing=True)
    ta.projection = "BOX"
    ta.projection_blend = 0.3
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(tdir + fabric + "_normal.png", check_existing=True)
    tn.image.colorspace_settings.name = "Non-Color"
    tn.projection = "BOX"
    tn.projection_blend = 0.3
    nt.links.new(mp.outputs[0], ta.inputs[0])
    nt.links.new(mp.outputs[0], tn.inputs[0])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.8
    nt.links.new(tn.outputs[0], nm.inputs["Color"])
    bsdf = nt.nodes["Principled BSDF"]
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    mix_old = [n for n in nt.nodes if n.type == "MIX"][0]
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    nt.links.new(mix_old.outputs[2], mul.inputs[6])
    nt.links.new(ta.outputs[0], mul.inputs[7])
    nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    if fabric == "hair":
        nm.inputs["Strength"].default_value = 0.3
        mp.inputs["Scale"].default_value = (3.5, 3.5, 3.5)
    if fabric == "skin":
        nm.inputs["Strength"].default_value = 0.12
        bsdf.inputs["Subsurface Weight"].default_value = 0.2
        bsdf.inputs["Subsurface Radius"].default_value = (1.0, 0.35, 0.2)
        bsdf.inputs["Subsurface Scale"].default_value = 0.02
    return m
