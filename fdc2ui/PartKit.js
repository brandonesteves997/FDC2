// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
.import "PlayerDefaults.js" as PL
// The parts, styles and settings of the items that can be taken apart, all in one form, so the Studio shows and moves them the
// same way. The Music player keeps its own file (PlayerDefaults.js) and is reached through here as well.
//
// An item's settings are in cfg.cluster, each key starting with its prefix (pre):
//   <pre>style   its style: only a starting point, where every part goes (fractions of the item) and which are on.
//                None = an item from before December 2026: it is drawn as it always was ("Original" in the Studio).
//   <pre>at      { part: [x, y, w, h] }: parts that were moved
//   <pre>show    { part: true | false }: parts switched on or off
//   <pre>only    this item is one part on its own (Split into separate items); <pre>in: its place in a box it is too small for
// rows: the settings, in sections. t: slider | switch | choice (a few words side by side) | drop (a list). Shown when one of
// "parts" is on, and "when" { key: [values] } holds.

var BACK = [{ key: "none", label: "None" }, { key: "panel", label: "Panel" }, { key: "line", label: "Outline" }]
var LOOKS = [{ key: "plain", label: "Plain" }, { key: "bold", label: "Bold" }, { key: "thin", label: "Thin" }, { key: "hollow", label: "Hollow" },
             { key: "seg", label: "Seven segment" }, { key: "tiles", label: "Flip tiles" }, { key: "drum", label: "Counter drums" }]
var ALIGN = [{ key: "left", label: "Left" }, { key: "centre", label: "Centre" }, { key: "right", label: "Right" }]
var BTN = [{ key: "plain", label: "Icon only" }, { key: "outline", label: "Outline" }, { key: "fill", label: "Filled" }]
function pct(v) { return v < 0.005 ? "Off" : Math.round(v * 100) + " %" }

// the sections every one of them ends with
function backRows(more) { return { title: "Background", rows: [
    { t: "choice", k: "back", label: "Behind it", opts: BACK },
    { t: "slider", k: "corner", label: "Round corners", lo: 0, hi: 1, st: 0.05, fmt: pct, when: { back: ["panel", "line"] } } ].concat(more || []) } }
function digitRows(parts, more, glows) { return { title: "Numbers and words", rows: [
    { t: "drop", k: "digits", label: "Numbers drawn as", opts: LOOKS, parts: parts },
    { t: "switch", k: "ghost", label: "Show unlit segments", parts: parts, when: { digits: ["seg"] } },
    { t: "slider", k: "glow", label: "Glow", lo: 0, hi: 1, st: 0.05, fmt: pct, parts: glows || parts, when: { digits: ["plain", "bold", "thin", "hollow", "seg"] } } ].concat(more || []) } }

