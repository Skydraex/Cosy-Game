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


def tuft(a, M, length, depth, seed, petals, scale=1.0):
    """buildkit2.planting without the trailing ivy (inside a glass case it would hang through the soil): leaf cards in three
    tones and one-colour clusters of five-petal heads, everything scaled for a small case."""
    rnd = random.Random(seed)
    n = max(3, int(length / (0.12 * scale)))
    for i in range(n):
        x = -length / 2 + length * (i + 0.5) / n
        for _ in range(2):
            d = Vector((rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.6), 1.0)).normalized()
            tone = rnd.choice((0.7, 0.85, 1.0))
            p = Vector((x + rnd.uniform(-0.03, 0.03), rnd.uniform(-depth / 2, depth / 2), rnd.uniform(0.02, 0.08) * scale))
            b2.put(a, b2._card(p, d, rnd.uniform(0.18, 0.26) * scale, rnd, (2, 1)), "leafcard", M.copy(), sharp=None)
            a.parts["Body"][-1] = (a.parts["Body"][-1][0], "leafcard", (tone, tone, tone * 0.92))
    for c, col in enumerate(petals):
        cx = -length / 2 + length * (c + 0.5) / len(petals)
        for _ in range(rnd.randint(3, 5)):
            pb, cc, _s = flower((cx + rnd.uniform(-0.06, 0.06), rnd.uniform(-depth / 3, depth / 3), (0.1 + rnd.uniform(0, 0.08)) * scale),
                                size=0.08 * scale, petals=5, tilt=(rnd.uniform(-35, 0), rnd.uniform(-20, 20), rnd.uniform(0, 70)))
            b2.put(a, pb, col, M.copy(), sharp=None)
            b2.put(a, cc, "flower_center", M.copy(), sharp=None)


def build_terrarium():
    """terrarium_small: back bed of leaf cards with pink / yellow / lilac / white heads; front left and right low tufts.
    Soil top ~0.78 m (Godot y) -> Blender z; the case is 0.56 x 0.4, front +Z (Blender -Y)."""
    a = A("terrarium_small_flora", 881, ao=0.2)
    R180 = Matrix.Rotation(math.pi, 4, "Z")
    tuft(a, Matrix.Translation(Vector((0.0, 0.09, 0.765))) @ R180, 0.42, 0.12, 901, ("petal_pink", "petal_yellow", "petal_purple"), 0.62)
    for sx, col in ((-1, "petal_white"), (1, "petal_pink")):
        tuft(a, Matrix.Translation(Vector((sx * 0.17, -0.08, 0.77))) @ R180, 0.12, 0.08, 905 + sx, (col,), 0.5)
    a.export("../housing/showcase")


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
    want = sys.argv[1:] or ["bug_house", "terrarium_small"]
    if "bug_house" in want:
        build()
    if "terrarium_small" in want:
        build_terrarium()
