#!/usr/bin/env python3
"""Turns a Blender .glb into the parts the head unit's 3D scene draws. Needs numpy.

usage: glb_to_car_mesh.py thing.glb <output folder> [--kind model|ground|edging|prop] [--model "Name"]
                          [--spacing metres] [--offset metres] [--length metres]

--kind model  (the default) a moving model: a car, a dinosaur... Four tyres called Tyre_FL, Tyre_FR, Tyre_RL,
              Tyre_RR make wheels that turn and steer; leave them all out for a model without wheels.
--kind ground a road tile that repeats along the way: its length is read from the model.
--kind edging a strip along the road's edge (kerbs, a verge, a barrier) that repeats; modelled for the left side.
--kind prop   something repeated beside the road (a lamp post, a tree); modelled for the left side.

Each .bin: uint32 vertices, uint32 indices, then float32 position+normal per vertex, then uint32 indices.
Parts are named <group>_<material>.bin: a model has body_, roof_ and wheel<corner>_ groups, scenery has part_.
"""
import sys, os, json, struct, re
import numpy as np


def arg(flag, default=None):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


if len(sys.argv) < 3:
    sys.exit(__doc__)
src, dst = sys.argv[1:3]
kind = arg('--kind', 'model')
if kind not in ('model', 'ground', 'edging', 'prop'):
    sys.exit('--kind must be model, ground, edging or prop')
name = arg('--model', os.path.splitext(os.path.basename(src))[0])

b = open(src, 'rb').read()
if b[:4] != b'glTF':
    sys.exit('Not a .glb file: export as glTF Binary (.glb) from Blender')
n = struct.unpack_from('<I', b, 12)[0]
g = json.loads(b[20:20 + n]); blob = b[28 + n:]


def acc(i):
    a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]
    dt = np.dtype({5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]); k = {'SCALAR': 1, 'VEC3': 3}[a['type']]
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0); stride = v.get('byteStride', dt.itemsize * k)
    idx = off + np.arange(a['count'])[:, None] * stride + np.arange(dt.itemsize * k)
    return np.frombuffer(blob, 'u1')[idx].view(dt).reshape(a['count'], k)


def local(nd):
    if 'matrix' in nd: return np.array(nd['matrix'], float).reshape(4, 4).T
    x, y, z, w = nd.get('rotation', [0, 0, 0, 1])
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M = np.eye(4); M[:3, :3] = R * np.array(nd.get('scale', [1, 1, 1])); M[:3, 3] = nd.get('translation', [0, 0, 0]); return M


def matname(pr):
    if 'material' not in pr: return 'trim'
    m = g['materials'][pr['material']].get('name', 'trim')
    m = re.sub(r'^MAT_', '', m, flags=re.I).lower()
    return re.sub(r'[^a-z0-9]', '', m) or 'trim'


meshes = []
moves = {}                                          # Move_yaw, Move_tilt, Move_pitch [_<percent>]: the whole model moves
def walk(i, P):
    nd = g['nodes'][i]; M = P @ local(nd)
    nm = nd.get('name', '')
    if nm.lower().startswith('move_'):
        bits = nm.split('.')[0].split('_')
        if len(bits) < 2 or bits[1].lower() not in ('yaw', 'tilt', 'pitch'):
            sys.exit('Cannot read "' + nm + '": name it Move_yaw, Move_tilt or Move_pitch (an Empty is best)')
        pct = 100
        if len(bits) > 2 and bits[2].isdigit(): pct = min(200, int(bits[2]))
        moves[bits[1].lower()] = round(pct / 100, 2)
        for c in nd.get('children', []): walk(c, M)
        return                                      # a Move_ object is only a marker: it is not drawn
    if 'mesh' in nd:
        A = M[:3, :3]
        for pr in g['meshes'][nd['mesh']]['primitives']:
            if 'indices' not in pr or 'NORMAL' not in pr['attributes']:
                continue
            V = acc(pr['attributes']['POSITION']) @ A.T + M[:3, 3]
            N = acc(pr['attributes']['NORMAL']) @ np.linalg.inv(A)
            N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            F = acc(pr['indices']).astype(np.int64).reshape(-1, 3)
            if np.linalg.det(A) < 0: F = F[:, ::-1]
            meshes.append((nd.get('name', ''), matname(pr), V, N, F))
    for c in nd.get('children', []): walk(c, M)
for r in g['scenes'][g.get('scene', 0)]['nodes']: walk(r, np.eye(4))
if not meshes:
    sys.exit('No meshes found in the file (were Normals ticked on export?)')

