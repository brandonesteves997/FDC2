#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""Gets the pictures out of a texture zip (or folder) as it was downloaded: Poly Haven, ambientCG, TextureCan, textures.com ...

usage: texture_set.py <thing.zip or folder> <output folder>

Finds which picture is which by its name (diff / color / albedo, nor_gl / nor_dx, rough, metal, ao, arm, disp ...) and writes each one
to the output folder as <kind>.<jpg|png|...>. EXR pictures become PNG (needs numpy and OpenEXR). Prints one line of JSON.
"""
import json, os, re, struct, sys, zipfile, zlib

KINDS = [                                  # first match wins; the words are whole pieces of the file name
    ('arm', {'arm', 'orm', 'aorm'}),
    ('normal', {'nor', 'normal', 'normals', 'nrm', 'norm', 'normalgl', 'normaldx', 'normalogl', 'normaldirectx', 'normalopengl', 'ddna'}),
    ('gloss', {'gloss', 'glossiness', 'smoothness', 'smooth'}),
    ('rough', {'rough', 'roughness', 'rgh'}),
    ('metal', {'metal', 'metallic', 'metalness', 'mtl', 'metalic'}),
    ('ao', {'ao', 'ambientocclusion', 'occlusion', 'occ'}),
    ('height', {'disp', 'displacement', 'height', 'heightmap', 'bump'}),
    ('colour', {'diff', 'diffuse', 'albedo', 'basecolor', 'basecolour', 'color', 'colour', 'col', 'alb', 'dif'}),
]
SKIP = {'opacity', 'alpha', 'preview', 'thumb', 'thumbnail', 'sphere', 'translucent', 'translucency', 'emission', 'emissive', 'mask', 'spec', 'specular', 'sss', 'fuzz'}
ORDER = ['.jpg', '.jpeg', '.png', '.webp', '.bmp', '.tif', '.tiff', '.tga', '.exr']      # the quickest to read first
MAX = 220 * 1024 * 1024


def words(path):
    n = os.path.splitext(os.path.basename(path))[0]
    n = re.sub(r'(?i)ambient[ _-]?occlusion', 'ambientocclusion', re.sub(r'(?i)base[ _-]?colou?r', 'basecolor', n))
    return [w for w in re.split(r'[^a-z0-9]+', re.sub(r'(?<=[a-z0-9])(?=[A-Z][a-z])', '_', n).lower()) if w]


def kind_of(path):
    w = words(path)
    for k, names in KINDS:
        hit = [i for i, x in enumerate(w) if x in names]
        # "metal_plate_diff_1k": the subject can be called metal or color too, so the last word that fits is the one that counts
        if hit: yield k, max(hit)


def which(path):
    w = words(path)
    if any(x in SKIP for x in w): return None
    if any('blend' == x for x in w[-1:]): return None
    hits = sorted(kind_of(path), key=lambda h: -h[1])
    return hits[0][0] if hits else None


def png(path, a):                          # 8-bit, grey or RGB, with nothing but the standard library
    h, w = a.shape[:2]
    c = 1 if a.ndim == 2 else a.shape[2]
    raw = b''.join(b'\0' + a[y].tobytes() for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2}[c], 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 3)) + chunk(b'IEND', b''))


def from_exr(src, dst, kind):
    import numpy as np
    try:
        import OpenEXR
    except ImportError:
        sys.exit('NOEXR')
    ch = {}
    for k, v in OpenEXR.File(src).channels().items(): ch[k] = np.asarray(v.pixels, dtype=np.float32)
    if 'RGBA' in ch: a = ch['RGBA'][..., :3]
    elif 'RGB' in ch: a = ch['RGB']
    elif all(k in ch for k in 'RGB'): a = np.stack([ch['R'], ch['G'], ch['B']], -1)
    else: a = ch.get('Y', next(iter(ch.values())))
    while a.shape[0] > 2048 or a.shape[1] > 2048: a = (a[:-1:2, :-1:2] + a[1::2, :-1:2] + a[:-1:2, 1::2] + a[1::2, 1::2]) / 4
    a = np.nan_to_num(a)
    if kind == 'colour': a = np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-6) ** (1 / 2.4) - .055)      # an EXR colour picture is linear
    if kind == 'normal' and a.min() < -.05: a = a * .5 + .5
    if kind == 'height':
        lo, hi = float(np.percentile(a, .5)), float(np.percentile(a, 99.5)); a = (a - lo) / max(1e-6, hi - lo)
    png(dst, np.ascontiguousarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)))


def main():
    src, dst = sys.argv[1:3]
    if os.path.isdir(src):
        names = [os.path.relpath(os.path.join(r, f), src) for r, _, fs in os.walk(src) for f in fs]
        read = lambda n: open(os.path.join(src, n), 'rb').read()
    else:
        try: z = zipfile.ZipFile(src)
        except zipfile.BadZipFile: sys.exit('it is not a zip file, or the download did not finish')
        names = [i.filename for i in z.infolist() if not i.is_dir() and i.file_size < MAX]
        read = z.read
    best = {}
    for n in names:
        ext = os.path.splitext(n)[1].lower()
        if ext not in ORDER or '__MACOSX' in n: continue
        k = which(n)
        if not k: continue
        w = words(n); dx = any(x in ('dx', 'normaldx', 'directx', 'normaldirectx') for x in w)
        score = ORDER.index(ext) + (50 if k == 'normal' and dx else 0)
        if k not in best or score < best[k][0]: best[k] = (score, n, ext, dx)
    if 'colour' not in best:                 # a lone picture is the colour
        rest = [n for n in names if os.path.splitext(n)[1].lower() in ORDER and '__MACOSX' not in n and which(n) is None and not any(x in SKIP for x in words(n))]
        if len(rest) == 1: best['colour'] = (0, rest[0], os.path.splitext(rest[0])[1].lower(), False)
    if 'colour' not in best and 'normal' not in best: sys.exit('no texture pictures found inside (it needs one with diff, color or albedo in its name)')
    os.makedirs(dst, exist_ok=True)
    out = {}
    for k, (_, n, ext, dx) in best.items():
        p = os.path.join(dst, k + ('.png' if ext == '.exr' else ext))
        if ext == '.exr':
            t = os.path.join(dst, k + '.exr'); open(t, 'wb').write(read(n)); from_exr(t, p, k); os.remove(t)
        else: open(p, 'wb').write(read(n))
        out[k] = os.path.basename(p)
        if k == 'normal': out['dx'] = dx
    print(json.dumps(out))


if __name__ == '__main__': main()
