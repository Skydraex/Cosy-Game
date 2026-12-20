"""Build + review the Eye & Face kit on Character art's current v2 head.

  source /home/claude/tools/bpyenv/bin/activate
  python tools/charart/eyekit/build.py --build soft --render team/review/eyekit_1.png [--iris green] [--export]
  env: RES=WxH (per view), SAMPLES, VIEWS=front,34,profile, EXPR=key:val,key:val (preview expression weights)
"""
import os
import sys
import argparse
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import bpy
from mathutils.bvhtree import BVHTree
import kitscene as K
import facekit as FK


def build_kit(build="soft", iris="green", skin=(0.82, 0.44, 0.31), hair=(0.16, 0.08, 0.05), cut=True):
    arm, body = K.load_head(build, cut_z=None)
    L = FK.landmarks(arm, body, build)
    frames = [FK.EyeFrame(L["eyes"][s], s) for s in ("Left", "Right")]
    co = FK.vco(body)
    faces = FK.poly_array(body)
    # ---- head stylisation (baked)
    L["mouth"] = FK.find_mouth_line(co, L["mouth"], faces)
    sty = FK.stylise_deltas(co, L)
    for k in os.environ.get("NOKEY", "").split(","):
        if k in sty:
            sty[k] = sty[k] * 0
    co1 = co + sum(sty.values())
    co1 = co1 + FK.eye_move_delta(co1, L)
    co1 = co1 + FK.nose_delta(co1, faces, L)
    # landmarks move with the stylisation (eyes are outside every hv_ region, so only the mouth may shift)
    L["mouth"] = FK.find_mouth_line(co1, L["mouth"], faces)
    sock = FK.socket_delta(co1, frames) * (0 if os.environ.get("NOSOCK") else 1)
    mask = np.zeros(len(co), bool)
    for F in frames:
        a, b, r, yf = F.ab(co1)
        mask |= (r < 1.9) & (r > 0.95) & (yf > 0.1)
    if os.environ.get("SOCKSMOOTH", "0") == "1":
        sock = FK.laplacian_smooth_delta(co1, faces, sock, mask, iters=3, lam=0.45)
    co_def = co1 + sock
    if os.environ.get("NOORBIT") is None:
        co_def = co_def + FK.orbit_smooth_delta(co_def, faces, frames)
        co_def = co_def + FK.nose_smooth_delta(co_def, faces, L)
        co_def = co_def + FK.face_smooth_delta(co_def, faces, L, frames)
    FK.set_co(body, co_def)
    print("MEASURE", FK.measure(co_def, L, frames))
    # ---- expressions
    jw = FK.jaw_weights(body)
    expr = FK.expression_deltas(co_def, L, jw)
    for k, d in expr.items():
        FK.add_key(body, k, co_def + d)
    # ---- head vertex colour: AO-ish neutral + dark mouth interior
    col = np.ones((len(co_def), 3))
    mo = L["mouth"]
    box = np.nonzero((np.abs(co_def[:, 0]) < 0.032) & (np.abs(co_def[:, 2] - mo[2]) < 0.02) & (co_def[:, 1] < mo[1] + 0.07))[0]
    bvh0 = BVHTree.FromPolygons([tuple(v) for v in co_def], faces)
    from mathutils import Vector
    for i in box:
        p0 = Vector(co_def[i]) + Vector((0, -0.0004, 0))
        hit = bvh0.ray_cast(p0, Vector((0, -1, 0)), 0.08)
        if hit[0] is not None:
            col[i] = (0.40, 0.15, 0.17)          # mouth interior (hidden when closed, dark when open)
    FK.set_col(body, col)
    M = FK.kit_materials(skin, hair, iris)
    body.data.materials.clear()
    body.data.materials.append(M["skin"])
    # ---- overlays (FacePaint, Lips) share every head key
    eyez = (L["eyes"]["Left"][2] + L["eyes"]["Right"][2]) / 2
    fr = FK.FACEPAINT_FRAME
    hy = L["head"][1]

    def fp_pred(c, n):
        return abs(c[0]) < 0.105 and fr["z0"] + 0.005 < c[2] - eyez < fr["z1"] - 0.005 and c[1] < hy - 0.035 and n[1] < -0.15

    def fp_uv(P):
        return np.stack([(P[:, 0] - fr["x0"]) / (fr["x1"] - fr["x0"]), (P[:, 2] - eyez - fr["z0"]) / (fr["z1"] - fr["z0"])], 1)
    keys = {k: d for k, d in expr.items()}
    paint, _ = FK.overlay_from(body, co_def, keys, "FacePaint", fp_pred, fp_uv, 0.00025, M["facepaint"])
    h = FK.LIPS_FRAME["half"]

    bvh_l = BVHTree.FromPolygons([tuple(v) for v in co_def], faces)
    from mathutils import Vector as _V

    def lip_pred(c, n):
        if not (abs(c[0]) < 0.042 and abs(c[2] - mo[2]) < 0.026 and c[1] < mo[1] + 0.03 and n[1] < -0.02):
            return False
        return bvh_l.ray_cast(_V(c) + _V((0, -0.0004, 0)), _V((0, -1, 0)), 0.1)[0] is None    # visible from the front

    def lip_uv(P):
        return np.stack([(P[:, 0] + h) / (2 * h), (P[:, 2] - mo[2] + h) / (2 * h)], 1)
    lips, _ = FK.overlay_from(body, co_def, keys, "Lips", lip_pred, lip_uv, 0.00012, M["lips"])
    # ---- eyes
    obs = {"Head": body, "FacePaint": paint, "Lips": lips}
    bvh = BVHTree.FromPolygons([tuple(v) for v in co_def], faces)
    for F in frames:
        F.bvh = bvh
    for F in frames:
        obs["Eye" + F.side] = FK.build_eyeball(F, [M["eye_sclera"], M["eye"]])
        obs["Cornea" + F.side] = FK.build_cornea(F, M["eye_cornea"])
        obs["Catchlights" + F.side] = FK.build_catchlights(F, [M["eye_catchlight"], M["eye_catchlight2"]])
        up, lo = FK.build_lids(F, M["skin"])
        obs[up.name] = up
        obs[lo.name] = lo
        obs["LidShadow" + F.side] = FK.build_lid_shadow(F, M["lid_shadow"])
        obs["Liner" + F.side] = FK.build_liner(F, M["liner"])
        obs["Lashes" + F.side] = FK.build_lashes(F, M["lash"])
        obs["LashLower" + F.side] = FK.build_lower_lash(F, M["lash_lower"])
    for o in FK.build_brows(frames, bvh, M["brow"]):
        obs[o.name] = o
    return arm, body, obs, L, frames


