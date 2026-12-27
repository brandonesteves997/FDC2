// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
.import "PartKit.js" as Kit
.import "Moves.js" as Moves
// How quickly each item needs reading, and how much a theme asks of the car and of the screen. The Studio's limit bar,
// its Parts list and the app's menu all use this, so they say the same thing.
//
// Two different limits:
//   the car      over OBD, FDC2 has to ask for every reading and the car answers only so many a second. A reading
//                costs by its speed; the same reading on two items is asked for once. An item no theme shows costs nothing.
//   the screen   everything on it has to be drawn. Over the CAN bus the car sends its readings unasked, so this is the
//                only limit there. The weights are estimates: the app's own bar measures the real thing.

var SPEEDS = ["fast", "medium", "slow"]
var NAMES = { fast: "Fast", medium: "Medium", slow: "Slow" }
var COLOURS = { fast: "#4AA3FF", medium: "#46C28A", slow: "#B7A57A" }     // told apart by their bars and word too
var READ = { fast: 10, medium: 3, slow: 0.5 }                             // what a reading costs the car
// what a car (or the screen, on the CAN bus) copes with, as gauges of each speed: 100 % is exactly these
var LIMITS = { slow: { fast: 1, medium: 2, slow: 2 }, medium: { fast: 1, medium: 4, slow: 2 }, fast: { fast: 2, medium: 4, slow: 2 },
               can: { fast: 8, medium: 12, slow: 12 } }
function sum(l) { return l.fast * READ.fast + l.medium * READ.medium + l.slow * READ.slow }
function limitText(kind) { var l = LIMITS[kind] || LIMITS.can; return l.fast + " fast, " + l.medium + " medium and " + l.slow + " slow gauge" + (l.slow === 1 ? "" : "s") }

// the car readings an item shows or works from (codeReads: the ones a code widget's own code uses)
// an item that moves with the car (fx.mv) needs what it moves with as well
function reads(o, codeReads) {
    var out = shown(o, codeReads), mv = (o.fx || {}).mv, more = mv && mv.does ? Moves.wants[mv.by || "revs"] || [] : []
    for (var i = 0; i < more.length; ++i) if (out.indexOf(more[i]) < 0) out = out.concat([more[i]])
    return out
}
function shown(o, codeReads) {
    var t = o.type, c = o.cluster || {}
    if (t === "gear") return ["rpm", "speed"]
    if (t === "gforce") return ["speed"]
    if (t === "zcar") return ["speed", "rpm"]
    if (Kit.styled(t, c) && t !== "music") {                              // made of parts: only what the shown ones need
        var a = t === "obc" ? ["speed"] : [], has = function (p) { return Kit.shows(t, c, p) }
        if (t === "obc" && (has("cons") || has("avg") || has("range"))) a.push("obc")
        if (t === "obc" && has("range")) a.push("fuel")
        if ((t === "obc" || t === "clock") && has("temp")) a.push("extTemp")
        if (t === "camera" && has("speed")) a.push("speed")
        return a
    }
    if (t === "obc") return ["obc", "speed"]
    if (t === "lamps") return ["lamps"]
    if (t === "custom") return codeReads || []
    if (t === "scene") return c.sc_by === "steady" ? [] : [c.sc_by === "revs" ? "rpm" : "speed"]
    if (t === "cog") return c.cg_by === "steady" || c.cg_by === "still" ? [] : [c.cg_by === "speed" ? "speed" : "rpm"]
    if (t === "label") return []
    if (t === "controls") return c.group === "roof" ? ["roof"] : (c.group === "window" ? ["windows"] : [])
    if (["dtc", "shape", "picture", "line", "carplay", "volume", "music", "visual", "clock", "laptimer", "camera", "roof", "saved", "menu", ""].indexOf(t || "") >= 0) return []
    if (c.csw === true && c.cswsrc && c.cswsrc !== t) return [t, c.cswsrc]          // a gauge whose colours follow another reading needs both
    return [t]                                                             // a gauge: its own reading
}
// its speed as it comes: "fast" | "medium" | "slow", or "" for an item that needs no reading. veh: the Vehicle object
function standard(o, veh, codeReads) {
    var t = o.type, r = reads(o, codeReads), best = -1
    if (r.length === 0) return ""
    if (t === "gear" || t === "zcar" || t === "gforce" || t === "obc" || t === "scene" || t === "cog") return "medium"      // worked out and smoothed: no needle to follow
    for (var i = 0; i < r.length; ++i) { var s = veh ? veh.readSpeed(r[i]) : 1; if (s >= 0 && (best < 0 || s < best)) best = s }
    return best < 0 ? (t === "lamps" || t === "controls" ? "slow" : "medium") : SPEEDS[best]
}
// the speed it has now: the one chosen for it (cluster.read: fast | medium | slow), else its standard
function speed(o, veh, codeReads) {
    var own = (o.cluster || {}).read || "", s = standard(o, veh, codeReads)
    return s === "" ? "" : (SPEEDS.indexOf(own) >= 0 ? own : s)
}

