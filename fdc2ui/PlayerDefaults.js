// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The Music player's settings (cfg.cluster, each key starting pl_), its parts and its styles.
// A style is only a starting point: where every part goes (fractions of the widget) and which are on. Moving a part keeps its
// new place in pl_at { part: [x, y, w, h] }; turning one on or off in pl_show { part: true | false }.
// pl_only: this item is one part on its own (Split into separate items); "back" is what lies behind the player.

var parts = [ { key: "cover", label: "Album cover" }, { key: "title", label: "Song name" }, { key: "artist", label: "Artist" }, { key: "bar", label: "Scrub bar" },
              { key: "now", label: "Time so far" }, { key: "total", label: "Song length" }, { key: "prev", label: "Previous" }, { key: "play", label: "Play and pause" },
              { key: "next", label: "Next" }, { key: "app", label: "Music app" } ]
function partName(p) { for (var i = 0; i < parts.length; ++i) if (parts[i].key === p) return parts[i].label; return p }

// aspect: the box shape (width / height) it is drawn for; at: its parts; app: where the music app's name goes when switched on
var styles = [
    { key: "side", app: [0.385, 0.02, 0.58, 0.075], label: "Side card", aspect: 2.6, at: { cover: [0.035, 0.09, 0.315, 0.82], title: [0.385, 0.1, 0.58, 0.17], artist: [0.385, 0.28, 0.58, 0.12], bar: [0.385, 0.44, 0.58, 0.14],
        now: [0.385, 0.57, 0.14, 0.09], total: [0.825, 0.57, 0.14, 0.09], prev: [0.5, 0.7, 0.09, 0.22], play: [0.618, 0.66, 0.114, 0.29], next: [0.76, 0.7, 0.09, 0.22] } },
    { key: "stack", app: [0.1, 0.012, 0.8, 0.034], label: "Tall card", aspect: 0.72, at: { cover: [0.1, 0.05, 0.8, 0.576], title: [0.08, 0.65, 0.84, 0.075], artist: [0.08, 0.725, 0.84, 0.05], bar: [0.08, 0.79, 0.84, 0.05],
        now: [0.08, 0.838, 0.24, 0.036], total: [0.68, 0.838, 0.24, 0.036], prev: [0.2, 0.885, 0.14, 0.09], play: [0.405, 0.868, 0.19, 0.12], next: [0.66, 0.885, 0.14, 0.09] } },
    { key: "big", app: [0.07, 0.05, 0.7, 0.055], label: "Big cover", aspect: 1, at: { cover: [0, 0, 1, 1], title: [0.07, 0.56, 0.86, 0.1], artist: [0.07, 0.665, 0.86, 0.06], bar: [0.07, 0.75, 0.86, 0.06],
        now: [0.07, 0.81, 0.2, 0.045], total: [0.73, 0.81, 0.2, 0.045], prev: [0.27, 0.845, 0.12, 0.11], play: [0.42, 0.82, 0.16, 0.15], next: [0.61, 0.845, 0.12, 0.11] } },
    { key: "blur", app: [0.42, 0.035, 0.53, 0.08], label: "Blurred cover", aspect: 2.2, at: { cover: [0.05, 0.14, 0.327, 0.72], title: [0.42, 0.13, 0.53, 0.16], artist: [0.42, 0.3, 0.53, 0.11], bar: [0.42, 0.46, 0.53, 0.12],
        now: [0.42, 0.57, 0.14, 0.085], total: [0.81, 0.57, 0.14, 0.085], prev: [0.52, 0.69, 0.09, 0.19], play: [0.632, 0.65, 0.122, 0.27], next: [0.778, 0.69, 0.09, 0.19] } },
    { key: "slim", app: [0.5, 0.17, 0.2, 0.3], label: "Slim bar", aspect: 8, at: { cover: [0.012, 0.1, 0.1, 0.8], title: [0.13, 0.14, 0.5, 0.38], artist: [0.13, 0.5, 0.5, 0.25], bar: [0.13, 0.78, 0.855, 0.14],
        prev: [0.72, 0.12, 0.075, 0.6], play: [0.812, 0.07, 0.085, 0.68], next: [0.912, 0.12, 0.075, 0.6] } },
    { key: "mini", app: [0.2, 0.0, 0.6, 0.14], label: "Buttons only", aspect: 3, at: { prev: [0.04, 0.17, 0.24, 0.66], play: [0.345, 0.03, 0.31, 0.94], next: [0.72, 0.17, 0.24, 0.66] } },
    { key: "vinyl", app: [0.5, 0.03, 0.46, 0.085], label: "Vinyl", aspect: 2.1, at: { cover: [0.03, 0.06, 0.419, 0.88], title: [0.5, 0.14, 0.46, 0.16], artist: [0.5, 0.31, 0.46, 0.11], bar: [0.5, 0.46, 0.46, 0.12],
        now: [0.5, 0.57, 0.15, 0.085], total: [0.81, 0.57, 0.15, 0.085], prev: [0.565, 0.69, 0.09, 0.19], play: [0.67, 0.65, 0.128, 0.27], next: [0.812, 0.69, 0.09, 0.19] } },
    { key: "tape", app: [0.2, 0.655, 0.6, 0.045], label: "Cassette", aspect: 1.4, at: { cover: [0.03, 0.03, 0.94, 0.78], title: [0.15, 0.1, 0.7, 0.085], artist: [0.15, 0.185, 0.7, 0.06], bar: [0.05, 0.885, 0.52, 0.07],
        prev: [0.63, 0.86, 0.09, 0.12], play: [0.74, 0.83, 0.125, 0.165], next: [0.885, 0.86, 0.09, 0.12] } },
    { key: "ring", app: [0.28, 0.225, 0.44, 0.05], label: "Ring", aspect: 1, at: { cover: [0.135, 0.165, 0.73, 0.73], title: [0.22, 0.3, 0.56, 0.085], artist: [0.24, 0.39, 0.52, 0.055], bar: [0, 0, 1, 1],
        prev: [0.23, 0.53, 0.13, 0.13], play: [0.4, 0.49, 0.2, 0.2], next: [0.64, 0.53, 0.13, 0.13] } }
]
// where a part goes when a style that leaves it out has it switched on
var spare = { cover: [0.02, 0.1, 0.2, 0.8], title: [0.05, 0.02, 0.9, 0.14], artist: [0.05, 0.16, 0.9, 0.1], bar: [0.05, 0.88, 0.9, 0.1], now: [0.03, 0.9, 0.12, 0.08], total: [0.85, 0.9, 0.12, 0.08],
              prev: [0.3, 0.3, 0.1, 0.3], play: [0.45, 0.3, 0.1, 0.3], next: [0.6, 0.3, 0.1, 0.3], app: [0.66, 0.02, 0.32, 0.08] }
