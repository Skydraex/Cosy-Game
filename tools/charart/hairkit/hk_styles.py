"""Hearthvale hair kit: style recipes (original designs). Each style(H, rng) -> dict(locks=[Lock], cap=mask_fn, ties=[...])."""
import math
import numpy as np
from hk_core import Lock

PI = math.pi
Z = np.array([0.0, 0.0, 1.0])


def nrm(v):
    return v / (np.linalg.norm(v) + 1e-12)


def ease(s):
    return s * s * (3 - 2 * s)


# ------------------------------------------------------------------ hairlines (cap masks)
def hairline(az, pts):
    a = abs(((az + 180) % 360) - 180)
    xs, ys = zip(*pts)
    return float(np.interp(a, xs, ys))


FULL = [(0, 20), (30, 17), (55, 6), (75, -10), (90, -14), (108, -32), (140, -55), (180, -63)]
UNDER = [(0, 21), (30, 18), (55, 7), (75, -8), (90, -12), (108, -28), (140, -50), (180, -58)]


def mask_full(az, el):
    return el - hairline(az, FULL)


SOFT_SIDES = [(0, 22), (30, 19), (55, 9), (75, -5), (95, -13), (120, -28), (150, -44), (180, -50)]


def mask_soft(az, el):
    return el - hairline(az, SOFT_SIDES)


def mask_under(az, el):
    return el - hairline(az, UNDER)


# ------------------------------------------------------------------ path helpers
def dir_azel(d):
    d = nrm(np.asarray(d, float))
    return math.degrees(math.atan2(d[0], -d[1])), math.degrees(math.asin(max(-1, min(1, d[2]))))


def sag(pitch, gamma):
    """Direction on a tilted sagittal circle: pitch 0 = front, 90 = top, 180 = back; gamma tilts toward +X."""
    p, g = math.radians(pitch), math.radians(gamma)
    return dir_azel((math.sin(g), -math.cos(p) * math.cos(g), math.sin(p) * math.cos(g)))


def adir(az, el):
    a, e = math.radians(az), math.radians(el)
    return np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])


def slerp(d0, d1, s):
    om = math.acos(max(-1.0, min(1.0, float(np.dot(d0, d1)))))
    if om < 1e-5:
        return d0
    return (math.sin((1 - s) * om) * d0 + math.sin(s * om) * d1) / math.sin(om)


def arc(H, a0, e0, a1, e1, o0, o1, n=6, bulge=0.0, shape=0.8):
    """Great-circle path over the head shell (no swirls near the crown) with growing offset (volume)."""
    pts = []
    d0, d1 = adir(a0, e0), adir(a1, e1)
    for s in np.linspace(0, 1, n):
        o = o0 + (o1 - o0) * s ** shape + bulge * math.sin(PI * s)
        pts.append(H.Sd(slerp(d0, d1, s), o))
    return pts


def via(H, keys):
    """keys: list of (az, el, off)."""
    return [H.S(a, e, o) for a, e, o in keys]


def fall(H, pts, length, flare=0.3, amp=0.0, wl=0.11, phase=0.0, wmix=0.5, step=0.02, curl_in=0.0, flick=0.0,
         drift=(0, 0, 0), k=0.35, amp_grow=0.0, zphase=True):
    """Continue a path downward under 'gravity' with outward flare and soft S-waves (displacement)."""
    P = [np.asarray(p, float) for p in pts]
    d = nrm(P[-1] - P[-2])
    p = P[-1].copy()
    if zphase:   # waves line up by absolute height across neighbouring locks (big readable wave bands)
        phase = phase - 2 * PI * (1.75 - p[2]) / wl
    base = []
    s = 0.0
    while s < length - 1e-6:
        rad = p - H.C
        rad[2] = 0
        rad = nrm(rad)
        want = nrm(np.array([0, 0, -1.0]) + rad * flare + np.asarray(drift, float))
        d = nrm(d * (1 - k) + want * k)
        p = p + d * step
        s += step
        base.append((p.copy(), s, rad))
    out = []
    for b, s, rad in base:
        lat = np.cross(Z, rad)
        wv = lat * math.cos(wmix * PI / 2) + rad * math.sin(wmix * PI / 2)
        ramp = min(1.0, s / 0.06)
        a = amp * (1 + amp_grow * s / max(length, 1e-6))
        disp = wv * a * ramp * math.sin(2 * PI * s / wl + phase)
        u = max(0.0, (s - (length - 0.07)) / 0.07)
        if curl_in:
            disp = disp - rad * curl_in * u ** 2 + Z * curl_in * 0.8 * u ** 3
        if flick:
            disp = disp + rad * flick * u ** 2 + Z * flick * 0.5 * u ** 3
        out.append(b + disp)
    return P + out


