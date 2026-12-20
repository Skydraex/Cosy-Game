"""Build the Hearthvale texture library.

  python3 tools/materials/build.py                 # everything
  python3 tools/materials/build.py wood roof       # only these groups
  python3 tools/materials/build.py --only wood_honey,roof_slate
  python3 tools/materials/build.py --size 512 ...  # quick low-res iteration (written to /tmp/mat_preview)

Writes assets/textures/<group>/<name>_{albedo,normal,rough,ao,height}.png + <name>.tres and a flat
swatch sheet /tmp/mat_swatch_<group>.png (2x2 tiled crops, to check seams).
"""
import sys, os, time, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import texlib as T
from registry import REGISTRY
import tres

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures")


def swatch(paths, out, cols=6, cell=256):
    rows = (len(paths) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 20)), (40, 34, 30))
    dr = ImageDraw.Draw(sheet)
    for i, (name, p) in enumerate(paths):
        im = Image.open(p).convert("RGB").resize((cell // 2, cell // 2), Image.LANCZOS)
        t = Image.new("RGB", (cell, cell))
        for a in (0, 1):
            for b in (0, 1):
                t.paste(im, (a * cell // 2, b * cell // 2))
        x, y = (i % cols) * cell, (i // cols) * (cell + 20)
        sheet.paste(t, (x, y + 20))
        dr.text((x + 4, y + 4), name, fill=(255, 240, 210))
    sheet.save(out)


def main():
    args = sys.argv[1:]
    size = None
    only = None
    groups = []
    i = 0
    while i < len(args):
        if args[i] == "--size":
            size = int(args[i + 1]); i += 2
        elif args[i] == "--only":
            only = set(args[i + 1].split(",")); i += 2
        else:
            groups.append(args[i]); i += 1
    out_root = TEX if size is None else "/tmp/mat_preview"
    done = []
    for name, spec in REGISTRY.items():
        if groups and spec["group"] not in groups:
            continue
        if only and name not in only:
            continue
        t0 = time.time()
        kw = dict(spec.get("kw", {}))
        n = size or spec.get("n", 1024)
        res = spec["fn"](n=n, **kw)
        if spec.get("post") == "neutral":
            res["albedo"] = T.neutral(res["albedo"], sat=0.3, mean=0.78)
        elif spec.get("post") == "grey":
            res["albedo"] = T.neutral(res["albedo"], sat=0.08, mean=0.75)
        elif spec.get("post") == "neutral_soft":
            res["albedo"] = T.neutral(res["albedo"], sat=0.45, mean=0.82) * np.array([1.0, 0.975, 0.93], np.float32)
        d = os.path.join(out_root, name)
        T.save_set(d, name, res["albedo"], res["height"], res.get("nstr", 4.0) * n / 1024.0,
                   rough=res.get("rough"), ao=res.get("ao"), extra=res.get("extra"),
                   size=spec.get("save_size"), normal=res.get("normal"))
        meta = {"tile_m": spec["m"], "size": n, "group": spec["group"], "tint_ready": spec["tint"],
                "notes": spec["notes"], "source": "procedural (tools/materials), Hearthvale original"}
        if res.get("strips"):
            spec = dict(spec, strips=res["strips"])
        if res.get("alpha") is not None:
            from PIL import Image as _I
            rgba = np.dstack([T.to8(np.clip(res["albedo"], 35 / 255, 235 / 255)), T.to8(res["alpha"])])
            _I.fromarray(rgba, "RGBA").save(os.path.join(d, f"{name}_albedo.png"), optimize=True)
            _I.fromarray(T.to8(res["alpha"])).save(os.path.join(d, f"{name}_alpha.png"), optimize=True)
        if spec.get("strips"):
            meta["strips"] = spec["strips"]
            meta["tile_m"] = [spec["m"], spec["m"]]
        with open(os.path.join(d, f"{name}.json"), "w") as f:
            json.dump(meta, f, indent=1)
        if size is None:
            tres.write_tres(d, name, spec)
        done.append((spec["group"], name, os.path.join(d, f"{name}_albedo.png")))
        print(f"{name}: {time.time() - t0:.1f}s", flush=True)
    for g in sorted(set(x[0] for x in done)):
        swatch([(nm, p) for gg, nm, p in done if gg == g], f"/tmp/mat_swatch_{g}.png")
        print("swatch", f"/tmp/mat_swatch_{g}.png")


if __name__ == "__main__":
    main()
