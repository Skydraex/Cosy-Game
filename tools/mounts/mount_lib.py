"""Hearthvale mount CONCEPT library (bpy 4.2 headless). Design-only concept sculpts, not game assets.

Builds mounts from the Wildlife team's soft primitives (tools/wildlife/wl_lib.py: egg/ball/tube/lathe + vertex colours),
with a two-segment leg chain per leg (Leg??_up -> Leg??_lo) so gait tests can swing hips/shoulders and bend knees/hocks.
Blender space: +Z up, mounts FACE +Y, origin at the feet, metres. The player (v2 slim, 1.86 m) faces -Y in its GLB, so it
is posed in its own frame and then turned 180 degrees onto the saddle.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "wildlife"))
import wl_lib as W  # noqa: E402
from wl_lib import hexc, mix, smooth01, xf, lathe, ball, egg, tube, flat_leaf, patch, disc  # noqa: E402,F401

CHAR = os.path.join(ROOT, "assets", "custom", "characters", "v2")
EYE, HI, BLUSH = "#2a2030", "#fffaf0", "#f2a0a8"


# ------------------------------------------------------------------ assembly (like wl_lib.Critter, returns a dict)
class Mount(W.Critter):
    def build_dict(self, prefix=""):
        objs = {}
        for g, plist in self.parts.items():
            out = bmesh.new()
            cl = out.loops.layers.color.new("Col")
            mats = []
            for bm, colfn, mat in plist:
                bm.normal_update()
                if mat not in mats:
                    mats.append(mat)
                mi = mats.index(mat)
                vmap = {v: out.verts.new(v.co) for v in bm.verts}
                for f in bm.faces:
                    try:
                        nf = out.faces.new([vmap[v] for v in f.verts])
                    except ValueError:
                        continue
                    nf.smooth = True
                    nf.material_index = mi
                    for ls, ld in zip(f.loops, nf.loops):
                        c = colfn(ls.vert.co, ls.vert.normal)
                        ld[cl] = (c[0], c[1], c[2], 1.0)
                bm.free()
            me = bpy.data.meshes.new(prefix + g)
            out.to_mesh(me)
            out.free()
            for m in mats:
                me.materials.append(mat_for(m))
            ob = bpy.data.objects.new(prefix + g, me)
            bpy.context.scene.collection.objects.link(ob)
            pv = self.pivots.get(g, Vector((0, 0, 0)))
            me.transform(Matrix.Translation(-pv))
            objs[g] = ob
        for g in self.pivots:
            if g not in objs:
                e = bpy.data.objects.new(prefix + g, None)
                bpy.context.scene.collection.objects.link(e)
                objs[g] = e
        root = bpy.data.objects.new(prefix + self.name, None)
        bpy.context.scene.collection.objects.link(root)
        for g, ob in objs.items():
            par = objs[self.parents[g]] if g in self.parents else root
            ob.parent = par
            ob.matrix_parent_inverse = Matrix.Identity(4)
            ob.location = self.pivots[g] - (self.pivots[self.parents[g]] if g in self.parents else Vector((0, 0, 0)))
        objs["_root"] = root
        return objs


_M = {}


def mat_for(kind):
    """fur (matte), gloss (eyes, hooves, horns tip), soft (inner ears), wood, cloth, metal."""
    if kind in _M:
        return _M[kind]
    m = bpy.data.materials.new("mt_" + kind)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    rough = {"fur": 0.85, "gloss": 0.22, "soft": 0.7, "wood": 0.6, "cloth": 0.9, "metal": 0.35, "horn": 0.4, "glow": 0.5}[kind]
    bsdf.inputs["Roughness"].default_value = rough
    if kind == "metal":
        bsdf.inputs["Metallic"].default_value = 1.0
    if kind == "fur":
        # soft sheen on fur and a hint of subsurface warmth
        try:
            bsdf.inputs["Sheen Weight"].default_value = 0.35
            bsdf.inputs["Subsurface Weight"].default_value = 0.04
        except KeyError:
            pass
    if kind == "glow":
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 3.0
    _M[kind] = m
    return m


def eyes(c, group, cx, y, z, r, yaw=28.0):
    """Big friendly storybook eyes (dark glossy, two catch-lights), turned `yaw` degrees out to the side."""
    for s in (-1, 1):
        loc = Vector((cx * s, y, z))
        bm = ball(r, loc=(0, 0, 0), scale=(0.55, 0.9, 1.05))
        xf(bm, rot=(0, 0, -s * yaw))
        xf(bm, loc=loc)
        c.add(group, bm, EYE, mat="gloss")
        out = Vector((s * math.sin(math.radians(90 - yaw)), math.cos(math.radians(90 - yaw)), 0)).normalized()
        c.add(group, ball(r * 0.28, loc=loc + out * r * 0.45 + Vector((0, r * 0.25, r * 0.4))), HI, mat="gloss")
        c.add(group, ball(r * 0.12, loc=loc + out * r * 0.5 + Vector((0, r * 0.35, -r * 0.35))), HI, mat="gloss")
        # soft lid (fur colour supplied by caller via eyelid())


def leg(c, nm, hip, knee, foot, r_up, r_knee, r_low, col_up, col_low, back=False):
    """Two-node leg: <nm>_up pivots at hip/shoulder, <nm>_lo pivots at the knee/hock (child of _up)."""
    up, lo = nm + "_up", nm + "_lo"
    c.node(up, hip)
    c.node(lo, knee, parent=up)
    c.add(up, tube([hip, (Vector(hip) + Vector(knee)) * 0.5 + Vector((0, 0.03 if not back else -0.04, 0)), knee],
                   [r_up, r_up * 0.82, r_knee], segs=14, smooth=3), col_up)
    c.add(lo, tube([knee, foot], [r_knee * 0.95, r_low], segs=12, smooth=0), col_low)
    return up, lo


def saddle(c, group, at, width, length, blanket="#3E7E86", trim="#F0DFBE", leather="#7A4A2B", brass="#C79B43", body_rx=0.34, drop=0.42):
    """Blanket + saddle + stirrups centred at `at` (top of the back). Returns the seat point."""
    ax, ay, az = at
    c.add(group, egg(width, length, 0.05, loc=(ax, ay, az - 0.02)), blanket, mat="cloth")
    # blanket skirt hanging down both flanks
    for s in (-1, 1):
        sk = egg(0.035, length * 0.85, 0.2, loc=(s * (body_rx * 0.93), ay, az - 0.17), rot=(0, s * 14, 0))
        c.add(group, sk, lambda co, n, s=s: hexc(trim) if co.z < az - 0.31 else hexc(blanket), mat="cloth")
    c.add(group, egg(width * 0.66, length * 0.7, 0.07, loc=(ax, ay, az + 0.04)), leather, mat="wood")
    c.add(group, ball(0.065, loc=(ax, ay + length * 0.62, az + 0.1), scale=(1.1, 0.8, 1.2)), leather, mat="wood")   # pommel
    c.add(group, egg(width * 0.5, 0.06, 0.08, loc=(ax, ay - length * 0.6, az + 0.1)), leather, mat="wood")     # cantle
    for s in (-1, 1):
        x0 = s * (width * 0.62)
        c.add(group, tube([(x0, ay + 0.03, az + 0.02), (s * (body_rx + 0.03), ay + 0.04, az - 0.2), (s * (body_rx + 0.06), ay + 0.05, az - drop)],
                          [0.012, 0.012, 0.012], segs=6), leather, mat="wood")
        st = lathe([(0.05, -0.012), (0.06, 0), (0.05, 0.012)], 10, loc=(s * (body_rx + 0.06), ay + 0.05, az - drop - 0.04), rot=(0, 90, 0))
        c.add(group, st, brass, mat="metal")
    return Vector((ax, ay - 0.02, az + 0.09))


# ------------------------------------------------------------------ player (v2 slim body, 1.86 m) + posing
SKIN = {"skin": "#E8B08A", "lips": "#C9707A", "eye": "#4A3328", "fixed_white": "#F6EEE2", "fixed_lash": "#2A1E1E",
        "fixed_shine": "#FFFFFF", "hair": "#7A3E24"}
OUTFIT_TINTS = [  # per outfit: {part file -> (primary, secondary)}, skin, hair
    ({"top": ("#C9707A", "#F0DFBE"), "bottom": ("#5B4A3A", "#7A4A2B"), "shoes": ("#7A4A2B", "#4E2F1E"), "hair": ("#7A3E24", "#C79B43")}, "#E8B08A"),
    ({"top": ("#6E8B4A", "#F0DFBE"), "bottom": ("#55627A", "#7A4A2B"), "shoes": ("#4E2F1E", "#7A4A2B"), "hair": ("#3A2A22", "#C79B43")}, "#B9805A"),
]


def _tinted(name, col, rough=0.7):
    key = "pl_%s_%s" % (name, col)
    m = bpy.data.materials.get(key)
    if m:
        return m
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    rgb = nt.nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = (*W.srgb_to_lin(hexc(col)), 1)
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(vc.outputs["Color"], mul.inputs[6])
    nt.links.new(rgb.outputs[0], mul.inputs[7])
    nt.links.new(mul.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    if name == "skin":
        try:
            b.inputs["Subsurface Weight"].default_value = 0.15
            b.inputs["Subsurface Radius"].default_value = (0.9, 0.35, 0.2)
            b.inputs["Subsurface Scale"].default_value = 0.02
        except KeyError:
            pass
    return m


def load_player(outfit=("top/sweater", "bottom/trousers", "shoes/boots", "hair/ponytail"), body="body/slim", tint=0):
    """Import the player body + an outfit, recoloured like the game's tint shader; returns (root, [armatures]).
    Player faces -Y, feet at z=0."""
    parts, skin_col = OUTFIT_TINTS[tint % len(OUTFIT_TINTS)]
    new_all = []
    for rel in (body,) + tuple(outfit):
        p = os.path.join(CHAR, rel + ".glb")
        if not os.path.exists(p):
            continue
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=p)
        new = [o for o in bpy.data.objects if o not in before]
        kind = rel.split("/")[0]
        pri, sec = parts.get(kind, ("#C9B6D8", "#F0DFBE"))
        for o in new:
            if o.type != "MESH":
                continue
            for i, slot in enumerate(o.material_slots):
                base = (slot.material.name.split(".")[0] if slot.material else "primary")
                if base == "primary":
                    col, r = pri, 0.85
                elif base == "secondary":
                    col, r = sec, 0.85
                elif base == "skin":
                    col, r = skin_col, 0.6
                elif base == "hair":
                    col, r = parts["hair"][0], 0.55
                else:
                    col, r = SKIN.get(base, "#C9B6D8"), (0.2 if base.startswith(("eye", "fixed")) else 0.7)
                o.material_slots[i].material = _tinted(base, col, r)
        new_all += new
    for o in list(new_all):
        if o.name.startswith("Icosphere"):
            new_all.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
    root = bpy.data.objects.new("PlayerRoot", None)
    bpy.context.scene.collection.objects.link(root)
    arms = [o for o in new_all if o.type == "ARMATURE"]
    for o in new_all:
        if o.parent is None:
            o.parent = root
    return root, arms


def _rot(arm, bone, axis, deg):
    pb = arm.pose.bones.get(bone)
    if pb is None:
        return
    bpy.context.view_layer.update()
    M = pb.matrix.copy()
    h = M.translation.copy()
    R = Matrix.Rotation(math.radians(deg), 4, axis)
    pb.matrix = Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ M


X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def pose(arms, kind):
    """Static concept poses in the player's own frame (forward = -Y).
    stand: arms relaxed. ride: astride a saddle, reins in hand. bench: seated on a cart bench, feet on the footboard.
    wave: bench + one arm raised (passenger)."""
    for a in arms:
        for pb in a.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
    seq = []
    seq += [("LeftUpperArm", Y, 72), ("RightUpperArm", Y, -72)]
    if kind == "stand":
        seq += [("LeftLowerArm", X, -12), ("RightLowerArm", X, -12)]
    if kind in ("ride", "ride_wide", "ride_low"):
        spread = {"ride": 30, "ride_wide": 36, "ride_low": 36}[kind]
        fwd = {"ride": 16, "ride_wide": 14, "ride_low": 34}[kind]
        knee = {"ride": 42, "ride_wide": 40, "ride_low": 60}[kind]
        seq += [("Spine", X, -6), ("LeftUpperLeg", Y, -spread), ("RightUpperLeg", Y, spread),
                ("LeftUpperLeg", X, -fwd), ("RightUpperLeg", X, -fwd),
                ("LeftLowerLeg", X, knee), ("RightLowerLeg", X, knee),
                ("LeftFoot", X, -18), ("RightFoot", X, -18),
                ("LeftUpperArm", Y, 12), ("RightUpperArm", Y, -12),
                ("LeftUpperArm", X, -14), ("RightUpperArm", X, -14),
                ("LeftLowerArm", X, -78), ("RightLowerArm", X, -78),
                ("LeftLowerArm", Z, -18), ("RightLowerArm", Z, 18),
                ("Neck", X, 6)]
    if kind in ("bench", "wave", "drive"):
        seq += [("LeftUpperLeg", X, -84), ("RightUpperLeg", X, -84),
                ("LeftUpperLeg", Y, -6), ("RightUpperLeg", Y, 6),
                ("LeftLowerLeg", X, 80), ("RightLowerLeg", X, 80)]
        if kind == "drive":
            seq += [("LeftUpperArm", X, -40), ("RightUpperArm", X, -40), ("LeftLowerArm", X, -55), ("RightLowerArm", X, -55)]
        if kind == "wave":
            seq += [("LeftUpperArm", Y, -150), ("LeftLowerArm", Y, -40), ("RightUpperArm", X, -20), ("RightLowerArm", X, -60)]
    for a in arms:
        for b, ax, d in seq:
            _rot(a, b, ax, d)
    bpy.context.view_layer.update()


def hips_height(arms):
    bpy.context.view_layer.update()
    a = arms[0]
    return (a.matrix_world @ a.pose.bones["Hips"].head).z


# ------------------------------------------------------------------ scene, lights, camera
def scene(res=(720, 480), samples=20, ground="#7FAE4E", sky_top="#5FA0DC", sky_bot="#CFE3F0"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _M.clear()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = os.environ.get("DENOISE", "0") == "1"
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 1
    sc.cycles.transparent_max_bounces = 4
    sc.cycles.blur_glossy = 1.0
    sc.cycles.sample_clamp_indirect = 4.0
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    try:
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "None"
    except TypeError:
        sc.view_settings.view_transform = "Filmic"
    sc.view_settings.exposure = -0.1
    # sky: soft gradient by ray direction (camera sees it), lighting from a warm/lavender ambience
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Window"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = (*W.srgb_to_lin(hexc(sky_bot)), 1)
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (*W.srgb_to_lin(hexc(sky_top)), 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.85
    for name, rot, energy, col, ang in (("key", (52, 0, -38), 3.2, "#FFE2B0", 6),
                                        ("fill", (60, 0, 150), 0.7, "#B7A9D6", 30),
                                        ("rim", (70, 0, 170), 1.4, "#FFD9A8", 8)):
        l = bpy.data.lights.new(name, "SUN")
        l.energy = energy
        l.color = W.srgb_to_lin(hexc(col))
        l.angle = math.radians(ang)
        o = bpy.data.objects.new(name, l)
        o.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(o)
    # ground disc with a soft painted falloff
    me = bpy.data.meshes.new("ground")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=40)
    bm.to_mesh(me)
    bm.free()
    g = bpy.data.objects.new("ground", me)
    sc.collection.objects.link(g)
    gm = bpy.data.materials.new("groundmat")
    gm.use_nodes = True
    gnt = gm.node_tree
    b = gnt.nodes["Principled BSDF"]
    noise = gnt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.6
    nr = gnt.nodes.new("ShaderNodeValToRGB")
    nr.color_ramp.elements[0].color = (*W.srgb_to_lin(hexc("#6B9C42")), 1)
    nr.color_ramp.elements[1].color = (*W.srgb_to_lin(hexc(ground)), 1)
    gnt.links.new(noise.outputs["Fac"], nr.inputs["Fac"])
    gnt.links.new(nr.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.95
    me.materials.append(gm)
    return sc


def camera(loc, target, lens=50, ortho=None):
    sc = bpy.context.scene
    cam = sc.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        cam.data.ortho_scale = ortho
    else:
        cam.data.lens = lens
    cam.data.clip_end = 200
    return cam


def render(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)