def helix(H, start, length, radius, pitch, phase=0.0, axis=(0, 0, -1), step=0.012, grow=0.4, lead=None):
    """Ringlet: spiral around an axis hanging from `start`."""
    ax = nrm(np.asarray(axis, float))
    rad = np.asarray(start, float) - H.C
    rad[2] = 0
    e1 = nrm(rad - ax * np.dot(rad, ax))
    e2 = np.cross(ax, e1)
    pts = [] if lead is None else [np.asarray(p, float) for p in lead]
    n = int(length / step)
    centre = np.asarray(start, float) + e1 * radius
    for i in range(n + 1):
        s = i * step
        th = 2 * PI * s / pitch + phase
        r = radius * (1 - grow + grow * min(1, s / 0.05)) * (1 - 0.35 * (s / length) ** 2)
        pts.append(centre + ax * s - e1 * r * math.cos(th) + e2 * r * math.sin(th))
    return pts


def jitter(rng, a):
    return rng.uniform(-a, a)


# ------------------------------------------------------------------ 1. long waves (ref 09 mood)
def long_waves(H, rng):
    L = []
    gam = 14.0                                     # side parting toward +X; more hair sweeps to -X
    ph0 = rng.uniform(0, 2 * PI)
    WL = 0.13

    def ph():
        return ph0 + jitter(rng, 0.5)
    # back curtain from the crown whorl (inner volume, darker)
    for i in range(10):
        u = i / 9.0
        ra = 180 + (u - 0.5) * 70
        pts = arc(H, ra, 52 + jitter(rng, 4), 180 + (u - 0.5) * 175, -46, -0.003, 0.022, n=6, bulge=0.012, shape=1.2)
        pts = fall(H, pts, 0.36 + jitter(rng, 0.02), flare=0.12, amp=0.016, wl=WL, phase=ph(), wmix=0.15, k=0.4)
        L.append(Lock(pts, 0.078, flat=0.5, twist=jitter(rng, 0.3), layer=0.0, swell=0.12, tip=2.5))
    # side sweeps from the parting
    for side, count, azs in ((-1, 9, (-72, -150)), (1, 7, (76, 150))):
        for i in range(count):
            u = i / (count - 1)
            pitch = 30 + 70 * u + jitter(rng, 3)
            ra, re = sag(pitch, gam)
            ta = azs[0] + (azs[1] - azs[0]) * u + jitter(rng, 4)
            te = -20 - 18 * u
            pts = arc(H, ra, re, ta, te, -0.002, 0.04 + 0.008 * u, n=7, bulge=0.02, shape=1.1)
            pts = fall(H, pts, 0.32 + jitter(rng, 0.04) + 0.04 * u, flare=0.4 - 0.15 * u, amp=0.02, wl=WL,
                       phase=ph(), wmix=0.35 + 0.3 * u, k=0.32)
            L.append(Lock(pts, 0.066 + jitter(rng, 0.006), flat=0.5, twist=jitter(rng, 0.45), layer=0.6 + 0.4 * rng.random(),
                          swell=0.18, tip=2.5))
    # outer back layer radiating from the whorl, lively tips
    for i in range(8):
        u = i / 7.0
        ra = 180 + (u - 0.5) * 40
        pts = arc(H, ra, 66 + jitter(rng, 3), 180 + (u - 0.5) * 215, -36, -0.002, 0.05, n=7, bulge=0.024, shape=1.0)
        pts = fall(H, pts, 0.40 + jitter(rng, 0.04), flare=0.3, amp=0.022, wl=WL, phase=ph(), wmix=0.3 + 0.4 * rng.random(),
                   k=0.3)
        L.append(Lock(pts, 0.07, flat=0.5, twist=jitter(rng, 0.5), layer=1.0, swell=0.2, tip=2.2))
    # face-framing swoop on the heavy side, kept above the brow
    for j, (o, wd) in enumerate(((0.03, 0.062), (0.042, 0.055), (0.02, 0.05))):
        ra, re = sag(26 + 5 * j, gam)
        keys = [(ra, re, -0.002), (ra - 16, re + 1, o * 0.9), (-32 - 5 * j, 15 - 2 * j, o), (-58 - 5 * j, 2 - 3 * j, o + 0.01),
                (-78 - 4 * j, -24 - 3 * j, o + 0.016), (-86 - 3 * j, -44, o + 0.02)]
        pts = via(H, keys)
        pts = fall(H, pts, 0.30 - 0.03 * j, flare=0.25, amp=0.02, wl=WL, phase=ph(), wmix=0.3, drift=(0, -0.2, 0), k=0.35)
        L.append(Lock(pts, wd, flat=0.48, twist=0.35 * (1 if j % 2 else -1), layer=1.0, swell=0.2, tip=2.3))
    # framing lock on the light side
    ra, re = sag(28, gam)
    pts = via(H, [(ra, re, -0.002), (ra + 18, re - 3, 0.022), (58, 2, 0.032), (80, -24, 0.036), (88, -44, 0.04)])
    pts = fall(H, pts, 0.27, flare=0.3, amp=0.02, wl=WL, phase=ph(), wmix=0.3, drift=(0, -0.15, 0))
    L.append(Lock(pts, 0.055, flat=0.48, twist=-0.3, layer=1.0, swell=0.2, tip=2.3))
    return dict(locks=L, cap=mask_full, budget=24000)


