"""DESIGN v4 roll-out: swap the v1 building components for the high-detail v2 kit in every generator module, so
all buildings get tile roofs, plank doors with voussoirs, framed windows, planked flower boxes, stone chimneys and
stone-block plinths without rewriting each building. Used by `gen_buildings.py --v2`."""
import sys
import buildkit as bk
import buildkit2 as b2
from envlib import Matrix, Vector

_orig_roof = bk.roof
_orig_plinth = bk.stone_plinth


def door(a, side, w, d, u, dw=1.6, dh=3.0, mat="door_green", frame="stone_warm", z=0.0, step=True, lamp=True, seed=0):
    b2.plank_door(a, side, w, d, u, dw=dw, dh=dh, mat=mat, frame_mat="stone_block", z=z, seed=seed, step=step, lamp=lamp)


def window_arch(a, side, w, d, u, z, ww=1.0, hh=1.4, shutters="door_green", flowers=True, frame="wood_dark", seed=0):
    b2.framed_window(a, side, w, d, u, z, ww=ww, hh=hh, arched=True, shutters=shutters, flowers=flowers,
                     frame="wood_honey" if frame == "wood_dark" else frame, seed=seed)


def chimney(a, x, y, z0, top, mat="stone_warm", lean=0.02, w=0.9, seed=0):
    b2.stone_course_chimney(a, x, y, z0, top, w=w, d=w * 0.9, mat="brick" if mat == "brick" else "stone_block",
                            mortar="fieldstone", seed=seed, lean=min(lean, 0.02) * 0.6)


def roof(a, w, d, z, h, mat, overhang=0.6, style="shingle", axis="x", seed=0, ridge_mat=None, **kw):
    if style == "thatch":
        return _orig_roof(a, w, d, z, h, mat, overhang=overhang, style=style, axis=axis, seed=seed, ridge_mat=ridge_mat, **kw)
    kw = {k: v for k, v in kw.items() if k in ("sag", "bow", "kick", "flare")}
    b2.tile_roof(a, w, d, z, h, mat, overhang=overhang, seed=seed, axis=axis, ridge_mat=mat, **kw)
    # timber wall plate + soffit board along both eaves: closes the pale gap between wall top and roof (AD: "white band")
    for side in (("front", "back") if axis == "x" else ("right", "left")):
        L = w if axis == "x" else d
        bk.put(a, bk.rbox(L + 0.24, 0.3, 0.5, bev=0.05, loc=(0, 0.04, 0.16)), "timber", bk.wall_mat(side, w, d, 0, 0.0, z))
        bk.put(a, bk.rbox(L + 0.5, overhang + 0.1, 0.07, bev=0.02, loc=(0, overhang * 0.5, 0.36)), "wood_dark", bk.wall_mat(side, w, d, 0, 0.0, z))
    return []


def flower_box(a, M, length, seed=0, petals=("petal_pink", "petal_yellow", "petal_white", "petal_red")):
    b2.planter_box(a, M @ Matrix.Translation(Vector((0, -0.04, -0.06))), length, seed)


def gable_timbers(a, w, d, z, h, mat="timber", axis="x"):
    # posts either side of a centred loft window + collar beam, instead of a king post through the window
    ends = ("right", "left") if axis == "x" else ("front", "back")
    span = d if axis == "x" else w
    for side in ends:
        M = bk.wall_mat(side, w, d, 0, 0.03, z)
        px = 0.85
        for sgn in (-1, 1):
            top = h * (1 - px / (span / 2)) - 0.1
            if top > 0.3:
                bk.put(a, bk.rbox(0.2, 0.2, top, bev=0.05, loc=(sgn * px, 0, top / 2)), mat, M.copy())
        cz = min(h * 0.72, 2.2)
        half = (span / 2) * (1 - cz / h) - 0.05
        if half > 0.2:
            bk.put(a, bk.rbox(2 * half, 0.2, 0.2, bev=0.05, loc=(0, 0, cz)), mat, M.copy())


def stone_plinth(a, w, d, h=0.65, mat="cobble", seed=0, rows=2, cobble=0.36, out=0.12):
    _orig_plinth(a, w, d, h, "stone_block" if mat in ("cobble", "stone", "stone_warm", "stone_dark") else mat, seed, rows, cobble, out)


PATCH = {"door": door, "window_arch": window_arch, "chimney": chimney, "roof": roof, "flower_box": flower_box,
         "gable_timbers": gable_timbers, "stone_plinth": stone_plinth}


def apply():
    for modname in ("buildkit", "gen_buildings", "gen_buildings2", "__main__"):
        m = sys.modules.get(modname)
        if m is None:
            continue
        for k, f in PATCH.items():
            if hasattr(m, k):
                setattr(m, k, f)


def _lean_export_wrapper():
    import envlib, math, random
    orig = envlib.Asset.export
    if getattr(orig, "_v2", False):
        return

    def export(self, subdir, fname=None):
        if subdir == "buildings" and self.name not in ("bridge", "well", "lamp_post", "notice_board", "market_stall", "wardrobe_booth"):
            rnd = random.Random(self.name)
            tx = math.tan(math.radians(rnd.uniform(-1.4, 1.4)))
            ty = math.tan(math.radians(rnd.uniform(-1.0, 1.0)))
            for plist in self.parts.values():
                for bm, _, _ in plist:
                    for v in bm.verts:
                        h = max(0.0, v.co.z - 0.6)
                        v.co.x += tx * h
                        v.co.y += ty * h
        return orig(self, subdir, fname)
    export._v2 = True
    envlib.Asset.export = export


_apply_components = apply


def apply():
    _apply_components()
    _lean_export_wrapper()
