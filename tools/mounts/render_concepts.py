"""Concept renders for the mount pitch. Usage (bpy venv):
  python tools/mounts/render_concepts.py hero <mount> [out.png]
  python tools/mounts/render_concepts.py turn <mount> <outdir>      (6 views, no rider)
  python tools/mounts/render_concepts.py lineup <out.png>
  python tools/mounts/render_concepts.py gait <mount> <walk|trot|bound|waddle> <outdir> [frames]
Low samples on purpose (2 CPUs, no GPU)."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Matrix
import mount_lib as L
import mounts as M
if os.environ.get('MV') == '2':
    import mounts_v2 as M

OUTFITS = [("top/sweater", "bottom/trousers", "shoes/boots", "hair/ponytail"),
           ("top/vest_shirt", "bottom/work_trousers", "shoes/ankle_boots", "hair/tousled")]


def place_mount(key, at=(0, 0, 0), yaw=0.0, prefix=""):
    c, info = M.ALL[key]()
    objs = c.build_dict(prefix)
    objs["_root"].location = at
    objs["_root"].rotation_euler = (0, 0, math.radians(yaw))
    return objs, info


def add_rider(objs, seat, pose, outfit=0, body="body/slim"):
    root, arms = L.load_player(OUTFITS[outfit], body=body, tint=outfit)
    L.pose(arms, pose)
    hz = L.hips_height(arms)
    root.parent = objs["Body"]
    root.matrix_parent_inverse = Matrix.Identity(4)
    root.rotation_euler = (0, 0, math.pi)
    # Body node origin is at the mount root (pivot 0,0,0) so seat coords are body-local
    root.location = (seat.x, seat.y + 0.02, seat.z - hz + float(os.environ.get('SEAT_DZ', '0.03')))
    return root


def riders(objs, info):
    if "seats" in info:
        add_rider(objs, info["seats"][0], "drive", 1, "body/slim_m")
        add_rider(objs, info["seats"][1], "wave", 0)
    else:
        add_rider(objs, info["seat"], info["pose"], 0)


FRAMING = {   # target height, distance
    "bramblehoof": (1.3, 6.2), "hearthox": (1.2, 9.5), "cloudfleece": (1.15, 5.6), "settwick": (0.9, 5.6)}


def hero(key, out):
    L.scene(res=(900, 600), samples=24)
    objs, info = place_mount(key)
    riders(objs, info)
    tz, d = FRAMING[key]
    cy = -0.9 if key == "hearthox" else 0.0
    a = math.radians(-50)
    L.camera((math.cos(a) * d * -1 * -1, math.sin(a) * d + cy, tz + 0.9), (0, cy, tz), lens=45)
    cam = bpy.context.scene.camera
    cam.location = (d * math.sin(math.radians(55)), d * math.cos(math.radians(55)) + cy, tz + 0.9)
    L.camera(cam.location, (0, cy, tz), lens=45)
    L.render(out)


def turn(key, outdir, n=6):
    L.scene(res=(480, 400), samples=16)
    objs, info = place_mount(key)
    tz, d = FRAMING[key]
    cy = -0.9 if key == "hearthox" else 0.0
    for i in range(n):
        a = math.radians(i * 360 / n + 90)
        L.camera((d * math.cos(a), d * math.sin(a) + cy, tz + 0.7), (0, cy, tz), lens=45)
        L.render(os.path.join(outdir, f"{key}_turn_{i}.png"))


def lineup(out):
    L.scene(res=(1600, 640), samples=20)
    # player standing, then each mount side-on (facing +X so we see profiles), spaced along X
    root, arms = L.load_player(OUTFITS[0])
    L.pose(arms, "stand")
    root.location = (-1.3, 0, 0)
    xs = {"settwick": 1.2, "cloudfleece": 3.6, "bramblehoof": 6.4, "hearthox": 11.2}
    for k, x in xs.items():
        objs, info = place_mount(k, at=(x, 0, 0), yaw=-90, prefix=k[:3] + "_")
    # height rails every 0.5 m (thin bars behind)
    mat = bpy.data.materials.new("rail")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.95, 0.92, 0.85, 1)
    for k in range(1, 6):
        z = k * 0.5
        bpy.ops.mesh.primitive_cylinder_add(radius=0.008 if k % 2 else 0.014, depth=18, location=(6.5, 2.2, z), rotation=(0, math.pi / 2, 0))
        bpy.context.active_object.data.materials.append(mat)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.02, depth=1.86, location=(-1.9, 0, 0.93))
    bpy.context.active_object.data.materials.append(mat)
    L.camera((6.0, -40, 1.4), (6.0, 0, 1.1), ortho=17.5)
    L.render(out)


# ------------------------------------------------------------------ gait test (procedural keyframes on the leg nodes)
GAITS = {
    # phase per leg (FL, FR, BL, BR), swing amplitude (deg) up / knee bend, body bob (m), cycles per sec
    "walk": ((0.25, 0.75, 0.0, 0.5), 18, 38, 0.025, 1),
    "trot": ((0.0, 0.5, 0.5, 0.0), 26, 55, 0.05, 2),
    "bound": ((0.0, 0.1, 0.5, 0.6), 30, 50, 0.09, 1),
    "waddle": ((0.0, 0.5, 0.5, 0.0), 22, 40, 0.02, 2),
}


def gait_pose(objs, key, gait, t):
    phases, amp, kamp, bob, bobs = GAITS[gait]
    for (nm, ph) in zip(("LegFL", "LegFR", "LegBL", "LegBR"), phases):
        up, lo = objs.get(nm + "_up"), objs.get(nm + "_lo")
        if up is None:
            continue
        p = 2 * math.pi * (t + ph)
        swing = math.sin(p)                      # +: leg forward
        lift = max(0.0, math.cos(p))             # swing phase (moving forward) -> knee bends
        back = nm.startswith("LegB")
        up.rotation_euler = (math.radians(-amp * swing * (1.0 if not back else 0.9)), 0, 0)
        lo.rotation_euler = (math.radians((-kamp if back else kamp) * lift * (1 if not back else -1) * (1 if back else 1)), 0, 0)
        if not back:
            lo.rotation_euler = (math.radians(kamp * lift), 0, 0)
        else:
            lo.rotation_euler = (math.radians(-kamp * 0.7 * lift), 0, 0)
    body = objs["Body"]
    body.location = (0, 0, bob * math.cos(2 * math.pi * t * bobs) ** 2 - bob * 0.5)
    roll = 0.0
    if gait == "waddle":
        roll = 5.0 * math.sin(2 * math.pi * t)
    pitch = 0.0
    if gait == "bound":
        pitch = 6.0 * math.sin(2 * math.pi * t)
    body.rotation_euler = (math.radians(pitch), math.radians(roll), 0)
    for hn in ("Neck", "Head"):
        if hn in objs and objs[hn].parent is body:
            objs[hn].rotation_euler = (math.radians(4 * math.sin(2 * math.pi * t * bobs + 0.6)), 0, 0)
            break
    if "Tail" in objs:
        objs["Tail"].rotation_euler = (math.radians(6 * math.sin(2 * math.pi * t * bobs)), 0, math.radians(8 * math.sin(2 * math.pi * t)))
    for w in ("WheelL", "WheelR"):
        if w in objs:
            objs[w].rotation_euler = (-t * 2 * math.pi * 0.6, 0, 0)


def gait(key, g, outdir, frames=12, rider=True):
    L.scene(res=(560, 400), samples=12)
    objs, info = place_mount(key)
    if rider:
        riders(objs, info)
    tz, d = FRAMING[key]
    cy = -0.9 if key == "hearthox" else 0.0
    L.camera((d * 0.98, -d * 0.2 + cy, tz + 0.35), (0, cy, tz - 0.1), lens=42)
    for f in range(frames):
        gait_pose(objs, key, g, f / frames)
        bpy.context.view_layer.update()
        L.render(os.path.join(outdir, f"{key}_{g}_{f:02d}.png"))


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if a[0] == "hero":
        hero(a[1], a[2] if len(a) > 2 else f"/tmp/mountr/{a[1]}_hero.png")
    elif a[0] == "turn":
        turn(a[1], a[2])
    elif a[0] == "lineup":
        lineup(a[1])
    elif a[0] == "gait":
        gait(a[1], a[2], a[3], int(a[4]) if len(a) > 4 else 12)
