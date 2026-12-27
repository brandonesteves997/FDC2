// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The ways a gauge can be drawn along a line: the wing, the open arc, the twin arcs and the angled path all share these,
// so "Blocks" or "Tapered" looks and behaves the same on each. A gauge gives its line as
//   geom = { len: length in pixels, at: function (u) -> [x, y, tx, ty], flip: true when its outside is on the other hand }
// with u from 0 (the scale's start) to 1 (its end) and (tx, ty) the direction it runs in.
// g is the Gauge: its colours, its value (dfrac), limits, segments and colour sweep.

var names = {
    solid: "Solid", even: "Even band", blocks: "Blocks", ticks: "Fine ticks", taper: "Tapered", line: "Line and marker",
    dots: "Dots", chev: "Chevrons", dbl: "Double line", outline: "Outlined", hexes: "Hexagons",
    fins: "Fins", pills: "Capsules", fade: "Fading band", rail: "Twin rails", round: "Round ends", point: "Pointed ends", slash: "Slanted ends" }
var kinds = ["even", "blocks", "ticks", "taper", "line", "dots", "chev", "dbl", "outline", "hexes", "fins", "pills", "fade", "rail", "round", "point", "slash"]
function has(k) { return kinds.indexOf(k) >= 0 }

function rgba(Qt, col, a) { return Qt.rgba(col.r, col.g, col.b, a) }

