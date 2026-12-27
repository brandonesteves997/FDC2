#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""Makes the scenery that comes with the build: the road, kerbs, a lamp post, a tree, the two effects (scan line
and speed lines) and a race-track pack (a wide track, red and white kerbs, a tyre wall, Armco, a catch fence, a
grandstand, floodlights, billboards, a marshal post, a tyre stack and a start gantry).
Each is written as a .glb (the same kind of file Blender exports, so it also serves as an example to open in
Blender) and then turned into a scenery folder with glb_to_car_mesh.py. Needs numpy.

usage: make_default_scenery.py <output root>      (writes <root>/ground/road, edging/kerbs, prop/lamp_post, prop/tree,
                                                    fx/scan_line, fx/speed_lines, and the race-track pack)

Sizes match the road the head unit drew before: 4.8 m wide, kerbs from its edge outwards.
Coordinates as glTF: +Y up, +Z forward along the road, +X to the left. Scenery is modelled for the left side.
"""
import sys, os, json, struct, subprocess
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))


def quad(p0, p1, p2, p3):                     # two triangles, flat normal (counter-clockwise seen from the front)
    V = np.array([p0, p1, p2, p3], float)
    n = np.cross(V[1] - V[0], V[2] - V[0]); n /= max(np.linalg.norm(n), 1e-9)
    return V, np.tile(n, (4, 1)), np.array([[0, 1, 2], [0, 2, 3]])


def box(x0, x1, y0, y1, z0, z1):
    P = lambda x, y, z: (x, y, z)
    faces = [quad(P(x0, y1, z0), P(x0, y1, z1), P(x1, y1, z1), P(x1, y1, z0)),     # top
             quad(P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1)),     # bottom
             quad(P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)),     # front (+z)
             quad(P(x1, y0, z0), P(x0, y0, z0), P(x0, y1, z0), P(x1, y1, z0)),     # back
             quad(P(x1, y0, z1), P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1)),     # +x
             quad(P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0))]     # -x
    return join(faces)


def flat(x0, x1, z0, z1, y=0.0):                # a flat strip on the ground, facing up
    return join([quad((x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0))])


def cylinder(r, y0, y1, seg=10, x=0.0, z=0.0):
    out = []
    for i in range(seg):
        a0, a1 = 2 * np.pi * i / seg, 2 * np.pi * (i + 1) / seg
        p = lambda a, y: (x + r * np.cos(a), y, z + r * np.sin(a))
        out.append(quad(p(a0, y0), p(a0, y1), p(a1, y1), p(a1, y0)))
        out.append(quad((x, y1, z), (x, y1, z), p(a0, y1), p(a1, y1)))
    return join(out)


def sphere(r, cx, cy, cz, seg=10, ring=7):
    out = []
    for j in range(ring):
        t0, t1 = np.pi * j / ring, np.pi * (j + 1) / ring
        for i in range(seg):
            a0, a1 = 2 * np.pi * i / seg, 2 * np.pi * (i + 1) / seg
            p = lambda t, a: (cx + r * np.sin(t) * np.cos(a), cy + r * np.cos(t), cz + r * np.sin(t) * np.sin(a))
            out.append(quad(p(t0, a0), p(t0, a1), p(t1, a1), p(t1, a0)))
    return join(out)


def join(parts):
    Vs, Ns, Fs, base = [], [], [], 0
    for V, N, F in parts:
        Vs.append(V); Ns.append(N); Fs.append(F + base); base += len(V)
    return np.vstack(Vs), np.vstack(Ns), np.vstack(Fs)


def write_glb(path, objects, empties=()):
    """objects: list of (node name, material name, (V, N, F)); empties: list of (node name, [x, y, z]) markers"""
    mats = sorted({m for _, m, _ in objects})
    blob = b''; views = []; accs = []; meshes = []; nodes = []
    def add(arr, target, comp, typ):
        nonlocal blob
        while len(blob) % 4: blob += b'\0'
        data = arr.tobytes(); views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(data), 'target': target})
        blob += data
        a = {'bufferView': len(views) - 1, 'componentType': comp, 'count': int(arr.shape[0]) if typ != 'SCALAR' else int(arr.size), 'type': typ}
        if typ == 'VEC3': a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
        accs.append(a); return len(accs) - 1
    for nm, mat, (V, N, F) in objects:
        pa = add(V.astype('<f4'), 34962, 5126, 'VEC3'); na = add(N.astype('<f4'), 34962, 5126, 'VEC3')
        ia = add(F.astype('<u4').reshape(-1), 34963, 5125, 'SCALAR')
        meshes.append({'primitives': [{'attributes': {'POSITION': pa, 'NORMAL': na}, 'indices': ia, 'material': mats.index(mat)}]})
        nodes.append({'name': nm, 'mesh': len(meshes) - 1})
    for nm, at in empties:
        nodes.append({'name': nm, 'translation': [float(x) for x in at]})
    while len(blob) % 4: blob += b'\0'
    gl = {'asset': {'version': '2.0', 'generator': 'FDC2 make_default_scenery.py'}, 'scene': 0,
          'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes,
          'materials': [{'name': 'MAT_' + m[0].upper() + m[1:]} for m in mats],
          'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}]}
    js = json.dumps(gl).encode()
    while len(js) % 4: js += b' '
    out = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
    out += struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + blob
    open(path, 'wb').write(out)


def road():                                     # 2 m tile: surface, edge lines, a 1 m centre dash
    return [('Surface', 'surface', flat(-2.4, 2.4, 0, 2)),
            ('Edge_L', 'lines', flat(2.25, 2.35, 0, 2, 0.004)),
            ('Edge_R', 'lines', flat(-2.35, -2.25, 0, 2, 0.004)),
            ('Centre', 'lines', flat(-0.06, 0.06, 0, 1, 0.004))]


def kerbs():                                    # 1 m tile from the road's edge outwards: two stripes and a small post
    return [('Stripe_A', 'stripe', box(0, 0.32, 0, 0.04, 0, 0.5)),
            ('Stripe_B', 'stripe2', box(0, 0.32, 0, 0.04, 0.5, 1.0)),
            ('Verge', 'verge', flat(0.32, 3.0, 0, 1, 0.002)),     # wide enough for the trees (2 m out) and lamp posts to stand on
            ('Post', 'posts', box(0.58, 0.66, 0, 0.12, 0.45, 0.53))]


def lamp_post():                                # stands at the origin; the arm reaches over the road (-x)
    return [('Pole', 'pole', cylinder(0.05, 0, 2.05, 8)),
            ('Arm', 'pole', box(-0.48, 0.0, 1.98, 2.06, -0.03, 0.03)),
            ('Lamp', 'lamp', box(-0.6, -0.4, 1.94, 2.0, -0.07, 0.07))]


def tree():
    return [('Trunk', 'trunk', cylinder(0.08, 0, 0.85, 8)),
            ('Leaves', 'leaves', sphere(0.5, 0, 1.2, 0, 10, 7))]


def scan_line():                                # a bright slice, 1.9 m wide and 1.3 m high, that sweeps nose to tail
    return [('Slice', 'highlight', join([quad((-0.95, 0, 0), (0.95, 0, 0), (0.95, 1.3, 0), (-0.95, 1.3, 0))]))]


SCAN_EMPTIES = [('Motion_sweep_1.6', (0, 0, 0)), ('Sweep_from', (0, 0, 2.2)), ('Sweep_to', (0, 0, -2.2))]
SCAN_BEHAVIOUR = {'alpha': {'highlight': 0.35}}


def speed_lines():                              # 12 streaks around the car in a 14 m tile that scrolls past, longer and seen as it speeds up
    out = []
    for i in range(12):
        x = (((i * 53) % 100) / 100 - .5) * 8
        y = .1 + ((i * 37) % 100) / 100 * 1.9
        if abs(x) < 1.5 and y < 1.4: x += -2 if x < 0 else 2
        z = (i * 1.9) % 14                      # the streak runs from z to z + 2.1; it stretches backwards from its front end
        flatq = quad((x - .012, y, z), (x - .012, y, z + 2.1), (x + .012, y, z + 2.1), (x + .012, y, z))
        upq = quad((x, y - .012, z), (x, y - .012, z + 2.1), (x, y + .012, z + 2.1), (x, y + .012, z))
        out.append(('Tie_speed_stretch+speed_show_' + 'abcdefghijkl'[i], 'lines', join([flatq, upq])))
    return out


SPEED_EMPTIES = [('Motion_scroll_4', (0, 0, 0))]
SPEED_BEHAVIOUR = {'alpha': {'lines': 0.6},
                   'motion': {'length': 14},
                   'ranges': {'*': {'speed_stretch': {'from': 0, 'to': 80}, 'speed_show': {'from': 6, 'to': 10}}}}


# ---------------------------------------------------------------- race-track pack
# Materials not named MAT_Lines, MAT_Stripe, MAT_Highlight or MAT_Lamp take their colour from the item's own "colours"
# (the .behaviour.json), so each piece keeps its own colours whatever the theme.
RED, WHITE, STEEL, TYRE = '#c8102e', '#ececf0', '#9aa1ab', '#141416'


def race_track():                               # 4 m tile, 9.6 m wide: asphalt, a darker racing line, white edge lines
    return [('Surface', 'surface', flat(-4.8, 4.8, 0, 4)),
            ('RacingLine', 'rubber', flat(-1.3, 1.3, 0, 4, 0.003)),
            ('Edge_L', 'lines', flat(4.55, 4.7, 0, 4, 0.004)),
            ('Edge_R', 'lines', flat(-4.7, -4.55, 0, 4, 0.004))]


TRACK_BEHAVIOUR = {'colours': {'surface': '#26282d', 'rubber': '#17181b'}}


def race_kerbs():                               # 2 m tile from the track's edge outwards: red and white rumble strip, gravel, grass
    return [('KerbRed', 'kerbred', box(0, 0.9, 0, 0.035, 0, 1.0)),
            ('KerbWhite', 'kerbwhite', box(0, 0.9, 0, 0.035, 1.0, 2.0)),
            ('Gravel', 'gravel', flat(0.9, 3.4, 0, 2, 0.002)),
            ('Grass', 'verge', flat(3.4, 9.0, 0, 2, 0.001))]


KERB_BEHAVIOUR = {'colours': {'kerbred': RED, 'kerbwhite': WHITE, 'gravel': '#b3a688', 'verge': '#25512a'}}


def tyre_wall():                                # 2.1 m tile: three stacks of three tyres, the top one painted white
    out = []
    for i in range(3):
        z = 0.35 + i * 0.7
        for lvl in range(3):
            y0 = lvl * 0.25
            out.append(('Tyre_%d_%d' % (i, lvl), 'tyrewhite' if lvl == 2 else 'tyre', cylinder(0.33, y0, y0 + 0.25, 10, 1.6, z)))
    return out + [('Grass', 'verge', flat(0.0, 9.0, 0, 2.1, 0.001))]


TYREWALL_BEHAVIOUR = {'colours': {'tyre': TYRE, 'tyrewhite': WHITE, 'verge': '#25512a'}}


def armco():                                    # 4 m tile: a steel guard rail on posts
    out = [('Rail', 'steel', box(1.2, 1.26, 0.45, 0.8, 0, 4)),
           ('RailLow', 'steel', box(1.2, 1.26, 0.2, 0.3, 0, 4))]
    for i in range(3):
        out.append(('Post_%d' % i, 'steel', box(1.26, 1.34, 0, 0.82, 0.1 + i * 1.9, 0.18 + i * 1.9)))
    return out + [('Grass', 'verge', flat(0.0, 9.0, 0, 4, 0.001))]


ARMCO_BEHAVIOUR = {'colours': {'steel': STEEL, 'verge': '#25512a'}}


def catch_fence():                              # 4 m tile: 3 m posts every 2 m with a see-through mesh panel
    out = [('Post_%d' % i, 'steel', box(1.5, 1.58, 0, 3.0, 0.0 + i * 2.0, 0.08 + i * 2.0)) for i in range(2)]
    panel = [quad((1.52, 0.4, 0), (1.52, 3.0, 0), (1.52, 3.0, 4), (1.52, 0.4, 4)),
             quad((1.52, 0.4, 4), (1.52, 3.0, 4), (1.52, 3.0, 0), (1.52, 0.4, 0))]      # both sides
    return out + [('Mesh', 'mesh', join(panel)), ('Grass', 'verge', flat(0.0, 9.0, 0, 4, 0.001))]


FENCE_BEHAVIOUR = {'colours': {'steel': STEEL, 'mesh': '#d6dae0', 'verge': '#25512a'}, 'alpha': {'mesh': 0.22}}


def grandstand():                               # 8 m wide along the road, 6 m deep going out, three rising tiers and a roof
    out = []
    for t in range(3):
        out.append(('Tier_%d' % t, 'concrete', box(1.0 + t * 1.5, 2.5 + t * 1.5, 0, 0.9 + t * 0.9, 0, 8)))
        out.append(('Seats_%d' % t, 'seats', box(1.0 + t * 1.5, 1.2 + t * 1.5, 0.9 + t * 0.9, 1.0 + t * 0.9, 0.2, 7.8)))
    for z in (0.15, 7.85):
        out.append(('Pole_%d' % int(z), 'steel', box(5.4, 5.55, 0, 4.2, z - 0.08, z + 0.08)))
    out.append(('Roof', 'roof', box(1.2, 5.7, 4.2, 4.3, 0, 8)))
    return out


GRANDSTAND_BEHAVIOUR = {'colours': {'concrete': '#7b7f87', 'seats': '#2458c4', 'steel': STEEL, 'roof': '#d9dce2'}}


def floodlight():                               # a tall pole with a bank of lamps leaning out over the track (-x)
    out = [('Pole', 'steel', cylinder(0.09, 0, 8.0, 8)),
           ('Frame', 'steel', box(-0.9, 0.15, 7.7, 7.95, -0.7, 0.7))]
    for i in range(4):
        out.append(('Lamp_%d' % i, 'lamp', box(-0.8, -0.6, 7.45, 7.68, -0.62 + i * 0.4, -0.38 + i * 0.4)))
    return out


FLOOD_BEHAVIOUR = {'colours': {'steel': STEEL}}


def billboard():                                # a red board with a white band, on two posts, facing the track
    return [('PostA', 'steel', box(0.0, 0.12, 0, 1.9, 0.1, 0.2)),
            ('PostB', 'steel', box(0.0, 0.12, 0, 1.9, 3.8, 3.9)),
            ('Board', 'board', box(-0.1, 0.0, 0.7, 2.1, 0, 4.0)),
            ('Band', 'boardband', box(-0.12, -0.1, 1.15, 1.65, 0.1, 3.9))]


BILLBOARD_BEHAVIOUR = {'colours': {'steel': STEEL, 'board': RED, 'boardband': WHITE}}


def marshal_post():                             # a small white hut with a roof and an orange flag on a pole
    return [('Hut', 'hut', box(0, 1.4, 0, 1.7, 0, 1.4)),
            ('Window', 'glassdark', box(-0.02, 0.0, 0.9, 1.4, 0.2, 1.2)),
            ('Roof', 'hutroof', box(-0.15, 1.55, 1.7, 1.8, -0.15, 1.55)),
            ('FlagPole', 'steel', cylinder(0.03, 1.8, 3.2, 6, 0.7, 0.7)),
            ('Flag', 'flag', box(0.2, 0.7, 2.7, 3.1, 0.68, 0.72))]


MARSHAL_BEHAVIOUR = {'colours': {'hut': WHITE, 'glassdark': '#1c2a3a', 'hutroof': RED, 'steel': STEEL, 'flag': '#ff8a00'}}


def tyre_stack():                               # one stack of four tyres, the top two white
    return [('Tyre_%d' % l, 'tyrewhite' if l >= 2 else 'tyre', cylinder(0.33, l * 0.25, l * 0.25 + 0.25, 12)) for l in range(4)]


TYRESTACK_BEHAVIOUR = {'colours': {'tyre': TYRE, 'tyrewhite': WHITE}}


def start_gantry():                             # a post on this side and a beam across the whole track at 5.5 m, with five lights
    out = [('Post', 'steel', box(-0.15, 0.15, 0, 5.5, -0.15, 0.15)),
           ('Beam', 'steel', box(-13.2, 0.15, 5.5, 5.95, -0.2, 0.2)),
           ('Sign', 'board', box(-9.2, -4.2, 5.2, 5.5, -0.22, 0.22))]
    for i in range(5):
        out.append(('Light_%d' % i, 'lamp', box(-9.0 + i * 1.0, -8.7 + i * 1.0, 5.0, 5.2, -0.24, 0.24)))
    return out


GANTRY_BEHAVIOUR = {'colours': {'steel': STEEL, 'board': '#101114'}, 'repeat': False}


# folder, key, name, kind, maker, converter options, markers (Empties), behaviour.json
ITEMS = [('ground', 'road', 'Road', 'ground', road, [], [], None),
         ('edging', 'kerbs', 'Kerbs', 'edging', kerbs, [], [], None),
         ('prop', 'lamp_post', 'Lamp post', 'prop', lamp_post, ['--spacing', '4', '--offset', '0.9'], [], None),
         ('prop', 'tree', 'Tree', 'prop', tree, ['--spacing', '3.1', '--offset', '2.0'], [], None),
         ('fx', 'scan_line', 'Scan line', 'fx', scan_line, [], SCAN_EMPTIES, SCAN_BEHAVIOUR),
         ('fx', 'speed_lines', 'Speed lines', 'fx', speed_lines, [], SPEED_EMPTIES, SPEED_BEHAVIOUR),
         # the race-track pack
         ('ground', 'race_track', 'Race track', 'ground', race_track, [], [], TRACK_BEHAVIOUR),
         ('edging', 'race_kerbs', 'Race kerbs', 'edging', race_kerbs, [], [], KERB_BEHAVIOUR),
         ('edging', 'tyre_wall', 'Tyre wall', 'edging', tyre_wall, [], [], TYREWALL_BEHAVIOUR),
         ('edging', 'armco', 'Armco barrier', 'edging', armco, [], [], ARMCO_BEHAVIOUR),
         ('edging', 'catch_fence', 'Catch fence', 'edging', catch_fence, [], [], FENCE_BEHAVIOUR),
         ('prop', 'grandstand', 'Grandstand', 'prop', grandstand, ['--spacing', '12', '--offset', '4.0'], [], GRANDSTAND_BEHAVIOUR),
         ('prop', 'floodlight', 'Floodlight tower', 'prop', floodlight, ['--spacing', '16', '--offset', '3.8'], [], FLOOD_BEHAVIOUR),
         ('prop', 'billboard', 'Billboard', 'prop', billboard, ['--spacing', '9', '--offset', '3.6'], [], BILLBOARD_BEHAVIOUR),
         ('prop', 'marshal_post', 'Marshal post', 'prop', marshal_post, ['--spacing', '20', '--offset', '3.6'], [], MARSHAL_BEHAVIOUR),
         ('prop', 'tyre_stack', 'Tyre stack', 'prop', tyre_stack, ['--spacing', '3', '--offset', '3.8'], [], TYRESTACK_BEHAVIOUR),
         ('prop', 'start_gantry', 'Start gantry', 'prop', start_gantry, ['--spacing', '30', '--offset', '3.6'], [], GANTRY_BEHAVIOUR)]

if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    root = sys.argv[1]
    for folder, key, name, kind, make, extra, empties, behaviour in ITEMS:
        out = os.path.join(root, folder, key)
        os.makedirs(out, exist_ok=True)
        glb = os.path.join(out, key + '.glb')
        write_glb(glb, make(), empties)
        if behaviour:                           # the .behaviour.json that goes with the .glb: ranges, motion, opacity
            json.dump(behaviour, open(os.path.join(out, key + '.behaviour.json'), 'w'), indent=2)
        subprocess.run([sys.executable, os.path.join(HERE, 'glb_to_car_mesh.py'), glb, out, '--kind', kind, '--model', name] + extra,
                       check=True, stdout=subprocess.DEVNULL)
        print(folder + '/' + key, 'made')
