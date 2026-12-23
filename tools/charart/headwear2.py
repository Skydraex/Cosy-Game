"""v2 hats / glasses / beard fitted to the humanoid heads (v1 generators run in old head space, mapped back).
Run: python tools/charart/headwear2.py [build] [id ...]
"""
import sys
import os
import json
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import cc
import sdf as S
import hair as H
import headwear as HW
import fit2
import hair2

OUT2 = cc.OUT + "/v2"
FAB = {"straw_hat": "linen", "beret": "felt", "beanie": "knit", "witch_hat": "felt", "flower_crown": None, "bandana": "linen",
       "cap": "felt", "bear_hat": "felt", "rain_hat": "leather"}


def glasses(h, arm):
    L = fit2.landmarks(arm)
    b = arm.data.bones
    eyes = [np.array(b["LeftEye"].head_local), np.array(b["RightEye"].head_local)]
    h.lo = np.array([-0.2, eyes[0][1] - 0.15, eyes[0][2] - 0.1], np.float32)
    h.hi = np.array([0.2, eyes[0][1] + 0.18, eyes[0][2] + 0.1], np.float32)
    y = eyes[0][1] - 0.035
    R = 0.032
    for e in eyes:
        c = (e[0], y, e[2])
        h.layer("primary", lambda P, c=c: S.torus(P, c, R, 0.0045, "y"))
        sx = np.sign(e[0])
        arm_pts = np.array([(e[0] + sx * R, y + 0.004, e[2] + 0.006), (sx * 0.085, y + 0.03, e[2] + 0.012),
                            (sx * 0.088, y + 0.12, e[2] - 0.004)], np.float32)
        h.layer("primary", lambda P, a=arm_pts: HW._chain(P, a, 0.004))
    h.layer("primary", lambda P: S.capsule(P, (eyes[1][0] + R * 0.9, y - 0.003, eyes[0][2] + 0.006),
                                         (eyes[0][0] - R * 0.9, y - 0.003, eyes[0][2] + 0.006), 0.0045))
    h.target = 2500
    # built in the real head's space: the v1 cull ("inside the OLD head envelope") would delete it wherever the old head
    # happens to overlap this build's eyes (elder: every face was culled, an empty file)
    h.cull_inside = False
    return dict(label="Round Glasses", colours={"primary": "Frames"})


def kit_head(bname, body):
    """The Eye & Face kit head of this build (kits/face/face_<b>.glb, the head the game shows) as world points +
    normals, with the cached body below the kit's neck so the field under the chin is closed. Plus its sockets."""
    from meshsdf import MeshSDF
    kd = f"{cc.ROOT}/assets/custom/characters/v2/kits/face"
    sock = json.load(open(f"{kd}/sockets_{bname}.json"))
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{kd}/face_{bname}.glb")
    new = [o for o in bpy.data.objects if o not in before]
    hk = next(o for o in new if o.type == "MESH" and o.name.startswith("HeadKit"))
    me = hk.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    mw = hk.matrix_world
    co = np.array([mw @ v.co for v in me.vertices], np.float64)
    nn = np.array([(mw.to_3x3() @ v.normal).normalized() for v in me.vertices], np.float64)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    bco, bnn = cc.vcoords(body), cc.vnormals(body)
    low = bco[:, 2] < co[:, 2].min() + 0.01
    return MeshSDF(np.concatenate([co, bco[low]]), np.concatenate([nn, bnn[low]])), sock, co