var kinds = {
    clock: { pre: "ck_", name: "Clock", tip: "clock",
        parts: [{ key: "face", label: "Watch face" }, { key: "time", label: "Time" }, { key: "sec", label: "Seconds" }, { key: "ampm", label: "am / pm" }, { key: "day", label: "Day" },
                { key: "date", label: "Date" }, { key: "temp", label: "Outside temperature" }, { key: "ring", label: "Seconds ring" }, { key: "rule", label: "Dividing line" }],
        styles: [
            { key: "big", label: "Big time", aspect: 2.4, at: { time: [0.04, 0.08, 0.92, 0.6], date: [0.04, 0.72, 0.92, 0.2] } },
            { key: "card", label: "Card", aspect: 2.6, at: { time: [0.06, 0.18, 0.52, 0.64], rule: [0.62, 0.2, 0.008, 0.6], day: [0.67, 0.2, 0.29, 0.2], date: [0.67, 0.42, 0.29, 0.18], temp: [0.67, 0.63, 0.29, 0.18] } },
            { key: "flip", label: "Flip clock", aspect: 2.3, at: { time: [0.03, 0.05, 0.94, 0.74], date: [0.05, 0.83, 0.9, 0.14] } },
            { key: "watch", label: "Watch", aspect: 1, at: { face: [0, 0, 1, 1], date: [0.56, 0.44, 0.22, 0.12] } },
            { key: "chrono", label: "Chronograph", aspect: 1, at: { face: [0, 0, 1, 1], day: [0.3, 0.27, 0.4, 0.08], temp: [0.34, 0.64, 0.32, 0.1] } },
            { key: "led", label: "LED digits", aspect: 2.7, at: { time: [0.03, 0.1, 0.73, 0.8], sec: [0.79, 0.5, 0.18, 0.4], day: [0.79, 0.12, 0.18, 0.17] } },
            { key: "factory", label: "Factory line", aspect: 6.4, at: { time: [0.02, 0.18, 0.28, 0.64], rule: [0.335, 0.24, 0.004, 0.52], date: [0.37, 0.28, 0.36, 0.44], temp: [0.76, 0.28, 0.22, 0.44] } },
            { key: "ring", label: "Seconds ring", aspect: 1, at: { ring: [0, 0, 1, 1], time: [0.17, 0.35, 0.66, 0.26], date: [0.24, 0.62, 0.52, 0.1], day: [0.27, 0.24, 0.46, 0.09] } },
            { key: "stack", label: "Stacked", aspect: 0.9, at: { time: [0.06, 0.05, 0.88, 0.72], date: [0.06, 0.82, 0.88, 0.13] } } ],
        spare: { face: [0.3, 0, 0.4, 1], time: [0.1, 0.3, 0.8, 0.4], sec: [0.82, 0.62, 0.15, 0.24], ampm: [0.82, 0.08, 0.15, 0.18], day: [0.05, 0.02, 0.5, 0.14], date: [0.05, 0.84, 0.6, 0.14], temp: [0.7, 0.84, 0.28, 0.14],
                 ring: [0, 0, 1, 1], rule: [0.05, 0.75, 0.9, 0.01] },
        base: { back: "none", corner: 0.25, digits: "bold", ghost: true, glow: 0, align: "centre", h24: true, zero: true, datefmt: "short", from: "car", face: "ticks", second: "tick", faceback: true, twoline: false },
        set: { card: { back: "panel", align: "left" }, flip: { digits: "tiles" }, watch: { face: "numbers", datefmt: "num" }, chrono: { face: "race" }, led: { digits: "seg", glow: 0.35 }, factory: { digits: "plain", align: "left" },
               ring: {}, stack: { twoline: true, digits: "bold" } },
        ofStyle: ["back", "corner", "digits", "face", "align", "glow", "twoline", "datefmt"],
        sections: [
            { title: "Watch face", parts: ["face"], rows: [
                { t: "drop", k: "face", label: "Marks", opts: [{ key: "ticks", label: "Ticks" }, { key: "numbers", label: "Numbers" }, { key: "race", label: "Racing" }, { key: "dots", label: "Dots" }, { key: "roman", label: "Roman numbers" }, { key: "plain", label: "Hands only" }] },
                { t: "choice", k: "second", label: "Second hand", opts: [{ key: "tick", label: "Ticks" }, { key: "sweep", label: "Sweeps" }, { key: "off", label: "None" }] },
                { t: "switch", k: "faceback", label: "Filled face" } ] },
            digitRows(["time", "sec"], [
                { t: "choice", k: "align", label: "Words line up", opts: ALIGN, parts: ["time", "date", "day", "temp"] } ]),
            { title: "Time and date", rows: [
                { t: "switch", k: "h24", label: "24-hour time", hint: "Off counts to 12; am / pm is in What it shows", parts: ["time", "ampm"] },
                { t: "switch", k: "zero", label: "09:05 rather than 9:05", parts: ["time"] },
                { t: "switch", k: "twoline", label: "Hours above minutes", parts: ["time"] },
                { t: "drop", k: "datefmt", label: "Date written as", parts: ["date"], opts: [{ key: "short", label: "25 Dec" }, { key: "long", label: "Friday 25 December" }, { key: "mid", label: "Fri 25 Dec" }, { key: "slash", label: "25/12/2026" }, { key: "num", label: "25" }] },
                { t: "choice", k: "from", label: "Time comes from", opts: [{ key: "car", label: "The car" }, { key: "dev", label: "This device" }] } ] },
            backRows() ],
        order: ["ring", "face", "rule", "time", "ampm", "sec", "day", "date", "temp"] },

    obc: { pre: "tr_", name: "Trip info", tip: "trip",
        parts: [{ key: "title", label: "Heading" }, { key: "dist", label: "Distance" }, { key: "time", label: "Driving time" }, { key: "avg", label: "Average speed" }, { key: "top", label: "Top speed" }, { key: "cons", label: "Fuel used" },
                { key: "range", label: "Range" }, { key: "temp", label: "Outside temperature" }, { key: "reset", label: "Reset button" }],
        styles: [
            { key: "list", label: "List", aspect: 1.5, at: { dist: [0.05, 0.05, 0.9, 0.18], time: [0.05, 0.28, 0.9, 0.18], avg: [0.05, 0.51, 0.9, 0.18], cons: [0.05, 0.74, 0.9, 0.18] } },
            { key: "columns", label: "Columns", aspect: 5, at: { dist: [0.01, 0.1, 0.235, 0.8], time: [0.255, 0.1, 0.235, 0.8], avg: [0.505, 0.1, 0.235, 0.8], cons: [0.755, 0.1, 0.235, 0.8] } },
            { key: "tiles", label: "Tiles", aspect: 1.7, at: { dist: [0, 0, 0.485, 0.48], time: [0.515, 0, 0.485, 0.48], avg: [0, 0.52, 0.485, 0.48], cons: [0.515, 0.52, 0.485, 0.48] } },
            { key: "hero", label: "One big, three small", aspect: 1.8, at: { dist: [0.05, 0.06, 0.9, 0.5], time: [0.04, 0.64, 0.29, 0.3], avg: [0.355, 0.64, 0.29, 0.3], cons: [0.67, 0.64, 0.29, 0.3] } },
            { key: "factory", label: "Factory list", aspect: 1.35, at: { title: [0.06, 0.05, 0.6, 0.11], reset: [0.78, 0.03, 0.17, 0.15], dist: [0.06, 0.23, 0.88, 0.15], time: [0.06, 0.42, 0.88, 0.15], avg: [0.06, 0.61, 0.88, 0.15], cons: [0.06, 0.8, 0.88, 0.15] } },
            { key: "odo", label: "Trip counter", aspect: 2.6, at: { dist: [0.03, 0.06, 0.94, 0.58], avg: [0.05, 0.72, 0.42, 0.22], time: [0.53, 0.72, 0.42, 0.22] } },
            { key: "led", label: "LED readout", aspect: 2.4, at: { dist: [0.03, 0.05, 0.45, 0.42], time: [0.52, 0.05, 0.45, 0.42], avg: [0.03, 0.53, 0.45, 0.42], cons: [0.52, 0.53, 0.45, 0.42] } },
            { key: "slim", label: "Slim line", aspect: 12, at: { dist: [0.01, 0.15, 0.18, 0.7], time: [0.21, 0.15, 0.18, 0.7], avg: [0.41, 0.15, 0.2, 0.7], cons: [0.63, 0.15, 0.22, 0.7], temp: [0.87, 0.15, 0.12, 0.7] } },
            { key: "bars", label: "Race tower", aspect: 0.95, at: { title: [0, 0, 1, 0.13], dist: [0, 0.16, 1, 0.19], time: [0, 0.37, 1, 0.19], avg: [0, 0.58, 1, 0.19], top: [0, 0.79, 1, 0.19] } } ],
        spare: { title: [0.05, 0, 0.6, 0.1], dist: [0.05, 0.1, 0.4, 0.2], time: [0.55, 0.1, 0.4, 0.2], avg: [0.05, 0.35, 0.4, 0.2], top: [0.55, 0.35, 0.4, 0.2], cons: [0.05, 0.6, 0.4, 0.2], range: [0.55, 0.6, 0.4, 0.2], temp: [0.05, 0.82, 0.4, 0.16], reset: [0.84, 0.84, 0.14, 0.14] },
        base: { back: "none", corner: 0.25, digits: "bold", ghost: true, glow: 0, align: "left", cell: "row", icons: false, units: true, labels: true, look: "plain", cellback: "none", hold: true },
        set: { columns: { cell: "stack", align: "centre" }, tiles: { cell: "stack", cellback: "panel", icons: true }, hero: { cell: "stack", align: "centre", back: "panel" }, factory: { back: "panel", icons: true, digits: "plain" },
               odo: { cell: "wide", digits: "drum", align: "centre" }, led: { cell: "stack", digits: "seg", glow: 0.3 }, slim: { cell: "row", labels: false, icons: true }, bars: { cell: "row", cellback: "slant", digits: "bold" } },
        ofStyle: ["back", "corner", "digits", "cell", "icons", "align", "cellback", "glow", "labels"],
        sections: [
            { title: "Each reading", rows: [
                { t: "drop", k: "cell", label: "Laid out", opts: [{ key: "row", label: "Name left, number right" }, { key: "stack", label: "Name above the number" }, { key: "wide", label: "Number, name beside it" }] },
                { t: "choice", k: "cellback", label: "Behind each", opts: [{ key: "none", label: "None" }, { key: "panel", label: "Tile" }, { key: "slant", label: "Slanted" }, { key: "line", label: "Line" }] },
                { t: "switch", k: "labels", label: "Names" }, { t: "switch", k: "icons", label: "Icons", when: { cell: ["row", "stack"] } }, { t: "switch", k: "units", label: "Units (mph, mi)" },
                { t: "choice", k: "align", label: "Lines up", opts: ALIGN, when: { cell: ["stack"] } } ] },
            digitRows(["dist", "time", "avg", "top", "cons", "range", "temp"]),
            backRows(),
            { title: "Extras", rows: [
                { t: "switch", k: "hold", label: "Hold to start a new trip", hint: "Press and hold it for a second in the car. It also starts again after two hours parked." },
                { t: "choice", k: "look", label: "Reset button", opts: BTN, parts: ["reset"] } ] } ],
        order: ["dist", "time", "avg", "top", "cons", "range", "temp", "title", "reset"] },

    gear: { pre: "ge_", name: "Gear", tip: "gearpart",
        parts: [{ key: "ring", label: "Rev ring" }, { key: "gate", label: "Gear gate" }, { key: "gear", label: "Gear" }, { key: "prev", label: "Gear below" }, { key: "next", label: "Gear above" }, { key: "row", label: "All the gears" }, { key: "revs", label: "Rev bar" }, { key: "label", label: "Caption" }],
        styles: [
            { key: "big", label: "Big number", aspect: 0.85, at: { gear: [0.05, 0.03, 0.9, 0.8], label: [0.1, 0.86, 0.8, 0.11] } },
            { key: "gate", label: "Gear gate", aspect: 1, at: { gate: [0.04, 0.04, 0.92, 0.92] } },
            { key: "knob", label: "Gear knob", aspect: 1, at: { gate: [0, 0, 1, 1] } },
            { key: "tile", label: "Flip tile", aspect: 0.75, at: { gear: [0.04, 0.03, 0.92, 0.94] } },
            { key: "led", label: "Race LED", aspect: 0.8, at: { gear: [0.12, 0.13, 0.76, 0.84], revs: [0.04, 0.02, 0.92, 0.07] } },
            { key: "row", label: "Row of gears", aspect: 6.5, at: { row: [0.01, 0.06, 0.98, 0.88] } },
            { key: "wheel", label: "Between its neighbours", aspect: 1.9, at: { prev: [0.02, 0.27, 0.24, 0.46], gear: [0.28, 0.04, 0.44, 0.92], next: [0.74, 0.27, 0.24, 0.46] } },
            { key: "ring", label: "In a rev ring", aspect: 1, at: { ring: [0, 0, 1, 1], gear: [0.24, 0.17, 0.52, 0.56], label: [0.3, 0.75, 0.4, 0.09] } },
            { key: "factory", label: "Factory", aspect: 1.5, at: { gear: [0.08, 0.14, 0.42, 0.72], label: [0.54, 0.28, 0.4, 0.17], row: [0.54, 0.52, 0.4, 0.2] } } ],
        spare: { ring: [0, 0, 1, 1], gate: [0.55, 0.1, 0.4, 0.8], gear: [0.2, 0.1, 0.6, 0.7], prev: [0, 0.35, 0.18, 0.3], next: [0.82, 0.35, 0.18, 0.3], row: [0.05, 0.86, 0.9, 0.12], revs: [0.05, 0.02, 0.9, 0.06], label: [0.2, 0.88, 0.6, 0.1] },
        base: { back: "none", corner: 0.25, digits: "bold", ghost: true, glow: 0, neutral: "N", caption: "gear", marks: "number", knob: false, warn: false, hint: false, rowmark: "fill", thick: 0.6 },
        set: { gate: { back: "panel", corner: 0.3 }, knob: { knob: true }, tile: { digits: "tiles" }, led: { digits: "seg", glow: 0.45 }, row: { back: "panel", corner: 0.5 }, ring: {}, factory: { back: "line", digits: "plain", caption: "gear", rowmark: "dot" } },
        ofStyle: ["back", "corner", "digits", "glow", "knob", "rowmark", "caption"],
        sections: [
            digitRows(["gear", "prev", "next"], [
                { t: "choice", k: "neutral", label: "Neutral shows as", parts: ["gear", "row"], opts: [{ key: "N", label: "N" }, { key: "0", label: "0" }, { key: "dash", label: "-" }] },
                { t: "choice", k: "caption", label: "Caption", parts: ["label"], opts: [{ key: "gear", label: "Gear" }, { key: "est", label: "Gear (estimated)" }, { key: "learn", label: "Learning" }] } ], ["gear", "ring"]),
            { title: "Gate and gears", parts: ["gate", "row", "ring"], rows: [
                { t: "switch", k: "knob", label: "On a gear knob", parts: ["gate"] },
                { t: "choice", k: "rowmark", label: "The gear you are in", parts: ["row"], opts: [{ key: "fill", label: "Filled" }, { key: "line", label: "Underlined" }, { key: "dot", label: "Only its colour" }] },
                { t: "slider", k: "thick", label: "Ring thickness", lo: 0.2, hi: 1.5, st: 0.05, fmt: pct, parts: ["ring"] } ] },
            backRows(),
            { title: "Extras", rows: [
                { t: "switch", k: "warn", label: "Red near the limit", hint: "From the car's red line" },
                { t: "switch", k: "hint", label: "Shift-up arrow", hint: "Shows beside the gear as the revs near the limit", parts: ["gear"] } ] } ],
        order: ["ring", "gate", "revs", "row", "gear", "prev", "next", "label"] },

    laptimer: { pre: "lt_", name: "Lap timer", tip: "lappart",
        parts: [{ key: "dial", label: "Stopwatch" }, { key: "time", label: "This lap" }, { key: "lap", label: "Lap number" }, { key: "delta", label: "Ahead or behind" }, { key: "best", label: "Best lap" }, { key: "last", label: "Last lap" }, { key: "list", label: "List of laps" },
                { key: "bar", label: "Against your best" }, { key: "start", label: "Start and stop" }, { key: "lapb", label: "Lap button" }, { key: "reset", label: "Reset button" }],
        styles: [
            { key: "card", label: "Card", aspect: 1.9, at: { lap: [0.05, 0.07, 0.5, 0.13], time: [0.05, 0.22, 0.9, 0.36], best: [0.05, 0.64, 0.28, 0.28], last: [0.36, 0.64, 0.28, 0.28], start: [0.84, 0.66, 0.12, 0.24], lapb: [0.7, 0.66, 0.12, 0.24] } },
            { key: "big", label: "Big time", aspect: 3, at: { time: [0.02, 0.05, 0.96, 0.66], best: [0.04, 0.76, 0.44, 0.2], last: [0.52, 0.76, 0.44, 0.2] } },
            { key: "watch", label: "Stopwatch", aspect: 0.86, at: { dial: [0, 0, 1, 1], time: [0.28, 0.66, 0.44, 0.1], lap: [0.36, 0.4, 0.28, 0.065] } },
            { key: "tower", label: "Lap tower", aspect: 0.75, at: { lap: [0, 0, 1, 0.1], time: [0, 0.11, 1, 0.19], list: [0, 0.32, 1, 0.54], start: [0.02, 0.88, 0.3, 0.11], lapb: [0.35, 0.88, 0.3, 0.11], reset: [0.68, 0.88, 0.3, 0.11] } },
            { key: "led", label: "LED digits", aspect: 2.8, at: { time: [0.02, 0.08, 0.96, 0.58], lap: [0.03, 0.74, 0.28, 0.2], delta: [0.36, 0.74, 0.28, 0.2], best: [0.69, 0.74, 0.28, 0.2] } },
            { key: "delta", label: "Ahead or behind", aspect: 2.2, at: { bar: [0.04, 0.08, 0.92, 0.14], delta: [0.04, 0.27, 0.92, 0.36], time: [0.04, 0.71, 0.44, 0.22], best: [0.52, 0.71, 0.44, 0.22] } },
            { key: "slim", label: "Slim bar", aspect: 8, at: { lap: [0.015, 0.22, 0.12, 0.56], time: [0.15, 0.1, 0.3, 0.8], delta: [0.47, 0.2, 0.16, 0.6], best: [0.65, 0.22, 0.17, 0.56], lapb: [0.845, 0.12, 0.065, 0.76], start: [0.92, 0.12, 0.065, 0.76] } },
            { key: "factory", label: "Factory", aspect: 1.5, at: { lap: [0.06, 0.08, 0.6, 0.11], time: [0.06, 0.22, 0.88, 0.26], best: [0.06, 0.54, 0.88, 0.12], last: [0.06, 0.68, 0.88, 0.12], delta: [0.06, 0.82, 0.88, 0.12] } },
            { key: "flip", label: "Flip tiles", aspect: 2.9, at: { time: [0.02, 0.05, 0.96, 0.68], best: [0.04, 0.79, 0.44, 0.17], last: [0.52, 0.79, 0.44, 0.17] } } ],
        spare: { dial: [0, 0, 0.4, 1], time: [0.05, 0.05, 0.9, 0.3], lap: [0.05, 0, 0.4, 0.1], delta: [0.55, 0, 0.4, 0.12], best: [0.05, 0.6, 0.4, 0.14], last: [0.55, 0.6, 0.4, 0.14], list: [0.05, 0.4, 0.9, 0.4], bar: [0.05, 0.38, 0.9, 0.08], start: [0.62, 0.84, 0.1, 0.14], lapb: [0.75, 0.84, 0.1, 0.14], reset: [0.88, 0.84, 0.1, 0.14] },
        base: { back: "none", corner: 0.25, digits: "bold", ghost: true, glow: 0, align: "centre", dec: "2", look: "plain", play: "fill", labels: true, against: "best", tap: true, rowback: true, cell: "stack" },
        set: { card: { back: "panel", align: "left", cell: "stack" }, tower: { align: "left", look: "fill", digits: "bold" }, led: { digits: "seg", glow: 0.4, dec: "2" }, delta: {}, slim: { back: "panel", corner: 0.5, cell: "row", dec: "1" },
               factory: { back: "line", align: "left", digits: "plain", cell: "row" }, flip: { digits: "tiles", dec: "1" }, watch: { digits: "plain", dec: "1" }, big: { cell: "row" } },
        ofStyle: ["back", "corner", "digits", "align", "glow", "dec", "cell", "look"],
        sections: [
            digitRows(["time", "delta", "best", "last"], [
                { t: "choice", k: "dec", label: "Shows", opts: [{ key: "0", label: "Seconds" }, { key: "1", label: "Tenths" }, { key: "2", label: "Hundredths" }], parts: ["time", "best", "last", "list"] },
                { t: "choice", k: "align", label: "Words line up", opts: ALIGN },
                { t: "switch", k: "labels", label: "Names (Best, Last)", parts: ["best", "last"] },
                { t: "choice", k: "cell", label: "Best and last", opts: [{ key: "stack", label: "Name above" }, { key: "row", label: "Name beside" }], parts: ["best", "last"], when: { labels: [true] } } ]),
            { title: "Buttons and list", parts: ["start", "lapb", "reset", "list"], rows: [
                { t: "choice", k: "play", label: "Start button", opts: BTN, parts: ["start"] },
                { t: "choice", k: "look", label: "Other buttons", opts: BTN, parts: ["lapb", "reset"] },
                { t: "switch", k: "rowback", label: "Stripe behind every other lap", parts: ["list"] } ] },
            backRows(),
            { title: "Extras", rows: [
                { t: "choice", k: "against", label: "Ahead or behind is against", opts: [{ key: "best", label: "Your best" }, { key: "last", label: "Your last" }], parts: ["delta", "bar"] },
                { t: "switch", k: "tap", label: "Tap the time to use it", hint: "In the car. Tap: start, then a new lap. Double tap: stop. Hold: reset" },
                { t: "empty", label: "See it before the first lap" } ] } ],
        order: ["dial", "bar", "list", "time", "lap", "delta", "best", "last", "reset", "lapb", "start"] },

    dtc: { pre: "fc_", name: "Fault codes", tip: "faultpart",
        parts: [{ key: "frame", label: "Code reader" }, { key: "icon", label: "Engine light" }, { key: "count", label: "How many" }, { key: "head", label: "Heading" }, { key: "list", label: "The codes" }, { key: "hint", label: "Hint" }, { key: "read", label: "Read again button" }, { key: "clear", label: "Clear button" }],
        styles: [
            { key: "card", label: "Card", aspect: 1.7, at: { icon: [0.05, 0.07, 0.12, 0.2], head: [0.2, 0.09, 0.6, 0.16], read: [0.85, 0.07, 0.11, 0.2], list: [0.05, 0.32, 0.9, 0.5], hint: [0.05, 0.85, 0.9, 0.09] } },
            { key: "list", label: "List", aspect: 1.4, at: { head: [0.02, 0.02, 0.96, 0.15], list: [0.02, 0.2, 0.96, 0.66], hint: [0.02, 0.89, 0.96, 0.09] } },
            { key: "reader", label: "Code reader", aspect: 0.72, at: { frame: [0, 0, 1, 1], head: [0.16, 0.12, 0.68, 0.07], list: [0.15, 0.2, 0.7, 0.33], read: [0.17, 0.7, 0.28, 0.13], clear: [0.55, 0.7, 0.28, 0.13] } },
            { key: "light", label: "Just the light", aspect: 1, at: { icon: [0.12, 0.05, 0.76, 0.68], count: [0.2, 0.76, 0.6, 0.2] } },
            { key: "number", label: "Big number", aspect: 1.1, at: { count: [0.1, 0.03, 0.8, 0.6], head: [0.04, 0.68, 0.92, 0.15], hint: [0.04, 0.86, 0.92, 0.09] } },
            { key: "banner", label: "Banner", aspect: 7, at: { icon: [0.012, 0.12, 0.1, 0.76], head: [0.13, 0.16, 0.3, 0.68], list: [0.45, 0.08, 0.43, 0.84], read: [0.9, 0.16, 0.085, 0.68] } },
            { key: "factory", label: "Factory message", aspect: 2.4, at: { icon: [0.05, 0.25, 0.2, 0.5], head: [0.3, 0.14, 0.65, 0.2], list: [0.3, 0.38, 0.65, 0.44] } },
            { key: "led", label: "LED readout", aspect: 2.2, at: { count: [0.03, 0.08, 0.2, 0.52], head: [0.03, 0.66, 0.2, 0.14], list: [0.28, 0.08, 0.7, 0.84] } },
            { key: "buttons", label: "With buttons", aspect: 1.5, at: { head: [0.05, 0.05, 0.9, 0.15], list: [0.05, 0.24, 0.9, 0.46], read: [0.05, 0.77, 0.43, 0.18], clear: [0.52, 0.77, 0.43, 0.18] } } ],
        spare: { frame: [0, 0, 1, 1], icon: [0.02, 0.02, 0.12, 0.18], count: [0.85, 0.02, 0.13, 0.2], head: [0.05, 0.02, 0.7, 0.15], list: [0.05, 0.22, 0.9, 0.5], hint: [0.05, 0.9, 0.9, 0.08], read: [0.05, 0.76, 0.2, 0.14], clear: [0.3, 0.76, 0.2, 0.14] },
        base: { back: "none", corner: 0.25, digits: "bold", ghost: false, glow: 0, align: "left", rows: 3, meaning: true, look: "outline", rowback: "none", quiet: false, hold: true, okicon: true },
        set: { card: { back: "panel", look: "plain" }, reader: { rows: 4, meaning: false, look: "fill", align: "centre" }, light: { align: "centre" }, number: { align: "centre" }, banner: { back: "panel", corner: 0.5, rows: 2, look: "plain" }, factory: { back: "line", rows: 2 },
               led: { digits: "seg", ghost: true, glow: 0.3, align: "centre", rowback: "stripe" }, buttons: { back: "panel", look: "fill" } },
        ofStyle: ["back", "corner", "digits", "align", "rows", "meaning", "look", "rowback", "glow", "ghost"],
        sections: [
            { title: "The codes", parts: ["list"], rows: [
                { t: "slider", k: "rows", label: "Codes at once", lo: 1, hi: 8, st: 1, fmt: function (v) { return "" + Math.round(v) } },
                { t: "switch", k: "meaning", label: "What each code means" },
                { t: "choice", k: "rowback", label: "Behind each code", opts: [{ key: "none", label: "None" }, { key: "stripe", label: "Stripes" }, { key: "tile", label: "Tiles" }] } ] },
            digitRows(["count", "list"], [{ t: "choice", k: "align", label: "Words line up", opts: ALIGN }]),
            { title: "Buttons", parts: ["read", "clear"], rows: [{ t: "choice", k: "look", label: "Buttons", opts: BTN }] },
            backRows(),
            { title: "Extras", rows: [
                { t: "switch", k: "okicon", label: "Green tick when all is well", parts: ["icon"] },
                { t: "switch", k: "quiet", label: "Hide it when there are no codes", hint: "Only in the car" },
                { t: "switch", k: "hold", label: "Tap to read again, hold to clear", hint: "In the car. Clearing always asks first" },
                { t: "empty", label: "See it with no codes" } ] } ],
        order: ["frame", "icon", "count", "head", "list", "hint", "read", "clear"] },

    camera: { pre: "cm_", name: "Reverse camera", tip: "camerapart",
        parts: [{ key: "view", label: "Picture" }, { key: "title", label: "Heading" }, { key: "speed", label: "Speed" }, { key: "steer", label: "Wheels" }],
        styles: [
            { key: "plain", label: "Picture only", aspect: 1.78, at: { view: [0, 0, 1, 1] } },
            { key: "titled", label: "With a heading", aspect: 1.78, at: { view: [0, 0, 1, 1], title: [0.03, 0.03, 0.4, 0.08] } },
            { key: "round", label: "Round", aspect: 1, at: { view: [0, 0, 1, 1] } },
            { key: "mirror", label: "Rear-view mirror", aspect: 3.6, at: { view: [0, 0, 1, 1] } },
            { key: "hud", label: "Corner marks", aspect: 1.78, at: { view: [0, 0, 1, 1], title: [0.3, 0.03, 0.4, 0.07], speed: [0.76, 0.84, 0.21, 0.11] } },
            { key: "monitor", label: "Monitor", aspect: 1.5, at: { view: [0, 0, 1, 1], title: [0.3, 0.915, 0.4, 0.055] } },
            { key: "side", label: "Beside the wheels", aspect: 2.4, at: { view: [0, 0, 0.76, 1], title: [0.79, 0.06, 0.2, 0.09], steer: [0.8, 0.22, 0.18, 0.5], speed: [0.79, 0.8, 0.2, 0.14] } } ],
        spare: { view: [0, 0, 1, 1], title: [0.03, 0.03, 0.4, 0.08], speed: [0.76, 0.84, 0.21, 0.11], steer: [0.03, 0.55, 0.16, 0.4] },
        base: { back: "none", corner: 0.08, shape: "rect", frame: "none", guides: "bands", bend: true, bumper: true, flip: false, warm: 1, digits: "bold", align: "centre", ghost: false, glow: 0 },
        set: { round: { shape: "round", frame: "ring" }, mirror: { shape: "mirror", frame: "ring", flip: true }, hud: { frame: "corners", guides: "thin" }, monitor: { frame: "bezel" }, titled: { align: "left" } },
        ofStyle: ["corner", "shape", "frame", "guides", "flip", "align"],
        sections: [
            { title: "Picture", parts: ["view"], rows: [
                { t: "choice", k: "shape", label: "Shape", opts: [{ key: "rect", label: "Box" }, { key: "round", label: "Round" }, { key: "mirror", label: "Mirror" }] },
                { t: "slider", k: "corner", label: "Round corners", lo: 0, hi: 1, st: 0.05, fmt: pct, when: { shape: ["rect"] } },
                { t: "drop", k: "frame", label: "Frame", opts: [{ key: "none", label: "None" }, { key: "ring", label: "Rim" }, { key: "corners", label: "Corner marks" }, { key: "bezel", label: "Monitor" }] },
                { t: "switch", k: "flip", label: "Left and right swapped", hint: "As a mirror shows it" } ] },
            { title: "Guide lines", parts: ["view"], rows: [
                { t: "choice", k: "guides", label: "Drawn as", opts: [{ key: "bands", label: "Three colours" }, { key: "thin", label: "Thin" }, { key: "dots", label: "Dots" }, { key: "off", label: "None" }] },
                { t: "switch", k: "bend", label: "Bend with the steering", when: { guides: ["bands", "thin", "dots"] } },
                { t: "switch", k: "bumper", label: "Bumper along the bottom" } ] } ],
        order: ["view", "title", "steer", "speed"] }
}

