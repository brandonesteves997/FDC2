# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""
build_z4_blend.py - builds z4_e85.blend from z4_geom.py, inside Blender.

Run it either way:
  - Blender's Scripting tab: open this file and press Run Script
  - headless:  blender -b -P build_z4_blend.py

Blender is Z-up. The head unit is Y-up with the nose at +z, so points are stored as
Blender (X, Y, Z) = (x, -z, y): the car faces Blender's -Y (Front view, numpad 1) and
+X is the car's LEFT. export_z4_wire.py converts back.
"""
import bpy, os, sys, json, math

D = globals().get("Z4_DIR") or os.path.dirname(os.path.abspath(__file__))
if D not in sys.path:
    sys.path.insert(0, D)
import importlib
import z4_geom as G
importlib.reload(G)


def B(p):
    return (p[0], -p[2], p[1])


def new_coll(name, parent=None):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(c)
    return c


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)


def line_obj(name, lines, coll, mirror=False, props=None, loc=None):
    """one mesh object holding many polylines as loose edges. A closed polyline (first point ==
    last point) becomes a loop without a repeated vertex. Vertices are written in order, so the
    exporter gets the same polylines back by chaining from the lowest unused vertex."""
    verts, edges = [], []
    for l in lines:
        closed = len(l) > 2 and all(abs(l[0][k] - l[-1][k]) < 1e-6 for k in range(3))
        pts = l[:-1] if closed else l
        i0 = len(verts)
        for p in pts:
            verts.append(B(p))
        for i in range(len(pts) - 1):
            edges.append((i0 + i, i0 + i + 1))
        if closed:
            edges.append((i0 + len(pts) - 1, i0))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, edges, [])
    me.update()
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    if mirror:
        md = ob.modifiers.new("Mirror", 'MIRROR')
        md.use_axis[0] = True
        md.use_mirror_merge = False
    ob["mirror_x"] = bool(mirror)
    for k, v in (props or {}).items():
        ob[k] = json.dumps(v) if isinstance(v, (list, dict)) else v
    if loc:
        ob.location = loc
    return ob


def main():
    clear_scene()
    d = G.build_data()
    g = d["groups"]
    root = new_coll("Z4_E85")
    cb = new_coll("body", root)
    cr = new_coll("roof_poses", root)
    cw = new_coll("wheel", root)
    cl = new_coll("lamps", root)

    # a real surface for looks (and for anyone who wants to edit the shape): built from the skin sections
    secs = g["skin"]["sections"]
    verts, faces, idx = [], [], []
    for s in secs:
        row = []
        for p in s:
            row.append(len(verts))
            verts.append(B(p))
        idx.append(row)
    for i in range(len(idx) - 1):
        n = min(len(idx[i]), len(idx[i + 1])) - 1
        for j in range(n):
            faces.append((idx[i][j], idx[i][j + 1], idx[i + 1][j + 1], idx[i + 1][j]))
    me = bpy.data.meshes.new("body_surface")
    me.from_pydata(verts, [], faces)
    me.update()
    body = bpy.data.objects.new("body_surface", me)
    cb.objects.link(body)
    md = body.modifiers.new("Mirror", 'MIRROR')
    md.use_axis[0] = True
    body["sections"] = json.dumps(secs)
    body["note"] = "Not exported as lines. Its sections drive the translucent skin and the scan line."
    body.display_type = 'WIRE'
    body.hide_render = True

    line_obj("shell_mesh", g["shell_mesh"]["lines"], cb, True, {"role": "carLines", "alpha": 0.22, "width": 1.0})
    line_obj("shell_key", g["shell_key"]["lines"], cb, True, {"role": "carLines", "glow": True, "width": 1.7})
    line_obj("details", g["details"]["lines"], cb, True, {"role": "carLines", "alpha": 0.85, "width": 1.5, "names": g["details"]["names"]})
    line_obj("details_single", g["details_single"]["lines"], cb, False, {"role": "carLines", "alpha": 0.85, "width": 1.5, "names": g["details_single"]["names"]})
    line_obj("glass", g["glass"]["lines"], cb, True, {"role": "carGlass", "width": 2.2, "fill": g["glass"]["fill"]})
    for side in ("door_L", "door_R"):
        dd = g[side]
        line_obj(side, dd["lines"], cb, False, {"pivot": dd["pivot"], "axis": dd["axis"], "open_angle": dd["open_angle"]})

    for i, p in enumerate(g["roof"]["poses"]):
        lines = p["sections"] + p["longs"] + [p["window"]]
        ob = line_obj("roof_pose_%d" % i, lines, cr, False, {"fold": p["fold"], "parts": [len(p["sections"]), len(p["longs"]), 1], "role": "carRoof"})
        ob.hide_viewport = i != 0
        ob.hide_render = i != 0

    # wheel parts in local space; shown at the front left axle (object location), exported without it
    w = g["wheel"]
    ax = d["wheel"]["axle"]["front"]
    loc = B(ax)
    for part in ("tyre", "inner", "sidewall", "rim", "disc", "hat", "hub"):
        line_obj("wheel_" + part, [w[part]], cw, False, {"role": "carWheels"}, loc)
    for part in ("spokes", "slots", "ticks"):
        line_obj("wheel_" + part, w[part], cw, False, {"role": "carWheels", "spins": True}, loc)
    line_obj("brake_caliper", [g["brake"]["caliper"]], cw, False, {"role": "carTaillights"}, loc)

    for i, lp in enumerate(g["lamps"]):
        e = bpy.data.objects.new("lamp_%02d_%s" % (i, lp["type"]), None)
        e.empty_display_type = 'SPHERE'
        e.empty_display_size = lp["r"]
        e.location = B(lp["p"])
        e["type"] = lp["type"]
        e["mirror_x"] = True
        cl.objects.link(e)

    # reference photo behind the model (side view, roof up), scaled so its wheelbase matches the real 2.495 m.
    # Measured on the 800 x 600 picture: front wheel centre x 162, rear x 647, ground y 428 (194.4 px per metre).
    ref = os.path.join(D, "ref", "side_roof_up.jpg")
    if os.path.exists(ref):
        img = bpy.data.images.load(ref, check_existing=True)
        e = bpy.data.objects.new("ref_side_photo", None)
        e.empty_display_type = 'IMAGE'
        e.data = img
        pxm = (647 - 162) / 2.495
        e.empty_display_size = 800 / pxm
        zc = G.FA - (400 - 162) / pxm
        e.location = (-1.3, -zc, (428 - 300) / pxm)
        e.rotation_euler = (math.pi / 2, 0, math.pi / 2)
        e.color[3] = 0.5
        e.use_empty_image_alpha = True
        e.hide_render = True
        root.objects.link(e)

    meta = {k: d[k] for k in ("version", "name", "units", "axes", "dims", "wheel")}
    bpy.context.scene["z4_meta"] = json.dumps(meta)
    bpy.context.scene.unit_settings.system = 'METRIC'

    out = os.path.join(D, "z4_e85.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print("Z4: saved", out)


main()