def beard(h, arm, bname, kit):
    """Beard fitted to the kit face (AD r82): a feathered shell that hugs jaw, chin and cheeks (its edge thins out onto
    the skin, no plate rim), a moustache shell over the upper lip, and soft clumps under the chin - small hair-kit-like
    locks on the younger builds, the approved white 'cloud' volume on elders. Nothing behind the cheek (no stray fleck)."""
    sdf, sock, kco = kit
    mo = np.array(sock["mouth_line"], np.float32)
    eye = np.array(sock["eye_centres"]["Left"], np.float32)
    zc = dict(zip(sock["canon"]["z_canon"], sock["canon"]["z_actual"]))
    chin_z = float(eye[2] + zc[-0.128])
    nose_z = float(eye[2] + zc[-0.052])
    mhw = float(sock["mouth_half_width"])
    front = kco[(np.abs(kco[:, 0]) < 0.006) & (np.abs(kco[:, 2] - chin_z) < 0.006)]
    chin_y = float(front[:, 1].min()) if len(front) else float(mo[1]) + 0.01
    cheek_back = float(eye[1]) + 0.045                # well in front of the ear
    cloud = bname.startswith("elder")
    h.lo = np.array([-0.15, mo[1] - 0.08, chin_z - (0.16 if cloud else 0.1)], np.float32)
    h.hi = np.array([0.15, cheek_back + 0.03, eye[2] + 0.0], np.float32)
    rng = np.random.RandomState(9)

    def region(P):
        """< 0 inside the beard area of the face/jaw."""
        x = np.abs(P[..., 0])
        t = np.clip((x - 0.6 * mhw) / (1.5 * mhw), 0, 1)
        line = (mo[2] - 0.011) + ((eye[2] - 0.062) - (mo[2] - 0.011)) * (t * t * (3 - 2 * t))
        m = P[..., 2] - line                                        # below the lip / cheek line
        m = np.maximum(m, P[..., 1] - cheek_back + 0.6 * np.maximum(0, P[..., 2] - (mo[2] - 0.01)))  # sideburn slopes forward
        m = np.maximum(m, (chin_z - 0.05) - P[..., 2])               # under-jaw limit
        m = np.maximum(m, P[..., 1] - (chin_y + 0.085) + 0.6 * np.maximum(0, (chin_z + 0.01) - P[..., 2]))  # throat
        return m

    def shell(P):
        m = region(P)
        inside = np.clip(-m / 0.03, 0, 1)
        th = 0.0015 + (0.013 if not cloud else 0.013) * inside * inside * (3 - 2 * inside)   # feathered edge
        # clumped relief like the hair kit: soft vertical locks (wavy in x) plus a little lumpy noise
        lock = np.sin(P[..., 0] * 210.0 + 40.0 * P[..., 2] * P[..., 0] + 3.0 * S.noise3(P, 40.0, 5))
        th = th + (0.0026 * lock + 0.002 * S.noise3(P, 90.0, 3)) * inside
        return S.smax(sdf(P) - th, m, 0.002)

    lip_y = float(kco[(np.abs(kco[:, 0]) < 0.004) & (np.abs(kco[:, 2] - (mo[2] + 0.008)) < 0.004)][:, 1].min())

    def moustache(P):
        # two soft tapered locks from under the nose, out over the upper lip, drooping at the mouth corners
        d = None
        for sx in (1, -1):
            a = (sx * 0.003, lip_y - 0.004, mo[2] + 0.013)
            b = (sx * (mhw * 0.75), lip_y + 0.006, mo[2] + 0.006)
            c = (sx * (mhw + 0.006), lip_y + 0.014, mo[2] - 0.010)
            x = S.smin(S.round_cone(P, a, b, 0.0085, 0.0065), S.round_cone(P, b, c, 0.0065, 0.004), 0.004)
            d = x if d is None else S.smin(d, x, 0.004)
        return d

    prims = []                                      # drawn once: build_mesh evaluates the field twice
    if cloud:
        for i in range(18):
            a = rng.uniform(-1, 1)
            c = np.array([a * 0.055, chin_y + 0.03 * abs(a) + 0.03, chin_z - rng.uniform(-0.01, 0.05)], np.float32)
            prims.append(("s", c, rng.uniform(0.026, 0.036)))
        for i, (dz, r) in enumerate(((0.065, 0.032), (0.088, 0.026))):
            prims.append(("s", np.array([0.006 * (-1) ** i, chin_y + 0.035, chin_z - dz], np.float32), r))
    else:
        for i in range(13):                         # locks along the jaw underside, ear-front to chin
            a = (i / 12.0) * 2 - 1
            c = np.array([a * 0.058, chin_y + 0.012 + 0.05 * a * a, chin_z - 0.006 + 0.03 * a * a], np.float32)
            tip = c + np.array([a * 0.006, 0.004, -rng.uniform(0.022, 0.034)], np.float32)
            prims.append(("c", c, tip, rng.uniform(0.014, 0.017), 0.006))
    k_cl = 0.01 if cloud else 0.006
    if not cloud:
        # AD r84: the short beard read as a flat cutout. Locks over the whole beard area give it volume and clumps,
        # and their tips break the outline into soft tufts (hair-kit style) instead of a hard painted edge.
        head_c = np.array([0.0, float(eye[1]) + 0.07, 0.0])
        cand = kco[(region(kco) < -0.004) & (kco[:, 2] > chin_z - 0.045)]
        if len(cand):
            pick = cand[rng.choice(len(cand), size=min(70, len(cand)), replace=False)]
            for p_ in pick:
                n_ = np.array([p_[0] - head_c[0], p_[1] - head_c[1], 0.0])
                n_ = n_ / (np.linalg.norm(n_) + 1e-9)
                base = p_ + n_ * 0.006
                ln = rng.uniform(0.02, 0.034)
                tip = base + n_ * 0.006 + np.array([0.0, 0.0, -ln]) + np.array([p_[0] * 0.08, 0.0, 0.0])
                prims.append(("c", base.astype(np.float32), tip.astype(np.float32), rng.uniform(0.008, 0.011), 0.0035))

    def clumps(P):
        d = None
        for pr in prims:
            x = S.sphere(P, pr[1], pr[2]) if pr[0] == "s" else S.round_cone(P, *pr[1:])
            d = x if d is None else S.smin(d, x, k_cl)
        return d

    h.layer("hair", lambda P: S.smin(S.smin(shell(P), moustache(P), 0.003), clumps(P), 0.008))
    h.cull_inside = False
    h.target = 6000
    return dict(label="Bushy Beard", colours={"hair": "Beard (hair colour)"}, keeps_hair_top=True)


