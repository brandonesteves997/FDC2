// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// What the pieces inside an item can be made of: the same materials, rims and screws as a card (Materials.js), one piece at a
// time. An item's choices are in cfg.cluster.mo = { piece: { mat, mat_g, mat_b, mat_s, mat_edge, mat_sunk, mat_pic, rim, rim_w,
// fix, fix_n, fix_s, fix_in, drop } }, their colours in cfg.cols as mo_<piece>, mor_<piece> (rim), mof_<piece> (screws).
// A piece that is not named there is drawn as it always was.
var names = { needle: "Needle", cap: "Needle cap", fill: "Lit part of the bar", casing: "Case round the bar", keys: "Buttons", housing: "Lamp housings", back: "Background", face: "Watch face", hands: "Hands", gate: "Gate plate",
              knob: "Knob", stopwatch: "Stopwatch case", cells: "Behind each reading", reader: "Code reader", frame: "Frame", cover: "Frame round the cover", tape: "Cassette", dface: "Face", bezel: "Ring round the dial", scale: "Scale marks", ring: "Ring", strip: "Bar", trace: "Graph", digits: "Digits", art: "Dial drawing", lights: "Shift lights", level: "Level bar", bars: "Moving bars",
              dial: "Dial", ball: "Ball", letters: "Numbers and words", line: "Line" }
// pieces that are only an outline: a rim round something
var hollow = ["frame", "cover", "bezel"]
// pieces that are a drawing: the material is laid over it, and its own colours and light and dark show through (MadeInk.qml). They take
// a material only, no rim and no screws
var ink = ["scale", "ring", "strip", "trace", "digits", "art", "lights", "level", "bars"]
function isInk(t, k) { return ink.indexOf(k) >= 0 || (k === "letters" && t !== "label") }
// pieces big enough for screws
var screwed = ["dface", "bezel", "casing", "keys", "housing", "back", "face", "gate", "stopwatch", "cells", "reader", "frame", "cover", "tape", "dial"]
// pieces that keep the item's own colour until another is chosen
var keeps = ["fill", "needle", "letters", "line", "hands"]
function name(k) { return names[k] || k }
// what a gauge that is one drawing is called ("" = there is nothing but its numbers)
function drawing(comp, cl) {
    if (comp === "arc" || comp === "twin") return "ring"
    if (["wing", "step", "path", "minimal"].indexOf(comp) >= 0) return "strip"
    if (comp === "spark") return "trace"
    if (comp === "artDial" || comp === "artShape") return "art"
    if (["seven", "tiles", "roll", "frame", "stripe", "boxed"].indexOf(cl.digv || "") >= 0 && comp.indexOf("dig") === 0) return "digits"
    return ""
}
// the pieces an item has now. t: its type, cl: its settings, comp: a gauge's kind (dial, bar ...), g(k): a setting of a made-of-parts item
function pieces(t, cl, comp, g, has) {
    cl = cl || {}
    switch (t) {
    case "lamps": return ["housing"]
    case "controls": return cl.look === "minimal" ? [] : ["keys"]
    case "volume": return (cl.vl_style === "knob" ? ["knob"] : ["bar", "slider", "wedge", undefined, ""].indexOf(cl.vl_style) >= 0 ? ["casing"] : []).concat(cl.vl_style === "buttons" ? [] : ["level"]).concat(["keys", "letters"])
    case "gforce": return ["dial", "ball", "letters"]
    case "visual": return ["bars"]
    case "picture": return ["frame"]
    case "label": return ["letters"]
    case "line": return ["line"]
    }
    if (comp !== "") {                                       // a gauge
        var a = []
        if (comp === "dial") a = ["dface", "bezel", "scale"].concat(cl.needleform === "marker" ? [] : ["needle", "cap"]).concat(("" + (cl.needleform || "")).indexOf("ring") === 0 ? ["ring"] : [])
        else if (comp === "bar") { var b = cl.barv || "flat"; a = ["flat", "ramp", "slant", "hex", "tube", "therm"].indexOf(b) >= 0 ? ["strip", "fill", "casing"] : ["strip", "casing"] }
        else { var d = drawing(comp, cl); if (d !== "") a = [d] }
        if (comp !== "dial" && comp !== "shiftStrip" && comp !== "bar") a.push("dface")       // a bar is solid: nothing shows behind it
        if (t === "rpm" && (comp === "shiftStrip" || ["", "off"].indexOf(cl.shift || "") < 0)) a.push("lights")
        if (comp !== "shiftStrip" && has("letters")) a.push("letters")
        return a
    }
    if (!g) return []
    var out = []
    if (t === "clock") { if (has("face")) out.push("face", "hands") }
    else if (t === "gear") { if (has("gate")) out.push(g("knob") ? "knob" : "gate") }
    else if (t === "laptimer") { if (has("dial")) out.push("stopwatch"); if (["start", "lapb", "reset"].some(has)) out.push("keys") }
    else if (t === "obc") { out.push("cells"); if (has("reset")) out.push("keys") }
    else if (t === "dtc") { if (has("frame")) out.push("reader"); if (has("read") || has("clear")) out.push("keys") }
    else if (t === "camera") return ["frame"]
    else if (t === "music") { if (has("cover")) out.push(g("cover") === "tape" ? "tape" : "cover"); if (["play", "prev", "next"].some(has)) out.push("keys") }
    if (t === "clock" || t === "gear") { if (has("ring")) out.push("ring") }
    if (t === "music" && has("bar")) out.push("level")
    if (t !== "camera") out.push("letters")
    if (t !== "clock" || !has("face")) out.push("back")      // a background of its own, whether or not the style has one
    return out
}
function of(cfg, k) { var m = cfg && cfg.cluster ? cfg.cluster.mo : null, o = m ? m[k] : null; return o && ((o.mat || "") !== "" || (o.rim || "") !== "") ? o : null }
