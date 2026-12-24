"""Elbow-swivel continuity for baking (Animation Polish, P69 phase 2).

Blender's two-bone IK puts the elbow in the plane (shoulder, wrist target, pole). When a key's wrist target passes close to the
shoulder->pole line, or the authored pole jumps between keys, the elbow flips to the other side of the arm in ONE frame (the scan
found 20-39 cm elbow jumps per frame in talk_3, fish_show, point_sky, bed_get_in, the left hand on 2H tools ...). This keeps the
wrist targets exactly as authored (contacts, grips and impact frames unchanged) and only limits how fast the elbow may swivel
around the shoulder-wrist axis: it follows the authored swivel, at most MAX_SWIVEL degrees per 30 Hz frame.

Used by build.py for every non-emote clip (emotes keep their approved bakes)."""
import math
import bpy
from mathutils import Vector, Quaternion

MAX_SWIVEL = 22.0          # degrees per frame (660 deg/s): fast strikes still swing, flips become a short roll
FPS = 30


def _perp(v, axis):
    p = v - axis * v.dot(axis)
    return p.normalized() if p.length > 1e-6 else None


def bake(eng, clip):
    rig, A = eng.rig, eng.arm
    pb = A.pose.bones
    E = rig.empties
    tracks = eng.build_tracks(clip)
    n = max(1, int(round(clip.length * FPS)))
    prev = {"l": None, "r": None}
    eng.last_swivel = {}
    # loops: a first pass settles the swivel at the end of the cycle, so the second pass starts from it (no seam pop)
    for rnd in range(2 if clip.loop else 1):
        frames = _pass(eng, clip, tracks, n, prev)
    if clip.name in SMOOTH_WRISTS and clip.loop:
        _smooth_loop(frames, [rig.actual("wrist.l"), rig.actual("wrist.r")])
    return frames


# Fast loops whose wrists flick (the forearm pumps while the hand keeps its authored orientation): the hand's own rotation
# is low-passed around the cycle (binomial 1-6-15-20-15-6-1 over +-3 frames). No contact in these clips, so nothing can drift off a target.
SMOOTH_WRISTS = {"sprint", "jog"}


def _smooth_loop(frames, bones):
    n = len(frames) - 1                     # last frame == first
    w = (1, 6, 15, 20, 15, 6, 1)
    for b in bones:
        if b not in frames[0]:
            continue
        qs = [frames[i][b][1] for i in range(n)]
        out = []
        for i in range(n):
            acc = Quaternion((0, 0, 0, 0))
            ref = qs[i]
            for k, wk in zip(range(-3, 4), w):
                q = qs[(i + k) % n].copy()
                if q.dot(ref) < 0:
                    q.negate()
                acc = Quaternion((acc.w + wk * q.w, acc.x + wk * q.x, acc.y + wk * q.y, acc.z + wk * q.z))
            out.append(acc.normalized())
        for i in range(n):
            frames[i][b] = (frames[i][b][0], out[i])
        frames[n][b] = (frames[n][b][0], out[0])


def _pass(eng, clip, tracks, n, prev):
    rig, A = eng.rig, eng.arm
    pb = A.pose.bones
    E = rig.empties
    frames = []
    for f in range(n + 1):
        t = min(f / FPS, clip.length)
        eng.apply(clip, tracks, t)
        for s in "lr":
            if pb[rig.actual("lowerarm." + s)].constraints["IK"].mute:
                prev[s] = None
                continue
            S = A.matrix_world @ pb[rig.actual("upperarm." + s)].head
            T = E["T_hand_" + s].matrix_world.translation
            axis = (T - S)
            if axis.length < 1e-4:
                continue
            axis.normalize()
            el = A.matrix_world @ pb[rig.actual("lowerarm." + s)].head
            d_auth = _perp(el - S, axis)
            if d_auth is None:
                continue
            d = d_auth
            if prev[s] is not None:
                d_prev = _perp(prev[s], axis)
                if d_prev is not None:
                    ang = math.degrees(d_prev.angle(d_auth))
                    if ang > MAX_SWIVEL:
                        # rotate the previous swivel toward the authored one by at most MAX_SWIVEL
                        rax = d_prev.cross(d_auth)
                        if rax.length < 1e-6:
                            rax = axis
                        d = Quaternion(rax.normalized(), math.radians(MAX_SWIVEL)) @ d_prev
                        d = _perp(d, axis) or d_auth
                        eng.last_swivel[s] = max(eng.last_swivel.get(s, 0.0), ang)
                        # pole straight out along the wanted swivel; the calibrated pole angle maps it to the elbow
                        pole_now = E["P_elbow_" + s].matrix_world.translation
                        mid = S + axis * axis.dot(el - S)
                        # where the authored pole sits relative to the authored elbow swivel: keep that offset
                        dp = _perp(pole_now - S, axis)
                        if dp is not None:
                            off = d_auth.rotation_difference(dp)
                            d_pole = off @ d
                        else:
                            d_pole = d
                        E["P_elbow_" + s].location = A.matrix_world.inverted() @ (mid + d_pole * 1.0)
                        bpy.context.view_layer.update()
                        el = A.matrix_world @ pb[rig.actual("lowerarm." + s)].head
                        d = _perp(el - S, axis) or d
            prev[s] = d
        frames.append(eng.read_basis())
    return frames