# ------------------------------------------------------------------ 2. long voluminous curls (ref 11 mood)
def long_curls(H, rng):
    L = []
    gam = -10.0
    ph0 = rng.uniform(0, 2 * PI)
    # inner wavy curtain behind (fills the mass, darker)
    for i in range(9):
        u = i / 8.0
        pts = arc(H, 180 + (u - 0.5) * 60, 55, 180 + (u - 0.5) * 190, -42, -0.003, 0.03, n=6, bulge=0.015)
        pts = fall(H, pts, 0.3, flare=0.25, amp=0.02, wl=0.08, phase=ph0 + u, wmix=0.4)
        L.append(Lock(pts, 0.075, flat=0.5, twist=jitter(rng, 0.4), layer=0.0, tip=2.5, swell=0.1))
    # crown: smooth wavy locks from the parting / whorl down to the ear line, each ending in a ringlet
    exits = []
    for side, count, azs in ((-1, 9, (-62, -170)), (1, 9, (62, 170))):
        for i in range(count):
            u = i / (count - 1)
            pitch = 28 + 100 * u + jitter(rng, 3)
            ra, re = sag(pitch, gam)
            ta = azs[0] + (azs[1] - azs[0]) * u + jitter(rng, 3)
            te = -16 - 22 * u + jitter(rng, 3)
            keys = arc(H, ra, re, ta, te, -0.002, 0.04, n=7, bulge=0.026, shape=1.0)
            # a couple of soft waves over the crown before the ringlet starts
            for k in range(2, len(keys) - 1):
                rad = nrm(keys[k] - H.C)
                keys[k] = keys[k] + rad * 0.006 * math.sin(k * 1.9 + u * 3)
            exits.append((keys, u))
    for keys, u in exits:
        start = keys[-1]
        rad = start - H.C
        rad[2] = 0
        rad = nrm(rad)
        ax = nrm(np.array([0, 0, -1.0]) + rad * 0.3)
        r = 0.02 + 0.006 * rng.random()
        pts = helix(H, start, 0.30 + jitter(rng, 0.05), r, 0.06 + jitter(rng, 0.008), phase=rng.uniform(0, 2 * PI), axis=ax,
                    lead=keys[:-1], grow=0.6)
        L.append(Lock(pts, 0.034, flat=0.55, twist=0.0, layer=0.55 + 0.45 * rng.random(), tip=2.0, spacing=0.011,
                      root_w=0.9))
    # outer back ringlets from the whorl
    for i in range(9):
        u = i / 8.0
        keys = arc(H, 180 + (u - 0.5) * 50, 64, 180 + (u - 0.5) * 150, -38, -0.002, 0.042, n=7, bulge=0.02)
        start = keys[-1]
        rad = start - H.C
        rad[2] = 0
        ax = nrm(np.array([0, 0, -1.0]) + nrm(rad) * 0.25)
        pts = helix(H, start, 0.33 + jitter(rng, 0.04), 0.022, 0.062, phase=rng.uniform(0, 2 * PI), axis=ax, lead=keys[:-1],
                    grow=0.6)
        L.append(Lock(pts, 0.036, flat=0.55, layer=0.8 + 0.2 * rng.random(), tip=2.0, spacing=0.011, root_w=0.9))
    # face-framing ringlets in front of the ears
    for sgn in (-1, 1):
        ra, re = sag(24, gam)
        keys = via(H, [(ra, re, -0.002), (ra + sgn * 25, re - 4, 0.025), (sgn * 66, -6, 0.03), (sgn * 82, -30, 0.032)])
        pts = helix(H, keys[-1], 0.26, 0.018, 0.052, phase=1.0 if sgn > 0 else 2.5, axis=(0, -0.15, -1), lead=keys[:-1], grow=0.6)
        L.append(Lock(pts, 0.032, flat=0.55, layer=1.0, tip=2.0, spacing=0.011, root_w=0.9))
    return dict(locks=L, cap=mask_full, budget=30000)