info = {'name': name, 'kind': kind}
groups = {}
if kind == 'model':
    # wheels: all four tyres, or none (a model with no wheels)
    have = [c for c in ('FL', 'FR', 'RL', 'RR') if any(m[0] == 'Tyre_' + c for m in meshes)]
    if have and len(have) < 4:
        sys.exit('Only some tyres found (' + ', '.join(have) + '): name all four Tyre_FL, Tyre_FR, Tyre_RL, Tyre_RR, or none')
    centre = {}
    for c in have:
        P = np.vstack([m[2] for m in meshes if m[0] == 'Tyre_' + c]); centre[c] = (P.min(0) + P.max(0)) / 2
        print(c, np.round(centre[c], 3))
    # Tied parts: an object named Tie_<value>_<action>[_anything] moves with one of the car's values (see the model
    # README). Each is its own group (tie0, tie1 ...), kept apart and measured from its pivot: the end nearest the front
    # for stretch, its middle for everything else.
    VALUES = ('speed', 'rpm', 'throttle', 'steer', 'brake', 'handbrake', 'lights', 'highbeam', 'left', 'right',
              'reverse', 'roof', 'doors', 'doorleft', 'doorright', 'dsc', 'yaw', 'lean', 'pitch', 'boost', 'coolant',
              'oil', 'fuel', 'sport', 'fog', 'cruise', 'locked', 'running', 'night', 'parking', 'dscoff')
    ACTIONS = ('stretch', 'grow', 'glow', 'show', 'hide', 'spin', 'roll', 'turn', 'tilt', 'lean')
    ties = []
    tieOf = {}
    for nm, mat, V, N, F in meshes:
        if not nm.lower().startswith('tie_'): continue
        bits = nm.split('_')
        if len(bits) < 3 or bits[1].lower() not in VALUES or bits[2].lower().split('.')[0] not in ACTIONS:
            sys.exit('Cannot read "' + nm + '": name it Tie_<value>_<action>, value one of ' + ', '.join(VALUES)
                     + ', action one of ' + ', '.join(ACTIONS))
        val, act = bits[1].lower(), bits[2].lower().split('.')[0]
        if act in ('spin', 'roll') and val not in ('speed', 'rpm'):
            sys.exit('"' + nm + '": spin and roll go with speed or rpm only')
        key = nm.split('.')[0]                     # Tie_speed_stretch and Tie_speed_stretch.001 are separate objects
        if key not in tieOf:
            tieOf[key] = {'group': 'tie%d' % len(tieOf), 'value': val, 'action': act, 'pts': []}
        tieOf[key]['pts'].append(V)
    for key, t in tieOf.items():
        P = np.vstack(t.pop('pts'))
        mid = (P.min(0) + P.max(0)) / 2
        t['at'] = [round(float(x), 3) for x in (np.array([mid[0], mid[1], P[:, 2].max()]) if t['action'] == 'stretch' else mid)]
        ties.append(t)
        print(key, '->', t['value'], t['action'], t['at'])
    if ties:
        info['ties'] = ties
    if moves:
        info['move'] = moves
        print('whole model moves:', moves)
    for nm, mat, V, N, F in meshes:
        if nm.startswith('Logo_'): continue          # textured roundels: not used
        if nm.lower().startswith('tie_'):
            t = tieOf[nm.split('.')[0]]
            groups.setdefault(t['group'] + '_' + ('paint' if mat == 'body' else mat), []).append((V - np.array(t['at']), N, F)); continue
        if centre and nm.startswith(('Rim_', 'Tyre_', 'Brake_')) and nm[-2:] in centre:
            grp = 'wheel' + nm[-2:].lower(); V = V - centre[nm[-2:]]
        elif nm.startswith(('Roof_Fabric', 'Door_Glass')): grp = 'roof'
        else: grp = 'body'
        if mat == 'indicators':                    # each side blinks on its own; +x is the left
            mat = 'chrome' if nm.startswith('Badge') else mat + ('l' if V[:, 0].mean() > 0 else 'r')
        if mat == 'body': mat = 'paint'
        groups.setdefault(grp + '_' + mat, []).append((V, N, F))
    if centre:
        info['wheels'] = {c.lower(): [round(float(x), 3) for x in centre[c]] for c in centre}
else:
    allV = np.vstack([m[2] for m in meshes])
    lo, hi = allV.min(0), allV.max(0)
    shift = np.zeros(3)
    if kind in ('ground', 'edging'):               # a tile starts at z = 0 and repeats every "length" metres
        shift[2] = -lo[2]
        info['length'] = round(float(arg('--length', hi[2] - lo[2])), 3)
        if info['length'] < 0.05: sys.exit('The tile is too short along the road (its length is measured along -Y in Blender)')
        if kind == 'ground': info['width'] = round(float(hi[0] - lo[0]), 3)
    else:
        info['spacing'] = round(float(arg('--spacing', 10)), 2)
        info['offset'] = round(float(arg('--offset', 1)), 2)
    for nm, mat, V, N, F in meshes:
        groups.setdefault('part_' + mat, []).append((V + shift, N, F))

os.makedirs(dst, exist_ok=True)
for key, parts in sorted(groups.items()):
    base = 0; vs = []; fs = []
    for V, N, F in parts:
        vs.append(np.hstack([V, N])); fs.append(F + base); base += len(V)
    V = np.vstack(vs).astype('<f4'); F = np.vstack(fs).astype('<u4')
    open(os.path.join(dst, key + '.bin'), 'wb').write(struct.pack('<II', len(V), F.size) + V.tobytes() + F.tobytes())
    print(key, len(F))
json.dump(info, open(os.path.join(dst, 'model.json'), 'w'), indent=2)
