.pragma library
// The model widget's settings, read the same way by the widget (ZCar.qml), the car's own menu (SideMenu.qml) and the
// Theme Studio. Stored in the item's cluster as zc_<key>; the car's Widgets menu can override some for one theme
// without changing the theme (Config.widgetOverrides: the same keys without "zc_").
//
// Five slots, each an item from the models folder (models/<kind>/<folder>, id "folder:<folder>"):
//   model   what drives along            zc_model, zc_model_look
//   ground  what it drives on            zc_ground, zc_ground_on, zc_ground_look
//   edging  the strip down the sides     zc_edging, zc_edging_on, zc_edging_look, zc_edging_side
//   prop1   repeated beside the road     zc_prop1, zc_prop1_on, zc_prop1_look, zc_prop1_side, zc_prop1_spacing
//   prop2   the same, a second one       zc_prop2 ... (as prop1)
// look: solid | outline | mesh; side: left | right | both; spacing: metres (empty: the prop's own, from its model.json).
// Effects: zc_speed_lines, zc_scan, zc_glow, zc_intensity.
//
// Older themes: no model or "wire" is the Z4 drawn as an Outline, with its scenery the same (the old wireframe look);
// "solid" is the Z4 drawn solid; the old zc_kerbs, zc_lamp_posts and zc_trees switches turn the matching slots on.

var slots = [
    { k: "model", n: "Model", kind: "model", list: "CarModels", def: "folder:z4_e85_solid" },
    { k: "ground", n: "Ground", kind: "ground", list: "SceneGrounds", def: "folder:road", onDef: true },
    { k: "edging", n: "Edging", kind: "edging", list: "SceneEdgings", def: "folder:kerbs", old: "kerbs", onDef: true, side: true },
    { k: "prop1", n: "Prop 1", kind: "prop", list: "SceneProps", def: "folder:lamp_post", old: "lamp_posts", onDef: false, side: true, spacing: true },
    { k: "prop2", n: "Prop 2", kind: "prop", list: "SceneProps", def: "folder:tree", old: "trees", onDef: false, side: true, spacing: true }
]
var looks = [{ k: "solid", n: "Solid" }, { k: "outline", n: "Outline" }, { k: "mesh", n: "Mesh" }]
var sideList = [{ k: "both", n: "Both sides" }, { k: "left", n: "Left" }, { k: "right", n: "Right" }]
var effects = [{ k: "speed_lines", n: "Speed lines", d: false }, { k: "scan", n: "Scan line", d: false }, { k: "glow", n: "Glow", d: true }]

function slot(k) { for (var i = 0; i < slots.length; ++i) if (slots[i].k === k) return slots[i]; return null }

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
        if (what === "on") { var o = s.old ? raw(cl, ov, s.old) : undefined; return o !== undefined ? o === true : s.onDef === true }
        if (what === "side") return "both"
        if (what === "spacing") return ""
    }
    for (var i = 0; i < effects.length; ++i) if (effects[i].k === k) return effects[i].d
    return undefined
}
function on(cl, ov, k) { return get(cl, ov, k) === true }
function lookIndex(v) { return v === "outline" ? 1 : v === "mesh" ? 2 : 0 }
function name(list, id) { for (var i = 0; i < (list || []).length; ++i) if (list[i].id === id) return list[i].name; return "" }
function lookName(v) { for (var i = 0; i < looks.length; ++i) if (looks[i].k === v) return looks[i].n; return "Solid" }
function sideName(v) { for (var i = 0; i < sideList.length; ++i) if (sideList[i].k === v) return sideList[i].n; return "Both sides" }
