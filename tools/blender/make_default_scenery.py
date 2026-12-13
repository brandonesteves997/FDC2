#!/usr/bin/env python3
"""Makes the scenery that comes with the build: the road, kerbs, a lamp post and a tree.
Each is written as a .glb (the same kind of file Blender exports, so it also serves as an example to open in
Blender) and then turned into a scenery folder with glb_to_car_mesh.py. Needs numpy.

usage: make_default_scenery.py <output root>      (writes <root>/grounds/road, edgings/kerbs, props/lamp_post, props/tree)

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


def write_glb(path, objects):
    """objects: list of (node name, material name, (V, N, F))"""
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
    while len(blob) % 4: blob += b'\0'
    gl = {'asset': {'version': '2.0', 'generator': 'E85 make_default_scenery.py'}, 'scene': 0,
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


ITEMS = [('grounds', 'road', 'Road', 'ground', road, []),
         ('edgings', 'kerbs', 'Kerbs', 'edging', kerbs, []),
         ('props', 'lamp_post', 'Lamp post', 'prop', lamp_post, ['--spacing', '4', '--offset', '0.9']),
         ('props', 'tree', 'Tree', 'prop', tree, ['--spacing', '3.1', '--offset', '2.0'])]

if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    root = sys.argv[1]
    for folder, key, name, kind, make, extra in ITEMS:
        out = os.path.join(root, folder, key)
        os.makedirs(out, exist_ok=True)
        glb = os.path.join(out, key + '.glb')
        write_glb(glb, make())
        subprocess.run([sys.executable, os.path.join(HERE, 'glb_to_car_mesh.py'), glb, out, '--kind', kind, '--model', name] + extra,
                       check=True, stdout=subprocess.DEVNULL)
        print(folder + '/' + key, 'made')
