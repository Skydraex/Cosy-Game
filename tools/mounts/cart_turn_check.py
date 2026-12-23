import math, itertools
# Hearthox & Willow Cart footprint (from tools/mounts/mounts_v2.py): ox centre at 0, nose +1.55, rump -1.25, half width 0.55,
# yoke half width 0.78 at +0.84; hitch at the yoke (+0.84); cart axle 3.44 m behind the hitch; cart box from axle-0.85 to axle+1.15,
# half width 1.08 (wheel rims). Total length nose->tailboard 5.6 m.
L = 3.44
def rect(cx, cy, h, back, front, hw):
    ux, uy = math.cos(h), math.sin(h); vx, vy = -uy, ux
    pts = []
    for a in (back, (back+front)/2, front):
        for b in (-hw, 0, hw):
            pts.append((cx + ux*a + vx*b, cy + uy*a + vy*b))
    return pts
def run(w, ex, ey, R, Y0=30.0):
    # path: north along x=ex, right turn radius R, east along y=Y0+ey
    ys = Y0 + ey - R
    path = []
    for i in range(400): path.append((ex, ys - 20 + i*0.05, math.pi/2))
    for i in range(200):
        a = math.pi - i/199*math.pi/2  # angle from arc centre
        cx, cy = ex + R, ys
        path.append((cx + R*math.cos(a), cy + R*math.sin(a), a - math.pi/2))
    for i in range(500): path.append((ex + R + i*0.05, Y0 + ey, 0.0))
    # trailer
    hx, hy = path[0][0] + 0.84*math.cos(path[0][2]), path[0][1] + 0.84*math.sin(path[0][2])
    axx, axy = hx, hy - L
    def inside(p):
        x, y = p
        inA = (-w/2 <= x <= w/2) and y <= Y0 + w/2
        inB = (Y0 - w/2 <= y <= Y0 + w/2) and x >= -w/2
        return inA or inB
    for (x, y, h) in path:
        hx, hy = x + 0.84*math.cos(h), y + 0.84*math.sin(h)
        dx, dy = hx - axx, hy - axy; d = math.hypot(dx, dy)
        axx, axy = hx - dx/d*L, hy - dy/d*L
        ch = math.atan2(dy, dx)
        for p in rect(x, y, h, -1.25, 1.55, 0.55) + rect(hx, hy, h, -0.1, 0.1, 0.78) + rect(axx, axy, ch, -0.85, 1.15, 1.08):
            if not inside(p): return False
    return True
for w in [3.8, 4.2, 4.5, 4.8, 6.0, 9.0, 12.0]:
    ok = None
    for R in [4.5, 5.0, 5.5, 6.0, 7.0, 8.0]:
        for ex in [-w/2+1.2 + k*0.25 for k in range(int((w-2.4)/0.25)+1)]:
            for ey in [-w/2+1.2 + k*0.25 for k in range(int((w-2.4)/0.25)+1)]:
                if run(w, ex, ey, R): ok = (R, round(ex,2), round(ey,2)); break
            if ok: break
        if ok: break
    print(f"street width {w:4.1f} m: 90-degree corner {'OK' if ok else 'NO'} {ok or ''}")