function has(t) { return t === "music" || kinds[t] !== undefined }
function def(t) { return kinds[t] }
function pre(t) { return t === "music" ? "pl_" : kinds[t].pre }
function styles(t) { return t === "music" ? PL.styles : kinds[t].styles }
function parts(t) { return t === "music" ? PL.parts : kinds[t].parts }
function partName(t, p) { if (p === "back") return "Background"; var a = parts(t); for (var i = 0; i < a.length; ++i) if (a[i].key === p) return a[i].label; return p }
// from December 2026 on an item names its style; one without is drawn as it always was
function styled(t, cl) { return t === "music" || (has(t) && !!cl && !!cl[pre(t) + "style"]) }
function preset(t, cl) { if (t === "music") return PL.preset(cl); var a = styles(t), k = cl && cl[pre(t) + "style"]; for (var i = 0; i < a.length; ++i) if (a[i].key === k) return a[i]; return a[0] }
function standard(t, cl, k) {
    if (t === "music") return PL.standard(cl, k)
    if (k === "style") return preset(t, cl).key
    var d = kinds[t], s = d.set[preset(t, cl).key] || {}
    return s[k] !== undefined ? s[k] : d.base[k]
}
function get(t, cl, k) {
    if (t === "music") return PL.get(cl, k)
    if (k === "style") return preset(t, cl).key
    var v = cl ? cl[pre(t) + k] : undefined
    return v === undefined || v === null || v === "" ? standard(t, cl, k) : v
}
function only(t, cl) { return (cl && has(t) && cl[pre(t) + "only"]) || "" }
function shows(t, cl, p) {
    if (t === "music") return PL.shows(cl, p)
    var o = only(t, cl)
    if (o !== "") return o === p
    var s = cl && cl[pre(t) + "show"] ? cl[pre(t) + "show"][p] : undefined
    return s === undefined ? preset(t, cl).at[p] !== undefined : s === true
}
function anyOf(t, cl, list) { return !list || list.some(function (p) { return shows(t, cl, p) }) }
function shown(t, cl) { return parts(t).map(function (p) { return p.key }).filter(function (p) { return shows(t, cl, p) }) }
function place(t, cl, p) {
    if (t === "music") return PL.place(cl, p)
    var q = pre(t), s = preset(t, cl), i = cl && cl[q + "in"], a = cl && cl[q + "at"] ? cl[q + "at"][p] : undefined
    if (only(t, cl) !== "") return i && i.length === 4 ? i : [0, 0, 1, 1]
    return a && a.length === 4 ? a : s.at[p] || kinds[t].spare[p]
}
function moved(t, cl) { var a = cl && cl[pre(t) + "at"]; return !!a && Object.keys(a).length > 0 }
function split(t, cl) {
    if (t === "music") return PL.split(cl)
    var q = pre(t), out = []
    function own(p) { var o = {}; for (var k in cl) if ([q + "at", q + "show", q + "in"].indexOf(k) < 0) o[k] = cl[k]; o[q + "only"] = p; return o }
    if (get(t, cl, "back") !== "none") out.push({ part: "back", r: [0, 0, 1, 1], cl: own("back") })
    kinds[t].order.forEach(function (p) { if (shows(t, cl, p)) out.push({ part: p, r: place(t, cl, p).slice(), cl: own(p) }) })
    return out
}
function withStyle(t, cl, k) {
    if (t === "music") return PL.withStyle(cl, k)
    var q = pre(t), drop = kinds[t].ofStyle.concat(["at", "show"]), o = {}
    for (var x in cl) if (x.slice(0, q.length) !== q || (drop.indexOf(x.slice(q.length)) < 0 && k !== "")) o[x] = cl[x]
    if (k === "") delete o[q + "style"]; else o[q + "style"] = k
    return o
}
function rowOn(t, cl, r) {
    if (!anyOf(t, cl, r.parts)) return false
    for (var k in (r.when || {})) if (r.when[k].indexOf(get(t, cl, k)) < 0) return false
    return true
}
function label(list, key) { for (var i = 0; i < list.length; ++i) if (list[i].key === key) return list[i].label; return "" + key }