function draw(c, Qt, g, geom, lw, style, finish) {
    var f = g.stale ? 0 : g.dfrac, L = geom.len, sg = geom.flip ? -1 : 1
    var span = g.maxV - g.spec.min, redF = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / span : 2
    // a drawn shape can be thicker in places (geom.w), leave its unlit part out (geom.track) and fill from elsewhere (geom.from)
    var tk = geom.track || "", f0 = geom.from > 0 ? geom.from : 0, lo = Math.min(f0, f), hi = Math.max(f0, f)
    function W(u) { return geom.w ? geom.w(Math.max(0, Math.min(1, u))) : 1 }
    // geom.side: 1 / -1 = all its thickness lies outside / inside the line that was drawn, 0 = half on each side
    var so = (geom.side || 0) / 2
    function pt(u, v) { v += so; var p = geom.at(Math.max(0, Math.min(1, u))), k = lw * W(u); return [p[0] + p[3] * sg * v * k, p[1] - p[2] * sg * v * k] }   // v: across the line, + is outside
    function band(u0, u1, v0, v1) {             // v0 / v1: numbers, or functions of u
        var a = edge(u0, u1, v1), b = edge(u0, u1, v0), i
        c.beginPath()
        for (i = 0; i < a.length; ++i) if (i === 0) c.moveTo(a[0][0], a[0][1]); else c.lineTo(a[i][0], a[i][1])
        for (i = b.length - 1; i >= 0; --i) c.lineTo(b[i][0], b[i][1])
        c.closePath(); c.fill()
    }
    // one edge of the band, v across the line. At a sharp corner of a drawn shape (geom.corners) the outer edge runs out to
    // a point and the inner one stops at the fold, so the band, and each block near the corner, turns cleanly
    function edge(u0, u1, v) {
        var n = Math.max(1, Math.ceil((u1 - u0) * L / 5)), out = [], C = geom.corners || [], i, j, q = 0, u, vv
        function fold(k, vv) { var cv = (vv + so) * lw * W(k.u) * sg; return [k.x + k.nx * cv, k.y + k.ny * cv] }
        for (i = 0; i <= n; ++i) {
            u = u0 + (u1 - u0) * i / n; vv = typeof v === "function" ? v(u) : v
            while (q < C.length && C[q].u <= u + 1e-9) {
                if (C[q].u >= u0 - 1e-9) { out.push(fold(C[q], typeof v === "function" ? v(C[q].u) : v)); if (Math.abs(C[q].u - u) < 1e-9) u = -1 }
                ++q; if (u < 0) break
            }
            if (u < 0) continue
            for (j = 0; j < C.length; ++j) { var r = -(vv + so) * sg * C[j].turn * lw * W(C[j].u) / 2; if (r > 0 && Math.abs(geom.dist(u) - C[j].d) < r) break }
            out.push(j < C.length ? fold(C[j], vv) : pt(u, vv))
        }
        return out
    }
    // the band with rounded or pointed ends, as one outline
    function capped(u0, u1, e0, e1, point) {
        var a = edge(u0, u1, 0.5), b = edge(u0, u1, -0.5), i
        function cap(u, d, from, to) {
            var p = geom.at(u).slice(), m = pt(u, 0), k = lw * W(u) / 2, q; p[0] = m[0]; p[1] = m[1]
            if (point) { c.lineTo(p[0] + p[2] * d * k * 1.5, p[1] + p[3] * d * k * 1.5); return }
            for (q = 1; q < 12; ++q) { var r = Math.PI * q / 12; c.lineTo(p[0] + (from[0] - p[0]) * Math.cos(r) + p[2] * d * k * Math.sin(r), p[1] + (from[1] - p[1]) * Math.cos(r) + p[3] * d * k * Math.sin(r)) }
        }
        c.beginPath(); c.moveTo(a[0][0], a[0][1])
        for (i = 1; i < a.length; ++i) c.lineTo(a[i][0], a[i][1])
        if (e1) cap(u1, 1, a[a.length - 1])
        for (i = b.length - 1; i >= 0; --i) c.lineTo(b[i][0], b[i][1])
        if (e0) cap(u0, -1, b[0])
        c.closePath(); c.fill()
    }
    function litCol(u, part) { return "" + (part && u > redF + 1e-6 ? g.segRed : (g.swAlong ? g.fillAt(u) : g.mainColor)) }
    function offCol(u) { if (tk === "line") return rgba(Qt, u > redF + 1e-6 ? g.segRed : g.dimColor, 0.35); return u > redF + 1e-6 ? rgba(Qt, g.segRed, 0.35) : "" + g.dimColor }
    function fill(u1, v0, v1) {                 // the lit part as one band, or piece by piece for a colour sweep along it
        var a = Math.min(f0, u1), b = Math.max(f0, u1), d = b - a
        if (d < 0.004) return
        if (!g.swAlong) { c.fillStyle = "" + g.mainColor; band(a, b, v0, v1); return }
        var n = Math.max(1, Math.ceil(d * 48))
        for (var i = 0; i < n; ++i) { c.fillStyle = "" + g.fillAt(a + d * (i + 0.5) / n); band(a + d * i / n, Math.min(b, a + d * (i + 1) / n + 0.004), v0, v1) }
    }
    function track(v0, v1) {
        if (tk === "hide") return
        if (tk === "line" && typeof v0 === "number" && v1 - v0 > 0.3) {       // only its two edges
            var e = Math.min(0.12, Math.max(1, lw * 0.07) / lw); c.fillStyle = "" + g.dimColor; band(0, 1, v0, v0 + e); band(0, 1, v1 - e, v1)
            if (redF <= 1) { c.fillStyle = "" + g.redZone; band(Math.max(0, redF), 1, v1 - e, v1) }
            return
        }
        c.fillStyle = "" + g.dimColor; band(0, 1, v0, v1)
        if (redF <= 1) { c.fillStyle = rgba(Qt, g.redZone, 0.45); band(Math.max(0, redF), 1, v0, v1) }
    }
    function glow(v0, v1) {
        if (!g.glowOn || f < 0.004) return
        var s = g.pGlow === "strong"
        for (var i = 2; i >= 1; --i) { c.fillStyle = rgba(Qt, g.glowColor, s ? 0.16 : 0.1); band(lo, hi, v0 - i * (s ? 0.5 : 0.3), v1 + i * (s ? 0.5 : 0.3)) }
    }
    function many(def, lo) { return Math.max(lo || 4, g.segN > 0 ? g.segN : def) }
    function each(n, fn) { for (var i = 0; i < n; ++i) { var m = (i + 0.5) / n, on = !g.stale && m <= hi + 1e-6 && m >= lo - 1e-6; if (!on && tk === "hide") continue; c.fillStyle = on ? litCol(m, true) : offCol(m); fn(i, m, on) } }
    var n, gap, hw
    switch (style) {
    case "blocks":
        n = many(Math.round(Math.max(10, Math.min(30, L / (lw * 1.1)))))
        gap = g.segGap / n / 2; glow(-0.5, 0.5)
        each(n, function (i) { band(i / n + gap, (i + 1) / n - gap, -0.5, 0.5) }); break
    case "ticks":                                // a row of fine ticks, every fifth one longer (a race tacho's sweep)
        n = many(Math.round(Math.max(20, Math.min(60, L / Math.max(4, lw * 0.42)))), 10); glow(-0.5, 0.5)
        each(n, function (i, m) { hw = 0.27 / n; band(m - hw, m + hw, i % 5 === 0 ? -0.75 : -0.4, 0.5) }); break
    case "dots":
        n = many(Math.round(Math.max(10, Math.min(32, L / (lw * 1.25))))); glow(-0.4, 0.4)
        each(n, function (i, m) { var p = pt(m, 0); c.beginPath(); c.arc(p[0], p[1], Math.min(lw * W(m) * 0.46, L / n * 0.42), 0, Math.PI * 2); c.fill() }); break
    case "hexes":
        n = many(Math.round(Math.max(8, Math.min(28, L / (lw * 1.2))))); glow(-0.4, 0.4)
        each(n, function (i, m) {
            var p = geom.at(m), q = pt(m, 0), r = Math.min(lw * W(m) * 0.56, L / n * 0.52), a0 = Math.atan2(p[3], p[2])
            c.beginPath()
            for (var k = 0; k < 6; ++k) { var a = a0 + Math.PI / 6 + k * Math.PI / 3, x = q[0] + Math.cos(a) * r, y = q[1] + Math.sin(a) * r; if (k === 0) c.moveTo(x, y); else c.lineTo(x, y) }
            c.closePath(); c.fill() }); break
    case "fins":                                 // blades that lean the way the value runs
        n = many(Math.round(Math.max(12, Math.min(44, L / (lw * 0.62)))), 8); glow(-0.5, 0.5)
        each(n, function (i) {
            var a = i / n, w = 0.5 / n, k = 0.5 / n, P = [[a, -0.5], [a + w, -0.5], [a + w + k, 0.5], [a + k, 0.5]]
            c.beginPath()
            for (var q = 0; q < 4; ++q) { var e = pt(P[q][0], P[q][1]); if (q === 0) c.moveTo(e[0], e[1]); else c.lineTo(e[0], e[1]) }
            c.closePath(); c.fill() }); break
    case "pills": {                              // round-ended pieces lying along the line
        n = many(Math.round(Math.max(5, Math.min(16, L / (lw * 2.2)))), 3); glow(-0.35, 0.35)
        var pw = lw * 0.62, ends = Math.min(0.42, pw / 2 / (L / n)); c.save(); c.lineCap = "round"; c.lineWidth = pw
        each(n, function (i) {
            var a = (i + ends + 0.05) / n, b = (i + 1 - ends - 0.05) / n, st = Math.max(1, Math.ceil((b - a) * L / 6)); c.strokeStyle = c.fillStyle; c.beginPath()
            for (var q = 0; q <= st; ++q) { var e = pt(a + Math.max(0.0001, b - a) * q / st, 0); if (q === 0) c.moveTo(e[0], e[1]); else c.lineTo(e[0], e[1]) }
            c.stroke() })
        c.restore(); break }
    case "fade": {                               // faint at the start, full at the value, with a bright edge there
        track(-0.5, 0.5); glow(-0.5, 0.5)
        var fn = Math.max(1, Math.ceil(f * 40))
        c.save()
        for (var fi = 0; fi < fn && Math.abs(f - f0) > 0.004; ++fi) { var fk = (fi + 0.5) / fn, fu = f0 + (f - f0) * fk, fa = f0 + (f - f0) * fi / fn, fb = f0 + (f - f0) * (fi + 1) / fn; c.globalAlpha = 0.12 + 0.88 * Math.pow(fk, 1.5); c.fillStyle = litCol(fu, true); band(Math.min(fa, fb), Math.min(hi, Math.max(fa, fb) + 0.001), -0.5, 0.5) }
        c.restore()
        if (f > 0.004) { hw = Math.max(1.5, lw * 0.09) / L; c.fillStyle = "" + g.markEdge; band(Math.max(0, f - hw), f, -0.62, 0.62) }
        break }
    case "rail": {                               // two thin rails, a block between them
        track(0.34, 0.5); track(-0.5, -0.34); glow(-0.5, 0.5); fill(f, 0.34, 0.5); fill(f, -0.5, -0.34)
        if (!g.stale) { hw = Math.max(3, lw * 0.32) / L; c.fillStyle = litCol(f, true); band(Math.max(0, f - hw), Math.min(1, f + hw), -0.24, 0.24) }
        break }
    case "chev":                                 // arrow heads that point the way the value runs
        n = many(Math.round(Math.max(8, Math.min(26, L / (lw * 1.0))))); glow(-0.5, 0.5)
        each(n, function (i) {
            var a = i / n, w = 0.55 / n, tip = 0.42 / n, P = [[a, -0.5], [a + w, -0.5], [a + w + tip, 0], [a + w, 0.5], [a, 0.5], [a + tip, 0]]
            c.beginPath()
            for (var k = 0; k < 6; ++k) { var q = pt(P[k][0], P[k][1]); if (k === 0) c.moveTo(q[0], q[1]); else c.lineTo(q[0], q[1]) }
            c.closePath(); c.fill() }); break
    case "taper": {
        var low = function (u) { return 0.5 - (0.16 + 0.94 * u) }
        if (tk !== "hide") { c.fillStyle = "" + g.dimColor; band(0, 1, low, 0.5) }
        if (redF <= 1 && tk !== "hide") { c.fillStyle = rgba(Qt, g.redZone, 0.45); band(Math.max(0, redF), 1, low, 0.5) }
        glow(-0.3, 0.5); fill(f, low, 0.5); break }
    case "line": {
        track(-0.08, 0.08); glow(-0.16, 0.16); fill(f, -0.15, 0.15)
        if (!g.stale) { var m0 = pt(f, 0)        // a round marker with a dark ring, so it stands off the line
            c.fillStyle = "" + g.markEdge; c.beginPath(); c.arc(m0[0], m0[1], lw * 0.62, 0, Math.PI * 2); c.fill()
            c.fillStyle = litCol(f, false); c.beginPath(); c.arc(m0[0], m0[1], lw * 0.46, 0, Math.PI * 2); c.fill() }
        break }
    case "dbl":                                  // the value outside, a thin scale line inside
        track(-0.5, -0.36); if (tk !== "hide") { c.fillStyle = "" + g.dimColor; band(0, 1, -0.05, 0.5) } glow(-0.05, 0.5); fill(f, -0.05, 0.5); break
    case "outline": {
        var t = Math.max(1, lw * 0.09) / lw, e = Math.max(1, lw * 0.09) / L
        c.fillStyle = "" + g.dimColor; band(0, 1, 0.5 - t, 0.5); band(0, 1, -0.5, -0.5 + t); band(0, e, -0.5, 0.5); band(1 - e, 1, -0.5, 0.5)
        if (redF <= 1) { c.fillStyle = rgba(Qt, g.redZone, 0.35); band(Math.max(0, redF), 1 - 2 * e, -0.5 + 2 * t, 0.5 - 2 * t) }
        glow(-0.4, 0.4); if (f > 3 * e) fill(Math.min(f, 1 - 2 * e), -0.5 + 2.2 * t, 0.5 - 2.2 * t); break }
    case "round": case "point": {                // the plain band with rounded or pointed ends
        var tip = style === "point", open_ = !geom.closed
        if (tk === "") {
            c.fillStyle = "" + g.dimColor; capped(0, 1, open_, open_, tip)
            if (redF < 1) { c.fillStyle = rgba(Qt, g.redZone, 0.45); capped(Math.max(0, redF), 1, false, open_, tip) }
        } else track(-0.5, 0.5)
        glow(-0.5, 0.5)
        if (hi - lo < 0.004) break
        if (!g.swAlong) { c.fillStyle = "" + g.mainColor; capped(lo, hi, open_ || lo > 0, open_ || hi < 0.999, tip); break }
        fill(f, -0.5, 0.5)
        if (open_ || lo > 0) { c.fillStyle = "" + g.fillAt(lo); capped(lo, Math.min(1, lo + 1 / L), true, false, tip) }
        if (open_ || hi < 0.999) { c.fillStyle = "" + g.fillAt(hi); capped(Math.max(0, hi - 1 / L), hi, false, true, tip) }
        break }
    case "slash": {                              // the plain band with its ends cut on a slant
        var sd = Math.min(0.3, lw * 0.75 / L), sl = function (u0, u1) {
            var a = edge(sd + u0 * (1 - sd), sd + u1 * (1 - sd), 0.5), b = edge(u0 * (1 - sd), u1 * (1 - sd), -0.5), i; c.beginPath()
            for (i = 0; i < a.length; ++i) if (i === 0) c.moveTo(a[0][0], a[0][1]); else c.lineTo(a[i][0], a[i][1])
            for (i = b.length - 1; i >= 0; --i) c.lineTo(b[i][0], b[i][1])
            c.closePath(); c.fill() }
        if (tk === "") { c.fillStyle = "" + g.dimColor; sl(0, 1); if (redF < 1) { c.fillStyle = rgba(Qt, g.redZone, 0.45); sl(Math.max(0, redF), 1) } } else track(-0.5, 0.5)
        glow(-0.5, 0.5)
        if (hi - lo < 0.004) break
        var sn = g.swAlong ? Math.max(1, Math.ceil((hi - lo) * 48)) : 1
        for (var si = 0; si < sn; ++si) { c.fillStyle = g.swAlong ? "" + g.fillAt(lo + (hi - lo) * (si + 0.5) / sn) : "" + g.mainColor; sl(lo + (hi - lo) * si / sn, Math.min(hi, lo + (hi - lo) * (si + 1) / sn + (sn > 1 ? 0.004 : 0))) }
        break }
    case "shade": break                          // only the finish, over what is drawn already
    default:                                     // even: one plain band with square ends
        track(-0.5, 0.5); glow(-0.5, 0.5); fill(f, -0.5, 0.5)
    }
    marks(c, Qt, g, geom, lw)
    if (finish && g.lit3d) {                     // the surface finish: light along one side, shade along the other, only on what is drawn
        c.save(); c.globalCompositeOperation = "source-atop"
        c.fillStyle = Qt.rgba(1, 1, 1, g.rich ? 0.42 : 0.2); band(0, 1, 0.12, 0.38)
        c.fillStyle = Qt.rgba(0, 0, 0, g.rich ? 0.42 : 0.24); band(0, 1, -0.75, -0.2)
        if (g.rich) { c.fillStyle = Qt.rgba(1, 1, 1, 0.5); band(0, 1, 0.2, 0.28) }
        c.restore()
    }
}
// the extra marker (Data tab) and the held peak, on any gauge that runs along a line
function marks(c, Qt, g, geom, lw) {
    var sg = geom.flip ? -1 : 1
    function bar(u, col, out) {
        var p = geom.at(Math.max(0, Math.min(1, u))), nx = p[3] * sg, ny = -p[2] * sg
        c.save(); c.lineCap = "butt"; c.strokeStyle = "" + col; c.lineWidth = Math.max(2, lw * 0.2)
        c.beginPath(); c.moveTo(p[0] - nx * lw * out, p[1] - ny * lw * out); c.lineTo(p[0] + nx * lw * out, p[1] + ny * lw * out); c.stroke(); c.restore()
    }
    if (g.markFrac >= 0) bar(g.markFrac, g.markColor, 0.75)
    peak(c, g, geom, lw)
}
function peak(c, g, geom, lw) {
    if (g.pPeak !== "on" || g.peakF < 0.01 || g.stale) return
    var sg = geom.flip ? -1 : 1, p = geom.at(Math.max(0, Math.min(1, g.peakF))), nx = p[3] * sg, ny = -p[2] * sg
    c.save(); c.lineCap = "butt"; c.strokeStyle = "" + g.redZone; c.lineWidth = Math.max(2, lw * 0.18)
    c.beginPath(); c.moveTo(p[0] - nx * lw * 0.65, p[1] - ny * lw * 0.65); c.lineTo(p[0] + nx * lw * 0.65, p[1] + ny * lw * 0.65); c.stroke(); c.restore()
}
// an arc as a line: from angle a0 over span (negative = the other way round)
function arcLine(cx, cy, r, a0, span) {
    var d = span < 0 ? -1 : 1
    return { len: Math.abs(span) * r, flip: d < 0, at: function (u) { var a = a0 + span * u, s = Math.sin(a), k = Math.cos(a); return [cx + k * r, cy + s * r, -s * d, k * d] } }
}