def set_expr(obs, spec):
    if not spec:
        return
    for kv in spec.split(","):
        k, v = kv.split(":")
        for o in obs.values():
            ks = o.data.shape_keys
            if ks and k in ks.key_blocks:
                ks.key_blocks[k].value = float(v)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", default="soft")
    ap.add_argument("--iris", default="green")
    ap.add_argument("--render", default="")
    ap.add_argument("--export", action="store_true")
    ap.add_argument("--label", default="")
    ap.add_argument("--expr-sheet", default="")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    arm, body, obs, L, frames = build_kit(a.build, a.iris)
    set_expr(obs, os.environ.get("EXPR", ""))
    if os.environ.get("DEBUGLIDS"):
        dm = FK.principled("dbg", (0.1, 0.3, 1.0), 0.5)
        for n, o in obs.items():
            if n.startswith("Lid") and "Shadow" not in n:
                o.data.materials[0] = dm
    for n in os.environ.get("HIDE", "").split(","):
        for k, o in obs.items():
            if n and k.startswith(n):
                o.hide_render = True
    if a.export:
        import export as EX
        EX.export_all(a.build, arm, body, obs, L, frames)
    if a.render:
        # hide the body below the shoulders for speed
        eyez = L["eyes"]["Left"][2]
        c = (0.0, float(os.environ.get("CY", "-0.075")), eyez - 0.03)
        if os.environ.get("CLOSE") == "eye":
            c = tuple(L["eyes"]["Left"] + [float(os.environ.get("CX", "0.005")), 0, float(os.environ.get("CZ", "0"))])
        elif os.environ.get("CLOSE") == "mouth":
            c = tuple(L["mouth"] + [0, 0.02, 0.005])
        res = tuple(int(x) for x in os.environ.get("RES", "480x600").split("x"))
        names = {"front": 0, "34": 35, "profile": 90, "34r": -35}
        views = [(names[v], v) for v in os.environ.get("VIEWS", "front,34,profile").split(",")]
        dist = float(os.environ.get("DIST", "0.85"))
        K.render_views(c, a.render, views=views, res=res, samples=int(os.environ.get("SAMPLES", "32")), dist=dist, lens=85)
    if a.expr_sheet:
        sets = [("rest", "soft_smile:0.6"), ("smile", "smile:1"), ("blink", "blink:1,soft_smile:0.4"), ("open", "open:1,soft_smile:0.3"),
                ("O", "O:1"), ("E", "E:1"), ("raise", "raise:1,soft_smile:0.4,open:0.25"), ("furrow", "furrow:1")]
        eyez = L["eyes"]["Left"][2]
        c = (0.0, -0.1, eyez - 0.035)
        K.setup_render(tuple(int(x) for x in os.environ.get("XRES", "260x300").split("x")), int(os.environ.get("XSAMPLES", "16")))
        K.lights(c)
        K.camera_at(c, 12, 0.62, 85)
        paths = []
        for tag, spec in sets:
            for o in obs.values():
                if o.data.shape_keys:
                    for kb in o.data.shape_keys.key_blocks[1:]:
                        kb.value = 0.0
            set_expr(obs, spec)
            pth = f"/tmp/eyekit_x_{tag}.png"
            bpy.context.scene.render.filepath = pth
            bpy.ops.render.render(write_still=True)
            paths.append(pth)
        K.stitch(paths, a.expr_sheet, label="rest(soft_smile .6) | smile | blink | open | O | E | brows raise | brows furrow")
    print("done")
    sys.stdout.flush()
    os._exit(0)