# ------------------------------------------------------------------ 3. short swept undercut (ref 10 mood)
def swept_undercut(H, rng):
    L = []
    # side parting on -X; 8 distinct locks root along it and sweep over the top toward +X and back (overlapping, gaps between)
    gam = -30.0
    for i in range(8):
        u = i / 7.0
        ra, re = sag(26 + 78 * u, gam)
        lift = (0.024 + 0.008 * math.sin(PI * min(1, u * 1.6))) * (1.0 if i % 2 == 0 else 0.75)
        keys = [H.S(ra, re, -0.003), H.S(ra + 18, re + 8, lift * 0.85),
                H.Sd(slerp(adir(ra + 18, re + 8), adir(70 + 50 * u, 40 - 6 * u), 0.5), lift),
                H.S(78 + 52 * u, 36 - 8 * u, lift * 0.6), H.S(102 + 48 * u, 20 - 10 * u, 0.006)]
        L.append(Lock(keys, 0.055 + jitter(rng, 0.005), flat=0.55, twist=0.45 * (1 if i % 2 else -1), groove=0.35,
                      layer=0.75 + 0.25 * (i % 2 == 0), tip=2.4, swell=0.18, root_w=0.85, tip_round=0.7))
    # short side below the parting: two flat locks swept back (part of the fade)
    for j in range(2):
        keys = [H.S(-52 - 10 * j, 14 + 6 * j, -0.003), H.S(-80 - 12 * j, 18 + 6 * j, 0.01), H.S(-120 - 8 * j, 16 + 6 * j, 0.006),
                H.S(-150, 14 + 6 * j, 0.0)]
        L.append(Lock(keys, 0.06, flat=0.4, layer=0.5, tip=4.0, tip_round=1.0))
    # under-locks (darker) so gaps show hair, not scalp
    for i in range(4):
        u = i / 3.0
        ra, re = sag(40 + 60 * u, gam)
        keys = [H.S(ra, re, -0.003), H.S(60 + 40 * u, 45, 0.012), H.S(120 + 30 * u, 25, 0.0)]
        L.append(Lock(keys, 0.09, flat=0.4, layer=0.1, tip=4.0, tone=-0.5, tip_round=1.0))
    # crown -> smooth nape: wide flat locks whose ends sink under the fade shell (no tips)
    for i in range(8):
        u = i / 7.0
        pts = arc(H, 180 + (u - 0.5) * 70, 72, 180 + (u - 0.5) * 150, -34, -0.002, -0.02, n=7, bulge=0.008, shape=0.35)
        L.append(Lock(pts, 0.12, flat=0.28, layer=0.4, tip=20.0, tip_round=0.5, groove=0.1))
    return dict(locks=L, cap=mask_soft, cap_off=0.0045, cap_relax=30, budget=16000, root=0.5)
# ------------------------------------------------------------------ 4. bob with fringe
def bob_fringe(H, rng):
    L = []
    gam = -8.0
    # under-layer all round (wide, dark-root): nothing shows through to the scalp
    for i in range(14):
        u = i / 13.0
        ta = 62 + 236 * u
        pts = arc(H, 180 + (u - 0.5) * 90, 52, ta, -40, -0.003, 0.016, n=6, bulge=0.008)
        pts = fall(H, pts, 0.05, flare=0.08, curl_in=0.02, k=0.5)
        L.append(Lock(pts, 0.095, flat=0.5, layer=0.0, tip=4.0, tip_round=0.8, tone=-0.6))
    # outer bob: from the parting/whorl down to the jaw line, curling under
    for side, count, azs in ((-1, 10, (-64, -178)), (1, 9, (64, 178))):
        for i in range(count):
            u = i / (count - 1)
            pitch = 40 + 95 * u + jitter(rng, 3)
            ra, re = sag(pitch, gam)
            ta = azs[0] + (azs[1] - azs[0]) * u + jitter(rng, 2)
            pts = arc(H, ra, re, ta, -36 - 8 * u, -0.002, 0.036, n=7, bulge=0.018, shape=1.2)
            pts = fall(H, pts, 0.075 + jitter(rng, 0.008), flare=0.22, amp=0.0, curl_in=0.03, k=0.5)
            L.append(Lock(pts, 0.072 + jitter(rng, 0.005), flat=0.5, twist=jitter(rng, 0.25), layer=0.65 + 0.35 * rng.random(),
                          tip=3.0, swell=0.15, tip_round=0.7))
    # fringe: separate side-swept locks with gaps, blunt rounded ends above the brows
    for i in range(6):
        u = i / 5.0
        az = -34 + 66 * u
        ra, re = sag(48 + jitter(rng, 2), gam)
        keys = [(ra + az * 0.3, re, -0.002), (az * 0.8 - 4, 32, 0.022), (az - 6, 14, 0.024), (az - 12, -2 - 3 * abs(u - 0.4), 0.018)]
        L.append(Lock(via(H, keys), 0.042, flat=0.52, twist=jitter(rng, 0.2), layer=1.0, tip=4.5, swell=0.2, spacing=0.012,
                      tip_round=1.0))
    return dict(locks=L, cap=mask_full, budget=20000)


