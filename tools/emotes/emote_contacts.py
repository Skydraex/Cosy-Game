"""Emote contact checks + motion GIF frames (Emotes team, P69).

  source /home/claude/tools/bpyenv/bin/activate
  HV_RIG=humanoid [HV_RIG_GLB=.../sturdy.glb] python tools/emotes/emote_contacts.py emote_clap emote_think [--gif=/tmp/g] [--view=front34]

Per clip it bakes (in memory) and prints:
  palms   closest distance between the two palm centres (Left/RightHandSlot), and the frames where they touch (< 4.5 cm)
  chin    closest distance from the right index fingertip to the chin (a point fixed to the Head bone)
  hips    lowest / highest hips height; feet: lowest toe/foot height and the largest planted-foot slide
With --gif=<dir> it also renders every 2nd frame (Cycles, small) to <dir>/<clip>/f_###.png; assemble with make_gif.py.
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ANIM = os.path.join(HERE, "..", "anim")
sys.path.insert(0, ANIM)
import bpy
from mathutils import Vector
from hvanim.rig import Rig
from hvanim.engine import Engine
from hvanim import preview
from hvanim import clips as clipdefs

CHIN_REST = Vector((0.0, -0.128, 1.568))
MOUTH_REST = Vector((0.0, -0.140, 1.605))     # slim adult, armature space; scaled with the head for other builds


def world(A, pb, name, tail=False):
    b = pb.get(name)
    if b is None: return None
    return A.matrix_world @ (b.tail if tail else b.head)


def main(argv):
    names = [a for a in argv if not a.startswith("--")]
    opts = {a.split("=")[0][2:]: (a.split("=")[1] if "=" in a else True) for a in argv if a.startswith("--")}
    rig = Rig()
    eng = Engine(rig)
    lib = clipdefs.build_all(rig, eng)
    A = rig.arm
    head_rest = rig.Bact.get("Head")
    hz = rig.B["head"].to_translation().z
    chin_local = None
    if head_rest is not None:
        chin_local = head_rest.inverted() @ (CHIN_REST * (hz / 1.647))
    for n in names:
        clip = lib[n]
        frames = eng.bake(clip)
        pb = A.pose.bones
        best_palm, touch, best_chin, hips = 9.0, [], 9.0, []
        tips = {"index": 9.0, "thumb": 9.0, "mouth": 9.0}
        palm_at = opts.get("palm_at")           # --palm_at=0.45: palm-normal angle to forward (deg) of the RIGHT hand there
        heart_at = opts.get("heart_at")         # --heart_at=0.5: index tips / thumb tips / gap of the heart there
        wr_r = rig.actual("wrist.r")
        _f, back_rest = rig._hand_dirs("r")
        back_local = rig.Bact[wr_r].to_3x3().inverted() @ back_rest
        low_foot, slide = 9.0, 0.0
        foot0 = None
        for i, fr in enumerate(frames):
            eng.apply_baked(fr)
            l, r = world(A, pb, "LeftHandSlot"), world(A, pb, "RightHandSlot")
            if l is not None and r is not None:
                d = (l - r).length
                best_palm = min(best_palm, d)
                if d < 0.045: touch.append(i)
                if os.environ.get("HV_DBG"): print("DBG", i, round(d, 3))
            for k, b in (("index", "IndexDistal"), ("thumb", "ThumbDistal")):
                a1, a2 = world(A, pb, "Left" + b, tail=True), world(A, pb, "Right" + b, tail=True)
                if a1 is not None and a2 is not None: tips[k] = min(tips[k], (a1 - a2).length)
            if chin_local is not None:
                mouth = A.matrix_world @ (pb["Head"].matrix @ (head_rest.inverted() @ (MOUTH_REST * (hz / 1.647))))
                pr = world(A, pb, "RightHandSlot")
                if pr is not None: tips["mouth"] = min(tips["mouth"], (pr - mouth).length)
            tip = world(A, pb, "RightIndexDistal", tail=True)
            if tip is not None and chin_local is not None:
                chin = A.matrix_world @ (pb["Head"].matrix @ chin_local)
                if (tip - chin).length < best_chin:
                    best_chin = (tip - chin).length
                    # offset to move the fingertip onto the chin, in character terms (right, fwd, up)
                    dv = chin - tip
                    chin_fix = (-dv.x, -dv.y, dv.z)
            if palm_at is not None and i == int(round(float(palm_at) * (len(frames) - 1))):
                back = (pb[wr_r].matrix.to_3x3() @ back_local).normalized()
                palm = -back
                fwd = Vector((0, -1, 0))
                import math as _m
                print("PALM %s f%d palm-vs-forward %.0f deg (palm %s)" % (n, i, _m.degrees(palm.angle(fwd)), tuple(round(x, 2) for x in palm)))
            if heart_at is not None and i == int(round(float(heart_at) * (len(frames) - 1))):
                il, ir = world(A, pb, "LeftIndexDistal", True), world(A, pb, "RightIndexDistal", True)
                tl, tr = world(A, pb, "LeftThumbDistal", True), world(A, pb, "RightThumbDistal", True)
                top, bot = (il + ir) / 2, (tl + tr) / 2
                print("HEART %s f%d index %.3f thumb %.3f gap(top-bottom) %.3f lobes-apart %.3f top-above-bottom %.3f" % (
                    n, i, (il - ir).length, (tl - tr).length, (top - bot).length,
                    (world(A, pb, "LeftMiddleIntermediate") - world(A, pb, "RightMiddleIntermediate")).length, top.z - bot.z))
                # AD r98: how the heart sits for the viewer. roll = lean of the lobes->point axis in the frontal plane
                # (0 = upright), pitch = lean toward/away from the viewer, height = centre as a fraction of head height,
                # out = centre in front of the chest bone (m), side = centre off the body midline (m)
                import math as _m
                ax = top - bot
                ctr = (top + bot) / 2
                ch = world(A, pb, rig.actual("chest") if isinstance(rig.actual("chest"), str) else "UpperChest")
                hp0 = world(A, pb, "Hips")
                print("HEARTPOSE %s f%d roll %.1f deg pitch %.1f deg height %.3f out %.3f side %.3f" % (
                    n, i, _m.degrees(_m.atan2(ax.x, ax.z)), _m.degrees(_m.atan2(-ax.y, ax.z)), ctr.z / hz,
                    (ch.y - ctr.y) if ch is not None else -1, ctr.x - (hp0.x if hp0 is not None else 0.0)))
            hp = world(A, pb, "Hips")
            if hp is not None: hips.append(hp.z)
            fl = [world(A, pb, b) for b in ("LeftFoot", "RightFoot", "LeftToes", "RightToes")]
            fl = [p for p in fl if p is not None]
            if fl:
                low_foot = min(low_foot, min(p.z for p in fl))
                if foot0 is None: foot0 = fl[:2]
                slide = max(slide, max(Vector((p.x - q.x, p.y - q.y, 0)).length for p, q in zip(fl[:2], foot0)))
        if best_chin < 0.3: print("CHINFIX %s right %.3f fwd %.3f up %.3f" % ((n,) + chin_fix))
        print("TIPS %s index %.3f thumb %.3f palm_r-mouth %.3f" % (n, tips["index"], tips["thumb"], tips["mouth"]))
        print("CONTACT %s palms %.3f m touch@%s | chin %.3f m | hips %.2f..%.2f | feet low %.3f slide %.3f" % (
            n, best_palm, _ranges(touch), best_chin, min(hips or [0]), max(hips or [0]), low_foot, slide))
        if "gif" in opts:
            d = os.path.join(opts["gif"], n)
            os.makedirs(d, exist_ok=True)
            sc = preview.setup_scene(w=int(opts.get("w", 240)), h=int(opts.get("h", 300)), samples=int(opts.get("samples", 8)))
            tgt = tuple(float(x) for x in opts.get("target", "0,0,1.15").split(","))
            preview.set_view(opts.get("view", "front34"), float(opts.get("zoom", 0.45)), tgt)
            step = int(opts.get("step", 2))
            for k, i in enumerate(range(0, len(frames), step)):
                eng.apply_baked(frames[i])
                sc.render.filepath = os.path.join(d, "f_%03d.png" % k)
                bpy.ops.render.render(write_still=True)
            print("GIFFRAMES", d)


def _ranges(idx):
    if not idx: return "-"
    out, a, b = [], idx[0], idx[0]
    for i in idx[1:]:
        if i == b + 1: b = i
        else:
            out.append("%d-%d" % (a, b) if b > a else str(a))
            a = b = i
    out.append("%d-%d" % (a, b) if b > a else str(a))
    return ",".join(out)


if __name__ == "__main__":
    main(sys.argv[1:])