def drop_islands(ob, keep=0.04):
    """Delete loose bits under `keep` of the vertices (the marching-cubes speck that read as a dark fleck)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    seen = set()
    parts = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            u = stack.pop()
            comp.append(u)
            for e in u.link_edges:
                w = e.other_vert(u)
                if w.index not in seen:
                    seen.add(w.index)
                    stack.append(w)
        parts.append(comp)
    n = len(bm.verts)
    kill = [v for p in parts if len(p) < keep * n for v in p]
    if kill:
        bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    return len(kill)


def build(pid, bname):
    arm, body, hm = hair2.setup(bname)
    S.Grid.chain = hair2._orig_chain       # hats keep the v1 blending
    H.cap = hair2._orig_cap
    kit = kit_head(bname, body) if pid == "beard" else None
    bpy.data.objects.remove(body, do_unlink=True)
    h = HW.Hat()
    folder = "acc" if pid in ("glasses", "beard") else "hat"
    if pid == "glasses":
        meta = glasses(h, arm)
        ob = h.build_mesh("Glasses", voxel=0.0018)
    elif pid == "beard":
        meta = beard(h, arm, bname, kit)
        ob = h.build_mesh("Beard", voxel=0.0022)
        print("beard: dropped", drop_islands(ob), "island verts")
    else:
        fn = HW.HATS[pid]
        meta = fn(h)
        ob = h.build_mesh("Hat" if folder == "hat" else "Beard", voxel=0.0045)
        hm.map_object(ob)
    cc.rigid(ob, arm, "Head")
    path = f"{OUT2}/{folder}/{pid}.glb" if bname == "slim" else f"{OUT2}/{folder}/{bname}/{pid}.glb"
    cc.export_glb(path, arm, [ob])
    meta.update(slot=folder, id=pid, tris=cc.mesh_stats([ob]), materials=sorted({m.name for m in ob.data.materials}))
    meta.setdefault("hides", [])
    if folder == "hat" and not meta.get("keeps_hair_top"):
        meta["hides"].append("HairTop")
    if FAB.get(pid):
        meta["fabric"] = {"primary": FAB[pid], "secondary": FAB[pid]}
    if pid == "beard":
        meta["fabric"] = {"hair": "hair"}
    os.makedirs(f"{cc.ROOT}/tools/charart/cache/meta2", exist_ok=True)
    json.dump(meta, open(f"{cc.ROOT}/tools/charart/cache/meta2/{folder}_{pid}.json", "w"), indent=1)
    print("v2 head", folder, pid, bname, meta["tris"])


if __name__ == "__main__":
    args = sys.argv[1:]
    bname = args.pop(0) if args and args[0] in ("slim", "sturdy", "elder", "child", "soft", "slim_m", "sturdy_m", "elder_m") else "slim"
    for pid in args or (list(HW.HATS) + ["glasses", "beard"]):
        build(pid, bname)
    cc.finish()