// the colours an item draws with now
function colours(t, cl) {
    if (t === "music") return PL.colours(cl)
    var k = []
    function add(c, ok) { if (ok && k.indexOf(c) < 0) k.push(c) }
    function h(p) { return shows(t, cl, p) }
    function s(x) { return get(t, cl, x) }
    var tiles = s("digits") === "tiles" || s("digits") === "drum", one = only(t, cl), back = (one === "" || one === "back") && s("back") !== "none"
    switch (t) {
    case "clock": add("dialText", h("time") || h("sec") || h("face")); add("dimText", h("date") || h("day") || h("temp") || h("ampm") || h("face")); add("accent", h("ring") || (h("face") && s("second") !== "off") || (h("rule"))); add("track", h("ring") || (tiles && h("time")))
                  add("trayBg", back || (h("face") && s("faceback"))); break
    case "obc": add("dialText", true); add("dimText", s("labels") || s("units") || h("title")); add("accent", s("icons") || s("cellback") === "slant"); add("track", tiles || s("cellback") === "line"); add("text", h("reset")); add("trayBg", back || s("cellback") === "panel" || s("cellback") === "slant"); break
    case "gear": add("dialText", h("gear") || h("gate")); add("dimText", h("label") || h("prev") || h("next") || h("row") || h("gate")); add("accent", h("ring") || h("row") || h("gate") || h("revs") || s("hint")); add("track", h("ring") || h("revs") || h("gate") || tiles); add("redZone", true); add("trayBg", back || h("gate")); break
    case "laptimer": add("dialText", true); add("dimText", h("lap") || h("best") || h("last") || h("list") || h("dial")); add("accent", true); add("track", h("bar") || h("list") || tiles || s("look") === "fill"); add("text", h("lapb") || h("reset") || h("start")); add("needle", h("dial")); add("redZone", h("delta") || h("bar")); add("trayBg", back || h("dial")); break
    case "dtc": add("accent", h("list")); add("dialText", h("head") || h("count")); add("dimText", h("list") || h("hint")); add("text", h("read") || h("clear")); add("redZone", true); add("track", s("look") === "fill" || s("rowback") !== "none" || tiles); add("trayBg", back || h("frame")); break
    case "camera": add("dialText", h("speed")); add("dimText", h("title") || h("steer")); add("accent", s("frame") !== "none" || h("steer")); add("trayBg", s("frame") === "bezel"); break
    }
    add("glow", Number(s("glow") || 0) > 0 && ["tiles", "drum"].indexOf(s("digits")) < 0)
    return k
}
