"""Build Hearthvale clips.

  source /home/claude/tools/bpyenv/bin/activate
  python tools/anim/build.py                       # bake every clip -> tools/anim/baked/<clip>.json
  python tools/anim/build.py axe_chop_2h --preview # bake one clip and render a contact sheet to /tmp/hvprev/<clip>.png
  options: --view front34|side|front|back34  --frames 8  --zoom 1.0  --views side,front
Then convert in Godot:  tools/godot.sh --headless -s res://tools/anim/make_library.gd
"""
import sys, os, json, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from hvanim.rig import Rig
from hvanim.engine import Engine, frames_to_json, baked_from_json
from hvanim import preview
from hvanim import clips as clipdefs

from hvanim.profiles import current as _profile
_P = _profile()["name"]
BAKED = os.environ.get("HV_BAKED") or os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                                   "baked" if _P == "kaykit" else "baked_" + _P)


def main(argv):
    names = [a for a in argv if not a.startswith("--")]
    opts = {a.split("=")[0][2:]: (a.split("=")[1] if "=" in a else True) for a in argv if a.startswith("--")}
    os.makedirs(BAKED, exist_ok=True)
    rig = Rig()
    eng = Engine(rig)
    lib = clipdefs.build_all(rig, eng)
    todo = names or list(lib.keys())
    for n in todo:
        if n not in lib:
            print("NO SUCH CLIP", n)
            continue
        clip = lib[n]
        t0 = time.time()
        if "nobake" in opts and os.path.exists(os.path.join(BAKED, n + ".json")):
            d = json.load(open(os.path.join(BAKED, n + ".json")))
            frames = baked_from_json(d)
        else:
            if n.startswith("emote_") or "nostable" in opts:
                frames = eng.bake(clip)
            else:
                from hvanim import stable          # Animation Polish: elbow-swivel continuity (no one-frame elbow flips)
                frames = stable.bake(eng, clip)
            d = frames_to_json(clip, frames, rig)
            if d.get("speed"):
                d["speed"] = d["speed"] * eng.remap.kf   # strides scale with leg length
            with open(os.path.join(BAKED, n + ".json"), "w") as f:
                json.dump(d, f, separators=(",", ":"))
        print("BAKED %s  %d frames  %.1fs" % (n, len(frames), time.time() - t0))
        if "preview" in opts:
            rig.attach_tool(clip.tool)
            preview.setup_scene()
            preview.add_props(clip.props)
            nf = int(opts.get("frames", 8))
            last = len(frames) - (2 if clip.loop else 1)
            if "at" in opts:
                idxs = [int(round(float(x) * last)) for x in opts["at"].split(",")]
            else:
                idxs = [int(round(i * last / (nf - 1))) for i in range(nf)]
            mark = set()
            if clip.impact is not None:
                imp = int(round(clip.impact * clip.length * 30))
                # swap the nearest sample for the impact frame
                j = min(range(len(idxs)), key=lambda k: abs(idxs[k] - imp))
                idxs[j] = imp
                mark.add(imp)
            os.makedirs("/tmp/hvprev", exist_ok=True)
            out = "/tmp/hvprev/%s%s.png" % (n, opts.get("suffix", ""))
            extra = opts["views"].split(",") if "views" in opts else None
            tgt = None
            if "target" in opts:
                tgt = tuple(float(x) for x in opts["target"].split(","))
            preview.render_frames(eng, frames, idxs, out, view=opts.get("view", "front34"), mark=mark,
                                  zoom=float(opts.get("zoom", 0.8)), target=tgt, extra_views=extra)
            print("PREVIEW", out, idxs)


if __name__ == "__main__":
    main(sys.argv[1:])