var covers = [ { key: "square", label: "Square" }, { key: "circle", label: "Round" }, { key: "vinyl", label: "Record" }, { key: "tape", label: "Cassette" } ]
var backs = [ { key: "none", label: "None" }, { key: "panel", label: "Panel" }, { key: "blur", label: "Blurred cover" } ]
var bars = [ { key: "slider", label: "Slider" }, { key: "bar", label: "Bar" }, { key: "blocks", label: "Blocks" }, { key: "steps", label: "Rising bars" }, { key: "wedge", label: "Wedge" },
             { key: "wave", label: "Sound wave" }, { key: "ring", label: "Ring" } ]
var plays = [ { key: "fill", label: "Filled" }, { key: "outline", label: "Outline" }, { key: "plain", label: "Icon only" } ]
var aligns = [ { key: "left", label: "Left" }, { key: "centre", label: "Centre" }, { key: "right", label: "Right" } ]
var lines = [ { key: "artist", label: "Artist" }, { key: "both", label: "Artist and album" }, { key: "album", label: "Album" } ]
var idles = [ { key: "last", label: "Last song, dimmed" }, { key: "text", label: "\"Nothing playing\"" } ]

var base = { style: "side", cover: "square", back: "panel", corner: 0.25, shade: 0, spin: true, bar: "slider", thick: 1, segs: 40, gap: 0.35, handle: "round", glow: 0,
             look: "plain", play: "fill", align: "left", line2: "artist", scroll: false, remain: false,
             covercol: false, tapopen: false, swipe: false, idle: "last" }
var perStyle = { side: {}, stack: { align: "centre" }, big: { back: "none", shade: 0.8, corner: 0.12 }, blur: { back: "blur" }, slim: { bar: "bar", handle: "none", thick: 0.8 }, mini: { back: "none" },
                 vinyl: { cover: "vinyl", back: "none" }, tape: { cover: "tape", back: "none", align: "centre", bar: "bar", handle: "none" }, ring: { cover: "circle", back: "none", shade: 0.5, bar: "ring", thick: 0.55, align: "centre", handle: "round" } }

