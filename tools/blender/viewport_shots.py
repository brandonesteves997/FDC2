# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""viewport_shots.py - saves screenshots of Blender's 3D view (model + reference photo) into renders/.
Run from the Scripting tab with z4_e85.blend open."""
import bpy, os, math
from mathutils import Euler

D = globals().get("Z4_DIR") or os.path.dirname(os.path.abspath(bpy.data.filepath))
OUT = os.path.join(D, "renders")
os.makedirs(OUT, exist_ok=True)
win = bpy.context.window
area = max((a for a in win.screen.areas if a.type == 'VIEW_3D'), key=lambda a: a.width * a.height)
space = area.spaces.active
region = [r for r in area.regions if r.type == 'WINDOW'][0]
r3d = space.region_3d
space.shading.type = 'WIREFRAME'
space.overlay.show_floor = True

views = {
    # name: (euler rotation of the view, distance, perspective, show photo)
    "side_with_photo": ((math.pi / 2, 0, math.pi / 2), 5.2, 'ORTHO', True),
    "front34": ((math.radians(68), 0, math.radians(35)), 7.0, 'PERSP', False),
    "rear34": ((math.radians(65), 0, math.radians(145)), 7.0, 'PERSP', False),
    "top": ((0, 0, 0), 5.6, 'ORTHO', False),
}
photo = bpy.data.objects.get("ref_side_photo")
with bpy.context.temp_override(window=win, area=area, region=region):
    bpy.ops.screen.screen_full_area()
win = bpy.context.window
area = max((a for a in win.screen.areas if a.type == 'VIEW_3D'), key=lambda a: a.width * a.height)
region = [r for r in area.regions if r.type == 'WINDOW'][0]
r3d = area.spaces.active.region_3d
for name, (rot, dist, persp, show) in views.items():
    if photo:
        photo.hide_viewport = not show
    r3d.view_rotation = Euler(rot).to_quaternion()
    r3d.view_distance = dist
    r3d.view_location = (0, 0, 0.6)
    r3d.view_perspective = persp
    with bpy.context.temp_override(window=win, area=area, region=region):
        bpy.ops.wm.redraw_timer(type='DRAW_WIN_SWAP', iterations=2)
        bpy.ops.screen.screenshot_area(filepath=os.path.join(OUT, "viewport_%s.png" % name))
    print("Z4: saved viewport_%s.png" % name)
if photo:
    photo.hide_viewport = False
with bpy.context.temp_override(window=win, area=area, region=region):
    bpy.ops.screen.back_to_previous()