# ------------------------------------------------------------------ 5. braided pigtails
def braid(H, top, length, rng, side, strands=3, w=0.034):
    """Three interleaved strands around a hanging centreline. Returns (locks, ring centres/axes for ties)."""
    lead = [top + np.array([0.0, 0.01, 0.02]), top]
    cl = fall(H, lead, length, flare=0.05, drift=(0, -0.45, 0), k=0.5, step=0.012)
    cl = np.array(cl[1:])
    cl = H.push_out(cl, 0.03, skip=1, iters=6)
    from hk_core import catmull
    cl = catmull(cl, 0.006)
    T = np.gradient(cl, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    up = np.array([0, -1.0, 0]) if True else None
    locks = []
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(cl, axis=0), axis=1))])
    for k in range(strands):
        P = []
        for i, c in enumerate(cl):
            n1 = nrm(np.cross(T[i], [0, 0, 1.0]) if abs(T[i][2]) < 0.95 else np.cross(T[i], [1.0, 0, 0]))
            n2 = np.cross(T[i], n1)
            th = 2 * PI * s[i] / 0.07 + 2 * PI * k / 3
            fade = 1 - 0.55 * (s[i] / s[-1]) ** 2
            P.append(c + n1 * 0.015 * math.sin(th) * fade + n2 * 0.008 * math.sin(2 * th) * fade)
        locks.append(Lock(P, w, flat=0.66, twist=0.0, layer=0.6 + 0.2 * k, tip=8.0, collide=False, root_w=0.85, spacing=0.008))
    end = cl[-1]
    endT = T[-1]
    # tuft below the bottom tie
    tuft = []
    for j in range(4):
        a = 2 * PI * j / 4 + 0.4
        n1 = nrm(np.cross(endT, [0, 0, 1.0]))
        n2 = np.cross(endT, n1)
        d = nrm(endT + (n1 * math.cos(a) + n2 * math.sin(a)) * 0.2)
        P = [end - endT * 0.01, end + d * 0.025, end + d * 0.05 + endT * 0.012]
        tuft.append(Lock(P, 0.02, flat=0.6, layer=1.0, tip=1.8, collide=False, spacing=0.008))
    return locks + tuft, [(cl[2], T[2]), (end - endT * 0.004, endT)]


def tie_ring(c, axis, radius=0.016, w=0.011):
    axis = nrm(np.asarray(axis, float))
    n1 = nrm(np.cross(axis, [0, 0, 1.0]) if abs(axis[2]) < 0.95 else np.cross(axis, [1.0, 0, 0]))
    n2 = np.cross(axis, n1)
    P = [c + (n1 * math.cos(a) + n2 * math.sin(a)) * radius for a in np.linspace(0, 2 * PI * 1.08, 20)]
    return Lock(P, w, flat=0.75, tip=50.0, root_w=1.0, collide=False, up=axis, spacing=0.006)


