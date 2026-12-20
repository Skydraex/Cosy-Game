"""Scene/rig setup: imports the KayKit character, adds IK constraints and target empties, attaches tools."""
import math
import bpy
from mathutils import Matrix, Vector, Quaternion

ROOT = "/home/claude/hearthvale"
CHAR = ROOT + "/assets/kaykit/characters/%s.glb"
TOOLS = ROOT + "/assets/custom/tools/%s.glb"
FARM = ROOT + "/assets/custom/farm/%s.glb"

DEFORM = ["root", "hips", "spine", "chest", "head",
          "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
          "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r",
          "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
          "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]

# Godot CharacterModel.GRIPS (tool origin offset in handslot.r space, glTF axes)
GRIPS = {"axe": (0, -0.05, 0), "pickaxe": (0, -0.1, 0), "hoe": (0, -0.35, 0), "hammer": (0, -0.05, 0),
         "watering_can": (0, 0, 0), "fishing_rod": (0, -0.1, 0), "bug_net": (0, -0.2, 0), "seed_bag": (0, 0.05, 0.05)}

# Grip rotation (degrees about the shaft, i.e. handslot Y) we ask the Player team to use in CharacterModel.GRIPS.
# KayKit's handslot X axis is the finger direction; the Art tools put their business end at -X, which would
# point the axe blade back at the wrist. Rotating 180 deg about the shaft makes blades/heads/spouts face along
# the knuckles, which is what every swing here is authored for.
GRIP_ROT_Y = {"axe": 180.0, "pickaxe": 180.0, "hoe": 180.0, "hammer": 180.0, "watering_can": 180.0,
              "fishing_rod": 0.0, "bug_net": 0.0}

# The tool's "business end" axis in its own (glTF) space: Tool(blade=...) aims this axis.
TOOL_FRONT = {"bug_net": (0, 0, 1)}


def tool_key(name):
    k = name.split("/")[-1].replace(".glb", "")
    for t in ("_copper", "_iron", "_gold", "_starsteel"):
        k = k.replace(t, "")
    return k


# Pole angles found by tools/anim/calibrate (see README): elbow/knee bend toward the pole empty.
POLE_ANGLE = {"arm.l": 180.0, "arm.r": 0.0, "leg.l": -90.0, "leg.r": -90.0}


class Rig:
    def __init__(self, model="Knight", parts=None):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=CHAR % model)
        self.arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
        self.arm.name = "Rig"
        # keep body parts only (weapons/shields off)
        keep = parts or ["%s_Head" % model, "%s_Body" % model, "%s_ArmLeft" % model, "%s_ArmRight" % model,
                         "%s_LegLeft" % model, "%s_LegRight" % model]
        for o in list(bpy.data.objects):
            if o.type == 'MESH' and o.name not in keep:
                bpy.data.objects.remove(o, do_unlink=True)
        self.arm.animation_data_create()
        self.arm.animation_data.action = None
        for pb in self.arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
            for c in list(pb.constraints):
                pb.constraints.remove(c)
        self.B = {b.name: b.matrix_local.copy() for b in self.arm.data.bones}
        self.rest_rel = {}
        for b in self.arm.data.bones:
            self.rest_rel[b.name] = (b.parent.matrix_local.inverted() @ b.matrix_local) if b.parent else b.matrix_local.copy()
        # wrist -> handslot rest offset (rotation + position), per side
        self.slot_rel = {}
        for s in "lr":
            self.slot_rel[s] = self.B["wrist." + s].inverted() @ self.B["handslot." + s]
        self.empties = {}
        self._make_controls()
        self.tool_obj = None
        self.tool_name = ""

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
        for s in "lr":
            # ---- arms: IK on lowerarm (chain 2) to the wrist target, wrist copies the target rotation
            t = self._empty("T_hand_" + s)
            p = self._empty("P_elbow_" + s)
            ik = A.pose.bones["lowerarm." + s].constraints.new('IK')
            ik.name = "IK"
            ik.target = t
            ik.pole_target = p
            ik.pole_angle = math.radians(POLE_ANGLE["arm." + s])
            ik.chain_count = 2
            ik.use_stretch = False
            cr = A.pose.bones["wrist." + s].constraints.new('COPY_ROTATION')
            cr.name = "ROT"
            cr.target = t
            # ---- legs
            ft = self._empty("T_foot_" + s)
            kp = self._empty("P_knee_" + s)
            ik = A.pose.bones["lowerleg." + s].constraints.new('IK')
            ik.name = "IK"
            ik.target = ft
            ik.pole_target = kp
            ik.pole_angle = math.radians(POLE_ANGLE["leg." + s])
            ik.chain_count = 2
            ik.use_stretch = False
            cr = A.pose.bones["foot." + s].constraints.new('COPY_ROTATION')
            cr.name = "ROT"
            cr.target = ft
        self.set_ik(False, False, True)

    def set_ik(self, arm_l, arm_r, legs):
        pb = self.arm.pose.bones
        for s, on in (("l", arm_l), ("r", arm_r)):
            pb["lowerarm." + s].constraints["IK"].mute = not on
            pb["wrist." + s].constraints["ROT"].mute = not on
        for s in "lr":
            pb["lowerleg." + s].constraints["IK"].mute = not legs
            pb["foot." + s].constraints["ROT"].mute = not legs

    # ------------------------------------------------------------------ geometry helpers
    def rest_head(self, bone):
        return self.B[bone].to_translation()

    def rest_rot(self, bone):
        return self.B[bone].to_quaternion()

    # ------------------------------------------------------------------ tools
    def attach_tool(self, name):
        """Parent a tool GLB to handslot.r exactly like Godot's CharacterModel.set_held (GRIPS offsets)."""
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
        import os
        path = name if "/" in name else (TOOLS % name if os.path.exists(TOOLS % name) else FARM % name)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        holder = bpy.data.objects.new("ToolHolder", None)
        bpy.context.scene.collection.objects.link(holder)
        for o in new:
            if o.parent is None:
                o.parent = holder
        holder.parent = self.arm
        holder.parent_type = 'BONE'
        holder.parent_bone = "handslot.r"
        blen = self.arm.data.bones["handslot.r"].length
        g = GRIPS.get(tool_key(name), (0, 0, 0))
        gy = GRIP_ROT_Y.get(tool_key(name), 0.0)
        # Blender bone parenting is relative to the bone tail; glTF -> Blender axis fix (-90 deg about X)
        holder.matrix_parent_inverse = Matrix.Identity(4)
        holder.matrix_basis = Matrix.Translation((0, -blen, 0)) @ Matrix.Translation(g) @ Matrix.Rotation(math.radians(gy), 4, 'Y') \
            @ Matrix.Rotation(math.radians(-90), 4, 'X')
        self.tool_obj = holder
