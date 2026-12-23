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


def head_weights(body, names=("Head", "Jaw", "LeftEye", "RightEye")):
    n = len(body.data.vertices)
    w = np.zeros(n)
    gi = {g.index: g.name for g in body.vertex_groups}
    for v in body.data.vertices:
        for e in v.groups:
            if gi[e.group] in names:
                w[v.index] += e.weight
    return w


def build_kit(build="soft", iris="green", skin=(0.82, 0.44, 0.31), hair=(0.125, 0.064, 0.042), cut=True):
    import pickle
    import cleanhead as CH
    from mathutils import Vector
    # AD round 53: every adult build carries the approved slim face; the child build has its own child face (AD, 22 Dec)
    # SPEC v25 (Face Artist, AD round 77): masculine bodies (<b>_m, cached by tools/charart/masc/masc_blend.py) get the masculine
    # face (MakeHuman male source, facekit PRESETS "masc"; elder_m = "masc_elder" with soft age cues)
    dflt = "child" if build == "child" else ("masc_elder" if build == "elder_m" else ("masc" if build.endswith("_m") else "slim"))
    FACE_SRC = os.environ.get("FACE_SRC", dflt)
    os.environ["FACE_SRC_USED"] = FACE_SRC          # recorded in sockets_<build>.json (mascify kits skips native masculine kits)
    FK.apply_preset(FACE_SRC)
    f = FK.FACE
    arm, body = K.load_head(build, cut_z=None)
    co_c = FK.vco(body)
    cached_col = None
    ca = body.data.color_attributes.get("Col")
    if ca is not None and ca.domain == "POINT":
        arr = np.zeros(len(body.data.vertices) * 4, np.float32)
        ca.data.foreach_get("color", arr)
        cached_col = arr.reshape(-1, 4)[:, :3].astype(np.float64)
    faces = FK.poly_array(body)
    ex = pickle.load(open(f"{FK.ROOT}/tools/charart/cache/v2_{build}_extra.pkl", "rb"))
    hy = np.array(arm.data.bones["Head"].head_local)
    # ---- clean MakeHuman head fitted on the cached cranium (hair still fits), cached neck/body kept
    fd = CH.fit(build, co_c, ex["eyes"][0][1][2], head_weights(body), src=os.environ.get("MH_SRC", FACE_SRC))
    co = fd["co"]
    # cranium = Character art's cached cranium exactly (hair / hat kits were fitted to it; a 2-5 mm fit residual let the scalp
    # poke through the parting in Godot). The clean face blends into it across the upper forehead.
    ez_c = ex["eyes"][0][1][2]
    wcr = (FK.sstep(ez_c + 0.060, ez_c + 0.095, co_c[:, 2]) * fd["w"])[:, None]
    co = co * (1 - wcr) + co_c * wcr
    # ---- normalised space: every build is shaped at the reference head size (soft: clean face width 0.2034 m) so the
    # kit's metric constants hold for small heads (child) too; everything is scaled back at the end
    piv = hy.copy()
    ez_ = CH.helper_eyes(fd)["Left"][0][2]
    Wpre = max(2 * np.abs(co[(np.abs(co[:, 2] - z) < 0.002) & (co[:, 1] < hy[1] - 0.04), 0]).max() for z in np.linspace(ez_ - 0.04, ez_, 9))
    g = float(os.environ.get("NORM", 0.2034 / Wpre))
    nz = lambda P: piv + (np.asarray(P, np.float64) - piv) * g
    co = nz(co)
    _jp = CH.joints(fd)
    jp = lambda bn, end="head": nz(_jp(bn, end))
    he = {sd: (nz(c_), r_ * g) for sd, (c_, r_) in CH.helper_eyes(fd).items()}
    eyez0 = he["Left"][0][2]
    mid = np.abs(co[:, 0]) < 0.004
    crown = co[mid & (co[:, 2] > eyez0), 2].max()
    mo0 = np.array([0.0, jp("oris01")[1], (jp("oris01")[2] + jp("oris05")[2]) / 2])
    chin0 = co[mid & (co[:, 1] < mo0[1] + 0.03) & (co[:, 2] < mo0[2]), 2].min()
    wf = FK.sstep(hy[1] + 0.02, hy[1] - 0.05, co[:, 1]) * FK.sstep(eyez0 + 0.06, eyez0 + 0.005, co[:, 2]) * FK.sstep(chin0 - 0.03, chin0 + 0.03, co[:, 2])
    co[:, 0] *= 1 + (f["face_w"] - 1) * wf
    W0 = max(2 * np.abs(co[(np.abs(co[:, 2] - z) < 0.002) & (co[:, 1] < hy[1] - 0.04), 0]).max() for z in np.linspace(eyez0 - 0.04, eyez0, 9))
    chin_t = crown - W0 / f["WH"]
    neck_z = float(arm.data.bones["Neck"].head_local[2])
    chin_t = min(chin_t, (eyez0 - 0.014) - f.get("compress_min", 0.74) * ((eyez0 - 0.014) - chin0))      # never compress the lower face below this
    co, cz, k = CH.lower_face_compress(co, eyez0 - 0.014, chin0, max(chin_t, chin0), neck_z, fd["w"])
    if f.get("keep_neck", 0.0) > 0:
        # child: the lower-face compress also lifts the back of the neck; there the kit keeps the cached (body-fitted) neck so it
        # still reaches over the torso's neck opening (facecustom neck_seam.py)
        nw = head_weights(body, ("Neck",))
        zc_ = nz(co_c)[:, 2]
        back = FK.sstep(hy[1] - 0.04, hy[1] + 0.0, co_c[:, 1])
        wn = (FK.sstep(0.3, 0.7, nw) * FK.sstep(chin0 + 0.01, chin0 - 0.02, zc_) * np.maximum(back, FK.sstep(chin0 - 0.02, chin0 - 0.06, zc_)) * f["keep_neck"])[:, None]
        co = co * (1 - wn) + nz(co_c) * wn
    if f.get("neck_taper", 0.0) > 0:
        # child (AD round 71): the neck read long and thick. Taper it toward the jaw (narrower under the chin, full width at the
        # base) and keep the bottom band untouched, so facecustom's neck seam still lands on the torso opening
        nlo = float(nz(np.array([0.0, 0.0, neck_z]))[2])          # Neck bone head (normalised) ~ the torso's neck opening
        ch_ = max(chin_t, chin0)
        wt = FK.sstep(nlo + 0.020, nlo + 0.045, co[:, 2]) * FK.sstep(ch_ + 0.004, ch_ - 0.012, co[:, 2])
        wt *= FK.sstep(hy[1] + 0.06, hy[1] + 0.02, co[:, 1])          # not the back of the skull
        ax = np.array([0.0, float(np.median(co[(np.abs(co[:, 2] - (nlo + 0.04)) < 0.005), 1])) if (np.abs(co[:, 2] - (nlo + 0.04)) < 0.005).any() else hy[1]])
        sc = 1 - f["neck_taper"] * wt
        co[:, 0] = co[:, 0] * sc
        co[:, 1] = ax[1] + (co[:, 1] - ax[1]) * (1 - 0.6 * f["neck_taper"] * wt)
        print("NECK taper band", round(nlo, 4), "->", round(ch_, 4))
    print("COMPRESS k", round(k, 3), "chin", round(chin0, 4), "->", round(chin_t, 4), "W0", round(W0, 4), "s", round(fd["s"], 3))
    # smaller occiput (AD round 30): back of the skull pulled in; hair shells still cover it
    y0 = hy[1] + 0.015
    wo = FK.sstep(y0, y0 + 0.05, co[:, 1]) * FK.sstep(hy[2] - 0.02, hy[2] + 0.04, co[:, 2]) * fd["w"]
    co[:, 1] = y0 + (co[:, 1] - y0) * (1 - (1 - f["occiput"]) * wo)
    cran_ref = co.copy()
    # slimmer neck: scale about the neck axis between the jaw and the shoulders
    chin_now = max(chin_t, chin0)
    wn = FK.sstep(chin_now + 0.012, chin_now - 0.02, co[:, 2]) * FK.sstep(hy[2] - 0.20, hy[2] - 0.13, co[:, 2]) * FK.sstep(hy[1] - 0.075, hy[1] - 0.03, co[:, 1])
    band = wn > 0.5
    if band.any():
        yc = float(co[band, 1].mean())
        co[:, 0] *= 1 - (1 - f["neck"]) * wn
        co[:, 1] = yc + (co[:, 1] - yc) * (1 - (1 - f["neck"]) * wn)
    # ---- landmarks
    eyes, eyes_old = {}, {}
    for side in ("Left", "Right"):
        c, rr = he[side]
        C = np.array([c[0], c[1] - rr[1] + FK.EYE["R"], c[2]])
        eyes_old[side] = C.copy()
        if FK.EYE["half_ipd"] > 0:
            C[0] = np.sign(c[0]) * FK.EYE["half_ipd"]
        C[2] += FK.EYE["raise_"]
        eyes[side] = C
    L = dict(eyes=eyes, eyes_old=eyes_old, mouth=cz(mo0), head=hy, jaw=cz(jp("jaw")))
    L["helper"] = {sd: (he[sd][0] + (eyes[sd] - eyes_old[sd]), he[sd][1] * 1.0) for sd in he}
    frames = [FK.EyeFrame(L["eyes"][s], s) for s in ("Left", "Right")]
    jw = CH.true_jaw_weights()
    # ---- face shaping
    co = co + FK.eye_move_delta(co, L)
    L["mouth"] = FK.find_mouth_line(co, L["mouth"], faces)
    ring, upper, hw, hidden = FK.lip_rings(co, faces, L["mouth"], jw)
    L["mouth_hw"] = hw
    L["mouth"][2] = float(co[(ring == 0) & (np.abs(co[:, 0]) < 0.006), 2].mean())
    if os.environ.get("NOSHAPE") is None:
        co = FK.mouth_shape(co, faces, ring, upper, hidden, L)
        co = co + FK.nose_delta3(co, faces, L)
        co = co + FK.cheek_delta(co, L)
        co = co + FK.nostril_fill(co, faces, L)[0]
        co = co + FK.ear_delta(co, faces, L)
    sock = FK.socket_delta(co, frames, helper=L["helper"], faces=faces) * (0 if os.environ.get("NOSOCK") else 1)
    co_def = co + sock
    if os.environ.get("NOORBIT") is None:
        co_def = co_def + FK.orbit_smooth_delta(co_def, faces, frames)
        co_def = co_def + FK.face_smooth3(co_def, faces, L, frames, ring)
        if f.get("orbit_iron", 0.0) > 0:
            # masculine source (Face Artist): the MakeHuman male orbit keeps small folds at the inner corner / under the eye after
            # the socket remap; iron a band around each eye outside the lid rim (the rim itself stays on the kit lids)
            wi = np.zeros(len(co_def))
            for F in frames:
                dr = np.linalg.norm(co_def - F.C, axis=1) / F.R
                wi = np.maximum(wi, FK.sstep(1.14, 1.28, dr) * (1 - FK.sstep(1.9, 2.4, dr)) * (co_def[:, 1] < F.C[1] + 0.01))
            co_def = FK.taubin(co_def, FK.edges_of(faces), np.clip(wi * f["orbit_iron"], 0, 0.9), 40)
    if any(f.get(k_, 0.0) > 0 for k_ in ("brow_ridge", "adams_apple", "chin_flat", "jaw_line")):
        co_def = co_def + FK.masc_post_delta(co_def, L)
        # masculine (AD r82 #7): iron the side/back of the neck between the jaw and the seam band (slim_m showed a fold behind the jaw)
        nz_ = float(nz(np.array([0.0, 0.0, neck_z]))[2])
        wn_ = FK.sstep(nz_ + 0.03, nz_ + 0.05, co_def[:, 2]) * FK.sstep(L["mouth"][2] - 0.045, L["mouth"][2] - 0.065, co_def[:, 2])
        wn_ *= FK.sstep(hy[1] - 0.045, hy[1] - 0.015, co_def[:, 1])          # behind the jaw angle / sides; the throat front keeps the Adam's apple
        co_def = FK.taubin(co_def, FK.edges_of(faces), np.clip(wn_ * 0.85, 0, 0.9), 40)
    # scalp: exactly the cached cranium (after the occiput trim), 1.5 mm inside it, so no hair / hat kit shows skin through
    wfin = (FK.sstep(ez_c + 0.050, ez_c + 0.082, co_c[:, 2]) * fd["w"])[:, None]
    cdir = cran_ref - np.array([0.0, hy[1], eyez0 + 0.02])
    cdir /= np.linalg.norm(cdir, axis=1, keepdims=True) + 1e-9
    co_def = co_def * (1 - wfin) + (cran_ref - cdir * 0.0030) * wfin
    if f.get("skull_clamp", 0.0) > 0:
        # child: the clean child skull is fuller than the cached one in the blend band above the brows; never let it stand
        # outside the cached cranium (hair / hat kits are fitted to that), back and sides only (the forehead stays the face's)
        cpt = np.array([0.0, hy[1], eyez0 + 0.02])
        rk = np.linalg.norm(co_def - cpt, axis=1)
        rc = np.linalg.norm(cran_ref - cpt, axis=1) - 0.0020
        wcl = FK.sstep(ez_c + 0.015, ez_c + 0.045, co_c[:, 2]) * FK.sstep(hy[1] - 0.06, hy[1] - 0.02, co_c[:, 1]) * fd["w"]
        over = np.maximum(rk - rc, 0.0) * wcl
        co_def = co_def - ((co_def - cpt) / np.maximum(rk, 1e-9)[:, None]) * over[:, None]
    FK.set_co(body, co_def)
    L["mouth_hw"] = float(np.abs(co_def[ring == 0, 0]).max())
    L["mouth"][2] = float(co_def[(ring == 0) & (np.abs(co_def[:, 0]) < 0.006), 2].mean())
    L["mouth"][1] = float(co_def[(ring >= 0) & (ring <= 8), 1].min())
    L["ring"], L["upper"] = ring, upper
    MS = FK.measure(co_def, L, frames)
    MS["mouth_w_over_iris"] = round(L["mouth_hw"] / abs(frames[0].C[0]), 2)
    print("MEASURE", {k: float(v) for k, v in MS.items()})
    L["measure"] = MS
    # ---- expressions
    expr = FK.expression_deltas3(co_def, L, jw, ring, upper, hidden)
    if os.environ.get("NOCREATOR") is None:
        expr.update(FK.creator_deltas(co_def, L))
    for kname, d in expr.items():
        FK.add_key(body, kname, co_def + d)
    # ---- head vertex colour: neutral + dark mouth interior
    col = np.ones((len(co_def), 3)) * 0.97
    if cached_col is not None:        # neck / shoulders keep Character art's baked shade so the HeadKit <-> Body_Torso seam matches
        wcol = FK.sstep(0.15, 0.85, fd["w"])[:, None]
        col = cached_col * (1 - wcol) + col * wcol
    bag = hidden & (np.abs(co_def[:, 2] - L["mouth"][2]) < 0.02) & (np.abs(co_def[:, 0]) < L["mouth_hw"] * 0.97) & (ring < 0)
    col[bag] = (0.40, 0.15, 0.17)
    FK.set_col(body, col)
    M = FK.kit_materials(skin, hair, iris)
    body.data.materials.clear()
    body.data.materials.append(M["skin"])
    try:
        body.shadow_terminator_shading_offset = 0.35
        body.shadow_terminator_geometry_offset = 0.3
    except Exception:
        pass
    # ---- overlays (FacePaint, Lips) share every head key
    eyez = (L["eyes"]["Left"][2] + L["eyes"]["Right"][2]) / 2
    fr = FK.FACEPAINT_FRAME

    def fp_pred(c, n):
        return abs(c[0]) < 0.105 and fr["z0"] + 0.005 < c[2] - eyez < fr["z1"] - 0.005 and c[1] < hy[1] - 0.035 and n[1] < -0.15

    # canonical face space: eyes at x = +-0.045, eye line 0, nose tip -0.052, mouth line -0.085, chin -0.128 (so one paint
    # texture fits every build)
    tipz = float(FK.nose_landmarks(co_def, L)[2] - eyez)
    moz = float(L["mouth"][2] - eyez)
    chz = float(-MS["H"] * (1 - MS["eye_line"]))
    kx = 0.045 / abs(frames[0].C[0])
    L["canon"] = dict(z_actual=[chz - 0.03, chz, moz, tipz, 0.0, 0.09], z_canon=[-0.158, -0.128, -0.085, -0.052, 0.0, 0.09], kx=kx)

    def fp_uv(P):
        zc = np.interp(P[:, 2] - eyez, L["canon"]["z_actual"], L["canon"]["z_canon"])
        return np.stack([(P[:, 0] * kx - fr["x0"]) / (fr["x1"] - fr["x0"]), (zc - fr["z0"]) / (fr["z1"] - fr["z0"])], 1)
    keys = {k: d for k, d in expr.items()}
    paint, _ = FK.overlay_from(body, co_def, keys, "FacePaint", fp_pred, fp_uv, 0.00025, M["facepaint"])
    # Lips: the vermilion rings themselves (UV: u = x across the mouth, v = 0.5 +- ring / 20 -> canonical lip space)
    lipset = (ring >= 0) & (ring <= 9)
    def _one_side(fc):
        sides = {bool(upper[v]) for v in fc if ring[v] > 0}
        return len(sides) <= 1
    lip_faces = {i for i, fc in enumerate(faces) if all(lipset[v] for v in fc) and _one_side(fc)}
    rv = np.where(upper, 1.0, -1.0) * np.clip(ring, 0, 10) / 20.0
    hw = L["mouth_hw"]

    def lip_uv_idx(used):
        used = np.array(used)
        return np.stack([0.5 + co_def[used, 0] / (2 * hw * 1.25), 0.5 + rv[used]], 1)
    lips, _ = FK.overlay_from(body, co_def, keys, "Lips", None, None, 0.00012, M["lips"], face_idx=lip_faces, uv_idx=lip_uv_idx)
    # ---- eyes
    obs = {"Head": body, "FacePaint": paint, "Lips": lips}
    bvh = BVHTree.FromPolygons([tuple(v) for v in co_def], faces)
    for F in frames:
        F.bvh = bvh
    for F in frames:
        obs["Eye" + F.side] = FK.build_eyeball(F, [M["eye_sclera"], M["eye"]])
        obs["Cornea" + F.side] = FK.build_cornea(F, M["eye_cornea"])
        obs["Catchlights" + F.side] = FK.build_catchlights(F, [M["eye_catchlight"], M["eye_catchlight2"]])
        FK.toe_in([obs["Eye" + F.side], obs["Cornea" + F.side], obs["Catchlights" + F.side]], F, FK.FACE["toe_in"])
        FK.look_keys([obs["Eye" + F.side], obs["Cornea" + F.side], obs["Catchlights" + F.side]], F)
        up, lo = FK.build_lids(F, M["skin"])
        obs[up.name] = up
        obs[lo.name] = lo
        obs["LidShadow" + F.side] = FK.build_lid_shadow(F, M["lid_shadow"])
        obs["Liner" + F.side] = FK.build_liner(F, M["liner"])
        obs["Lashes" + F.side] = FK.build_lashes(F, M["lash"])
        obs["LashLower" + F.side] = FK.build_lower_lash(F, M["lash_lower"])
    for o in FK.build_brows(frames, bvh, M["brow"]):
        obs[o.name] = o
    for k_ in list(obs):
        if k_.startswith("Cornea"):
            obs[k_].hide_render = True      # preview only (the export un-hides it): the shell washed the iris in Cycles
    obs["Teeth"] = FK.build_teeth(co_def, L, [M["teeth"], M["mouth_in"], M["tongue"]])
    # ---- back to the build's real size
    un = lambda P: piv + (np.asarray(P, np.float64) - piv) / g
    for o in obs.values():
        ks = o.data.shape_keys
        if ks:
            for kb in ks.key_blocks:
                a_ = np.zeros(len(o.data.vertices) * 3, np.float32)
                kb.data.foreach_get("co", a_)
                kb.data.foreach_set("co", un(a_.reshape(-1, 3)).astype(np.float32).reshape(-1))
        FK.set_co(o, un(FK.vco(o)))
    for F in frames:
        F.C = un(F.C)
        F.R = F.R / g
    for sd in L["eyes"]:
        L["eyes"][sd] = un(L["eyes"][sd])
    L["mouth"] = un(L["mouth"])
    L["jaw"] = un(L["jaw"])
    L["mouth_hw"] = L["mouth_hw"] / g
    L["scale"] = g
    L["canon"]["z_actual"] = [float(v) / g for v in L["canon"]["z_actual"]]
    L["canon"]["kx"] = float(L["canon"]["kx"] * g)
    print("NORM g", round(g, 3))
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
        if a.build.endswith("_m"):
            # masculine kit: the hair-kit cranium (back / sides of the skull) stays exactly the feminine kit's (masc_cranium.py)
            import subprocess
            subprocess.run(["/usr/local/bin/python3", os.path.join(HERE, "masc_cranium.py"), "--build", a.build], check=True)
    if a.render:
        # hide the body below the shoulders for speed
        eyez = L["eyes"]["Left"][2]
        c = (0.0, float(os.environ.get("CY", "-0.075")), eyez - 0.03)
        if os.environ.get("CLOSE") == "eye":
            c = tuple(L["eyes"]["Left"] + [float(os.environ.get("CX", "0.005")), 0, float(os.environ.get("CZ", "0"))])
        elif os.environ.get("CLOSE") == "mouth":
            c = tuple(L["mouth"] + [0, 0.02, 0.005])
        res = tuple(int(x) for x in os.environ.get("RES", "480x600").split("x"))
        names = {"front": 0, "34": 35, "profile": 90, "34r": -35, "back": 180, "backside": 140}
        views = [(names[v], v) for v in os.environ.get("VIEWS", "front,34,profile").split(",")]
        dist = float(os.environ.get("DIST", "0.85"))
        K.render_views(c, a.render, views=views, res=res, samples=int(os.environ.get("SAMPLES", "32")), dist=dist, lens=85)
    if a.expr_sheet:
        sets = [("rest", "smile:0.5"), ("smile", "smile:1"), ("blink", "blink:1,smile:0.4"), ("open", "open:1,smile:0.3"),
                ("O", "O:1"), ("E", "E:1,smile:0.4"), ("raise", "raise:1,smile:0.4"), ("furrow", "furrow:1"),
                ("surprised", "surprised:1"), ("sad", "sad:1"), ("wink", "wink:1,smile:0.5"), ("smirk", "smirk:1"),
                ("lookl", "look_l:1,smile:0.5"), ("lookr", "look_r:1,smile:0.5"), ("looku", "look_u:1,smile:0.5"), ("lookd", "look_d:1,smile:0.5")]
        eyez = L["eyes"]["Left"][2]
        c = (0.0, -0.1, eyez - 0.035)
        K.setup_render(tuple(int(x) for x in os.environ.get("XRES", "300x340").split("x")), int(os.environ.get("XSAMPLES", "16")))
        K.lights(c)
        K.camera_at(c, 12, 0.5, 85)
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
        h = len(paths) // 2
        K.stitch(paths[:h], "/tmp/eyekit_x_row1.png", label="rest (smile .5) | smile | blink | open | O | E | brows raise | brows furrow")
        K.stitch(paths[h:], "/tmp/eyekit_x_row2.png", label="surprised | sad | wink | smirk | look_l | look_r | look_u | look_d")
        from subprocess import run
        run(["/usr/local/bin/python3", "-c", "import sys;from PIL import Image;a=Image.open(sys.argv[1]);b=Image.open(sys.argv[2]);s=Image.new('RGB',(max(a.width,b.width),a.height+b.height),(240,230,214));s.paste(a,(0,0));s.paste(b,(0,a.height));s.save(sys.argv[3])", "/tmp/eyekit_x_row1.png", "/tmp/eyekit_x_row2.png", a.expr_sheet], check=True)
    print("done")
    sys.stdout.flush()
    os._exit(0)
