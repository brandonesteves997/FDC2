# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""
export_z4_wire.py - reads the Z4 objects in the open .blend and writes the head unit's line data:
  z4_wire.json  (plain JSON, for any tool)
  z4_wire.js    (the same data as a QML JavaScript file: headunit/models/z4_wire.js)

Run it after any edit in Blender:
  - Scripting tab: open this file and press Run Script (with z4_e85.blend open)
  - headless:  blender -b z4_e85.blend -P export_z4_wire.py

Each line object stores polylines as loose edges, written in order. They are chained back into
polylines here, starting from the lowest unused vertex, so edits that add or move vertices still work.
Blender (X, Y, Z) is converted back to head unit (x, y, z) = (X, Z, -Y).
"""
import bpy, os, json

D = globals().get("Z4_DIR") or os.path.dirname(os.path.abspath(bpy.data.filepath or __file__))


def H(v):
    return [round(v[0], 4), round(v[2], 4), round(-v[1], 4)]


def polylines(ob):
    me = ob.data
    nb = {}
    for e in me.edges:
        a, b = e.vertices[0], e.vertices[1]
        nb.setdefault(a, []).append(b)
        nb.setdefault(b, []).append(a)
    seen = set()
    out = []
    for v0 in sorted(nb):
        if v0 in seen:
            continue
        line = [v0]
        seen.add(v0)
        cur = v0
        while True:
            nxt = [n for n in sorted(nb[cur]) if n not in seen]
            if not nxt:
                if len(line) > 2 and v0 in nb[cur]:
                    line.append(v0)          # closed loop
                break
            cur = nxt[0]
            seen.add(cur)
            line.append(cur)
        out.append([H(me.vertices[i].co) for i in line])
    return out


def prop(ob, k, default=None):
    if k not in ob:
        return default
    v = ob[k]
    if isinstance(v, str) and v[:1] in "[{":
        return json.loads(v)
    return v


def need(name):
    ob = bpy.data.objects.get(name)
    if ob is None:
        raise RuntimeError("Z4 export: object '%s' is missing" % name)
    return ob


def main():
    meta = json.loads(bpy.context.scene["z4_meta"])
    groups = {}
    for name in ("shell_mesh", "shell_key", "details", "details_single", "glass"):
        ob = need(name)
        gp = {"role": prop(ob, "role", "carLines"), "mirror_x": bool(prop(ob, "mirror_x", False)), "lines": polylines(ob)}
        for k in ("alpha", "width", "glow", "names", "fill"):
            if k in ob:
                gp[k] = prop(ob, k)
        groups[name] = gp
    groups["skin"] = {"role": "carLines", "mirror_x": True, "sections": prop(need("body_surface"), "sections")}

    poses = []
    for ob in sorted([o for o in bpy.data.objects if o.name.startswith("roof_pose_")], key=lambda o: int(o.name.split("_")[-1])):
        ls = polylines(ob)
        nb, nr, nw = prop(ob, "parts")
        poses.append({"fold": prop(ob, "fold"), "sections": ls[:nb], "longs": ls[nb:nb + nr], "window": ls[nb + nr]})
    counts = set(sum(len(l) for l in p["sections"] + p["longs"]) + len(p["window"]) for p in poses)
    if len(counts) != 1:
        raise RuntimeError("Z4 export: roof poses have different point counts %s" % counts)
    groups["roof"] = {"role": "carRoof", "poses": poses}

    for side in ("door_L", "door_R"):
        ob = need(side)
        groups[side] = {"pivot": prop(ob, "pivot"), "axis": prop(ob, "axis"), "open_angle": prop(ob, "open_angle"), "lines": polylines(ob)}

    wheel = {"role": "carWheels"}
    for part in ("tyre", "inner", "sidewall", "rim", "disc", "hat", "hub"):
        wheel[part] = polylines(need("wheel_" + part))[0]
    for part in ("spokes", "slots", "ticks"):
        wheel[part] = polylines(need("wheel_" + part))
    groups["wheel"] = wheel
    groups["brake"] = {"role": "carTaillights", "disc": wheel["disc"], "caliper": polylines(need("brake_caliper"))[0]}

    lamps = []
    for ob in sorted([o for o in bpy.data.objects if o.name.startswith("lamp_")], key=lambda o: o.name):
        lamps.append({"type": prop(ob, "type"), "p": H(ob.location), "r": round(ob.empty_display_size, 4)})
    groups["lamps"] = lamps

    data = dict(meta)
    data["groups"] = groups
    txt = json.dumps(data, separators=(",", ":"))
    with open(os.path.join(D, "z4_wire.json"), "w") as f:
        f.write(txt)
    with open(os.path.join(D, "z4_wire.js"), "w") as f:
        f.write(".pragma library\n// Made by export_z4_wire.py from z4_e85.blend. Do not edit by hand: edit the .blend and re-run the exporter.\nvar data = " + txt + ";\n")
    print("Z4: wrote z4_wire.json and z4_wire.js (%d KB) in %s" % (len(txt) // 1024, D))


main()