def braided_pigtails(H, rng):
    L, ties = [], []
    for sgn in (-1, 1):
        tie = H.S(sgn * 118, -44, 0.03)
        # locks from the centre parting drawn smoothly back/down to the tie point
        for i in range(9):
            u = i / 8.0
            pitch = 22 + 128 * u
            ra, re = sag(pitch, sgn * 2.0)
            mid = arc(H, ra, re, sgn * (70 + 60 * u), -18 - 8 * u, -0.002, 0.024, n=5, bulge=0.012)
            keys = mid + [tie]
            L.append(Lock(keys, 0.064, flat=0.42, twist=0.0, layer=0.6 + 0.4 * rng.random(), tip=1.3, root_w=0.9, swell=0.1,
                          tip_round=0.8))
        # back: parted straight down the middle, each half drawn sideways to its tie
        for j, er in enumerate((48, 25, 2, -20, -40, -56)):
            keys = [H.S(sgn * 177, er, -0.002), H.S(sgn * 160, er * 0.75 - 12, 0.016), H.S(sgn * 140, -36, 0.024), tie]
            L.append(Lock(keys, 0.07, flat=0.42, layer=0.5 + 0.3 * rng.random(), tip=1.3, tip_round=0.8, swell=0.1))
        bl, rings = braid(H, tie, 0.24, rng, sgn)
        L += bl
        ties += [tie_ring(c, a, 0.021, 0.013) for c, a in rings]
    # soft face-framing wisps
    for sgn in (-1, 1):
        ra, re = sag(24, 0)
        keys = via(H, [(ra, re, -0.002), (sgn * 30, 16, 0.02), (sgn * 64, -6, 0.022), (sgn * 78, -32, 0.022)])
        pts = fall(H, keys, 0.07, flare=0.2, amp=0.008, wl=0.08, phase=1.0, drift=(0, -0.2, 0))
        L.append(Lock(pts, 0.03, flat=0.5, layer=1.0, tip=1.8, spacing=0.012))
    return dict(locks=L, cap=mask_full, ties=ties, budget=24000)

# ------------------------------------------------------------------ 6. messy bun with loose strands
def coil(centre, axis, r0, r1, turns, phase, w, rng, layer=1.0):
    axis = nrm(np.asarray(axis, float))
    n1 = nrm(np.cross(axis, [0, 0, 1.0]) if abs(axis[2]) < 0.95 else np.cross(axis, [1.0, 0, 0]))
    n2 = np.cross(axis, n1)
    P = []
    n = int(18 * turns)
    for i in range(n + 1):
        s = i / n
        a = phase + 2 * PI * turns * s
        r = r0 + (r1 - r0) * s
        P.append(centre + (n1 * math.cos(a) + n2 * math.sin(a)) * r + axis * (0.012 * math.sin(PI * s) + jitter(rng, 0.002)))
    return Lock(P, w, flat=0.6, layer=layer, tip=2.0, root_w=0.6, collide=False, up=None, spacing=0.01)


def messy_bun(H, rng):
    L = []
    B = H.S(180, 14, 0.028)                     # occipital, base sunk into the hair mass
    bun_axis = nrm(nrm(B - H.C) + np.array([0, 0, 0.35]))
    tgt = lambda: H.S(180 + jitter(rng, 14), 14 + jitter(rng, 7), 0.006)
    # hair gathered from every side into the bun (irregular widths/spacing, some overlap)
    azs = np.sort(np.concatenate([np.linspace(-180, 180, 15, endpoint=False) + rng.uniform(-9, 9, 15), rng.uniform(-180, 180, 4)]))
    for az in azs:
        el0 = np.interp(abs(az), [0, 40, 75, 100, 140, 180], [20, 17, 2, -18, -48, -58])
        w = rng.uniform(0.055, 0.085)
        mid = H.Sd(slerp(adir(az * 0.96, el0 + 9), adir(180, 14), 0.5), 0.02 + 0.012 * rng.random())
        keys = [H.S(az, el0, -0.002), H.S(az * 0.96, el0 + 9, 0.012 + 0.014 * rng.random()), mid, tgt()]
        L.append(Lock(keys, w, flat=0.45, twist=jitter(rng, 0.5), layer=0.4 + 0.6 * rng.random(), tip=1.4, swell=0.15,
                      tip_round=0.8))
    # 5 locks from the front hairline straight up over the crown and down INTO the bun (visible connection)
    for j in range(5):
        az = -36 + 18 * j
        keys = [H.S(az, 21, -0.002), H.S(az * 0.6, 50, 0.026), H.S(180 + az * 0.4, 62, 0.024), H.S(180 + az * 0.3, 30, 0.03),
                B + nrm(B - H.C) * 0.005]
        L.append(Lock(keys, 0.06, flat=0.45, twist=jitter(rng, 0.3), layer=0.85, tip=1.4, tip_round=0.8, swell=0.15))
    # the bun: loose coils around the sunk base
    for j in range(7):
        ax = nrm(bun_axis + np.array([jitter(rng, 0.35), jitter(rng, 0.35), jitter(rng, 0.35)]))
        L.append(coil(B + ax * 0.004 * j, ax, 0.028 + 0.008 * rng.random(), 0.048 + 0.01 * rng.random(), 0.9 + 0.35 * rng.random(),
                      rng.uniform(0, 2 * PI), 0.05, rng, layer=0.6 + 0.4 * rng.random()))
    # loose escaping strands: face-framing tendrils, temple wisps, nape wisps
    for sgn in (-1, 1):
        keys = via(H, [(sgn * 26, 20, -0.002), (sgn * 46, 8, 0.02), (sgn * 72, -16, 0.026), (sgn * 84, -40, 0.03)])
        pts = fall(H, keys, 0.12, flare=0.3, amp=0.014, wl=0.07, phase=0.5 * sgn, drift=(0, -0.3, 0))
        L.append(Lock(pts, 0.03, flat=0.5, twist=0.6 * sgn, layer=1.0, tip=1.6, spacing=0.012))
        keys = via(H, [(sgn * 62, 6, -0.002), (sgn * 80, -10, 0.018), (sgn * 92, -34, 0.024)])
        pts = fall(H, keys, 0.07, flare=0.4, amp=0.012, wl=0.06, phase=2.0, drift=(0, -0.1, 0))
        L.append(Lock(pts, 0.024, flat=0.5, twist=-0.5 * sgn, layer=0.9, tip=1.6, spacing=0.012))
        keys = via(H, [(sgn * 158, -50, -0.002), (sgn * 162, -60, 0.012)])
        pts = fall(H, keys, 0.07, flare=0.3, amp=0.01, wl=0.06, phase=1.0, drift=(sgn * 0.2, 0, 0))
        L.append(Lock(pts, 0.026, flat=0.5, layer=0.9, tip=1.6, spacing=0.012))
    return dict(locks=L, cap=mask_full, budget=21000)


