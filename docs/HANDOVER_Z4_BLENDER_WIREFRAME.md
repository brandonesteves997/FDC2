# HANDOVER: build a real BMW Z4 (FDC2) wireframe in Blender for the FDC2 head unit

For: the next agent.  From: the FDC2 OS head unit project.
Goal: replace the hand-typed "simple wire car" in `ZCar.qml` with an accurate, good-looking
2003 BMW Z4 (FDC2) wireframe made in Blender, exported as line data the head unit can draw.

You cannot assume the person knows Blender or Linux. They are a novice on Windows with WSL2.
Give them one small copy-paste step at a time, and never ask them to model anything by hand.
Everything below must be doable by you running Blender headless (`blender -b -P script.py`)
and handing back files.

---------------------------------------------------------------------------------------------------

## 1. What exists today (what you are replacing)

File: `headunit/ZCar.qml` (about 410 lines). It is a QML `Canvas` (2D context) that draws a
glowing hologram wireframe Z4 on a night road. There is NO real 3D engine: the file has its own tiny
projection function (`P(x,y,z)` -> `W()` -> `V()`) with a chase camera (yaw, pitch, drag to orbit,
double tap to reset) and draws everything as 2D polylines and fills.

How the current car is built (this is what you replace):
- `body[]`: 15 hand-typed cross sections, nose to tail: `[z, halfWidth, underside, shoulderHeight]`.
  These are expanded into rings of 6 to 8 points per section and mirrored for the other side.
- `det[]`: a handful of hand-typed detail polylines (kidney grilles, headlights, side crease,
  mirrors, seats, roll hoops, exhausts, boot lid, diffuser).
- Windscreen: one 5-point polygon.
- Soft top: 4 "bow" polylines that slide from the screen header into the well behind the seats
  as `fold` goes 0 (roof up) to 1 (stowed). It also lifts in an arc (`lift = sin(fold*pi)`).
- Doors: a 5-point outline, swings out when `Vehicle.doorDriver` / `Vehicle.doorPass` is true.
- Wheels: 4 wheels, each = tyre ring, inner tyre ring, brake disc, hub, 8 tyre-edge ticks and
  5 spokes. Spokes rotate with `spin`. Front wheels steer (`st = -turn * 0.5`).
- Lamps: drawn as glow dots at fixed positions (headlight, indicator front, tail, indicator rear,
  reverse). They light from `Vehicle.*` signals.
- Ground ring, corner markers, road, lamp posts, trees, kerbs, speed lines: drawn by the same
  Canvas, NOT part of the car. Leave these alone.
- Effects that depend on the car lines: translucent skin (panels facing away from the camera glow
  more), a hologram scan line (one cross section sweeping nose to tail), brake disc glow (front
  gets more at sharp stops), handbrake lights the rear wheels, DSC slide rotates the whole body
  about the front axle (`slide`).

Reference renders of the current car (what the person has now): 
`z4_e85_wireframe_side.png` and `z4_e85_wireframe_front34.png` (in the outputs folder).

### Coordinate system used by ZCar.qml (match it exactly or convert on export)
- 1 unit is about 1 metre. Car runs nose = +z (about +2.08) to tail = -z (about -2.0).
  So overall length is about 4.1 units, half width about 0.9 (0.94 at the rear arches),
  roof/screen header about y = 1.31, road is y = 0.
- +y is up. x is across the car. "The car's own right is -x" (see the lamp code), so +x is the
  car's LEFT side. The code builds one half (positive x) and mirrors it with `[-x, y, z]`.
- Wheel centres: front `(+-0.90, 0.36, +1.35)`, rear `(+-0.94, 0.36, -1.25)`. Tyre radius 0.37
  (so the model should be about 0.74 m tyre diameter incl. sidewall; scale accordingly).
- The real FDC2 numbers to check your model against (verify them, do not trust memory):
  length about 4091 mm, width about 1781 mm, height about 1290 mm, wheelbase about 2495 mm.
  If the real car is slightly different from the 4.1 / 1.8 above, scale the Blender model so the
  wheelbase lines up with the current front/rear axle z positions (2.60 apart) and keep the
  wheels where the code expects them, OR export the real axle positions and change `ZCar.qml`
  to read them. Say which you chose in your report.

### How colours work (do not bake colours into the model)
The widget has colour ROLES from the theme: `carLines`, `carWheels`, `carGlass`, `carPaint`,
`roadMarks`, `carHighlight`, `carRoof`, `carHeadlights`, `carHighbeam`, `carTaillights`,
`carSignal`, `carReverse`, `carFault`. The model must export plain geometry grouped by role,
so QML can colour each group with its role colour. No materials, no colours in the data.

