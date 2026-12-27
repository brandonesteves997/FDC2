# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""viewport_pose.py - fills the window with the 3D view and points it at the car.
Set POSE before running: side_with_photo, front34, rear34, top. Press 'Back to Previous' at the top to undo."""
import bpy, math
from mathutils import Euler

POSE = globals().get("POSE", "side_with_photo")
views = {
    "side_with_photo": ((math.pi / 2, 0, math.pi / 2), 2.47, 'ORTHO', True, -1.04),
    "front34": ((math.radians(70), 0, math.radians(32)), 4.2, 'PERSP', False, -0.55),
    "rear34": ((math.radians(68), 0, math.radians(148)), 4.2, 'PERSP', False, -0.55),
    "top": ((0, 0, math.pi / 2), 2.9, 'ORTHO', False, 0.0),
}
rot, dist, persp, show, shift = views[POSE]
dist = globals().get("DIST", dist)
shift = globals().get("SHIFT", shift)
win = bpy.context.window
area = max((a for a in win.screen.areas if a.type == 'VIEW_3D'), key=lambda a: a.width * a.height)
region = [r for r in area.regions if r.type == 'WINDOW'][0]
with bpy.context.temp_override(window=win, area=area, region=region):
    bpy.ops.screen.screen_full_area()
area = max((a for a in win.screen.areas if a.type == 'VIEW_3D'), key=lambda a: a.width * a.height)
sp = area.spaces.active
sp.shading.type = 'WIREFRAME'
sp.overlay.show_floor = False
sp.overlay.show_axis_x = sp.overlay.show_axis_y = False
sp.show_gizmo = False
r3d = sp.region_3d
photo = bpy.data.objects.get("ref_side_photo")
if photo:
    photo.hide_viewport = not show
r3d.view_rotation = Euler(rot).to_quaternion()
r3d.view_distance = dist
r3d.view_perspective = persp
# move the car into the top part of the window (the middle of this screen is covered by another window)
if POSE == "top":
    r3d.view_location = (0, 0, 0.6)
else:
    r3d.view_location = (0, 0, 0.6 + shift)
