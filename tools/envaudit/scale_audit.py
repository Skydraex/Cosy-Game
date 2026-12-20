#!/usr/bin/env python3
"""Scale audit for Hearthvale environment / housing GLBs (no engine, no Blender).

Reads each .glb's JSON + binary chunk, applies node transforms, and reports in metres (glTF = Godot axes, Y up):
  - overall bounds (W x H x D)
  - eaves height  = lowest vertex of any roof material (roof_*, thatch*)
  - ridge height  = highest vertex of any roof material
  - doors         = connected pieces of door_* material (leaf height / width, base y)
  - windows       = connected pieces of window_glow / glass (sill y, height, width)
Usage:  python3 tools/envaudit/scale_audit.py [--md out.md] [--json out.json]
"""
import json, struct, sys, os, glob
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PLAYER_H = 1.86
CT = {5120: ('b', 1), 5121: ('B', 1), 5122: ('h', 2), 5123: ('H', 2), 5125: ('I', 4), 5126: ('f', 4)}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load_glb(path):
    b = open(path, 'rb').read()
    if path.endswith('.gltf'):                     # text glTF + external .bin (KayKit)
        g = json.loads(b)
        import base64
        uri = g['buffers'][0]['uri']
        if uri.startswith('data:'):
            return g, base64.b64decode(uri.split(',', 1)[1])
        return g, open(os.path.join(os.path.dirname(path), uri), 'rb').read()
    assert b[:4] == b'glTF', path
    jl = struct.unpack('<I', b[12:16])[0]
    g = json.loads(b[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack('<I', b[off:off + 4])[0]
    return g, b[off + 8: off + 8 + bl]


def accessor(g, bin_, i):
    a = g['accessors'][i]
    bv = g['bufferViews'][a['bufferView']]
    fmt, sz = CT[a['componentType']]
    n = NC[a['type']]
    start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride', 0) or sz * n
    dt = np.dtype('<' + fmt)
    if stride == sz * n:
        arr = np.frombuffer(bin_, dtype=dt, count=a['count'] * n, offset=start).reshape(a['count'], n)
    else:
        arr = np.stack([np.frombuffer(bin_, dtype=dt, count=n, offset=start + k * stride) for k in range(a['count'])])
    return arr.astype(np.float64) if fmt == 'f' else arr


def node_matrix(n):
    if 'matrix' in n:
        return np.array(n['matrix'], dtype=float).reshape(4, 4).T
    m = np.eye(4)
    t = n.get('translation', [0, 0, 0]); r = n.get('rotation', [0, 0, 0, 1]); s = n.get('scale', [1, 1, 1])
    x, y, z, w = r
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m[:3, :3] = R * np.array(s)
    m[:3, 3] = t
    return m


def prims(path):
    """Yield (node_name, material_name, world_positions Nx3, indices Mx3)."""
    g, bin_ = load_glb(path)
    mats = [m.get('name', '?') for m in g.get('materials', [])]
    out = []

    def walk(ni, parent):
        n = g['nodes'][ni]
        m = parent @ node_matrix(n)
        if 'mesh' in n:
            for p in g['meshes'][n['mesh']]['primitives']:
                pos = accessor(g, bin_, p['attributes']['POSITION'])
                pos = pos @ m[:3, :3].T + m[:3, 3]
                idx = accessor(g, bin_, p['indices']).reshape(-1, 3) if 'indices' in p else np.arange(len(pos)).reshape(-1, 3)
                out.append((n.get('name', '?'), mats[p['material']] if 'material' in p else '?', pos, idx))
        for c in n.get('children', []):
            walk(c, m)
    sc = g['scenes'][g.get('scene', 0)]
    for r in sc['nodes']:
        walk(r, np.eye(4))
    return out


def components(pos, idx, merge=0.06):
    """Connected pieces of a primitive: union triangles sharing (quantised) vertices, then merge boxes that touch."""
    key = np.round(pos / 0.004).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    parent = np.arange(inv.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for t in idx:
        a, b, c = find(inv[t[0]]), find(inv[t[1]]), find(inv[t[2]])
        parent[b] = a; parent[c] = a
    roots = np.array([find(i) for i in inv])
    boxes = []
    for r in np.unique(roots):
        p = pos[roots == r]
        boxes.append([p.min(0), p.max(0)])
    changed = True
    while changed:
        changed = False
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                if np.all(a[0] - merge <= b[1]) and np.all(b[0] - merge <= a[1]):
                    boxes[i] = [np.minimum(a[0], b[0]), np.maximum(a[1], b[1])]
                    del boxes[j]
                    changed = True
                    break
            if changed:
                break
    return boxes


def is_roof(m):
    return m.startswith('roof') or m.startswith('thatch') or m in ('cloth_teal_stripe',)


def measure(path):
    ps = prims(path)
    allp = np.concatenate([p[2] for p in ps])
    mn, mx = allp.min(0), allp.max(0)
    r = {'file': os.path.relpath(path, ROOT), 'w': mx[0] - mn[0], 'h': mx[1] - mn[1], 'd': mx[2] - mn[2],
         'ymin': mn[1], 'ymax': mx[1], 'mats': sorted({p[1] for p in ps}), 'nodes': sorted({p[0] for p in ps})}
    roof = [p[2] for p in ps if is_roof(p[1])]
    if roof:
        rp = np.concatenate(roof)
        r['eaves'] = rp[:, 1].min(); r['ridge'] = rp[:, 1].max()
    doors, wins = [], []
    for node, mat, pos, idx in ps:
        if mat.startswith('door'):
            for a, b in components(pos, idx):
                s = b - a
                hw = max(s[0], s[2])
                if s[1] > 1.2 and hw > 0.5:          # a leaf, not shutters / trim
                    doors.append({'mat': mat, 'base': a[1], 'h': s[1], 'w': hw})
        if mat in ('window_glow', 'glass', 'glass_warm', 'window'):
            for a, b in components(pos, idx):
                s = b - a
                hw = max(s[0], s[2])
                if s[1] > 0.25 and hw > 0.25:
                    wins.append({'sill': a[1], 'h': s[1], 'w': hw})
    r['doors'] = sorted(doors, key=lambda d: (d['base'], -d['h']))
    r['windows'] = sorted(wins, key=lambda d: d['sill'])
    return r


def fmt(v, nd=2):
    return '-' if v is None else ('%.' + str(nd) + 'f') % v


def main():
    groups = [('buildings', 'assets/custom/environment/buildings/*.glb'),
              ('decor', 'assets/custom/environment/decor/*.glb'),
              ('trees', 'assets/custom/environment/trees/*.glb'),
              ('rocks', 'assets/custom/environment/rocks/*.glb'),
              ('housing', 'assets/custom/housing/*.glb')]
    extra = ['assets/custom/farm/sign.glb', 'assets/custom/farm/workbench.glb']
    res = {}
    for name, pat in groups:
        res[name] = []
        for f in sorted(glob.glob(os.path.join(ROOT, pat))):
            try:
                res[name].append(measure(f))
            except Exception as e:  # keep going, report the failure
                res[name].append({'file': os.path.relpath(f, ROOT), 'error': str(e)})
    res['extra'] = [measure(os.path.join(ROOT, f)) for f in extra if os.path.exists(os.path.join(ROOT, f))]
    # Assets as PLACED in the v0.1 world with a code-side scale (KayKit placeholders used by stations / fallbacks).
    placed = [  # (label, path, scale, where)
        ('market station (KayKit market x5)', 'assets/kaykit/medieval/buildings/yellow/building_market_yellow.gltf', 5.0, 'src/gameplay/stations.gd _market'),
        ('wardrobe "gazebo" (KayKit tent x6.25)', 'assets/kaykit/medieval/decoration/props/tent.gltf', 6.25, 'stations.gd _wardrobe'),
        ('wardrobe cabinet x1.1', 'assets/kaykit/furniture/cabinet_medium.gltf', 1.1, 'stations.gd _wardrobe'),
        ('wardrobe stool x1.0', 'assets/kaykit/furniture/chair_stool_wood.gltf', 1.0, 'stations.gd _wardrobe'),
        ('cooking stove x1.1', 'assets/kaykit/restaurant/stove_multi.gltf', 1.1, 'stations.gd _cooking'),
        ('cooking table x1.1', 'assets/kaykit/restaurant/kitchentable_A.gltf', 1.1, 'stations.gd _cooking'),
        ('station sign x1.4', 'assets/custom/farm/sign.glb', 1.4, 'stations.gd _sign'),
        ('workbench x1.0', 'assets/custom/farm/workbench.glb', 1.0, 'stations.gd _workbench'),
        ('KayKit barrel x5', 'assets/kaykit/medieval/decoration/props/barrel.gltf', 5.0, 'stations/world fallback'),
        ('KayKit crate_A_big x5', 'assets/kaykit/medieval/decoration/props/crate_A_big.gltf', 5.0, 'stations.gd _workbench'),
        ('KayKit well x6.5 (fallback)', 'assets/kaykit/medieval/buildings/yellow/building_well_yellow.gltf', 6.5, 'world_village._well fallback'),
        ('KayKit home_A x7 (fallback)', 'assets/kaykit/medieval/buildings/blue/building_home_A_blue.gltf', 7.0, 'world_village._building fallback'),
        ('KayKit tavern x7 (fallback)', 'assets/kaykit/medieval/buildings/yellow/building_tavern_yellow.gltf', 7.0, 'world_village._building fallback'),
        ('farm buildable windmill (KayKit x7)', 'assets/kaykit/medieval/buildings/yellow/building_windmill_yellow.gltf', 7.0, 'src/farm/build_catalogue.gd'),
        ('farm buildable well (KayKit x4.5)', 'assets/kaykit/medieval/buildings/yellow/building_well_yellow.gltf', 4.5, 'build_catalogue.gd'),
        ('farm buildable tent (KayKit x7)', 'assets/kaykit/medieval/decoration/props/tent.gltf', 7.0, 'build_catalogue.gd'),
        ('trading booth (market_stall scaled to 2.6 m wide)', 'assets/custom/environment/buildings/market_stall.glb', 2.6 / 6.46, 'src/social/social_world.gd _build_trading_post'),
        ('community board (notice_board to 2.4 m wide)', 'assets/custom/environment/buildings/notice_board.glb', 2.4 / 3.38, 'social_world.gd'),
        ('trading post lantern_post (to 2.8 m tall)', 'assets/custom/environment/decor/lantern_post.glb', 2.8 / 1.63, 'social_world.gd'),
        ('notice board scaled to 2.6 m wide', 'assets/custom/environment/buildings/notice_board.glb', 2.6 / 3.38, 'social_world.gd help board'),
    ]
    res['placed'] = []
    for label, f, sc, where in placed:
        fp = os.path.join(ROOT, f)
        if not os.path.exists(fp):
            continue
        try:
            r = measure(fp)
        except Exception as e:
            res['placed'].append({'file': label, 'error': str(e)}); continue
        for k in ('w', 'h', 'd', 'ymin', 'ymax', 'eaves', 'ridge'):
            if k in r: r[k] *= sc
        for dd in r['doors'] + r['windows']:
            for k in dd:
                if k != 'mat': dd[k] *= sc
        r['file'] = label + '.xxx'; r['where'] = where
        res['placed'].append(r)
    lines = []
    for name in res:
        lines.append('\n## %s  (player = %.2f m)\n' % (name, PLAYER_H))
        lines.append('| asset | W | H | D | H / player | eaves | ridge | door leaf h x w (base y) | windows: n, lowest sill, typical h x w |')
        lines.append('|---|---|---|---|---|---|---|---|---|')
        for r in res[name]:
            if 'error' in r:
                lines.append('| %s | ERROR %s |' % (os.path.basename(r['file']), r['error'])); continue
            d = '; '.join('%.2f x %.2f (%.2f)' % (x['h'], x['w'], x['base']) for x in r['doors'][:3]) or '-'
            if r['windows']:
                ws = r['windows']
                w = '%d, sill %.2f, %.2f x %.2f' % (len(ws), ws[0]['sill'], float(np.median([x['h'] for x in ws])), float(np.median([x['w'] for x in ws])))
            else:
                w = '-'
            lines.append('| %s | %.2f | %.2f | %.2f | %.2f | %s | %s | %s | %s |' % (
                os.path.basename(r['file'])[:-4], r['w'], r['h'], r['d'], r['ymax'] / PLAYER_H,
                fmt(r.get('eaves')), fmt(r.get('ridge')), d, w))
    text = '\n'.join(lines)
    print(text)
    if '--md' in sys.argv:
        open(sys.argv[sys.argv.index('--md') + 1], 'w').write(text + '\n')
    if '--json' in sys.argv:
        json.dump(res, open(sys.argv[sys.argv.index('--json') + 1], 'w'), indent=1, default=float)


if __name__ == '__main__':
    main()