---------------------------------------------------------------------------------------------------

## 2. What the person wants

A REAL Z4 wireframe: recognisable FDC2 proportions and surfacing (long bonnet, short rear deck,
the flame-surfaced flanks and creases, the kidney grille, the twin-pod headlights, side gill,
the roll hoops behind the seats, the soft-top), drawn as clean glowing technical lines in the
same hologram style as the current one. It must look good at the size it is shown (a widget
roughly 300 to 900 px wide) and must still orbit smoothly when dragged.

It must keep every behaviour the current car has (section 4).
It must keep working with the existing Config options and per-widget colours.

---------------------------------------------------------------------------------------------------

## 3. Hard constraints

- Runtime: Qt 6.4.2 in the WSL2 simulation, Qt 6 (EGLFS) on a Raspberry Pi 5 in the car.
  The sandbox you work in has no Qt and no cmake, so you cannot run the head unit. Never claim
  anything in QML is tested. The person builds and sends back screenshots or errors.
- Do NOT use Qt Quick 3D, glTF loading, QtQuick3D, or any new Qt module. They are not in the
  Buildroot image. Do NOT add C++ if you can avoid it. Everything must stay in QML Canvas 2D.
- Performance budget (Pi 5, redraw about 30 fps while visible): draw the whole car in about
  3000 line segments or fewer in total, batched into a few `stroke()` calls (the current code
  uses a `batch()` helper to put many polylines in ONE stroke). Prefer fewer, longer polylines.
  Fills are expensive: keep to a few batched fills.
- Data format must be plain JSON (or a QML `.js` / `.qml` file with a `var` array) that loads
  with `Qt.include` or `XMLHttpRequest` on a local file. Keep it under about 300 KB.
- No logos, badges or BMW marks in the geometry. (Roundel / kidney outline shapes are fine as
  plain lines, the project rule is "inspired by", no trademarks drawn as logos.)
- Do not change how anything else in the widget functions. Do not add menus. Do not remove the
  old car: keep it as a fallback so the person can switch back (see section 6).

---------------------------------------------------------------------------------------------------

## 4. What the model must support (each is a separate group in the export)

Static body (never moves relative to the body):
- `shell`: the main surface lines. Cross sections, the long character lines (sill, shoulder,
  waist, bonnet crown and its power bulge, boot crown), the wheel arches, the side gill.
  Give the QML two sets: `shell_mesh` (fine, faint cross sections) and `shell_key` (bold
  lines that get the glow pass).
- `details`: kidney grilles, lower intake, headlight pods, tail lamps, mirrors, door shut lines,
  door handles, fuel flap, boot lid, diffuser, exhaust tips, roll hoops, seats, steering wheel,
  dash top edge. Keep each as its own named polyline.
- `glass`: windscreen outline and A-pillars, side window outlines, rear window outline.
- Provide `mirror_x: true` on anything that is symmetrical, so the file only stores half and
  QML mirrors it (cuts size in half). Store non-symmetrical items (none expected) in full.

Moving parts (each its own group with a pivot, because QML moves them):
- `wheel_{FL,FR,RL,RR}`: tyre outer ring, inner ring, a believable 5 or 10 spoke alloy (FDC2
  uses multi-spoke wheels; pick a plausible design), a drilled disc, hub. Modelled flat in
  their own space, centred on the axle so QML can rotate them (spin about the axle, steer
  about the vertical). Provide the axle centre and a local axis. Keep spokes as separate
  polylines because the current code spins them with `spin`.
- `brake`: the disc and caliper outline (QML glows these red when braking).
- `roof`: the folding soft top, exported as KEYFRAMES. The current code interpolates 4 bow lines
  with an ease curve and a lift arc. Export 7 poses from fully up (fold 0) to fully stowed
  (fold 1), each a set of polylines with the SAME topology, so QML can lerp point by point
  between neighbours. Also export the tonneau cover or boot lid state if the real mechanism
  moves it (the FDC2 top stows under a rear flap). Roof lines use role `carRoof`.
- `door_L`, `door_R`: outline of each door, plus the hinge point and axis. QML swings it
  open (currently 0.85 rad) when a door is open.
- `lamps`: points with a type and radius: `headlight`, `indicator_front`, `tail`,
  `indicator_rear`, `reverse`, `fog`, `highbeam_origin`. QML draws glow dots there.