# ------------------------------------------------------------------ 7. short curly crop
def curl_loop(H, root, axis, r, turns, rng, out=0.004):
    """A round coil standing off the scalp: starts at the root, loops ~1 turn around `axis` (tangent to the head)."""
    rad = nrm(root - H.C)
    axis = nrm(axis - rad * np.dot(axis, rad))
    n1 = -rad
    n2 = np.cross(axis, n1)
    centre = root + rad * (r + out)
    P = [root - rad * 0.003]
    n = int(16 * turns)
    for i in range(n + 1):
        sfrac = i / n
        a = 2 * PI * turns * sfrac
        rr = r * (1 + 0.25 * sfrac)
        P.append(centre + (n1 * math.cos(a) + n2 * math.sin(a)) * rr + axis * 0.012 * sfrac + rad * 0.004 * sfrac)
    return P


def curly_crop(H, rng):
    L = []
    # 18 curl CLUSTERS spread over the scalp; each = 3 fat coils sharing one centre so they read as one soft mass
    golden = PI * (3 - math.sqrt(5))
    cand = []
    N = 52
    for i in range(N):
        z = 1 - 2 * (i + 0.5) / N
        el = math.degrees(math.asin(z))
        az = math.degrees(i * golden) % 360 - 180
        if el > hairline(az, FULL) + 8:
            cand.append((az, el))
    for az, el in cand:
        top = float(np.clip((el + 15) / 60, 0, 1))
        size = 0.85 + 0.3 * top
        base_axis = nrm(np.cross(adir(az, el), Z) + np.array([jitter(rng, 0.3), jitter(rng, 0.3), jitter(rng, 0.3)]))
        tone = jitter(rng, 0.3)
        for k in range(3):
            a2, e2 = az + jitter(rng, 7), el + jitter(rng, 6)
            root = H.S(a2, e2, -0.002)
            axis = nrm(base_axis + np.array([jitter(rng, 0.25), jitter(rng, 0.25), jitter(rng, 0.25)]))
            pts = curl_loop(H, root, axis, (0.024 + 0.005 * rng.random()) * size, 1.0 + 0.25 * rng.random(), rng,
                            out=0.004 + 0.01 * top)
            L.append(Lock(pts, 0.06 * size, flat=0.75, layer=0.85 + 0.15 * top, tip=2.5, root_w=0.95, spacing=0.007,
                          tip_round=1.0, collide=False, tone=tone + jitter(rng, 0.15)))
    return dict(locks=L, cap=mask_full, cap_off=0.02, budget=24000, root=0.78, tone_amp=0.03)