// ---- seven-segment digits (race dash and clock numbers): one character in the box x, y, w, h
var seg7 = { "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": "",
             "A": "abcefg", "B": "cdefg", "C": "adef", "D": "bcdeg", "E": "adefg", "F": "aefg", "H": "bcefg", "L": "def", "N": "ceg", "O": "abcdef", "P": "abefg", "R": "eg", "U": "bcdef" }
function digit7(c, ch, x, y, w, h, on, off) {
    var t = Math.min(w * 0.2, h * 0.12), s = w * 0.07, m = y + h / 2, sl = 0.08       // t: how thick, sl: the slight lean
    function X(px, py) { return px + (y + h - py) * sl - h * sl / 2 }
    function poly(P) { c.beginPath(); for (var i = 0; i < P.length; ++i) { if (i === 0) c.moveTo(X(P[i][0], P[i][1]), P[i][1]); else c.lineTo(X(P[i][0], P[i][1]), P[i][1]) } c.closePath(); c.fill() }
    function hz(yy) { poly([[x + s + t * 0.1, yy], [x + s + t / 2 + t * 0.1, yy - t / 2], [x + w - s - t / 2 - t * 0.1, yy - t / 2], [x + w - s - t * 0.1, yy], [x + w - s - t / 2 - t * 0.1, yy + t / 2], [x + s + t / 2 + t * 0.1, yy + t / 2]]) }
    function vt(xx, y0, y1) { poly([[xx, y0 + t * 0.12], [xx + t / 2, y0 + t * 0.62], [xx + t / 2, y1 - t * 0.62], [xx, y1 - t * 0.12], [xx - t / 2, y1 - t * 0.62], [xx - t / 2, y0 + t * 0.62]]) }
    var top = y + t / 2, bot = y + h - t / 2, l = x + s, r = x + w - s
    var D = { a: function () { hz(top) }, g: function () { hz(m) }, d: function () { hz(bot) }, f: function () { vt(l, top, m) }, b: function () { vt(r, top, m) }, e: function () { vt(l, m, bot) }, c: function () { vt(r, m, bot) } }
    var lit = seg7[ch] !== undefined ? seg7[ch] : ""
    if (off !== "") { c.fillStyle = off; for (var k in D) if (lit.indexOf(k) < 0) D[k]() }
    c.fillStyle = on; for (var i = 0; i < lit.length; ++i) D[lit[i]]()
}
