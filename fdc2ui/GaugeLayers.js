// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// S3k: the layers inside one gauge, bottom to top. The gauge (Gauge.qml) stacks its parts in this order and the
// Studio's Bring forward / Send back buttons move a part one step past the next part that is switched on.
// cluster.order holds the order once it has been changed; parts it does not list keep their standard place.
// Older themes' layer settings (layer_<part>, fxlayer, shiftlayer, bglayer, txt.layer) still put a part below
// or above the gauge until its order is changed.

// standard order, bottom first: the value and label text are on top of everything
var parts = ["gauge", "pattern", "texture", "glow", "trail", "peak", "shimmer", "glass", "vignette", "shift", "text"]
var names = { pattern: "Face pattern", gauge: "Gauge drawing", texture: "Screen effect", glow: "Glow", trail: "Needle trail",
              peak: "Peak marker", shimmer: "Light sweep", glass: "Glass", vignette: "Edge shading", shift: "Shift lights",
              text: "Value and label text" }

// the face is made of a material (Style tab > Face pattern): it is solid, so it starts behind the drawing
function faced(cl) { return !!(cl && cl.mo && cl.mo.dface && (cl.mo.dface.mat || cl.mo.dface.rim)) }

function legacy(cl, txt, p) {                    // "under", "over" or "" from an older theme's layer setting
    cl = cl || {}
    if (p === "pattern") return cl.bglayer === "under" || (faced(cl) && !cl.bglayer) ? "under" : (cl.bglayer === "top" ? "over" : "")
    if (p === "text") return (txt || {}).layer === "under" ? "under" : ""
    if (p === "shift") return cl.shiftlayer === "under" ? "under" : ""
    var v = cl["layer_" + p]
    if ((v === undefined || v === "") && (p === "glass" || p === "vignette" || p === "shimmer")) v = cl.fxlayer || ""
    return v === "under" || v === "over" ? v : ""
}

// the full order, bottom first
function order(cl, txt) {
    cl = cl || {}
    var saved = cl.order && cl.order.length ? cl.order.filter(function (p) { return parts.indexOf(p) >= 0 }) : null
    if (saved) {
        var out = saved.filter(function (p, i, a) { return a.indexOf(p) === i })
        parts.forEach(function (p) {                       // a part it does not list goes back to its standard place
            if (out.indexOf(p) >= 0) return
            var i = parts.indexOf(p), at = out.length
            for (var j = i + 1; j < parts.length; ++j) { var k = out.indexOf(parts[j]); if (k >= 0) { at = k; break } }
            out.splice(at, 0, p)
        })
        return out
    }
    var below = [], mid = [], above = [], top = []
    parts.forEach(function (p) {
        if (p === "gauge") return
        var l = legacy(cl, txt, p)
        if (l === "under") below.push(p)
        else if (l === "over" && p !== "text") above.push(p)
        else if (p === "text") top.push(p)
        else if (parts.indexOf(p) < parts.indexOf("gauge")) below.push(p)
        else mid.push(p)
    })
    return below.concat(["gauge"]).concat(mid).concat(above).concat(top)
}

// z value of a part (bigger = nearer the front)
function z(cl, txt, p) { var i = order(cl, txt).indexOf(p); return i < 0 ? 0 : (i + 1) * 2 }

// the parts switched on for this gauge (the ones worth stepping past), bottom first
function active(cl, isRpm, has) {
    cl = cl || {}
    function on(k, offs) { var v = cl[k]; return v !== undefined && v !== "" && offs.indexOf(v) < 0 }
    return order(cl).filter(function (p) {
        if (has && has.indexOf(p) < 0 && p !== "gauge" && p !== "text") return false
        switch (p) {
        case "gauge": case "text": return true
        case "pattern": return on("bg", ["plain"]) || faced(cl)
        case "texture": return on("texture", ["none"])
        case "glow": case "trail": case "peak": case "shimmer": case "glass": case "vignette": return on(p, ["off"])
        case "shift": return isRpm && on("shift", ["off"])
        }
        return false
    })
}

// the cluster with part p moved one step forward (dir 1) or back (dir -1), past the next part that is on.
// Returns null when it is already at the front or back.
function move(cl, txt, p, dir, act) {
    var o = order(cl, txt), i = o.indexOf(p)
    if (i < 0) return null
    var j = i + dir
    while (j >= 0 && j < o.length && act.indexOf(o[j]) < 0) j += dir
    if (j < 0 || j >= o.length) return null
    var x = o[j]; o.splice(i, 1); o.splice(o.indexOf(x) + (dir > 0 ? 1 : 0), 0, p)
    var c = JSON.parse(JSON.stringify(cl || {}))
    c.order = o
    // the order now says it all: older layer settings would only confuse
    ;["bglayer", "shiftlayer", "fxlayer"].concat(parts.map(function (q) { return "layer_" + q })).forEach(function (k) { delete c[k] })
    return c
}
// where p is among the parts that are on: { at: 1-based from the back, of: how many }
function place(cl, txt, p, act) { var a = order(cl, txt).filter(function (q) { return act.indexOf(q) >= 0 }); return { at: a.indexOf(p) + 1, of: a.length } }
