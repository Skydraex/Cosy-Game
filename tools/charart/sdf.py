"""Tiny signed-distance-field modelling kit (numpy) used to build soft, rounded stylised meshes.

Every primitive returns a distance array for points P (shape (..., 3)).  Combine with smooth
unions (smin) for the soft "Dreamlight" blend between body parts, then polygonise with
marching cubes (see cc.sdf_to_mesh).
"""
import numpy as np


def _len(v):
    return np.sqrt(np.sum(v * v, axis=-1))


def sphere(P, c, r):
    return _len(P - np.asarray(c, np.float32)) - r


def ellipsoid(P, c, radii, rot=None):
    """rot: 3x3 matrix (world->local is rot.T) or None."""
    q = P - np.asarray(c, np.float32)
    if rot is not None:
        q = q @ np.asarray(rot, np.float32)
    r = np.asarray(radii, np.float32)
    k0 = _len(q / r)
    k1 = _len(q / (r * r))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def round_cone(P, a, b, r1, r2):
    """Capsule with different radii at a and b (iq's sdRoundCone, arbitrary orientation)."""
    a = np.asarray(a, np.float32)
    b = np.asarray(b, np.float32)
    ba = b - a
    l2 = float(ba @ ba)
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = P - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - y[..., None] * ba
    x2 = np.sum(xv * xv, axis=-1)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    out = (np.sqrt(x2 * a2 * il2) + y * rr) * il2 - r1
    m1 = np.sign(z) * a2 * z2 > k
    m2 = np.sign(y) * a2 * y2 < k
    out = np.where(m1, np.sqrt(x2 + z2) * il2 - r2, out)
    out = np.where(m2 & ~m1, np.sqrt(x2 + y2) * il2 - r1, out)
    return out


def capsule(P, a, b, r):
    return round_cone(P, a, b, r, r + 1e-5)


def torus(P, c, R, r, axis="z"):
    q = P - np.asarray(c, np.float32)
    if axis == "z":
        qx, qy = _len(q[..., :2]), q[..., 2]
    elif axis == "y":
        qx, qy = _len(q[..., [0, 2]]), q[..., 1]
    else:
        qx, qy = _len(q[..., 1:]), q[..., 0]
    return np.sqrt((qx - R) ** 2 + qy ** 2) - r


def rbox(P, c, half, r, rot=None):
    q = P - np.asarray(c, np.float32)
    if rot is not None:
        q = q @ np.asarray(rot, np.float32)
    d = np.abs(q) - (np.asarray(half, np.float32) - r)
    return _len(np.maximum(d, 0.0)) + np.minimum(np.max(d, axis=-1), 0.0) - r


def plane(P, n, d):
    n = np.asarray(n, np.float32)
    n = n / np.linalg.norm(n)
    return P @ n - d


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1.0 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def sub(a, b, k=0.0):
    """a minus b"""
    return smax(a, -b, k) if k > 0 else np.maximum(a, -b)


def inter(a, b, k=0.0):
    return smax(a, b, k) if k > 0 else np.maximum(a, b)


def rot_x(deg):
    t = np.radians(deg)
    c, s = np.cos(t), np.sin(t)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], np.float32)


def rot_y(deg):
    t = np.radians(deg)
    c, s = np.cos(t), np.sin(t)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], np.float32)


def rot_z(deg):
    t = np.radians(deg)
    c, s = np.cos(t), np.sin(t)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], np.float32)


def mirror_x(P):
    """Fold space so a shape built for +X also appears at -X."""
    Q = P.copy()
    Q[..., 0] = np.abs(Q[..., 0])
    return Q


def noise3(P, freq=8.0, seed=0):
    """Cheap smooth-ish value noise via summed sines (deterministic, no deps)."""
    rng = np.random.RandomState(seed)
    out = np.zeros(P.shape[:-1], np.float32)
    for i in range(4):
        d = rng.normal(size=3).astype(np.float32)
        d /= np.linalg.norm(d)
        ph = rng.uniform(0, 6.28)
        f = freq * (1.0 + 0.6 * i)
        out += np.sin(P @ d * f + ph) / (1.0 + i)
    return out / 2.1


class Grid:
    """Regular sample grid with a running distance field; primitives update only their bounding box."""

    def __init__(self, lo, hi, voxel):
        self.lo = np.asarray(lo, np.float32)
        self.hi = np.asarray(hi, np.float32)
        self.v = voxel
        n = np.ceil((self.hi - self.lo) / voxel).astype(int) + 1
        self.n = n
        xs = self.lo[0] + np.arange(n[0], dtype=np.float32) * voxel
        ys = self.lo[1] + np.arange(n[1], dtype=np.float32) * voxel
        zs = self.lo[2] + np.arange(n[2], dtype=np.float32) * voxel
        self.P = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), axis=-1)
        self.d = np.full(tuple(n), 1.0, np.float32)

    def _sl(self, bmin, bmax):
        if bmin is None:
            return (slice(None),) * 3
        a = np.floor((np.asarray(bmin) - self.lo) / self.v).astype(int)
        b = np.ceil((np.asarray(bmax) - self.lo) / self.v).astype(int) + 1
        a = np.clip(a, 0, self.n)
        b = np.clip(b, 0, self.n)
        return tuple(slice(int(a[i]), int(b[i])) for i in range(3))

    def union(self, fn, bmin=None, bmax=None, k=0.0):
        s = self._sl(bmin, bmax)
        if any(x.stop - x.start <= 0 for x in s if x.start is not None):
            return
        self.d[s] = smin(self.d[s], fn(self.P[s]), k)

    def subtract(self, fn, bmin=None, bmax=None, k=0.0):
        s = self._sl(bmin, bmax)
        self.d[s] = sub(self.d[s], fn(self.P[s]), k)

    def intersect(self, fn, k=0.0):
        self.d = inter(self.d, fn(self.P), k)

    def chain(self, pts, radii, k=0.0, pad=0.02):
        """Union a tapered tube through pts (a 'lock' of hair, a braid strand, a strap...)."""
        pts = np.asarray(pts, np.float32)
        radii = np.asarray(radii, np.float32)
        rmax = float(radii.max())
        bmin = pts.min(0) - rmax - k - pad
        bmax = pts.max(0) + rmax + k + pad

        def fn(P):
            d = np.full(P.shape[:-1], 1.0, np.float32)
            for i in range(len(pts) - 1):
                if np.linalg.norm(pts[i + 1] - pts[i]) < 1e-5:
                    continue
                d = np.minimum(d, round_cone(P, pts[i], pts[i + 1], float(radii[i]), float(radii[i + 1])))
            return d
        self.union(fn, bmin, bmax, k)
