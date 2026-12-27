#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""Turns a Blender .glb into the parts the head unit's 3D scene draws. Needs numpy.

usage: glb_to_car_mesh.py thing.glb <output folder> [--kind model|ground|edging|prop|fx] [--model "Name"]
                          [--spacing metres] [--offset metres] [--length metres]
                          [--place x,y,z] [--rot x,y,z] [--scale s] [--behaviour thing.behaviour.json]

--kind model  (the default) a moving model: a car, a dinosaur... Four tyres called Tyre_FL, Tyre_FR, Tyre_RL,
              Tyre_RR make wheels that turn and steer; leave them all out for a model without wheels.
--kind ground a road tile that repeats along the way: its length is read from the model.
--kind edging a strip along the road's edge (kerbs, a verge, a barrier) that repeats; modelled for the left side.
--kind prop   something repeated beside the road (a lamp post, a tree); modelled for the left side.
--kind fx     an effect (a scan line, speed lines, sparks): how it moves by itself is its "motion" (see below).

Every kind can have parts that follow the car:
  Tie_<value>_<action>[+<value>_<action>...][_name]   one part (Tie_speed_grow+rpm_glow follows two values)
and the items that repeat or stand in the scene (ground, edging, prop, fx) can also have markers (Empties):
  Scroll_<value>                    what moves it along the road (the road's speed when it is left out)
  Drive_<value>_<action>[+...]      the whole item follows a value (it grows, glows, shows ...)
  Motion_<scroll|sweep|none>[_rate] (fx only) how an effect moves by itself; a sweep also needs Sweep_from, Sweep_to
Any kind can have an Empty named Anchor: where the item sits on the widget by default (its position and size).

Ranges, motion and the default place come from <name>.behaviour.json beside the .glb (or --behaviour):
  { "ranges": { "<Tie name>|Drive|Scroll|*": { "<value>[_<action>]": { "from": 60, "to": 120, "amount": 0.5 } } },
    "motion": { "type": "scroll|sweep|none", "rate": 4, "length": 14, "from": [x,y,z], "to": [x,y,z] },
    "place":  { "pos": [0,0,0], "rot": [0,0,0], "scale": 1 },
    "colours": { "<material>": "#rrggbb" }, "alpha": { "<material>": 0.35 } }
from and to are in the value's own units (mph, rpm, bar, degrees C, per cent; 0..1 for the rest); amount is how
far lift, slide and push go at full, in metres (standard 1).

Each .bin: uint32 vertices, uint32 indices, then float32 position+normal per vertex, then uint32 indices, then (only a
part painted with a colour attribute) four bytes of colour per vertex.
Parts are named <group>_<material>.bin: a model has body_, roof_ and wheel<corner>_ groups, scenery has part_, and
every tied part is its own tie<n>_ group.
"""
import sys, os, json, struct, re
import numpy as np


def arg(flag, default=None):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


if len(sys.argv) < 3:
    sys.exit(__doc__)
src, dst = sys.argv[1:3]
kind = arg('--kind', 'model')
if kind not in ('model', 'ground', 'edging', 'prop', 'fx'):
    sys.exit('--kind must be model, ground, edging, prop or fx')
name = arg('--model', os.path.splitext(os.path.basename(src))[0])

EDITOR = '--objects' in sys.argv                    # for the Studio's Model editor: every object kept apart (o<n>_...), textures and colours too
def from_obj(path):
    """An .obj with its .mtl, as the same thing a .glb gives: objects of [name, material, points, normals, triangles, picture places]"""
    V = []; T = []; N = []; out = []; mats = {}; ob = mt = ''; cur = {}
    here = os.path.dirname(path)
    def num(l): return [float(x) for x in l.split()]
    def flush():
        for (o, m), fs in cur.items():
            key = {}; vs = []; F = []; miss = False
            for f in fs:
                ids = []
                for c in f:
                    if c not in key: key[c] = len(vs); vs.append(c)
                    ids.append(key[c])
                for i in range(1, len(ids) - 1): F.append((ids[0], ids[i], ids[i + 1]))
            P = np.array([V[c[0]] for c in vs], float); F = np.array(F, np.int64)
            if not len(F): continue
            U = np.array([T[c[1]][:2] if c[1] is not None and c[1] < len(T) else (0, 0) for c in vs], float)
            if all(c[2] is not None and c[2] < len(N) for c in vs): Q = np.array([N[c[2]] for c in vs], float)
            else:
                P, U, F = P[F.ravel()], U[F.ravel()], np.arange(F.size).reshape(-1, 3)
                q = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); Q = np.repeat(q, 3, 0)
            Q = Q / np.maximum(np.linalg.norm(Q, axis=1, keepdims=True), 1e-9); out.append((o, m, P, Q, F, U if T else None))
    for line in open(path, errors='replace'):
        t = line.split(None, 1)
        if len(t) < 2: continue
        k, r = t[0], t[1].strip()
        if k == 'v': V.append(num(r)[:3])
        elif k == 'vt': T.append(num(r))
        elif k == 'vn': N.append(num(r)[:3])
        elif k in ('o', 'g'): ob = r
        elif k == 'usemtl': mt = r
        elif k == 'mtllib':
            for f in (r, os.path.basename(r)):
                f = os.path.join(here, f)
                if os.path.exists(f):
                    m = None
                    for l in open(f, errors='replace'):
                        w = l.split(None, 1)
                        if len(w) < 2: continue
                        if w[0] == 'newmtl': m = mats.setdefault(w[1].strip(), {})
                        elif m is None: continue
                        elif w[0] == 'Kd': m['colour'] = num(w[1])[:3]
                        elif w[0] == 'd': m['alpha'] = float(w[1].split()[0])
                        elif w[0].lower() == 'map_kd': m['map'] = os.path.join(here, os.path.basename(w[1].strip().replace('\\', '/').split('/')[-1]))
                    break
        elif k == 'f':
            f = []
            for c in r.split():
                q = (c.split('/') + ['', ''])[:3]; f.append(tuple((int(x) - 1 if int(x) > 0 else int(x) + len(a)) if x else None for x, a in zip(q, (V, T, N))))
            cur.setdefault((ob, mt), []).append(f)
    flush()
    return out, mats
def from_stl(path):
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 80)[0] if len(b) > 84 else 0
    if len(b) == 84 + n * 50: P = np.frombuffer(b, np.dtype([('n', '<f4', 3), ('v', '<f4', (3, 3)), ('a', '<u2')]), n, 84)['v'].reshape(-1, 3).astype(float)
    else: P = np.array([[float(x) for x in l.split()[1:4]] for l in b.decode('ascii', 'replace').splitlines() if l.strip().startswith('vertex')], float)
    if not len(P): sys.exit('no triangles found in it')
    P = P[:, [0, 2, 1]] * [1, 1, -1]                # these are usually drawn with z up
    q = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); Q = np.repeat(q, 3, 0); Q /= np.maximum(np.linalg.norm(Q, axis=1, keepdims=True), 1e-9)
    return [('', '', P, Q, np.arange(len(P)).reshape(-1, 3), None)], {}
ready = None
if EDITOR and src.lower().endswith('.zip'):          # as downloaded: the best file inside is used
    import zipfile
    box = os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), 'unzipped')
    try: z = zipfile.ZipFile(src)
    except zipfile.BadZipFile: sys.exit('it is not a zip file, or the download did not finish')
    for i in z.infolist():
        if i.is_dir() or i.file_size > 600 * 1024 * 1024 or '..' in i.filename or i.filename.startswith(('/', '\\')): continue
        z.extract(i, box)
    found = [os.path.join(r, f) for r, _, fs in os.walk(box) for f in fs]
    src = next((f for e in ('.glb', '.gltf', '.fbx', '.obj', '.blend', '.dae', '.stl') for f in sorted(found, key=os.path.getsize, reverse=True) if f.lower().endswith(e)), None)
    if not src: sys.exit('no 3D model found inside the zip (it needs a GLB, GLTF, FBX, OBJ, STL or Blender file)')
if EDITOR and src.lower().endswith(('.fbx', '.blend', '.dae')): print(src); sys.exit(3)
buffers = []
if EDITOR and src.lower().endswith('.obj'): ready = from_obj(src)
elif EDITOR and src.lower().endswith('.stl'): ready = from_stl(src)
elif EDITOR and src.lower().endswith('.gltf'):
    import base64, urllib.parse
    g = json.load(open(src, encoding='utf-8'))
    for bf in g.get('buffers', []):
        u = bf.get('uri', '')
        buffers.append(base64.b64decode(u.split(',', 1)[1]) if u.startswith('data:') else open(os.path.join(os.path.dirname(src), urllib.parse.unquote(u)), 'rb').read())
    blob = buffers[0] if buffers else b''
else:
    b = open(src, 'rb').read()
    if b[:4] != b'glTF':
        sys.exit('Not a .glb file: export as glTF Binary (.glb) from Blender')
    n = struct.unpack_from('<I', b, 12)[0]
    g = json.loads(b[20:20 + n]); blob = b[28 + n:]
if not ready and any(x in g.get('extensionsRequired', []) for x in ('KHR_draco_mesh_compression', 'EXT_meshopt_compression')):
    sys.exit('this file is squashed (compressed) in a way that cannot be read here: export it again with compression off')


def acc(i):
    a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]
    data = buffers[v.get('buffer', 0)] if buffers else blob
    dt = np.dtype({5120: 'i1', 5122: '<i2', 5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]); k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0); stride = v.get('byteStride', dt.itemsize * k)
    idx = off + np.arange(a['count'])[:, None] * stride + np.arange(dt.itemsize * k)
    return np.frombuffer(data, 'u1')[idx].view(dt).reshape(a['count'], k)


def local(nd):
    if 'matrix' in nd: return np.array(nd['matrix'], float).reshape(4, 4).T
    x, y, z, w = nd.get('rotation', [0, 0, 0, 1])
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M = np.eye(4); M[:3, :3] = R * np.array(nd.get('scale', [1, 1, 1])); M[:3, 3] = nd.get('translation', [0, 0, 0]); return M


def matname(pr):
    if 'material' not in pr: return 'trim'
    m = g['materials'][pr['material']].get('name', 'trim')
    if EDITOR and not re.search('[a-z0-9]', re.sub(r'^MAT_', '', m, flags=re.I), re.I): m = 'material%d' % pr['material']
    m = re.sub(r'^MAT_', '', m, flags=re.I).lower()
    return re.sub(r'[^a-z0-9]', '', m) or 'trim'



# ---- what a part can follow, and what it can do (the README tables) ----
VALUES = ('speed', 'rpm', 'throttle', 'steer', 'brake', 'handbrake', 'lights', 'highbeam', 'left', 'right',
          'reverse', 'roof', 'doors', 'doorleft', 'doorright', 'dsc', 'yaw', 'lean', 'pitch', 'boost', 'coolant',
          'oil', 'fuel', 'sport', 'fog', 'cruise', 'locked', 'running', 'night', 'parking', 'dscoff')
ACTIONS = ('stretch', 'grow', 'glow', 'show', 'hide', 'spin', 'roll', 'turn', 'tilt', 'lean', 'lift', 'slide', 'push', 'colour')


def parse_drivers(nm, prefix):
    """Tie_speed_grow+rpm_glow_left -> [{'value':'speed','action':'grow'}, {'value':'rpm','action':'glow'}]"""
    base = nm.split('.')[0]
    body = base[len(prefix):]
    toks = body.split('+')
    out = []
    for i, tok in enumerate(toks):
        bits = tok.split('_')
        if len(bits) < 2 or bits[0].lower() not in VALUES or bits[1].lower() not in ACTIONS:
            sys.exit('Cannot read "' + nm + '": name it ' + prefix + '<value>_<action> (more than one joined with +), value one of '
                     + ', '.join(VALUES) + ', action one of ' + ', '.join(ACTIONS))
        if i < len(toks) - 1 and len(bits) != 2:
            sys.exit('Cannot read "' + nm + '": only the last part of a + name can have a name of your own after the action')
        out.append({'value': bits[0].lower(), 'action': bits[1].lower()})
    return out


def read_behaviour():
    """<name>.behaviour.json beside the .glb (or --behaviour): ranges, motion and the default place. Checked here."""
    path = arg('--behaviour', os.path.splitext(src)[0] + '.behaviour.json')
    if not os.path.exists(path):
        if '--behaviour' in sys.argv: sys.exit('No such file: ' + path)
        return {}
    try:
        bh = json.load(open(path))
    except ValueError as e:
        sys.exit(path + ' is not valid JSON: ' + str(e))
    rg = bh.get('ranges', {})
    if not isinstance(rg, dict): sys.exit('"ranges" in ' + path + ' must be an object')
    for who, ent in rg.items():
        if not isinstance(ent, dict): sys.exit('ranges["' + who + '"] must be an object of value: { from, to }')
        for key, r in ent.items():
            bits = key.split('_')
            if bits[0] not in VALUES or (len(bits) > 1 and (len(bits) != 2 or bits[1] not in ACTIONS + ('scroll',))):
                sys.exit('ranges["' + who + '"]["' + key + '"]: use a value (or value_action), value one of ' + ', '.join(VALUES))
            if not isinstance(r, dict) or any(k not in ('from', 'to', 'amount') for k in r) \
               or any(not isinstance(v, (int, float)) for v in r.values()):
                sys.exit('ranges["' + who + '"]["' + key + '"] must be numbers: { "from": .., "to": .., "amount": .. }')
    return bh


def vec(text, what):
    try:
        v = [float(x) for x in text.split(',')]
        assert len(v) == 3
        return v
    except Exception:
        sys.exit(what + ' needs three numbers, like 0,0.5,0')

behaviour = read_behaviour()
places = {}                                        # where each point sits on its picture, by the mesh's own array of points
picked = {}                                        # the file's own look for a material: colour, rough, metal, alpha, pictures
paint = {}                                         # painted colours, by the mesh's own array of points
meshes = []
moves = {}                                          # Move_yaw, Move_tilt, Move_pitch [_<percent>]: the whole model moves
markers = {}                                        # Scroll_, Drive_, Anchor, Motion_, Sweep_from, Sweep_to: Empties, not drawn
def picture(i):                                     # the bytes of a picture in the file, and its ending
    im = g['images'][g['textures'][i].get('source', g['textures'][i].get('extensions', {}).get('EXT_texture_webp', {}).get('source', 0))]
    if 'bufferView' in im:
        v = g['bufferViews'][im['bufferView']]; d = buffers[v.get('buffer', 0)] if buffers else blob; o = v.get('byteOffset', 0); d = bytes(d[o:o + v['byteLength']])
    elif im.get('uri', '').startswith('data:'):
        import base64; d = base64.b64decode(im['uri'].split(',', 1)[1])
    else:
        import urllib.parse; f = os.path.join(os.path.dirname(src), urllib.parse.unquote(im.get('uri', '')))
        if not os.path.exists(f): return None
        d = open(f, 'rb').read()
    return d, '.png' if d[:4] == b'\x89PNG' else '.webp' if d[8:12] == b'WEBP' else '.jpg'
def srgb(c): return '#' + ''.join('%02X' % int(round(255 * min(1, max(0, 12.92 * x if x <= .0031308 else 1.055 * x ** (1 / 2.4) - .055)))) for x in c[:3])
def remember(pr):
    if 'material' not in pr: return
    k = matname(pr)
    if k in picked: return
    m = g['materials'][pr['material']]; p = m.get('pbrMetallicRoughness', {}); q = picked[k] = {'colour': srgb(p.get('baseColorFactor', [1, 1, 1])), 'rough': p.get('roughnessFactor', 1.0), 'metal': p.get('metallicFactor', 1.0)}
    if m.get('alphaMode') == 'BLEND' and len(p.get('baseColorFactor', [])) == 4 and p['baseColorFactor'][3] < .98: q['alpha'] = round(p['baseColorFactor'][3], 3)
    if max(m.get('emissiveFactor', [0])) > .05 and 'emissiveTexture' not in m: q['glow'] = 1; q['colour'] = srgb(m['emissiveFactor'])
    for w, t in (('', p.get('baseColorTexture')), ('__n', m.get('normalTexture')), ('__r', p.get('metallicRoughnessTexture'))):
        if t and t.get('texCoord', 0) == 0: q['pic' + w] = t['index']
def walk(i, P):
    nd = g['nodes'][i]; M = P @ local(nd)
    nm = nd.get('name', '')
    low = nm.lower()
    if low.startswith(('scroll_', 'drive_', 'anchor', 'motion_', 'sweep_from', 'sweep_to')):
        if 'mesh' in nd: sys.exit('"' + nm + '" is a marker: make it an Empty, not a mesh')
        if low.startswith('scroll_'): markers['scroll'] = nm
        elif low.startswith('drive_'): markers['drive'] = nm
        elif low.startswith('anchor'):
            A = M[:3, :3]
            markers['anchor'] = {'pos': [round(float(x), 3) for x in M[:3, 3]],
                                 'scale': round(float(np.cbrt(abs(np.linalg.det(A)))), 3)}
        elif low.startswith('motion_'): markers['motion'] = nm
        elif low.startswith('sweep_from'): markers['sweep_from'] = [round(float(x), 3) for x in M[:3, 3]]
        else: markers['sweep_to'] = [round(float(x), 3) for x in M[:3, 3]]
        for c in nd.get('children', []): walk(c, M)
        return                                      # a marker is only a marker: it is not drawn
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
            if EDITOR and pr.get('mode', 4) != 4: continue
            if EDITOR and ('indices' not in pr or 'NORMAL' not in pr['attributes']):      # plain triangles, or no normals: worked out here
                P0 = acc(pr['attributes']['POSITION']).astype(float); I0 = acc(pr['indices']).astype(np.int64).ravel() if 'indices' in pr else np.arange(len(P0) // 3 * 3)
                P0 = P0[I0]; q = np.cross(P0[1::3] - P0[::3], P0[2::3] - P0[::3]); N0 = np.repeat(q, 3, 0) + 1e-12
                V = P0 @ A.T + M[:3, 3]; N = N0 @ np.linalg.inv(A); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
                if 'TEXCOORD_0' in pr['attributes']: places[id(V)] = acc(pr['attributes']['TEXCOORD_0']).astype(float)[I0]
                remember(pr); meshes.append((nd.get('name', ''), matname(pr), V, N, np.arange(len(V)).reshape(-1, 3))); continue
            if 'indices' not in pr or 'NORMAL' not in pr['attributes']:
                continue
            V = acc(pr['attributes']['POSITION']) @ A.T + M[:3, 3]
            N = acc(pr['attributes']['NORMAL']) @ np.linalg.inv(A)
            N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            F = acc(pr['indices']).astype(np.int64).reshape(-1, 3)
            if np.linalg.det(A) < 0: F = F[:, ::-1]
            if 'COLOR_0' in pr['attributes']:         # painted in Blender (a colour attribute): it darkens and tints the material's own colour
                C = acc(pr['attributes']['COLOR_0'])
                C = C.astype(float) / (np.iinfo(C.dtype).max if C.dtype.kind == 'u' else 1)
                paint[id(V)] = np.clip(np.hstack([C, np.ones((len(C), 4))])[:, :4] if C.shape[1] < 4 else C, 0, 1)
            if id(V) in paint: N = np.hstack([N, paint[id(V)]])
            if EDITOR:
                remember(pr)
                if 'TEXCOORD_0' in pr['attributes']:
                    U = acc(pr['attributes']['TEXCOORD_0']); places[id(V)] = U.astype(float) / (np.iinfo(U.dtype).max if U.dtype.kind == 'u' else 1)
            meshes.append((nd.get('name', ''), matname(pr), V, N, F))
    for c in nd.get('children', []): walk(c, M)
if ready:
    for nm, mt, V, N, F, U in ready[0]:
        k = re.sub(r'[^a-z0-9]', '', re.sub(r'^MAT_', '', mt, flags=re.I).lower()) or 'trim'
        if U is not None: places[id(V)] = np.stack([U[:, 0], 1 - U[:, 1]], 1)
        meshes.append((nm, k, V, N, F)); m = ready[1].get(mt)
        if m and k not in picked:
            picked[k] = {'colour': '#' + ''.join('%02X' % int(255 * min(1, max(0, x))) for x in m.get('colour', [.8, .8, .8])), 'rough': .55, 'metal': 0}
            if m.get('alpha', 1) < .98: picked[k]['alpha'] = m['alpha']
            if m.get('map') and os.path.exists(m['map']): picked[k]['file'] = m['map']; picked[k]['colour'] = '#FFFFFF'
else:
    for r in g['scenes'][g.get('scene', 0)]['nodes'] if g.get('scenes') else range(len(g.get('nodes', []))): walk(r, np.eye(4))
if not meshes:
    sys.exit('No meshes found in the file (were Normals ticked on export?)')

info = {'name': name, 'kind': kind}
groups = {}
objects = []
if EDITOR:                                          # the look the file came with, and its pictures
    os.makedirs(dst, exist_ok=True)
    KNOWN = ('body', 'paint', 'roof', 'wheels', 'rims', 'tyres', 'brakes', 'glass', 'interior', 'seats', 'trim', 'chrome', 'exhaust', 'mirror', 'headlights', 'taillights', 'indicators', 'indicatorsl', 'indicatorsr', 'reverselamps')
    look = {k: {} for k in ('colours', 'rough', 'metal', 'alpha', 'glow', 'maps')}
    for k, q in picked.items():
        t = 'paint' if k == 'body' else k
        if t not in KNOWN[1:] or 'pic' in q or 'file' in q: look['colours'][t] = q['colour']; look['rough'][t] = round(q['rough'], 3); look['metal'][t] = round(q['metal'], 3)
        for a in ('alpha', 'glow'):
            if a in q: look[a][t] = q[a]
        e = None
        if 'file' in q: e = os.path.splitext(q['file'])[1].lower(); d0 = open(q['file'], 'rb').read()
        elif 'pic' in q:
            z = picture(q['pic'])
            if z: d0, e = z
        if not e: continue
        open(os.path.join(dst, 'tex_' + t + e), 'wb').write(d0); mp = {'file': 'tex_' + t + e}
        if 'pic__n' in q or 'pic__r' in q:
            for w in ('__n', '__r'):
                z = picture(q['pic' + w]) if 'pic' + w in q else None
                if z: open(os.path.join(dst, 'tex_' + t + w + z[1]), 'wb').write(z[0]); mp[w[2:]] = 'tex_' + t + w + z[1]
        look['maps'][t] = mp
    info['_look'] = look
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
    ties = []
    tieOf = {}
    for nm, mat, V, N, F in meshes:
        if not nm.lower().startswith('tie_'): continue
        drv = parse_drivers(nm, 'Tie_')
        key = nm.split('.')[0]                     # Tie_speed_stretch and Tie_speed_stretch.001 are one object, moving together
        if key not in tieOf:
            tieOf[key] = {'group': 'tie%d' % len(tieOf), 'name': key, 'drivers': drv, 'value': drv[0]['value'],
                          'action': drv[0]['action'], 'pts': []}
        tieOf[key]['pts'].append(V)
    for key, t in tieOf.items():
        P = np.vstack(t.pop('pts'))
        mid = (P.min(0) + P.max(0)) / 2
        t['at'] = [round(float(x), 3) for x in (np.array([mid[0], mid[1], P[:, 2].max()]) if any(d['action'] == 'stretch' for d in t['drivers']) else mid)]
        ties.append(t)
        print(key, '->', ' + '.join(d['value'] + ' ' + d['action'] for d in t['drivers']), t['at'])
    if ties:
        info['ties'] = ties
    if moves:
        info['move'] = moves
        print('whole model moves:', moves)
    # jointed models: <name>.behaviour.json beside the .glb, with objects named Part_<part name>
    bfile = os.path.splitext(src)[0] + '.behaviour.json'
    parts = {}
    if os.path.exists(bfile):
        beh = json.load(open(bfile))
        for i, p in enumerate(beh.get('parts', [])):
            if p.get('parent') and p['parent'] not in parts: sys.exit('List the parent of "%s" before it' % p['name'])
            p['group'] = 'p%d' % i; parts[p['name']] = p
            if p.get('bend'):                        # a bending part: its length is how far it runs back from its pivot
                Q = [m[2] for m in meshes if m[0].split('.')[0] == 'Part_' + p['name']]
                if Q: p['bend']['length'] = round(float(p['pivot'][2] - np.vstack(Q)[:, 2].min()), 3)
        info['colours'] = beh.pop('colours', {})
        info['behaviour'] = beh = {k: v for k, v in beh.items() if k not in ('ranges', 'place', 'alpha', 'rough', 'metal', 'glow')}
    for nm, mat, V, N, F in meshes:
        if nm.startswith('Logo_'): continue          # textured roundels: not used
        if nm.startswith('Part_'):
            part = parts.get(nm[5:].split('.')[0])
            if not part and not EDITOR: sys.exit('"' + nm + '" is not listed in ' + os.path.basename(bfile))
            if mat == 'indicators': mat += 'l' if V[:, 0].mean() > 0 else 'r'
            if part: groups.setdefault(part['group'] + '_' + ('paint' if mat == 'body' else mat), []).append((V - np.array(part['pivot']), N, F, places.get(id(V)))); continue
        if nm.lower().startswith('tie_'):
            t = tieOf[nm.split('.')[0]]
            groups.setdefault(t['group'] + '_' + ('paint' if mat == 'body' else mat), []).append((V - np.array(t['at']), N, F, places.get(id(V)))); continue
        if centre and nm.startswith(('Rim_', 'Tyre_', 'Brake_')) and nm[-2:] in centre:
            grp = 'wheel' + nm[-2:].lower(); W = V; V = V - centre[nm[-2:]]
            if id(W) in places: places[id(V)] = places[id(W)]
        elif nm.startswith(('Roof_Fabric', 'Door_Glass')): grp = 'roof'
        elif EDITOR:
            key = nm.split('.')[0] if re.search(r'\.\d+$', nm) and False else nm
            if key not in objects: objects.append(key)
            grp = 'o%d' % objects.index(key)
        else: grp = 'body'
        if mat == 'indicators':                    # each side blinks on its own; +x is the left
            mat = 'chrome' if nm.startswith('Badge') else mat + ('l' if V[:, 0].mean() > 0 else 'r')
        if mat == 'body': mat = 'paint'
        groups.setdefault(grp + '_' + mat, []).append((V, N, F, places.get(id(V))))
    if centre:
        info['wheels'] = {c.lower(): [round(float(x), 3) for x in centre[c]] for c in centre}
else:
    allV = np.vstack([m[2] for m in meshes])
    lo, hi = allV.min(0), allV.max(0)
    shift = np.zeros(3)
    motion = dict(behaviour.get('motion', {})) if kind == 'fx' else {}
    if kind == 'fx':
        mk = markers.get('motion')
        if mk:                                      # Motion_<scroll|sweep|none>[_<rate>]
            bits = mk.split('.')[0].split('_')
            if len(bits) < 2 or bits[1].lower() not in ('scroll', 'sweep', 'none'):
                sys.exit('Cannot read "' + mk + '": name it Motion_scroll, Motion_sweep or Motion_none (then _<rate> if you like)')
            motion.setdefault('type', bits[1].lower())
            if len(bits) > 2:
                try: motion.setdefault('rate', float(bits[2]))
                except ValueError: sys.exit('Cannot read the rate in "' + mk + '": a number after the type, like Motion_sweep_1.6')
        motion.setdefault('type', 'none')
        if motion['type'] not in ('scroll', 'sweep', 'none'):
            sys.exit('"motion.type" must be scroll, sweep or none')
        if motion['type'] == 'sweep':
            motion.setdefault('from', markers.get('sweep_from'))
            motion.setdefault('to', markers.get('sweep_to'))
            if not motion['from'] or not motion['to']:
                sys.exit('A sweep needs two Empties named Sweep_from and Sweep_to (or "from" and "to" in the behaviour.json)')
        motion.setdefault('rate', 1.0)
    if kind in ('ground', 'edging') or (kind == 'fx' and motion['type'] == 'scroll'):   # a tile starts at z = 0 and repeats every "length" metres
        shift[2] = -lo[2]
        dflt = motion.get('length', hi[2] - lo[2]) if kind == 'fx' else hi[2] - lo[2]
        info['length'] = round(float(arg('--length', dflt)), 3)
        if info['length'] < 0.05: sys.exit('The tile is too short along the road (its length is measured along -Y in Blender)')
        if kind == 'ground': info['width'] = round(float(hi[0] - lo[0]), 3)
    elif kind == 'prop':
        info['spacing'] = round(float(arg('--spacing', 10)), 2)
        info['offset'] = round(float(arg('--offset', 1)), 2)
    if kind == 'fx':
        motion.pop('length', None)
        info['motion'] = motion
        print('motion:', motion)

    # parts that follow the car, on any item: each is its own group, measured from its own pivot
    ties = []
    tieOf = {}
    for nm, mat, V, N, F in meshes:
        if not nm.lower().startswith('tie_'): continue
        drv = parse_drivers(nm, 'Tie_')
        key = nm.split('.')[0]
        if key not in tieOf:
            tieOf[key] = {'group': 'tie%d' % len(tieOf), 'name': key, 'drivers': drv, 'value': drv[0]['value'],
                          'action': drv[0]['action'], 'pts': []}
        tieOf[key]['pts'].append(V + shift)
    for key, t in tieOf.items():
        P = np.vstack(t.pop('pts'))
        mid = (P.min(0) + P.max(0)) / 2
        t['at'] = [round(float(x), 3) for x in (np.array([mid[0], mid[1], P[:, 2].max()]) if any(d['action'] == 'stretch' for d in t['drivers']) else mid)]
        ties.append(t)
        print(key, '->', ' + '.join(d['value'] + ' ' + d['action'] for d in t['drivers']), t['at'])
    if ties:
        info['ties'] = ties

    # the whole item: what scrolls it, and what it follows as one
    if 'scroll' in markers:
        bits = markers['scroll'].split('.')[0].split('_')
        if len(bits) < 2 or bits[1].lower() not in VALUES:
            sys.exit('Cannot read "' + markers['scroll'] + '": name it Scroll_<value>, value one of ' + ', '.join(VALUES))
        v = bits[1].lower()
        sc = {'value': v}
        rg = behaviour.get('ranges', {})
        for who in ('Scroll', '*'):
            r = (rg.get(who) or {}).get(v) or (rg.get(who) or {}).get(v + '_scroll')
            if r: sc.update({k: r[k] for k in ('from', 'to') if k in r}); break
        info['scroll'] = sc
        print('scrolls with', sc)
    if 'drive' in markers:
        info['drive'] = {'name': 'Drive', 'drivers': parse_drivers(markers['drive'], 'Drive_')}
        print('whole item follows', info['drive']['drivers'])

    for nm, mat, V, N, F in meshes:
        if nm.lower().startswith('tie_'):
            t = tieOf[nm.split('.')[0]]
            groups.setdefault(t['group'] + '_' + ('paint' if mat == 'body' else mat), []).append((V + shift - np.array(t['at']), N, F, places.get(id(V))))
        else:
            groups.setdefault('part_' + mat, []).append((V + shift, N, F, places.get(id(V))))

if kind == 'model' and ('scroll' in markers or 'drive' in markers):
    sys.exit('Scroll_ and Drive_ are for ground, edging, prop and fx. On a model, name each part Tie_<value>_<action>')

if EDITOR:
    if objects: info['objects'] = objects
    look = info.pop('_look')
    for k, v in look.items():
        v = {**v, **(info.get(k) or {})}
        if v: info[k] = v
# what is the same for every kind: the ranges, fixed colours and opacities, and the default place
if behaviour.get('ranges'): info['ranges'] = behaviour['ranges']
for k in ('colours', 'alpha', 'rough', 'metal', 'glow'):
    if isinstance(behaviour.get(k), dict): info[k] = {**(info.get(k) or {}), **behaviour[k]}
pl = {'pos': [0, 0, 0], 'rot': [0, 0, 0], 'scale': 1}
if 'anchor' in markers:
    pl['pos'] = markers['anchor']['pos']; pl['scale'] = markers['anchor']['scale']
bp = behaviour.get('place', {})
for k in ('pos', 'rot'):
    if isinstance(bp.get(k), list) and len(bp[k]) == 3: pl[k] = [float(x) for x in bp[k]]
if isinstance(bp.get('scale'), (int, float)): pl['scale'] = float(bp['scale'])
if '--place' in sys.argv: pl['pos'] = vec(arg('--place'), '--place')
if '--rot' in sys.argv: pl['rot'] = vec(arg('--rot'), '--rot')
if '--scale' in sys.argv: pl['scale'] = float(arg('--scale'))
info['place'] = pl
if kind == 'prop' and behaviour.get('repeat') is False: info['repeat'] = False
print('default place:', pl)

os.makedirs(dst, exist_ok=True)
for key, parts in sorted(groups.items()):
    base = 0; vs = []; fs = []; us = []; mapped = EDITOR and any(U is not None for _, _, _, U in parts)
    for V, N, F, U in parts:
        if N.shape[1] == 3: N = np.hstack([N, np.ones((len(N), 4))])
        vs.append(np.hstack([V, N])); fs.append(F + base); base += len(V)
        if mapped: us.append(np.stack([U[:, 0], 1 - U[:, 1]], 1) if U is not None else np.zeros((len(V), 2)))
    V = np.vstack(vs); F = np.vstack(fs).astype('<u4')
    open(os.path.join(dst, key + '.bin'), 'wb').write(struct.pack('<II', len(V), F.size) + V[:, :6].astype('<f4').tobytes() + F.tobytes()
         + (np.round(V[:, 6:] * 255).astype('u1').tobytes() if any(N.shape[1] > 3 for _, N, _, _ in parts) else b'')
         + (np.vstack(us).astype('<f4').tobytes() if mapped else b''))
    print(key, len(F))
json.dump(info, open(os.path.join(dst, 'model.json'), 'w'), indent=2)
