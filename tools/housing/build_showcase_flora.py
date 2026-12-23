"""Bug-house planter flora in Lookdev's approved flower-card language (AD r88: "use the approved flower cards, as in the border
bed") -> assets/custom/housing/showcase/bug_house_flora.glb
usage: source /home/claude/tools/bpyenv/bin/activate && python tools/housing/build_showcase_flora.py

Built with tools/envart (buildkit2.planting: leaf cards, clustered five-petal heads, trailing ivy cards) so it keeps Lookdev's
materials; housing_showcase.gd instances it on top of the bug house and runs Lookdev.apply on it (not HouseKit's swap).
Godot space of the bug house: planters at x = +-1.4, soil top y = 0.5, running along Z from -1.3 to +1.3; fronts face the path.
"""
import sys, os, math, random
ENVART = os.path.join(os.path.dirname(__file__), "..", "envart")
sys.path.insert(0, os.path.abspath(ENVART))
from envlib import *          # noqa
import buildkit2 as b2
from gen_plaza import A

PALETTES = (("petal_pink", "petal_yellow", "petal_white", "petal_purple"), ("petal_blue", "petal_white", "petal_pink", "petal_orange"))


def build():
    a = A("bug_house_flora", 880, ao=0.2)
    for side, sx in enumerate((-1.0, 1.0)):
        # Godot (x, y, z) -> Blender (x, -z, y): the planter runs along Blender Y; its front (local +y) faces the path (x = 0)
        M = Matrix.Translation(Vector((sx * 1.4, 0.0, 0.47))) @ Matrix.Rotation(math.radians(-90 if sx < 0 else 90), 4, "Z")
        for k in range(5):
            u = -1.0 + 0.5 * k
            Mk = M @ Matrix.Translation(Vector((u, 0.0, 0.0)))
            b2.planting(a, Mk, 0.5, -0.05, 0.0, seed=890 + side * 10 + k, petals=(PALETTES[side][k % 4],), depth=0.6)
    a.export("../housing/showcase")


if __name__ == "__main__":
    build()
