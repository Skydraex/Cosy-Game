"""Scene/rig setup: imports the character armature for the active profile (KayKit or humanoid), adds IK constraints and
target empties, defines the held-item socket, finger chains, and attaches tools for previews."""
import math, os
import bpy
from mathutils import Matrix, Vector, Quaternion
from .profiles import current, FINGERS, PHALANX

ROOT = "/home/claude/hearthvale"
TOOLS = ROOT + "/assets/custom/tools/%s.glb"
FARM = ROOT + "/assets/custom/farm/%s.glb"

# KayKit logical bones the clips are written against.
LOGICAL = ["root", "hips", "spine", "chest", "head",
           "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
           "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r",
           "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
           "upperleg.r", "lowerleg.r", "foot.r", "toes.r", "jaw"]
DEFORM = LOGICAL  # (kept for old imports)

# Godot CharacterModel.GRIPS (tool origin offset in the hand socket, glTF axes)
GRIPS = {"axe": (0, -0.05, 0), "pickaxe": (0, -0.1, 0), "hoe": (0, -0.35, 0), "hammer": (0, -0.05, 0),
         "watering_can": (0, 0, 0), "fishing_rod": (0, -0.1, 0), "bug_net": (0, -0.2, 0), "seed_bag": (0, 0.05, 0.05)}
# Rotation about the shaft (handslot Y) used in CharacterModel.GRIPS: business end along the knuckles.
GRIP_ROT_Y = {"axe": 180.0, "pickaxe": 180.0, "hoe": 180.0, "hammer": 180.0, "watering_can": 180.0,
              "fishing_rod": 0.0, "bug_net": 0.0}
# The tool's "business end" axis in its own (glTF) space: Tool(blade=...) aims this axis.
TOOL_FRONT = {"bug_net": (0, 0, 1)}


def tool_key(name):
    k = name.split("/")[-1].replace(".glb", "")
    for t in ("_copper", "_iron", "_gold", "_starsteel"):
        k = k.replace(t, "")
    return k


# Pole angles (tools/anim/calibrate.py) per profile: elbows/knees bend toward their pole empties.
POLE_ANGLE = {"kaykit": {"arm.l": 180.0, "arm.r": 0.0, "leg.l": -90.0, "leg.r": -90.0}}