# ------------------------------------------------------------------ 8. shoulder-length straight
def shoulder_straight(H, rng):
    L = []
    gam = 4.0
    for i in range(9):
        u = i / 8.0
        pts = arc(H, 180 + (u - 0.5) * 60, 55, 180 + (u - 0.5) * 180, -45, -0.003, 0.02, n=6, bulge=0.01)
        pts = fall(H, pts, 0.17, flare=0.1, k=0.45, curl_in=0.018)
        L.append(Lock(pts, 0.08, flat=0.5, layer=0.0, tip=6.0, twist=jitter(rng, 0.2), tip_round=0.35))
    for side, count, azs in ((-1, 9, (-70, -172)), (1, 9, (70, 172))):
        for i in range(count):
            u = i / (count - 1)
            pitch = 26 + 110 * u + jitter(rng, 2)
            ra, re = sag(pitch, gam)
            ta = azs[0] + (azs[1] - azs[0]) * u + jitter(rng, 3)
            pts = arc(H, ra, re, ta, -22 - 16 * u, -0.002, 0.032, n=7, bulge=0.016, shape=1.2)
            grp = (0.0, 0.018, -0.012)[(i + (side > 0)) % 3]          # 3 soft length groups, not every lock
            pts = fall(H, pts, 0.2 + grp - 0.025 * (1 - u), flare=0.22, amp=0.004, wl=0.2, phase=rng.uniform(0, 6),
                       k=0.4, curl_in=0.022)
            L.append(Lock(pts, 0.074 + jitter(rng, 0.004), flat=0.5, twist=jitter(rng, 0.25), layer=0.6 + 0.4 * rng.random(),
                          tip=7.0, swell=0.12, tip_round=0.3))
    for sgn in (-1, 1):
        ra, re = sag(24, gam)
        keys = via(H, [(ra, re, -0.002), (ra + sgn * 22, re - 4, 0.024), (sgn * 60, 0, 0.03), (sgn * 80, -28, 0.032)])
        pts = fall(H, keys, 0.2, flare=0.2, drift=(0, -0.25, 0), k=0.4, curl_in=0.02)
        L.append(Lock(pts, 0.06, flat=0.48, layer=1.0, tip=3.0, twist=0.2 * sgn, tip_round=0.45))
    return dict(locks=L, cap=mask_full, budget=20000)


STYLES = {
    # id: (recipe, label, long hair? (spring chain candidate))
    "long_waves": (long_waves, "Long Waves", True),
    "long_curls": (long_curls, "Long Ringlets", True),
    "swept_undercut": (swept_undercut, "Swept Undercut", False),
    "bob_fringe": (bob_fringe, "Fringe Bob", False),
    "braided_pigtails": (braided_pigtails, "Braided Pigtails", True),
    "messy_bun": (messy_bun, "Messy Bun", True),
    "curly_crop": (curly_crop, "Curly Crop", False),
    "shoulder_straight": (shoulder_straight, "Shoulder Straight", True),
}


# Spring tuning for Player (per chain; Godot SpringBoneSimulator3D-style units). stiffness = return force (higher = snappier),
# drag = damping 0..1 (higher = settles faster, less overshoot), gravity = m/s^2 pull down, radius = chain collision radius (m).
SPRING_TUNING = {
    # per chain; *_scale lists are per bone root->tip (lower stiffness/drag at the tip = more lag + overshoot that settles)
    "long_waves":        {"stiffness": 1.5, "drag": 0.42, "gravity": 1.0, "radius": 0.025, "max_angle_deg": 32,
                          "stiffness_scale": [1.0, 0.7, 0.45], "drag_scale": [1.0, 0.85, 0.7]},
    "long_curls":        {"stiffness": 1.2, "drag": 0.34, "gravity": 1.1, "radius": 0.03, "max_angle_deg": 32,
                          "stiffness_scale": [1.0, 0.65, 0.38], "drag_scale": [1.0, 0.8, 0.62]},
    "braided_pigtails":  {"stiffness": 1.0, "drag": 0.30, "gravity": 1.3, "radius": 0.02, "max_angle_deg": 50,
                          "stiffness_scale": [1.0, 0.7, 0.5], "drag_scale": [1.0, 0.85, 0.7]},
    "shoulder_straight": {"stiffness": 2.4, "drag": 0.55, "gravity": 0.8, "radius": 0.022, "max_angle_deg": 18,
                          "stiffness_scale": [1.0, 0.8, 0.6], "drag_scale": [1.0, 0.9, 0.8]},
    "messy_bun":         {"stiffness": 2.0, "drag": 0.48, "gravity": 0.9, "radius": 0.01, "max_angle_deg": 25,
                          "stiffness_scale": [1.0, 0.75, 0.55], "drag_scale": [1.0, 0.9, 0.8]},
}
