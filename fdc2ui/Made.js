.pragma library
// What the pieces inside an item can be made of: the same materials, rims and screws as a card (Materials.js), one piece at a
// time. An item's choices are in cfg.cluster.mo = { piece: { mat, mat_g, mat_b, mat_s, mat_edge, mat_sunk, mat_pic, rim, rim_w,
// fix, fix_n, fix_s, fix_in, drop } }, their colours in cfg.cols as mo_<piece>, mor_<piece> (rim), mof_<piece> (screws).
// A piece that is not named there is drawn as it always was.
var names = { needle: "Needle", cap: "Needle cap", fill: "Bar", casing: "Case round the bar", keys: "Buttons", housing: "Lamp housings", back: "Background", face: "Watch face", hands: "Hands", gate: "Gate plate",
              knob: "Knob", stopwatch: "Stopwatch case", cells: "Behind each reading", reader: "Code reader", frame: "Frame", cover: "Frame round the cover", tape: "Cassette", dial: "Dial", ball: "Ball", letters: "Letters", line: "Line" }
// pieces that are only an outline: a rim round something
var hollow = ["frame", "cover"]
// pieces big enough for screws
var screwed = ["casing", "keys", "housing", "back", "face", "gate", "stopwatch", "cells", "reader", "frame", "cover", "tape", "dial"]
// pieces that keep the item's own colour until another is chosen
var keeps = ["fill", "needle", "letters", "line", "hands"]
function name(k) { return names[k] || k }
// the pieces an item has now. t: its type, cl: its settings, comp: a gauge's kind (dial, bar ...), g(k): a setting of a made-of-parts item
function pieces(t, cl, comp, g, has) {
    cl = cl || {}
    switch (t) {
    case "lamps": return ["housing"]
    case "controls": return cl.look === "minimal" ? [] : ["keys"]
    case "volume": return (cl.vl_style === "knob" ? ["knob"] : ["bar", "slider", "wedge", undefined, ""].indexOf(cl.vl_style) >= 0 ? ["casing"] : []).concat(["keys"])
    case "gforce": return ["dial", "ball"]
    case "picture": return ["frame"]
    case "label": return ["letters"]
    case "line": return ["line"]
    }
    if (comp === "dial") return (cl.needleform === "marker" ? [] : ["needle", "cap"])
    if (comp === "bar") return ["flat", "ramp", "slant", "hex", "tube", "therm", "blocks", "line", "tacho", "pointer", "centre"].indexOf(cl.barv || "flat") < 0 ? ["casing"]
                              : ["flat", "ramp", "slant", "hex", "tube", "therm"].indexOf(cl.barv || "flat") >= 0 ? ["fill", "casing"] : ["casing"]
    if (!g) return []
    var out = []
    if (t === "clock") { if (has("face")) out.push("face", "hands") }
    else if (t === "gear") { if (has("gate")) out.push(g("knob") ? "knob" : "gate") }
    else if (t === "laptimer") { if (has("dial")) out.push("stopwatch"); if (["start", "lapb", "reset"].some(has)) out.push("keys") }
    else if (t === "obc") { out.push("cells"); if (has("reset")) out.push("keys") }
    else if (t === "dtc") { if (has("frame")) out.push("reader"); if (has("read") || has("clear")) out.push("keys") }
    else if (t === "camera") return ["frame"]
    else if (t === "music") { if (has("cover")) out.push(g("cover") === "tape" ? "tape" : "cover"); if (["play", "prev", "next"].some(has)) out.push("keys") }
    if (t !== "clock" || !has("face")) out.push("back")      // a background of its own, whether or not the style has one
    return out
}
function of(cfg, k) { var m = cfg && cfg.cluster ? cfg.cluster.mo : null, o = m ? m[k] : null; return o && ((o.mat || "") !== "" || (o.rim || "") !== "") ? o : null }