function preset(cl) { var k = cl && cl.pl_style; for (var i = 0; i < styles.length; ++i) if (styles[i].key === k) return styles[i]; return styles[0] }
function styleOf(cl) { return preset(cl).key }
function standard(cl, k) { if (k === "style") return styleOf(cl); var p = perStyle[styleOf(cl)]; return p[k] !== undefined ? p[k] : base[k] }
function get(cl, k) {
    if (k === "style") return styleOf(cl)
    var v = cl ? cl["pl_" + k] : undefined
    return v === undefined || v === null || v === "" ? standard(cl, k) : v
}
function only(cl) { return (cl && cl.pl_only) || "" }
function shows(cl, p) {
    var o = only(cl)
    if (o !== "") return o === p
    var s = cl && cl.pl_show ? cl.pl_show[p] : undefined
    return s === undefined ? preset(cl).at[p] !== undefined : s === true
}
function shown(cl) { return parts.map(function (p) { return p.key }).filter(function (p) { return shows(cl, p) }) }
function place(cl, p) {
    if (only(cl) !== "") return cl.pl_in && cl.pl_in.length === 4 ? cl.pl_in : [0, 0, 1, 1]        // pl_in: smaller than the smallest box an item can have
    var a = cl && cl.pl_at ? cl.pl_at[p] : undefined
    var s = preset(cl)
    return a && a.length === 4 ? a : s.at[p] || (p === "app" && s.app) || spare[p]
}
// the player as separate items, back to front: [{ part, r: [x, y, w, h] in the widget, cl: its own settings }]
function split(cl) {
    var out = [], order = ["cover", "bar", "title", "artist", "now", "total", "app", "prev", "play", "next"]
    function own(p) { var o = {}; for (var k in cl) if (["pl_at", "pl_show", "pl_in"].indexOf(k) < 0) o[k] = cl[k]; o.pl_only = p; return o }
    if (get(cl, "back") !== "none") out.push({ part: "back", r: [0, 0, 1, 1], cl: own("back") })
    order.forEach(function (p) {
        if (!shows(cl, p)) return
        var c = own(p)
        if (p === "now") c.pl_align = "left"
        if (p === "total") c.pl_align = "right"
        out.push({ part: p, r: place(cl, p).slice(), cl: c })
    })
    return out
}
function moved(cl) { return !!(cl && cl.pl_at && Object.keys(cl.pl_at).length > 0) }
function hasButtons(cl) { return shows(cl, "prev") || shows(cl, "next") || shows(cl, "play") }
// which settings of the scrub bar's design mean something
function barUses(cl, k) {
    var b = get(cl, "bar")
    return k === "segs" || k === "gap" ? b === "blocks" || b === "steps" || b === "wave" : k === "handle" ? b === "slider" || b === "bar" || b === "ring" : true
}
// another style: its own look, places and parts; the extras and texts stay as they are
var ofStyle = ["cover", "back", "corner", "shade", "bar", "thick", "segs", "gap", "handle", "align", "at", "show", "play"]
function withStyle(cl, k) { var o = {}; for (var x in cl) if (ofStyle.indexOf(x.slice(3)) < 0 || x.slice(0, 3) !== "pl_") o[x] = cl[x]; o.pl_style = k; return o }
function labelOf(list, key) { for (var i = 0; i < list.length; ++i) if (list[i].key === key) return list[i].label; return key }
function colours(cl) {
    var k = []
    if (shows(cl, "bar") || hasButtons(cl)) k.push("accent")
    if (shows(cl, "bar") || get(cl, "look") === "fill") k.push("track")
    if (((only(cl) === "" || only(cl) === "back") && get(cl, "back") === "panel") || shows(cl, "cover")) k.push("trayBg")
    if (shows(cl, "title")) k.push("dialText")
    if (shows(cl, "artist") || shows(cl, "now") || shows(cl, "total") || shows(cl, "app")) k.push("dimText")
    if (hasButtons(cl)) k.push("text")
    if (shows(cl, "bar") && barUses(cl, "handle") && get(cl, "handle") !== "none") k.push("needle")
    if (shows(cl, "bar") && Number(get(cl, "glow")) > 0) k.push("glow")
    return k
}
