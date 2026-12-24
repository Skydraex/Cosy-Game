"""Heart-hands fitter (Emotes, AD r98): for a hold spot (up, fwd as in emote_set2.heart_front), solve the wrist x offset
and the in-plane roll so the index tips and the thumb tips meet (fingertips measured exactly as tests/emote_test.gd
does with ENGINETIPS=1), and report roll / pitch / height / out of the heart.
  source /home/claude/tools/bpyenv/bin/activate
  ENGINETIPS=1 COMMITTED=1 SQUARE=1 CHESTFWD=4 HV_RIG=humanoid python tools/emotes/heart_fit.py 0.87,0.50,0.3,19
  (config = up,fwd,elbow_pole_up,pitch_deg; "reach up,fwd ..." only reports IK reach; A0/R0 = start offset/roll)
COMMITTED = the r96 base hand frames the r98 fit started from; SQUARE = hips/spine/chest square (CHESTFWD deg lean)."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "anim"))
import bpy
from mathutils import Vector, Matrix
from hvanim.rig import Rig
from hvanim.engine import Engine, Clip, Key, P, D, R, Hand
from hvanim import clips as clipdefs
from hvanim.clips import Ctx
from hvanim.clips.emote_wheel import idle_stand
from hvanim.clips.emote_set2 import HEART_SHAPE

rig = Rig(); eng = Engine(rig); A = rig.arm
c = Ctx(rig, eng)
N = idle_stand(c, -1.0)
hz = rig.B["head"].to_translation().z
s = hz / 1.647
def W(r, f, u): return P(r * s, f * s, u * hz)
FD0 = Vector((-0.260, 0.201, 1.000)); BK0 = Vector((1.138, -0.864, 0.108))
if os.environ.get("COMMITTED"):   # the r96 hand frames + finger shape the AD approved in r98
    from hvanim.engine import phalanges
    FD0 = Vector((-0.247, 0.102, 1.000)); BK0 = Vector((1.084, -0.717, 0.039))
    HEART_SHAPE = phalanges((24.3, 21.1, 9.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), (48.9, 58.5, 37.3), -0.30, -115.2)
def rot_y(v, deg):   # roll in the frontal plane (about the forward axis); + tips the fingers toward +x
    a = math.radians(deg); return Vector((v.x * math.cos(a) + v.z * math.sin(a), v.y, -v.x * math.sin(a) + v.z * math.cos(a)))
PITCH = 0.0
def rot_x(v, deg):   # + tips the fingers (top of the heart) toward the viewer
    a = math.radians(deg); return Vector((v.x, v.y * math.cos(a) - v.z * math.sin(a), v.y * math.sin(a) + v.z * math.cos(a)))
def pose(up, fwd, a, roll, eu, yaw=0.0):
    fr, br = rot_x(rot_y(FD0, roll), PITCH), rot_x(rot_y(BK0, roll), PITCH)
    if yaw:
        M = Matrix.Rotation(math.radians(yaw), 3, 'Z'); fr, br = M @ fr, M @ br
    fl, bl = Vector((-fr.x, fr.y, fr.z)), Vector((-br.x, br.y, br.z))
    d = dict(N)
    if os.environ.get("SQUARE"):
        cf = float(os.environ.get("CHESTFWD", "1")); d.update({"hips": R(), "spine": R(fwd=cf), "chest": R(fwd=cf), "hips_loc": P(0.0, 0.0, -0.012)})
    d.update({"hand_r": Hand(W(a, fwd, up), D(*fr), D(*br), world=True), "hand_l": Hand(W(-a, fwd, up), D(*fl), D(*bl), world=True),
              "elbow_r": P(1.0, -0.2, eu), "elbow_l": P(-1.0, -0.2, eu), "fingers_r": HEART_SHAPE, "fingers_l": HEART_SHAPE})
    return d
def w(n, tail=True):
    b = A.pose.bones[n]; return A.matrix_world @ (b.tail if tail else b.head)
def measure(up, fwd, a, roll, eu, yaw=0.0):
    p = pose(up, fwd, a, roll, eu, yaw)
    cl = Clip("fit", 2 / 30, [Key(0.0, p, stop=True), Key(2 / 30, p, stop=True)])
    fr = eng.bake(cl); eng.apply_baked(fr[1])
    def et(side, fin):   # tests/emote_test.gd's fingertip: one more 0.8 segment past the distal joint
        d = w(side + fin + "Distal", False); m = w(side + fin + ("Proximal" if fin == "Thumb" else "Intermediate"), False)
        return d + (d - m) * 0.8
    if os.environ.get("ENGINETIPS"):
        il, ir, tl, tr = et("Left", "Index"), et("Right", "Index"), et("Left", "Thumb"), et("Right", "Thumb")
    else:
        il, ir, tl, tr = w("LeftIndexDistal"), w("RightIndexDistal"), w("LeftThumbDistal"), w("RightThumbDistal")
    top, bot = (il + ir) / 2, (tl + tr) / 2
    ax = top - bot; ctr = (top + bot) / 2
    ch = w("UpperChest", False)
    return dict(ixr=ir.x - top.x, txr=tr.x - bot.x, index=(il - ir).length, thumb=(tl - tr).length, gap=ax.length,
                roll=math.degrees(math.atan2(ax.x, ax.z)), pitch=math.degrees(math.atan2(-ax.y, ax.z)), height=ctr.z / hz,
                out=ch.y - ctr.y, chesth=ch.z / hz, reach=dict(eng.last_reach))
def solve(up, fwd, eu):
    global PITCH
    a, roll = float(os.environ.get("A0", "0.0238")), float(os.environ.get("R0", "0"))
    want = -0.003
    want = -0.003   # Blender: her right is -X, so the right tips sit 3 mm on her right of the midline
    for it in range(6):
        m = measure(up, fwd, a, roll, eu)
        print("it%d a %.4f roll %.2f | index %.1f cm thumb %.1f cm gap %.1f cm | ixr %.4f txr %.4f | %s" % (it, a, roll, m["index"] * 100, m["thumb"] * 100, m["gap"] * 100, m["ixr"], m["txr"], m["reach"]), flush=True)
        if abs(m["ixr"] - want) < 0.0015 and abs(m["txr"] - want) < 0.0015: break
        # finite differences on (a, roll)
        h1, h2 = 0.002, 2.0
        ma = measure(up, fwd, a + h1, roll, eu); mr = measure(up, fwd, a, roll + h2, eu)
        J = Matrix(((( ma["ixr"] - m["ixr"]) / h1, (mr["ixr"] - m["ixr"]) / h2), ((ma["txr"] - m["txr"]) / h1, (mr["txr"] - m["txr"]) / h2)))
        try:
            Ji = J.inverted()
        except ValueError:
            print("singular"); break
        dv = Ji @ Vector((want - m["ixr"], want - m["txr"]))
        a += max(-0.02, min(0.02, dv[0])); roll += max(-15, min(15, dv[1]))
    m = measure(up, fwd, a, roll, eu)
    print("RESULT up %.3f fwd %.3f eu %.2f a %.4f roll %.2f" % (up, fwd, eu, a, roll))
    fr = rot_x(rot_y(FD0, roll), PITCH); br = rot_x(rot_y(BK0, roll), PITCH)
    print("  hand_r fingers D(%.3f, %.3f, %.3f) back D(%.3f, %.3f, %.3f)" % (tuple(fr) + tuple(br)))
    print("  index %.1f cm thumb %.1f cm gap %.1f cm | heart roll %.1f pitch %.1f height %.3f (chest %.3f) out %.3f m | reach %s" % (
        m["index"] * 100, m["thumb"] * 100, m["gap"] * 100, m["roll"], m["pitch"], m["height"], m["chesth"], m["out"], m["reach"]))
    
sh = w("RightUpperArm", False); el = w("RightLowerArm", False); wr = w("RightHand", False)
print("SHOULDER rest-ish z %.3f y %.3f x %.3f | hz %.3f" % (sh.z, sh.y, sh.x, hz))
if sys.argv[1] == "reach":
    for cfg in sys.argv[2:]:
        v = [float(x) for x in cfg.split(",")]
        m = measure(v[0], v[1], -0.03, -15.0, -0.3)
        print("REACHTEST up %.2f fwd %.2f -> %s | height %.3f out %.3f" % (v[0], v[1], m["reach"], m["height"], m["out"]), flush=True)
    sys.exit(0)
for cfg in sys.argv[1:]:
    v = [float(x) for x in cfg.split(",")]
    PITCH = v[3] if len(v) > 3 else 0.0
    solve(v[0], v[1], v[2] if len(v) > 2 else -0.3)