// what an item costs to draw besides following its reading
function looks(o) {
    var c = o.cluster || {}, f = o.fx || {}, n = 0.5, k
    if (o.type === "zcar") n += 30
    else if (o.type === "visual") n += 20
    else if (o.type === "scene") n += 24
    else if (o.type === "cog") n += 1.5
    else if (o.type === "carplay") n += 10
    else if (o.type === "custom") n += 6
    else if (o.type === "music") n += (o.cluster || {}).pl_only ? 0.4 : 4           // one part of a split player is a tenth of it
    else if (o.type === "camera") n += 10
    else if (c.ck_only || c.tr_only || c.ge_only || c.lt_only || c.fc_only) n = 0.3        // one part of a split item
    function on(v) { return v !== undefined && v !== null && v !== "" && v !== "off" && v !== 0 && v !== false && v !== "0" }
    for (k in c) if (/glow|scan|shim|puls|sweep/.test(k) && on(c[k])) { n += 1.5; break }
    for (k in f) if (/glow|scan|shim|puls/.test(k) && on(f[k])) { n += 1.5; break }
    for (k in c.mo || {}) if (/^(ring|strip|trace|digits|art|lights|level|bars|letters)$/.test(k) && (o.type !== "label") && c.mo[k].mat) n += 1.5       // a drawing made of a material is lit again each time it moves
    return n
}

// How full a theme is. shapes: its items; src: "obd" | "can" | "all"; kind: how the car's OBD answers (slow | medium |
// fast); codeReadsOf(item): a code widget's readings. Returns { pct, car, screen (all in %), by ("car" | "screen"),
// n: { fast, medium, slow } gauges, limit: the kind whose limits count }
function load(shapes, veh, src, kind, codeReadsOf) {
    var best = {}, n = { fast: 0, medium: 0, slow: 0 }, draw = 0, i, k
    for (i = 0; i < shapes.length; ++i) {
        var o = shapes[i], cr = o.type === "custom" && codeReadsOf ? codeReadsOf(o) : [], s = speed(o, veh, cr)
        draw += looks(o)
        if (s === "") continue
        var piece = (o.cluster || {}).only || ""
        if (piece === "value" || piece === "label") { draw += 0.5; if (piece === "label") continue }        // a split gauge counts once
        else { ++n[s]; draw += READ[s] }
        var r = reads(o, cr)
        for (k = 0; k < r.length; ++k) {
            if (veh && veh.readSpeed(r[k]) < 0) continue                    // not something OBD can give
            best[r[k]] = Math.max(best[r[k]] || 0, READ[s])
        }
    }
    var need = 0; for (k in best) need += best[k]
    var car = src === "obd" ? need * 100 / sum(LIMITS[kind] || LIMITS.slow) : 0, screen = draw * 100 / sum(LIMITS.can)
    // over OBD the figure is the car's readings, so it follows the OBD speed; the drawing takes over only when that is what
    // is over the limit
    var by = src === "obd" && (screen <= 100 || car >= screen) ? "car" : "screen"
    return { pct: Math.round(by === "car" ? car : screen), car: Math.round(car), screen: Math.round(screen), by: by,
             n: n, limit: src === "obd" ? (LIMITS[kind] ? kind : "slow") : "can" }
}
