// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// S3v: the music visualiser's settings (cfg.cluster, each key starting vz_) and the standard of each.
// Some standards depend on the style, so each style looks right as soon as it is picked.

var styles = [
    { key: "bars", label: "Bars" },
    { key: "lines", label: "Lines" },
    { key: "terrain", label: "Terrain" },
    { key: "sphere", label: "Sphere" }
]
var variants = {
    bars: [ { key: "blocks", label: "Blocks" }, { key: "flat", label: "Flat bars" }, { key: "ring", label: "Ring" } ],
    lines: [ { key: "stacked", label: "Stacked lines" } ],
    terrain: [ { key: "wire", label: "Wire grid" }, { key: "spiky", label: "Spiky" } ],
    sphere: [ { key: "wire", label: "Wire ball" }, { key: "dots", label: "Dots" } ]
}
var actions = [
    { key: "height", label: "Height" },
    { key: "move", label: "Movement" },
    { key: "glow", label: "Glow" },
    { key: "pulse", label: "Pulse" }
]
var rowModes = [ { key: "time", label: "The sound moving back" }, { key: "grid", label: "A frequency grid" }, { key: "echo", label: "An echo of the front row" } ]
var colourBy = [ { key: "frequency", label: "Low to high sound" }, { key: "height", label: "How tall" }, { key: "depth", label: "Near to far" } ]
var sources = [ { key: "device", label: "Device audio" }, { key: "mic", label: "Microphone" } ]

var base = {
    src: "device", style: "bars", "3d": true, size: 1, depth: 1, int: 1, smooth: 0.3, lw: 2, gap: 0.25,
    zoom: 1, spin: 0, fog: 0.5, glow: 0.5, speed: 1, idle: true, floor: true, mirror: false, hide: true,
    colby: "frequency", aa: true, bands: false, rowmode: "time",
    b1on: true, b1from: 20, b1to: 150, b1act: "pulse",
    b2on: true, b2from: 150, b2to: 2000, b2act: "height",
    b3on: false, b3from: 4000, b3to: 16000, b3act: "glow"
}
var perStyle = {
    bars: { "var": "blocks", count: 32, rows: 1, yaw: 22, pitch: 18 },
    lines: { "var": "stacked", count: 48, rows: 24, yaw: 0, pitch: 28, colby: "depth", floor: false, lw: 2 },
    terrain: { "var": "wire", count: 40, rows: 28, yaw: 0, pitch: 24, floor: false, lw: 1.5, fog: 0.7 },
    sphere: { "var": "wire", count: 28, rows: 1, yaw: 0, pitch: 15, spin: 14, floor: false, lw: 1.5, fog: 0.4 }
}

function styleOf(cl) { var s = cl && cl.vz_style; return perStyle[s] ? s : "bars" }

function standard(cl, k) {
    var ps = perStyle[styleOf(cl)]
    if (k === "style") return styleOf(cl)
    if (ps[k] !== undefined) return ps[k]
    return base[k]
}

function get(cl, k) {
    var v = cl ? cl["vz_" + k] : undefined
    if (k === "var") {                         // a variant left from another style: that style's standard
        var list = variants[styleOf(cl)], ok = false
        for (var i = 0; i < list.length; ++i) if (list[i].key === v) ok = true
        return ok ? v : standard(cl, k)
    }
    if (k === "style") return styleOf(cl)
    return v === undefined || v === null || v === "" ? standard(cl, k) : v
}

// the readable name of a key's value, for menus
function labelOf(list, key) {
    for (var i = 0; i < list.length; ++i) if (list[i].key === key) return list[i].label
    return key
}
