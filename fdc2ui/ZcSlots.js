// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The model widget's settings, read the same way by the widget (ZCar.qml), the car's own menu (SideMenu.qml) and the
// FDC2 Studio. Stored in the item's cluster as zc_<key>; the car's Widgets menu can override some for one theme
// without changing the theme (Config.widgetOverrides: the same keys without "zc_").
//
// Seven slots, each an item from the widgets/models folder (widgets/models/<kind>/<folder>, id "folder:<folder>"):
//   model   what drives along            zc_model, zc_model_look
//   ground  what it drives on            zc_ground, zc_ground_on, zc_ground_look
//   edging  the strip down the sides     zc_edging, zc_edging_on, zc_edging_look, zc_edging_side
//   prop1   beside the road      zc_prop1, zc_prop1_on, zc_prop1_look, zc_prop1_repeat, zc_prop1_spacing,
//                                zc_prop1_left, zc_prop1_right (sides; each has its own zc_prop1_left_x ... _scale)
//   prop2   the same, a second one       zc_prop2 ... (as prop1)
//   fx1     an effect (scan line, speed lines ...)   zc_fx1, zc_fx1_on, zc_fx1_look
//   fx2     the same, a second one                  zc_fx2 ... (as fx1)
// Stacking: every slot can be repeated up to 5 times (maxStack). Copy 1 is the slot's own key; copies 2 .. 5 are
// "<slot>-2" ... "<slot>-5" (zc_ground-2, zc_prop1-3_left_x ...). Copy n is there while copy n-1 has zc_<copy>_more
// switched on ("Add a second one" in the Studio). A copy has every setting of its slot (item, look, side, placement ...).
// look: solid | outline | mesh; side: left | right | both; spacing: metres (empty: the prop's own, from its model.json).
// Placement (every slot): where the item sits on the widget, moved from the widget's centre point (the ground
// under the middle of the car) and kept on screen while the camera orbits:
//   zc_<slot>_x / _y / _z       metres across (+ right), up (+ up) and towards you (+ nearer)
//   zc_<slot>_rx / _ry / _rz    degrees about the screen's across, up and towards-you lines
//   zc_<slot>_scale             size, 1 = as modelled
// Empty = the item's own default ("place" in its model.json), else 0, 0, 0 / 1. Reset clears them.
// Effects: zc_glow, zc_intensity. The old zc_speed_lines and zc_scan switches now turn on FX 1 (Speed lines) and
// FX 2 (Scan line) in older themes.
//
// Older themes: no model or "wire" is the Z4 drawn as an Outline, with its scenery the same (the old wireframe look);
// "solid" is the Z4 drawn solid; the old zc_kerbs, zc_lamp_posts and zc_trees switches turn the matching slots on.

var slots = [
    { k: "model", n: "Model", kind: "model", list: "CarModels", def: "folder:ronin", onDef: true },   // S3u: can be off (props and effects only)
    { k: "ground", n: "Ground", kind: "ground", list: "SceneGrounds", def: "folder:road", onDef: true },
    { k: "edging", n: "Edging", kind: "edging", list: "SceneEdgings", def: "folder:kerbs", old: "kerbs", onDef: true, side: true },
    { k: "prop1", n: "Prop 1", kind: "prop", list: "SceneProps", def: "folder:lamp_post", old: "lamp_posts", onDef: false, sides: true, spacing: true },
    { k: "prop2", n: "Prop 2", kind: "prop", list: "SceneProps", def: "folder:tree", old: "trees", onDef: false, sides: true, spacing: true },
    { k: "fx1", n: "FX 1", kind: "fx", list: "SceneFx", def: "folder:speed_lines", old: "speed_lines", onDef: false, spacing: true },
    { k: "fx2", n: "FX 2", kind: "fx", list: "SceneFx", def: "folder:scan_line", old: "scan", onDef: false, spacing: true }
]
// the placement settings every slot has (key, label, unit, smallest, largest, standard, step)
var placeKeys = [
    { k: "x", n: "Left / right", u: "m", min: -8, max: 8, std: 0, step: 0.05 },
    { k: "y", n: "Up / down", u: "m", min: -4, max: 6, std: 0, step: 0.05 },
    { k: "z", n: "Ahead / behind", u: "m", min: -12, max: 12, std: 0, step: 0.05 },
    { k: "rx", n: "Tilt forward / back", u: "°", min: -180, max: 180, std: 0, step: 1 },
    { k: "ry", n: "Turn right / left", u: "°", min: -180, max: 180, std: 0, step: 1 },
    { k: "rz", n: "Lean sideways", u: "°", min: -180, max: 180, std: 0, step: 1 },
    { k: "scale", n: "Size", u: "×", min: 0.1, max: 4, std: 1, step: 0.05 }
]
var looks = [{ k: "solid", n: "Solid" }, { k: "outline", n: "Outline" }, { k: "mesh", n: "Mesh" }]
var sideList = [{ k: "both", n: "Both sides" }, { k: "left", n: "Left" }, { k: "right", n: "Right" }]
var effects = [{ k: "glow", n: "Glow", d: true }]

