"""Build hair-kit styles.  python tools/charart/hairkit/hk_build.py [build] [style ...]
-> assets/custom/characters/v2/kits/hair/[<build>/]<style>.glb and <style>_hat.glb  (+ cache/<build>_<style>.blend for renders)"""
import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import hk_core as K
import hk_styles as ST

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.environ.get("HK_CACHE", HERE + "/cache")
PREVIEW_COLORS = {"long_waves": (0.11, 0.04, 0.02), "long_curls": (0.24, 0.11, 0.05), "swept_undercut": (0.62, 0.62, 0.66),
                  "bob_fringe": (0.10, 0.055, 0.035), "braided_pigtails": (0.55, 0.20, 0.06), "messy_bun": (0.45, 0.13, 0.05),
                  "curly_crop": (0.06, 0.035, 0.025), "shoulder_straight": (0.72, 0.50, 0.22),
                  "tousled_crop": (0.30, 0.16, 0.07), "side_part": (0.12, 0.06, 0.03), "pixie": (0.42, 0.10, 0.05)}


def build(style, build="slim", seed=None):
    fn, label, long_ = ST.STYLES[style][:3]
    H = K.Head(build)
    import zlib
    rng = np.random.default_rng(seed if seed is not None else (zlib.crc32(style.encode()) % 9973))   # stable across runs
    spec = fn(H, rng)
    cap = K.build_cap(H, spec["cap"], off=spec.get("cap_off", 0.0045), relax=spec.get("cap_relax", 6))
    # The cap is simplified on its own (un-subdivide keeps its outline exactly) and joined AFTER the locks are decimated:
    # decimating them together ate the cap's hairline back into lobes, which showed as bald skin patches in game.
    m = cap.modifiers.new("unsub", "DECIMATE")
    m.decimate_type = "UNSUBDIV"
    m.iterations = 2
    K.apply_mods(cap)
    K.shade_smooth(cap)
    ao = K.ao_from_head(H, lo=spec.get("ao_lo", 0.70))
    K.bake_colors(cap, ao_head=ao, root=spec.get("root", 0.58), tone_amp=spec.get("tone_amp", 0.05))
    K.set_uvs(cap)
    cap_tris = K.tri_count([cap])
    print("cap tris", cap_tris)
    locks = K.build_locks(H, spec["locks"], seed=7, subdiv=1, K=spec.get("K", 8))
    parts = [locks] + [K.build_locks(H, x, seed=9, subdiv=1) for x in spec.get("extra", [])]
    hair = K.join(parts, "Locks") if len(parts) > 1 else locks
    hair.name = "Locks"
    K.bake_colors(hair, ao_head=ao, root=spec.get("root", 0.58), tone_amp=spec.get("tone_amp", 0.05))
    K.set_uvs(hair)
    K.decimate_to(hair, max(spec.get("budget", 22000) - cap_tris, 8000))
    hair = K.join([hair, cap], "Locks")
    hair.data.name = "Locks"
    # styles that cover the ears are pushed out over the kit ear (Pip's bob showed the ear through the fringe, AD r71)
    covers_ears = long_ or style in ("bob_fringe", "curly_crop")
    K.clear_head(H, hair, max_push=0.03 if covers_ears else 0.009)
    col = PREVIEW_COLORS.get(style, (0.3, 0.13, 0.06))
    K.assign(hair, K.hair_material(col))
    obs = [hair]
    if spec.get("ties"):
        ties = K.build_locks(H, spec["ties"], name="LocksTies", seed=3, subdiv=1)
        K.bake_colors(ties, mask=0.0, root=0.85, tone_amp=0.0)
        K.set_uvs(ties)
        K.decimate_to(ties, 1600)
        K.assign(ties, K.tie_material())
        obs.append(ties)
    for o in obs:
        K.skin_head(o, H.arm)
    sub = "" if build == "slim" else build + "/"
    K.export_glb(f"{K.KIT}/{sub}{style}.glb", H.arm, obs)
    tris = K.tri_count(obs)
    os.makedirs(CACHE, exist_ok=True)
    open(CACHE + "/.gdignore", "w").close()
    bpy.ops.wm.save_as_mainfile(filepath=f"{CACHE}/{build}_{style}.blend", compress=True)
    info = {"id": style, "label": label, "long": long_, "locks": len(spec["locks"]), "tris": tris,
            "file": f"{sub}{style}.glb", "hat_file": f"{sub}{style}_hat.glb"}
    # spring-bone variant for long hair (extra bones under Head; optional for Player)
    if long_:
        chains = K.add_spring(H, H.arm, obs, min_verts=40 if style == "messy_bun" else 400)
        K.export_glb(f"{K.KIT}/{sub}{style}_spring.glb", H.arm, obs)
        info["spring_file"] = f"{sub}{style}_spring.glb"
        info["spring_chains"] = chains
        info["spring_tuning"] = ST.SPRING_TUNING.get(style, {})
        info["spring_default"] = True
        K.remove_spring(H.arm)
        for o in obs:
            for vg in list(o.vertex_groups):
                o.vertex_groups.remove(vg)
            for m in list(o.modifiers):
                o.modifiers.remove(m)
            K.skin_head(o, H.arm)
    # hat-compatible variant
    for o in obs:
        K.squash_for_hat(H, o)
        if o.name.startswith("Locks"):
            K.clear_head(H, o, max_push=0.03 if covers_ears else 0.009)     # the press must not pull hair back onto the skin
    K.export_glb(f"{K.KIT}/{sub}{style}_hat.glb", H.arm, obs)
    bpy.ops.wm.save_as_mainfile(filepath=f"{CACHE}/{build}_{style}_hat.blend", compress=True)
    print(f"HAIRKIT {build} {style}: {len(spec['locks'])} locks, {tris} tris")
    import json
    os.makedirs(CACHE + "/meta", exist_ok=True)
    json.dump(info, open(f"{CACHE}/meta/{build}_{style}.json", "w"), indent=1)
    return tris


if __name__ == "__main__":
    args = sys.argv[1:]
    build_name = args.pop(0) if args and args[0] in ("slim", "sturdy", "soft", "elder", "child") else "slim"
    for st in args or list(ST.STYLES):
        build(st, build_name)
    K.finish()
