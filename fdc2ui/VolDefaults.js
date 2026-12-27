// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The Volume widget's settings (cfg.cluster, each key starting vl_) and the standard of each. Some standards depend on
// the style, so each style looks right as soon as it is picked.

var styles = [
    { key: "bar", label: "Bar" }, { key: "slider", label: "Slider" }, { key: "blocks", label: "Blocks" },
    { key: "steps", label: "Rising bars" }, { key: "wedge", label: "Wedge" }, { key: "wave", label: "Sound wave" },
    { key: "knob", label: "Knob" }, { key: "ring", label: "Ring" }, { key: "buttons", label: "Buttons" }
]
var dirs = [ { key: "auto", label: "By its shape" }, { key: "flat", label: "Lying flat" }, { key: "up", label: "Upright" } ]
var numbers = [ { key: "off", label: "Off" }, { key: "num", label: "40" }, { key: "pct", label: "40%" } ]
var looks = [ { key: "plain", label: "Icon only" }, { key: "outline", label: "Outline" }, { key: "fill", label: "Filled" } ]
var handles = [ { key: "none", label: "None" }, { key: "round", label: "Round" }, { key: "bar", label: "Upright bar" } ]
var touches = [ { key: "jump", label: "Goes to your finger" }, { key: "drag", label: "Only when dragged" } ]

var base = { style: "bar", dir: "auto", mute: true, pm: false, num: "num", look: "plain", src: false,
             segs: 16, gap: 0.3, thick: 1, round: 1, handle: "none", marks: false, glow: 0, blend: false, loud: false, loudat: 80,
             touch: "jump", step: 5, max: 100 }
var perStyle = {
    bar: {}, slider: { handle: "round" }, blocks: { segs: 16, round: 0.3 }, steps: { segs: 12, round: 0.4 }, wedge: { round: 0.5 },
    wave: { segs: 28, gap: 0.4 }, knob: { segs: 25, touch: "drag" }, ring: {}, buttons: { pm: true }
}
// which settings a style has: only these show in the Studio
var has = {
    segs: ["blocks", "steps", "wave", "knob"], gap: ["blocks", "steps", "wave"], thick: ["bar", "slider", "blocks", "steps", "wedge", "wave", "ring"],
    round: ["bar", "blocks", "steps", "wedge", "wave"], handle: ["bar", "slider", "ring"], marks: ["bar", "slider", "blocks", "steps", "wedge", "wave"],
    touch: ["bar", "slider", "blocks", "steps", "wedge", "wave", "knob", "ring"], dir: ["bar", "slider", "blocks", "steps", "wedge", "wave", "buttons"]
}
function styleOf(cl) { var s = cl && cl.vl_style; return perStyle[s] ? s : "bar" }
function round(cl) { var s = styleOf(cl); return s === "knob" || s === "ring" }
function uses(cl, k) { return !has[k] || has[k].indexOf(styleOf(cl)) >= 0 }
function standard(cl, k) {
    if (k === "style") return styleOf(cl)
    var p = perStyle[styleOf(cl)]
    return p[k] !== undefined ? p[k] : base[k]
}
function get(cl, k) {
    if (k === "style") return styleOf(cl)
    if (k === "pm" && styleOf(cl) === "buttons") return true
    var v = cl ? cl["vl_" + k] : undefined
    return v === undefined || v === null || v === "" || !uses(cl, k) ? standard(cl, k) : v
}
// the settings to forget when another style is picked: they mean something else there
var ofStyle = ["segs", "gap", "round", "handle", "touch", "thick"]
function labelOf(list, key) { for (var i = 0; i < list.length; ++i) if (list[i].key === key) return list[i].label; return key }
// the colours this item draws with now
function colours(cl) {
    var s = styleOf(cl), k = ["accent", "track"]
    if (get(cl, "num") !== "off" || s === "buttons") k.push("dialText")
    if (get(cl, "mute") || get(cl, "pm") || get(cl, "src")) k.push("text")
    if (s === "knob" || (uses(cl, "handle") && get(cl, "handle") !== "none")) k.push("needle")
    if (uses(cl, "marks") && get(cl, "marks")) k.push("dimText")
    if (get(cl, "blend") || get(cl, "loud")) k.push("redZone")
    if (Number(get(cl, "glow")) > 0) k.push("glow")
    return k
}
