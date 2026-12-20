"""Approximate signed distance to a closed-ish mesh: nearest vertex (KD-tree) + normal sign."""
import sys
sys.path.insert(0, "/home/claude/tools/charart_pylib")
import numpy as np
from scipy.spatial import cKDTree


class MeshSDF:
    def __init__(self, co, normals, densify=None):
        co = np.asarray(co, np.float64)
        nn = np.asarray(normals, np.float64)
        self.co = co
        self.nn = nn / (np.linalg.norm(nn, axis=1, keepdims=True) + 1e-12)
        self.tree = cKDTree(co)

    def __call__(self, P):
        shp = P.shape[:-1]
        Q = P.reshape(-1, 3)
        out = np.empty(len(Q), np.float32)
        step = 400000
        for a in range(0, len(Q), step):
            out[a:a + step] = self._eval(Q[a:a + step].astype(np.float64))
        return out.reshape(shp)

    def _eval(self, Q):
        d, i = self.tree.query(Q, k=6, workers=2)
        # blend the 3 nearest for a smoother field
        h = np.maximum(d[:, :1], 0.004)
        w = np.exp(-(d / h) ** 2)
        w /= w.sum(1, keepdims=True)
        out = np.zeros(len(Q))
        for k in range(6):
            v = Q - self.co[i[:, k]]
            out += w[:, k] * np.sum(v * self.nn[i[:, k]], 1)
        # use true distance magnitude away from the surface, signed by the normal test
        dist = d[:, 0]
        sgn = np.sign(out)
        return np.where(dist > 0.02, sgn * dist, out)