Optional but wanted if time allows:
- A low-poly "hull" (about 600 triangles) that is NOT drawn, only used to hide lines that
  are behind the car (hidden line removal). Export it as `hull` and say so. If you cannot do
  proper hidden lines cheaply, leave it out. The current car does not hide anything (it just
  fades back-facing panels), so do not make this a blocker.

---------------------------------------------------------------------------------------------------

## 5. How to build it in Blender (suggested pipeline, you decide the details)

1. Get a source for accurate shape. Options in order of preference:
   a. A properly licensed E85 Z4 model or blueprints (check the licence, free for personal use
      and embedding in a hobby product is the minimum). Do NOT use ripped game or paid-asset
      models. Record the source and licence in your report.
   b. Build it yourself from blueprint images (front, side, top, rear) placed as reference
      images in Blender, using the real dimensions above. Blueprints must be licensed or
      drawn by you. If you cannot get legal blueprints, build from your own knowledge of the
      car's proportions and tell the person it is an approximation.
2. Model quality: a clean, quad-based, low-to-medium poly surface (a few thousand faces) is
   plenty. The WIREFRAME LOOK comes from selecting feature edges, not from the full mesh.
3. Pick the lines to export:
   - Mark sharp edges / creases in Blender for the real character lines.
   - Use "Select Sharp Edges" and the silhouette edges, plus evenly spaced cross-section and
     longitudinal loops (every 0.1 to 0.15 m) for the faint mesh.
   - Convert to ordered polylines (not loose edges) so the QML can `moveTo`/`lineTo` them.
     Chain connected edges into the longest possible polylines.
   - Decimate polylines: drop collinear points (tolerance about 0.003 m) so the point count
     stays low.
4. Name everything with the group names in section 4, so one exporter script can emit them.
5. Write ONE Python exporter (`export_z4_wire.py`) that reads the .blend and writes
   `z4_wire.json`. The person must be able to re-run it after any edit.
6. Render preview images (front 3/4, side, top, rear) with the Freestyle or a simple line
   render, so you and the person can judge the likeness before touching QML.

Dependencies in the sandbox: network is restricted and installs are refused. If `blender` is
not present you may not be able to run it. Check `which blender` first. If it is missing, say
so plainly, then still deliver: the exporter script, the data format spec, the QML loader and
the instructions for the person to run Blender on their own PC (Blender is free). Do not fake
the model data.

---------------------------------------------------------------------------------------------------

## 6. Data format (proposed, adjust if you have a better one but document it)

```json
{
  "version": 1,
  "units": "metres",
  "axes": "x across (+x = car's left), y up, z nose is +",
  "wheel": { "radius": 0.37, "axle": { "front": [0.90, 0.36, 1.35], "rear": [0.94, 0.36, -1.25] } },
  "groups": {
    "shell_mesh": { "role": "carLines", "alpha": 0.22, "width": 1.0, "mirror_x": true, "lines": [ [[x,y,z],[x,y,z]] ] },
    "shell_key":  { "role": "carLines", "glow": true,  "width": 1.7, "mirror_x": true, "lines": [ ] },
    "details":    { "role": "carLines", "alpha": 0.85, "width": 1.5, "mirror_x": true, "lines": [ ] },
    "glass":      { "role": "carGlass", "width": 2.2, "mirror_x": true, "lines": [ ], "fill": [ ] },
    "roof": { "role": "carRoof", "poses": [ { "fold": 0.0, "lines": [ ] }, { "fold": 0.17, "lines": [ ] } ] },
    "door": { "pivot": [0.91, 0.54, 0.5], "axis": [0, 1, 0], "lines": [ ] },
    "wheel": { "role": "carWheels", "tyre": [ ], "inner": [ ], "disc": [ ], "hub": [ ], "spokes": [ [ ] ] },
    "brake": { "disc": [ ], "caliper": [ ] },
    "lamps": [ { "type": "headlight", "p": [0.60, 0.57, 1.92], "r": 0.045 } ]
  }
}
```

Wheel data is stored once in local space (axle at origin, wheel axis = x) and QML places it
at each axle with spin and steer, exactly as `ZCar.qml` does now with `R(r, t, o)`.

---------------------------------------------------------------------------------------------------

## 7. QML integration (do this last, keep it small, mark it UNTESTED)

Work on a COPY of `ZCar.qml`, called `ZCar2.qml`, and add a Config option so the person can switch
between the old car and the new one (there is already a `zcarStyle` property in `config.h`,
"wire" or "cartoon", that is not wired to any UI: you can reuse that idea, or add a new key).
Do not delete the old car code.

