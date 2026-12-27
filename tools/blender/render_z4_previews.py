# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""
render_z4_previews.py - renders the Z4 lines from z4_e85.blend as thin glowing-blue tubes
(front 3/4, side, top, rear) into a 'renders' folder next to the .blend.
Run with z4_e85.blend open (Scripting tab, Run Script) or: blender -b z4_e85.blend -P render_z4_previews.py
Nothing here changes the model: the tubes go in a temporary collection that is deleted afterwards.
"""
import bpy, os, math
from mathutils import Vector

D = globals().get("Z4_DIR") or os.path.dirname(os.path.abspath(bpy.data.filepath or __file__))
OUT = os.path.join(D, "renders")
os.makedirs(OUT, exist_ok=True)
scn = bpy.context.scene

tmp = bpy.data.collections.new("z4_preview_tmp")
scn.collection.children.link(tmp)


def tubes(name, ob, thick, colour, mirror=False, xforms=None):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = thick
    cu.bevel_resolution = 0
    me = ob.data
    nb = {}
    for e in me.edges:
        a, b = e.vertices[0], e.vertices[1]
        nb.setdefault(a, []).append(b)
        nb.setdefault(b, []).append(a)
    for e in me.edges:
        for sx in ((1, -1) if mirror else (1,)):
            for M in (xforms or [None]):
                sp = cu.splines.new('POLY')
                sp.points.add(1)
                for k, vi in enumerate(e.vertices):
                    co = me.vertices[vi].co.copy()
                    co.x *= sx
                    if M is not None:
                        co = M @ co
                    sp.points[k].co = (co.x, co.y, co.z, 1)
    o = bpy.data.objects.new(name, cu)
    o.color = colour
    tmp.objects.link(o)
    return o


BLUE = (0.35, 0.83, 1.0, 1)
WHITE = (0.8, 0.95, 1.0, 1)
for ob in [o for o in bpy.data.objects if o.type == 'MESH' and not o.hide_render]:
    n = ob.name
    if n == "body_surface":
        continue
    if n.startswith("wheel_") or n == "brake_caliper":
        from mathutils import Matrix
        meta = __import__("json").loads(scn["z4_meta"])
        ax_f, ax_r = meta["wheel"]["axle"]["front"], meta["wheel"]["axle"]["rear"]
        mats = []
        for ax in (ax_f, ax_r):
            for side in (1, -1):
                M = Matrix.Translation((side * ax[0], -ax[2], ax[1])) @ Matrix.Diagonal((side, 1, 1, 1))
                mats.append(M)
        tubes("t_" + n, ob, 0.004, BLUE, False, mats)
        continue
    thick = 0.0045 if n in ("shell_key", "glass") else (0.0018 if n == "shell_mesh" else 0.003)
    tubes("t_" + n, ob, thick, WHITE if n == "glass" else BLUE, bool(ob.get("mirror_x", False)))

# render settings
scn.render.engine = 'BLENDER_WORKBENCH'
scn.display.shading.light = 'FLAT'
scn.display.shading.color_type = 'OBJECT'
scn.render.resolution_x, scn.render.resolution_y = 1600, 800
scn.render.film_transparent = False
if scn.world is None:
    scn.world = bpy.data.worlds.new("World")
scn.world.color = (0.008, 0.012, 0.02)
try:
    scn.display.shading.background_type = 'WORLD'
except Exception:
    pass

hidden = []
for o in bpy.data.objects:
    if o.type == 'MESH' and not o.hide_render:
        o.hide_render = True
        hidden.append(o)

cam_data = bpy.data.cameras.new("z4_cam")
cam_data.lens = 50
cam = bpy.data.objects.new("z4_cam", cam_data)
tmp.objects.link(cam)
target = bpy.data.objects.new("z4_target", None)
target.location = (0, 0, 0.6)
tmp.objects.link(target)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
scn.camera = cam

views = {
    "front34": (6.0, -6.5, 2.6),
    "side": (-9.5, 0.0, 1.1),
    "top": (0.0, -0.01, 12.0),
    "rear34": (-5.5, 6.5, 3.0),
}
for name, pos in views.items():
    cam.location = pos
    scn.render.filepath = os.path.join(OUT, "z4_e85_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    print("Z4: rendered", scn.render.filepath)

for o in hidden:
    o.hide_render = False
for o in list(tmp.objects):
    data = o.data
    bpy.data.objects.remove(o, do_unlink=True)
    if data is not None and data.users == 0:
        if isinstance(data, bpy.types.Curve):
            bpy.data.curves.remove(data)
        elif isinstance(data, bpy.types.Camera):
            bpy.data.cameras.remove(data)
bpy.data.collections.remove(tmp)
print("Z4: previews in", OUT)