// A model (every copy of it) can have its own colour for each material it is made of: zc_<copy>_col_<material>, for
// example zc_model-2_col_paint. Empty = the model's own (its model.json "colours"), else the theme's colour for it.
// material -> the theme colour it normally takes (the same for the solid look; the line colour follows the theme)
var materialRoles = { paint: "solidPaint", roof: "solidRoof", wheels: "solidWheels", rims: "solidWheels", tyres: "solidTyres",
    brakes: "solidBrakes", glass: "solidGlass", interior: "solidInterior", seats: "solidSeats", trim: "solidTrim", chrome: "solidChrome",
    exhaust: "solidExhaust", mirror: "solidMirrors", headlights: "carHeadlights", taillights: "carTaillights",
    indicatorsl: "carSignal", indicatorsr: "carSignal", reverselamps: "carReverse" }
var materialNames = { paint: "Paint", roof: "Roof", wheels: "Wheels", rims: "Rims", tyres: "Tyres", brakes: "Brakes", glass: "Glass",
    interior: "Interior", seats: "Seats", trim: "Trim", chrome: "Chrome", exhaust: "Exhaust", mirror: "Mirrors", headlights: "Headlights",
    taillights: "Tail lights", indicatorsl: "Indicators (left)", indicatorsr: "Indicators (right)", reverselamps: "Reversing lamps" }
// the materials a model item is made of, in order: [{ k, n, role }]
function materials(item) {
    var out = [], seen = {}
    ;((item && item.parts) || []).forEach(function (f) {
        var m = f.slice(f.indexOf("_") + 1, -4)
        if (seen[m] || !materialRoles[m]) return
        seen[m] = true
        out.push({ k: m, n: materialNames[m] || m, role: materialRoles[m] })
    })
    return out
}
var maxStack = 5
// S3u: Prop 2 and FX 2 are no longer offered (Prop and FX each stack up to 5 copies); older themes that use them still
// show them, so they can be changed or switched off
function shownSlots(cl, ov) { return slots.filter(function (q) { return (q.k !== "prop2" && q.k !== "fx2") || on(cl, ov, q.k + "_on") }) }
function slotName(q) { return q.k === "prop1" ? "Prop" : (q.k === "fx1" ? "FX" : (q.k === "prop2" || q.k === "fx2" ? q.n + " (older theme)" : q.n)) }
// "ground-3" -> "ground"; "prop1-2" -> "prop1"
function baseOf(k) { return ("" + k).replace(/-\d+$/, "") }
function depthOf(k) { var m = /-(\d+)$/.exec("" + k); return m ? Number(m[1]) : 1 }
function stackKey(base, n) { return n <= 1 ? base : base + "-" + n }
function slot(k) { k = baseOf(k); for (var i = 0; i < slots.length; ++i) if (slots[i].k === k) return slots[i]; return null }
// the copies of a slot that exist: the slot itself, then each next one while the one before has "_more" on
function stackKeys(cl, ov, base) {
    var out = [base]
    for (var n = 2; n <= maxStack; ++n) {
        if (raw(cl, ov, stackKey(base, n - 1) + "_more") !== true) break
        out.push(stackKey(base, n))
    }
    return out
}

// the stored value: the override first, then the item's own, else undefined
function raw(cl, ov, k) {
    ov = ov || {}; cl = cl || {}
    if (ov[k] !== undefined && ov[k] !== "") return ov[k]
    if (cl["zc_" + k] !== undefined && cl["zc_" + k] !== "") return cl["zc_" + k]
    return undefined
}
function oldWire(cl, ov) { var m = raw(cl, ov, "model"); return m === undefined || m === "wire" }

