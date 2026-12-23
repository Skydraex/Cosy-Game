"""Skeleton helpers on top of facestyle/glbio.GLB (numpy only): node globals, joint positions, IBM rewrite."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "facestyle"))
from glbio import GLB  # noqa: E402


def q2m(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def local_mat(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    M = np.eye(4)
    R = q2m(n.get("rotation", [0, 0, 0, 1]))
    S = np.diag(n.get("scale", [1, 1, 1]))
    M[:3, :3] = R @ S
    M[:3, 3] = n.get("translation", [0, 0, 0])
    return M


def globals_(j):
    nodes = j["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    G = [None] * len(nodes)

    def g(i):
        if G[i] is None:
            L = local_mat(nodes[i])
            G[i] = (g(parent[i]) @ L) if i in parent else L
        return G[i]
    for i in range(len(nodes)):
        g(i)
    return G, parent


def joint_positions(glb):
    """name -> global position of every node (bones included)."""
    G, _ = globals_(glb.j)
    return {n.get("name", str(i)): G[i][:3, 3].copy() for i, n in enumerate(glb.j["nodes"])}


_NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
_DT = {5126: '<f4', 5123: '<u2', 5121: 'u1', 5125: '<u4', 5122: '<i2', 5120: 'i1'}


class Glb(GLB):
    """GLB with MAT4 / normalized-int support and a stride-aware writer."""
    def _info(s, i):
        a = s.j['accessors'][i]
        bv = s.j['bufferViews'][a['bufferView']]
        n = _NC[a['type']]
        dt = np.dtype(_DT[a['componentType']])
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        st = bv.get('byteStride', 0) or dt.itemsize * n
        return a, n, dt, off, st

    def acc(s, i):
        a, n, dt, off, st = s._info(i)
        if 'sparse' in a:
            raise ValueError('sparse accessor not supported')
        raw = np.frombuffer(bytes(s.bin), dtype='u1', count=st * (a['count'] - 1) + dt.itemsize * n, offset=off)
        out = np.empty((a['count'], n), dt)
        for k in range(n):
            out[:, k] = np.ndarray((a['count'],), dt, raw.data, k * dt.itemsize, (st,))
        return out.copy()

    def write(s, i, arr):
        a, n, dt, off, st = s._info(i)
        arr = np.asarray(arr).reshape(a['count'], n).astype(dt)
        buf = np.frombuffer(s.bin, dtype='u1')   # shares memory with the bytearray
        view = buf[off: off + st * (a['count'] - 1) + dt.itemsize * n]
        for k in range(n):
            np.ndarray((a['count'],), dt, view.data, k * dt.itemsize, (st,))[:] = arr[:, k]
        if 'min' in a and a['type'] in ('VEC3', 'VEC2', 'SCALAR', 'VEC4'):
            a['min'] = arr.min(0).astype(float).tolist()
            a['max'] = arr.max(0).astype(float).tolist()

    def float_acc(s, i):
        a = s.j['accessors'][i]
        v = s.acc(i).astype(np.float64)
        if a.get('normalized'):
            v /= {5121: 255.0, 5123: 65535.0, 5120: 127.0, 5122: 32767.0}[a['componentType']]
        return v
