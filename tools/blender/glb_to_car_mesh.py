#!/usr/bin/env python3
"""Full-detail car meshes for the solid Z4 (e85ui/car3d). Needs numpy.
usage: glb_to_car_mesh.py z4_e85_roof_up.glb e85ui/car3d
Each .bin: uint32 vertices, uint32 indices, float32 position+normal per vertex, uint32 indices."""
import sys, os, json, struct
import numpy as np

src, dst = sys.argv[1:3]      # add --model "Name" to make a models folder
b = open(src,'rb').read(); n = struct.unpack_from('<I',b,12)[0]
g = json.loads(b[20:20+n]); blob = b[28+n:]

def acc(i):
    a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]
    dt = np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]); k = {'SCALAR':1,'VEC3':3}[a['type']]
    off = v.get('byteOffset',0)+a.get('byteOffset',0); stride = v.get('byteStride', dt.itemsize*k)
    idx = off + np.arange(a['count'])[:,None]*stride + np.arange(dt.itemsize*k)
    return np.frombuffer(blob,'u1')[idx].view(dt).reshape(a['count'],k)

def local(nd):
    if 'matrix' in nd: return np.array(nd['matrix'],float).reshape(4,4).T
    x,y,z,w = nd.get('rotation',[0,0,0,1])
    R = np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                  [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
    M = np.eye(4); M[:3,:3] = R*np.array(nd.get('scale',[1,1,1])); M[:3,3] = nd.get('translation',[0,0,0]); return M

meshes = []
def walk(i,P):
    nd = g['nodes'][i]; M = P@local(nd)
    if 'mesh' in nd:
        A = M[:3,:3]
        for pr in g['meshes'][nd['mesh']]['primitives']:
            V = acc(pr['attributes']['POSITION'])@A.T + M[:3,3]
            N = acc(pr['attributes']['NORMAL'])@np.linalg.inv(A)
            N /= np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
            F = acc(pr['indices']).astype(np.int64).reshape(-1,3)
            if np.linalg.det(A) < 0: F = F[:,::-1]
            meshes.append((nd.get('name',''), g['materials'][pr['material']]['name'].replace('MAT_','').lower(), V, N, F))
    for c in nd.get('children',[]): walk(c,M)
for r in g['scenes'][g.get('scene',0)]['nodes']: walk(r,np.eye(4))

centre = {}
for c in ('FL','FR','RL','RR'):
    T = [m[2] for m in meshes if m[0]=='Tyre_'+c]
    if not T: sys.exit('No object called Tyre_'+c+' - see models/README.md')
    P = np.vstack(T); centre[c] = (P.min(0)+P.max(0))/2
    print(c, np.round(centre[c],3))

groups = {}
for name,mat,V,N,F in meshes:
    if name.startswith('Logo_'): continue          # textured roundels: not used
    if name.startswith(('Rim_','Tyre_','Brake_')): grp = 'wheel'+name[-2:].lower(); V = V-centre[name[-2:]]
    elif name.startswith(('Roof_Fabric','Door_Glass')): grp = 'roof'
    else: grp = 'body'
    if mat == 'indicators':                        # each side blinks on its own; +x is the car's left
        mat = 'chrome' if name.startswith('Badge') else mat + ('l' if V[:,0].mean() > 0 else 'r')
    if mat == 'body': mat = 'paint' if '--model' in sys.argv else mat
    groups.setdefault(grp+'_'+mat,[]).append((V,N,F))

os.makedirs(dst,exist_ok=True)
for key,parts in sorted(groups.items()):
    base = 0; vs = []; fs = []
    for V,N,F in parts:
        vs.append(np.hstack([V,N])); fs.append(F+base); base += len(V)
    V = np.vstack(vs).astype('<f4'); F = np.vstack(fs).astype('<u4')
    open(os.path.join(dst,key+'.bin'),'wb').write(struct.pack('<II',len(V),F.size)+V.tobytes()+F.tobytes())
    print(key, len(F))
if '--model' in sys.argv:
    name = sys.argv[sys.argv.index('--model')+1]
    wheels = {c.lower(): [round(float(x),3) for x in centre[c]] for c in centre}
    json.dump({'name': name, 'wheels': wheels}, open(os.path.join(dst,'model.json'),'w'), indent=2)