// the value in use, with the standard (and older themes' meaning) when it is not set
function get(cl, ov, k) {
    var v = raw(cl, ov, k)
    if (k === "model") return v === undefined || v === "wire" || v === "solid" ? "folder:z4_e85_solid" : v
    if (v !== undefined) return v
    var parts = k.split("_"), s = slot(parts[0]), what = parts.slice(1).join("_")
    if (s) {
        if (what === "") return s.def
        if (what === "look") return oldWire(cl, ov) ? "outline" : "solid"
        if (what === "more") return false
        if (what === "wander") return 0                         // a model that weaves on the road by itself: 0 .. 1
        if (what.indexOf("col_") === 0) return ""               // a colour of its own for one material of a model: empty = the model's / the theme's
        if (what === "on" && parts[0] !== s.k) return true      // a stacked copy is on while it exists
        if (what === "on") { var o = s.old ? raw(cl, ov, s.old) : undefined; return o !== undefined ? o === true : s.onDef === true }
        if (what === "side") return "both"
        if (what === "spacing") return ""
        if (what === "repeat") return ""                       // empty: the prop's own (model.json "repeat")
        if (what === "left" || what === "right") {              // older themes' single "side" is read as these two
            var sd = raw(cl, ov, parts[0] + "_side")
            return what === "left" ? sd !== "right" : sd !== "left"
        }
        if (isPlaceKey(what)) return ""
    }
    for (var i = 0; i < effects.length; ++i) if (effects[i].k === k) return effects[i].d
    return undefined
}
function isPlaceKey(w) { w = ("" + w).replace(/^(left|right)_/, ""); for (var i = 0; i < placeKeys.length; ++i) if (placeKeys[i].k === w) return true; return false }
function placeDef(pk) { for (var i = 0; i < placeKeys.length; ++i) if (placeKeys[i].k === pk) return placeKeys[i]; return null }
// the placement in use for a slot: the theme's value, else the item's own default (its model.json "place":
// { pos: [x, y, z], rot: [x, y, z], scale: s }), else the standard. item may be null.
function place(cl, ov, slotKey, item) {
    var out = {}, pl = (item && item.place) ? item.place : ({})
    var n = depthOf(slotKey), side = /_(left|right)$/.test(slotKey)
    var base = { x: (pl.pos || [])[0], y: (pl.pos || [])[1], z: (pl.pos || [])[2], rx: (pl.rot || [])[0], ry: (pl.rot || [])[1], rz: (pl.rot || [])[2], scale: pl.scale }
    // a stacked copy of the model stands beside the one before it until it is moved
    var shift = (n > 1 && baseOf(slotKey) === "model" && !side) ? 2.2 * (n - 1) : 0
    for (var i = 0; i < placeKeys.length; ++i) {
        var pk = placeKeys[i], v = get(cl, ov, slotKey + "_" + pk.k)
        out[pk.k] = v !== "" && v !== undefined && !isNaN(Number(v)) ? Number(v) : (base[pk.k] !== undefined && !isNaN(Number(base[pk.k])) ? Number(base[pk.k]) : pk.std)
        if (pk.k === "x" && !(v !== "" && v !== undefined && !isNaN(Number(v)))) out.x += shift
    }
    return out
}
// true when any of a slot's placement settings differs from the item's own default (shows the Reset button)
function placed(cl, ov, slotKey) {
    for (var i = 0; i < placeKeys.length; ++i) { var v = raw(cl, ov, slotKey + "_" + placeKeys[i].k); if (v !== undefined) return true }
    return false
}
function on(cl, ov, k) { return get(cl, ov, k) === true }
function lookIndex(v) { return v === "outline" ? 1 : v === "mesh" ? 2 : 0 }
function name(list, id) { for (var i = 0; i < (list || []).length; ++i) if (list[i].id === id) return list[i].name; return "" }
function lookName(v) { for (var i = 0; i < looks.length; ++i) if (looks[i].k === v) return looks[i].n; return "Solid" }
function sideName(v) { for (var i = 0; i < sideList.length; ++i) if (sideList[i].k === v) return sideList[i].n; return "Both sides" }