What to change in the Canvas `onPaint`:
- Replace the block from `// the car` (the `rings` / `pts` / `mesh` / `runs` / `keys` / `det`
  code) with a loop over the loaded groups, using the existing helpers `P()`, `batch()`,
  `glowLines()`, `L()`, `F()`, `mirror()`. Keep `onCar = true` before it so the DSC slide
  rotation still applies.
- Keep the translucent skin if you can build it from the new data (panel quads grouped by
  facing); if not, drop it and compensate with a slightly brighter `shell_mesh`.
- Keep: scan line (sweep a cross section through the new shell), brake glow, handbrake glow,
  lamp glow, door open state, roof fold, steering, wheel spin, DSC slide. These all read
  `Vehicle.*` and `zc.*` properties that already exist. Do not rename them.
- Roof: pick the two nearest poses for the current `fold` and lerp each point; keep the lift arc.
- Load the JSON once (`Component.onCompleted`), parse into plain arrays, never per frame.
- Put the data file in `headunit/art/` or a new `headunit/models/` and add it to the Qt
  resources in `CMakeLists.txt` the same way other assets are added. Check how `art/*.png`
  are included and copy that pattern. Remember the project's qmlcachegen workaround in
  `CMakeLists.txt` (some QML files are skipped by the cache compiler); a new QML file may need
  to be added to that skip list if it crashes the build.
- Performance: pre-project nothing, but pre-flatten polylines into typed arrays once, and avoid
  creating arrays inside `onPaint`. Measure by counting segments, you cannot run it.

---------------------------------------------------------------------------------------------------

## 8. Deliverables (in this order, send each as it is ready)

1. A short plan and your source/licence decision (model or blueprints).
2. `z4_e85.blend` and preview renders (front 3/4, side, top, rear), so the person can judge it.
3. `export_z4_wire.py` and `z4_wire.json`.
4. A static HTML or Python preview that draws the JSON the same way the QML will (same
   projection, same line weights and glow), so the look can be approved BEFORE the QML work.
   (The sandbox has Chromium + Playwright, so an HTML canvas page screenshot is a good proof.)
5. `ZCar2.qml` + the CMake / Config edits, clearly labelled UNTESTED, plus a one line
   revert instruction.
6. A tarball of the whole `fdc2os` tree in the project's usual naming (see section 9) and
   a handover note appended to `HANDOVER_STEP18_UPDATE.txt`.

Check your own work before reporting: segment counts, bounding box vs the real car, left/right
mirroring (a classic bug here is the car coming out reversed because +x is the car's LEFT),
wheel positions vs the arches, roof poses having identical point counts, JSON size.

---------------------------------------------------------------------------------------------------

## 9. Project conventions you must follow

- The head unit source lives in the `fdc2os/headunit` folder. Builds are delivered as
  `fdc2os_headunit_FULL_<build>.tar.gz` (latest at time of writing is 22bp). Bump the build
  letters, move the older tarball to `outputs/archive/`, and commit the new one to the person's
  PC with `device_commit_files` to `C:\Users\p0tow\Downloads\z4 headunit\`.
- Tell the person to install and run with:
  ```
  cd ~ && tar xzf "/mnt/c/Users/p0tow/Downloads/z4 headunit/fdc2os_headunit_FULL_<build>.tar.gz"
  touch ~/FDC2-data/headunit/CMakeLists.txt && cmake --build ~/FDC2-data/headunit/build
  FDC2_SCREEN=3840x1100 ~/FDC2-data/headunit/build/fdc2-headunit
  ```
  Terminal paste sometimes adds stray characters for this person, so keep each command short.
- Standing preferences: no "phase 2" talk, OEM looks are "inspired" (no logos), touch friendly,
  short hints, live preview, tap previews and tap again uses, do not add unrequested extras, and
  do not change how things already function when only content is requested.
- Be honest that nothing in QML has been compiled or run. The person builds and reports back.

## 10. Files to read first

- `headunit/ZCar.qml` (the whole thing, it is short)
- `headunit/WidgetBase.qml` (the colour role properties, lines 38 to 50)
- `headunit/config.h` / `config.cpp` (look for `zcar*` options)
- `headunit/CMakeLists.txt` (how QML files, art and resources are registered)
- `headunit/vehiclestate.h` (the `Vehicle.*` signals the car reacts to)
- `outputs/z4_e85_wireframe_side.png` and `z4_e85_wireframe_front34.png` (the current look)
- `outputs/HANDOVER_STEP18_UPDATE.txt` (the running change log for the whole project)