class Rig:
    def __init__(self, profile=None):
        self.p = profile or current()
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=self.p["glb"])
        self.arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
        self.arm.name = "Rig"
        keep = self.p.get("meshes")
        for o in list(bpy.data.objects):
            if o.type == 'MESH' and keep is not None and o.name not in keep:
                bpy.data.objects.remove(o, do_unlink=True)
        self.arm.animation_data_create()
        self.arm.animation_data.action = None
        for pb in self.arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
            for c in list(pb.constraints):
                pb.constraints.remove(c)
        bones = self.arm.data.bones
        self.deform = [b.name for b in bones]
        self.Bact = {b.name: b.matrix_local.copy() for b in bones}
        self.rest_rel = {}
        for b in bones:
            self.rest_rel[b.name] = (b.parent.matrix_local.inverted() @ b.matrix_local) if b.parent else b.matrix_local.copy()
        # ---- logical -> actual
        m = self.p["map"]
        self.lmap = {}
        for lg in LOGICAL:
            v = m.get(lg, lg) if m else lg
            if v is None:
                self.lmap[lg] = []
            elif isinstance(v, list):
                self.lmap[lg] = [(n, w) for n, w in v if n in self.Bact]
            else:
                self.lmap[lg] = [(v, 1.0)] if v in self.Bact else []
        # chest/head without UpperChest/Neck: give the remaining bone full weight
        for lg in ("chest", "head"):
            if self.lmap[lg] and abs(sum(w for _, w in self.lmap[lg]) - 1.0) > 1e-3:
                n = self.lmap[lg][-1][0]
                self.lmap[lg] = [(n, 1.0)]
        # B keyed by logical name (the last/main actual bone), plus actual names
        self.B = dict(self.Bact)
        for lg, lst in self.lmap.items():
            if lst:
                self.B[lg] = self.Bact[lst[-1][0]]
        self._setup_hands()
        self._setup_fingers()
        self._geometry()
        self.empties = {}
        self._make_controls()
        self.tool_obj = None
        self.tool_name = ""

    # ------------------------------------------------------------------ names
    def actual(self, lg):
        lst = self.lmap.get(lg)
        if lst is None:
            return lg if lg in self.Bact else None
        return lst[-1][0] if lst else None

    def parts(self, lg):
        lst = self.lmap.get(lg)
        if lst is None:
            return [(lg, 1.0)] if lg in self.Bact else []
        return lst

    # ------------------------------------------------------------------ hands / socket
    def _setup_hands(self):
        """slot_rel[s]: wrist(hand bone) -> held-item socket.  hand_c[s]: maps a (Y=fingers, Z=back) frame to the
        hand bone's orientation."""
        self.slot_rel, self.hand_c, self.slot_bone = {}, {}, {}
        for s in "lr":
            wr = self.actual("wrist." + s)
            Bw = self.Bact[wr]
            fdir, back = self._hand_dirs(s)
            frame = Matrix((fdir.cross(back).normalized(), fdir, back)).transposed().to_quaternion()
            self.hand_c[s] = frame.inverted() @ Bw.to_quaternion()
            slot = self.p["slot"]
            if slot == "bone":
                self.slot_bone[s] = "handslot." + s
                self.slot_rel[s] = Bw.inverted() @ self.Bact["handslot." + s]
                continue
            sb = slot["bone_" + s]
            if sb in self.Bact:
                self.slot_bone[s] = sb
                self.slot_rel[s] = Bw.inverted() @ self.Bact[sb]
                continue
            # virtual socket on the hand bone
            self.slot_bone[s] = None
            hl = self.hand_length(s)
            pos = Bw.to_translation() + fdir * hl * slot["along"] - back * slot["palm"]
            x = fdir if s == "r" else -fdir
            z = back
            y = z.cross(x).normalized()
            S = Matrix((x, y, z)).transposed().to_4x4()
            S.translation = pos
            self.slot_rel[s] = Bw.inverted() @ S

    def _finger_bone(self, s, finger, k=0):
        side = "Left" if s == "l" else "Right"
        n = side + finger + PHALANX[finger][k]
        return n if n in self.Bact else None

    def hand_length(self, s):
        mid = self._finger_bone(s, "Middle", 2)
        wr = self.Bact[self.actual("wrist." + s)].to_translation()
        if mid:
            b = self.arm.data.bones[mid]
            return (b.tail_local - wr).length
        if self.p["slot"] == "bone":
            return 0.17
        return self.arm.data.bones[self.actual("wrist." + s)].length * 1.0 + 0.1

    def _hand_dirs(self, s):
        wrb = self.arm.data.bones[self.actual("wrist." + s)]
        wr = wrb.head_local
        mid = self._finger_bone(s, "Middle", 0)
        f = ((self.arm.data.bones[mid].head_local - wr) if mid else (wrb.tail_local - wr)).normalized()
        th = self._finger_bone(s, "Thumb", 0)
        if th:
            t = self.arm.data.bones[th].tail_local - wr
            t = (t - f * t.dot(f)).normalized()
            back = f.cross(t) if s == "r" else t.cross(f)
        else:
            back = Vector((0, 0, 1))
            back = (back - f * back.dot(f)).normalized()
        return f, back.normalized()

    def slot_matrix(self, s):
        """Posed armature-space matrix of the held-item socket."""
        pb = self.arm.pose.bones
        wr = self.actual("wrist." + s)
        return pb[wr].matrix @ self.slot_rel[s]

    # ------------------------------------------------------------------ fingers
    def _setup_fingers(self):
        """fingers[s] = list of (bone, finger, phalanx index, flex axis in armature rest space, spread axis)."""
        self.fingers = {"l": [], "r": []}
        for s in "lr":
            if not self._finger_bone(s, "Index", 0):
                continue
            f, back = self._hand_dirs(s)
            palm = -back
            for fi in FINGERS:
                for k in range(3):
                    b = self._finger_bone(s, fi, k)
                    if not b:
                        continue
                    bb = self.arm.data.bones[b]
                    d = (bb.tail_local - bb.head_local).normalized()
                    if fi == "Thumb":
                        # thumb folds across the palm towards the little finger
                        axis = d.cross((palm + f * 0.3).normalized()).normalized()
                    else:
                        axis = d.cross(palm).normalized()
                    self.fingers[s].append((b, fi, k, axis, back))

    def has_fingers(self):
        return bool(self.fingers["l"] or self.fingers["r"])

    # ------------------------------------------------------------------ geometry landmarks
    def _geometry(self):
        g = {}
        g["hips"] = self.B["hips"].to_translation()
        g["spine"] = self.Bact[self.parts("spine")[0][0]].to_translation()
        g["chest"] = self.Bact[self.parts("chest")[0][0]].to_translation()
        g["neck"] = self.Bact[self.parts("head")[0][0]].to_translation()
        for s in "lr":
            g["sh_" + s] = self.B["upperarm." + s].to_translation()
            g["foot_" + s] = self.B["foot." + s].to_translation()
            g["leg_" + s] = (self.B["upperleg." + s].to_translation() - g["foot_" + s]).length
            wr = self.B["wrist." + s].to_translation()
            g["arm_" + s] = (wr - g["sh_" + s]).length + self.hand_length(s)
        top = 0.0
        for o in bpy.data.objects:
            if o.type == 'MESH':
                for c in o.bound_box:
                    top = max(top, (o.matrix_world @ Vector(c)).z)
        hb = self.B["head"].to_translation()
        g["height"] = top
        hh = max(0.15, top - hb.z)
        g["head_c"] = hb + Vector((0, -0.03, hh * 0.45))
        g["head_r"] = hh * 0.5
        self.geo = g

    # ------------------------------------------------------------------ controls
    def _empty(self, name, size=0.05):
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = size
        e.rotation_mode = 'QUATERNION'
        bpy.context.scene.collection.objects.link(e)
        self.empties[name] = e
        return e

    def _make_controls(self):
        A = self.arm
        pa = POLE_ANGLE.get(self.p["name"])
        if pa is None:
            pa = self._calibrate_poles()
        self.pole_angle = pa
        for s in "lr":
            t = self._empty("T_hand_" + s)
            p = self._empty("P_elbow_" + s)
            ik = A.pose.bones[self.actual("lowerarm." + s)].constraints.new('IK')
            ik.name = "IK"; ik.target = t; ik.pole_target = p
            ik.pole_angle = math.radians(pa["arm." + s]); ik.chain_count = 2; ik.use_stretch = False
            cr = A.pose.bones[self.actual("wrist." + s)].constraints.new('COPY_ROTATION')
            cr.name = "ROT"; cr.target = t
            ft = self._empty("T_foot_" + s)
            kp = self._empty("P_knee_" + s)
            ik = A.pose.bones[self.actual("lowerleg." + s)].constraints.new('IK')
            ik.name = "IK"; ik.target = ft; ik.pole_target = kp
            ik.pole_angle = math.radians(pa["leg." + s]); ik.chain_count = 2; ik.use_stretch = False
            cr = A.pose.bones[self.actual("foot." + s)].constraints.new('COPY_ROTATION')
            cr.name = "ROT"; cr.target = ft
        self.set_ik(False, False, True)

    def _calibrate_poles(self):
        """Find pole angles so elbows bend back/out and knees forward (any rig)."""
        A = self.arm
        pb = A.pose.bones
        out = {}
        tmp_t = bpy.data.objects.new("_cal_t", None); bpy.context.scene.collection.objects.link(tmp_t)
        tmp_p = bpy.data.objects.new("_cal_p", None); bpy.context.scene.collection.objects.link(tmp_p)
        for s, sx in (("l", 1), ("r", -1)):
            for kind, lo, up, tgt_off, pole_off in (
                    ("arm", "lowerarm.", "upperarm.", Vector((sx * 0.25, -0.25, -0.15)), Vector((sx * 0.3, 0.6, -0.3))),
                    ("leg", "lowerleg.", "upperleg.", None, Vector((0, -0.8, 0)))):
                lb = self.actual(lo + s)
                ub = self.actual(up + s)
                c = pb[lb].constraints.new('IK')
                c.target = tmp_t; c.pole_target = tmp_p; c.chain_count = 2
                root = self.Bact[ub].to_translation()
                L = self.arm.data.bones[ub].length + self.arm.data.bones[lb].length
                if kind == "arm":
                    tmp_t.location = root + tgt_off.normalized() * L * 0.75
                    tmp_p.location = root + pole_off
                else:
                    tmp_t.location = self.Bact[lb].to_translation() * 0 + root + Vector((0, 0, -L * 0.7))
                    tmp_p.location = self.Bact[lb].to_translation() + pole_off
                best = None
                for ang in range(-180, 180, 15):
                    c.pole_angle = math.radians(ang)
                    bpy.context.view_layer.update()
                    mid_joint = pb[lb].head
                    mid = (pb[ub].head + pb[lb].tail) / 2
                    sc = (mid_joint - mid).normalized().dot((tmp_p.location - mid).normalized())
                    if best is None or sc > best[0]:
                        best = (sc, ang)
                out[kind + "." + s] = float(best[1])
                pb[lb].constraints.remove(c)
        bpy.data.objects.remove(tmp_t); bpy.data.objects.remove(tmp_p)
        bpy.context.view_layer.update()
        print("POLES", self.p["name"], out)
        return out

    def set_ik(self, arm_l, arm_r, legs):
        pb = self.arm.pose.bones
        for s, on in (("l", arm_l), ("r", arm_r)):
            pb[self.actual("lowerarm." + s)].constraints["IK"].mute = not on
            pb[self.actual("wrist." + s)].constraints["ROT"].mute = not on
        for s in "lr":
            pb[self.actual("lowerleg." + s)].constraints["IK"].mute = not legs
            pb[self.actual("foot." + s)].constraints["ROT"].mute = not legs

    # ------------------------------------------------------------------ geometry helpers
    def rest_head(self, bone):
        return self.B[bone].to_translation()

    def rest_rot(self, bone):
        return self.B[bone].to_quaternion()

    # ------------------------------------------------------------------ tools
    def attach_tool(self, name):
        """Parent a tool GLB to the right-hand socket exactly like Godot's CharacterModel.set_held (GRIPS)."""
        if self.tool_name == name:
            return
        if self.tool_obj:
            for o in [self.tool_obj] + list(self.tool_obj.children_recursive):
                bpy.data.objects.remove(o, do_unlink=True)
            self.tool_obj = None
        self.tool_name = name
        if not name:
            return
        before = set(bpy.data.objects)
        path = name if "/" in name else (TOOLS % name if os.path.exists(TOOLS % name) else FARM % name)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        holder = bpy.data.objects.new("ToolHolder", None)
        bpy.context.scene.collection.objects.link(holder)
        for o in new:
            if o.parent is None:
                o.parent = holder
        wr = self.actual("wrist.r")
        holder.parent = self.arm
        holder.parent_type = 'BONE'
        holder.parent_bone = wr
        blen = self.arm.data.bones[wr].length
        g = GRIPS.get(tool_key(name), (0, 0, 0))
        gy = GRIP_ROT_Y.get(tool_key(name), 0.0)
        # bone parenting is relative to the bone tail; socket offset; glTF -> Blender axis fix (-90 deg about X)
        holder.matrix_parent_inverse = Matrix.Identity(4)
        holder.matrix_basis = Matrix.Translation((0, -blen, 0)) @ self.slot_rel["r"] @ Matrix.Translation(g) \
            @ Matrix.Rotation(math.radians(gy), 4, 'Y') @ Matrix.Rotation(math.radians(-90), 4, 'X')
        self.tool_obj = holder
