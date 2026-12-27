// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// A gauge's own shape, drawn point by point (cluster.gp, Studio > Gauge shape). One path the value runs along:
//   gp = { pts: [[x, y, kind, inX, inY, outX, outY, thick], ...], closed, rev, pins: [[value share, path share], ...], pair: "" | "x" | "y" }
// x, y: shares of the gauge's box. kind: 0 corner, 1 smooth (its curve follows its neighbours), 2 handles (inX.. outY, from the
// point). thick: how thick the line is there, 1 = standard. pair: the same line again, mirrored across the middle.
// pins stretch or squash parts of the scale: this value sits at that place on the path.

function num(v, d) { var n = Number(v); return v !== undefined && v !== null && v !== "" && isFinite(n) ? n : d }
function has(gp) { return !!gp && !!gp.pts && gp.pts.length >= 2 }
function pt(x, y, k, th, ix, iy, ox, oy) { return [r4(x), r4(y), k || 0, r4(ix || 0), r4(iy || 0), r4(ox || 0), r4(oy || 0), th === undefined ? 1 : r4(th)] }
function r4(v) { return Math.round(v * 10000) / 10000 }
function clone(o) { return JSON.parse(JSON.stringify(o)) }

// the control points of the stretch from point i to the next: [x0, y0, c1x, c1y, c2x, c2y, x1, y1], in shares
function seg(gp, i) {
    var P = gp.pts, n = P.length, a = P[i], b = P[(i + 1) % n]
    function handle(j, out) {                    // where point j's handle on that side is
        var p = P[j], k = num(p[2], 0)
        if (k === 2) return out ? [num(p[0], 0) + num(p[5], 0), num(p[1], 0) + num(p[6], 0)] : [num(p[0], 0) + num(p[3], 0), num(p[1], 0) + num(p[4], 0)]
        if (k === 0) return [p[0], p[1]]
        var l = gp.closed ? P[(j - 1 + n) % n] : P[Math.max(0, j - 1)], r = gp.closed ? P[(j + 1) % n] : P[Math.min(n - 1, j + 1)]
        // along the line between the neighbours, as long as a third of the way to the one on that side
        var tx = r[0] - l[0], ty = r[1] - l[1], tl = Math.sqrt(tx * tx + ty * ty) || 1, q = out ? r : l, d = Math.sqrt(Math.pow(q[0] - p[0], 2) + Math.pow(q[1] - p[1], 2)) / 3
        return out ? [p[0] + tx / tl * d, p[1] + ty / tl * d] : [p[0] - tx / tl * d, p[1] - ty / tl * d]
    }
    var c1 = handle(i, true), c2 = handle((i + 1) % n, false)
    return [a[0], a[1], c1[0], c1[1], c2[0], c2[1], b[0], b[1]]
}
function bez(s, t) { var m = 1 - t, a = m * m * m, b = 3 * m * m * t, c = 3 * m * t * t, d = t * t * t
                     return [a * s[0] + b * s[2] + c * s[4] + d * s[6], a * s[1] + b * s[3] + c * s[5] + d * s[7]] }
function straight(s) { return Math.abs(s[0] - s[2]) + Math.abs(s[1] - s[3]) + Math.abs(s[4] - s[6]) + Math.abs(s[5] - s[7]) < 1e-6 }

// the path worked out for a box of w x h pixels: at(u) gives [x, y, direction x, direction y] at the value share u
function build(gp, w, h) {
    var S = [], T = [], X = [], Y = [], n = gp.pts.length, m = gp.closed ? n : n - 1, L = 0, lx = 0, ly = 0
    for (var i = 0; i < m; ++i) {
        var s = seg(gp, i), k = straight(s) ? 1 : 24, t0 = num(gp.pts[i][7], 1), t1 = num(gp.pts[(i + 1) % n][7], 1)
        for (var j = i === 0 ? 0 : 1; j <= k; ++j) {
            var p = bez(s, j / k), x = p[0] * w, y = p[1] * h
            if (X.length > 0) L += Math.sqrt((x - lx) * (x - lx) + (y - ly) * (y - ly))
            X.push(x); Y.push(y); S.push(L); T.push(t0 + (t1 - t0) * j / k); lx = x; ly = y
        }
    }
    if (gp.rev) { X.reverse(); Y.reverse(); T.reverse(); S = S.map(function (v) { return L - v }).reverse() }
    var pins = [[0, 0]].concat((gp.pins || []).map(function (q) { return [Math.max(0, Math.min(1, num(q[0], 0))), Math.max(0, Math.min(1, num(q[1], 0)))] })
                                .sort(function (a, b) { return a[0] - b[0] })).concat([[1, 1]])
    for (i = 1; i < pins.length; ++i) pins[i][1] = Math.max(pins[i][1], pins[i - 1][1])          // the scale never runs backwards
    function place(u) {
        u = Math.max(0, Math.min(1, u))
        for (var i = 1; i < pins.length; ++i) if (u <= pins[i][0]) { var a = pins[i - 1], b = pins[i]; return b[0] > a[0] ? a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0]) : b[1] }
        return 1
    }
    function back(t) {                           // the value share at the place t on the path
        for (var i = 1; i < pins.length; ++i) if (t <= pins[i][1] + 1e-9) { var a = pins[i - 1], b = pins[i]; return b[1] > a[1] ? a[0] + (b[0] - a[0]) * (t - a[1]) / (b[1] - a[1]) : b[0] }
        return 1
    }
    // sharp corners: where they are, and the direction their point runs out in (GaugeStyles.edge)
    var C = [], N = X.length
    function corner(i, a, b, d) {
        var dot = a[0] * b[0] + a[1] * b[1]; if (dot > 0.97 || dot < -0.6) return null
        return { u: Math.max(0, Math.min(1, back(d / Math.max(1e-6, L)))), d: d, x: X[i], y: Y[i], nx: (a[1] + b[1]) / (1 + dot), ny: -(a[0] + b[0]) / (1 + dot),
                 turn: 2 * Math.tan(Math.acos(Math.max(-1, Math.min(1, dot))) / 2) * (a[0] * b[1] - a[1] * b[0] > 0 ? 1 : -1) }
    }
    for (i = 1; i < N - 1; ++i) { var k0 = corner(i, dir(i - 1), dir(i), S[i]); if (k0) C.push(k0) }
    if (gp.closed) { var k1 = corner(0, dir(N - 2), dir(0), 0), k2 = corner(N - 1, dir(N - 2), dir(0), L); if (k1) C.unshift(k1); if (k2) C.push(k2) }
    function find(d) { var a = 0, b = S.length - 1; while (b - a > 1) { var m = (a + b) >> 1; if (S[m] <= d) a = m; else b = m } return a }
    function dir(i) { var j = Math.min(X.length - 2, Math.max(0, i)), dx = X[j + 1] - X[j], dy = Y[j + 1] - Y[j], l = Math.sqrt(dx * dx + dy * dy) || 1; return [dx / l, dy / l] }
    return {
        len: Math.max(1, L), xs: X, ys: Y, corners: C, closed: gp.closed === true, dist: function (u) { return place(u) * L },
        at: function (u) {
            var d = place(u) * L, i = find(d), l = S[i + 1] - S[i], t = l > 0 ? (d - S[i]) / l : 0, a = dir(i), b = t > 0.5 ? dir(i + 1) : dir(i - 1), k = Math.abs(t - 0.5)
            // between two short pieces of a curve the direction turns bit by bit; at a sharp corner it does not
            if (l < L / 12 && a[0] * b[0] + a[1] * b[1] > 0.9) { var dx = a[0] * (1 - k) + b[0] * k, dy = a[1] * (1 - k) + b[1] * k, q = Math.sqrt(dx * dx + dy * dy) || 1; a = [dx / q, dy / q] }
            return [X[i] + (X[i + 1] - X[i]) * t, Y[i] + (Y[i + 1] - Y[i]) * t, a[0], a[1]]
        },
        w: function (u) { var d = place(u) * L, i = find(d), l = S[i + 1] - S[i]; return T[i] + (T[i + 1] - T[i]) * (l > 0 ? (d - S[i]) / l : 0) }
    }
}
// the same line mirrored across the box's middle, for a pair
function mirrored(gp, axis) {
    var o = clone(gp)
    o.pts = o.pts.map(function (p) { var q = p.slice(); if (axis === "y") { q[1] = r4(1 - q[1]); q[4] = -num(q[4], 0); q[6] = -num(q[6], 0) } else { q[0] = r4(1 - q[0]); q[3] = -num(q[3], 0); q[5] = -num(q[5], 0) } return q })
    if (o.tx && o.tx.length === 4) { if (axis === "y") o.tx[1] = r4(1 - o.tx[1] - o.tx[3]); else o.tx[0] = r4(1 - o.tx[0] - o.tx[2]) }
    if (o.tb && o.tb.length === 4) { if (axis === "y") o.tb[1] = r4(1 - o.tb[1] - o.tb[3]); else o.tb[0] = r4(1 - o.tb[0] - o.tb[2]) }
    delete o.pair
    return o
}
// which side of the line is outside: the one away from the middle of the shape (-1: the other side of the direction)
function outside(geo) {
    var n = geo.xs.length, cx = 0, cy = 0, i
    for (i = 0; i < n; ++i) { cx += geo.xs[i] / n; cy += geo.ys[i] / n }
    var a = geo.at(0), z = geo.at(1), m = 0; cx = (cx + (a[0] + z[0]) / 2) / 2; cy = (cy + (a[1] + z[1]) / 2) / 2
    for (i = 0; i < 12; ++i) { var p = geo.at((i + 0.5) / 12); m += (p[0] - cx) * p[3] - (p[1] - cy) * p[2] }
    return m >= -1e-6 ? 1 : -1
}
function trace(c, gp, w, h, from) {              // adds the line to the canvas path
    var n = gp.pts.length, m = gp.closed ? n : n - 1
    c.moveTo(gp.pts[0][0] * w, gp.pts[0][1] * h)
    for (var i = 0; i < m; ++i) { var s = seg(gp, i); c.bezierCurveTo(s[2] * w, s[3] * h, s[4] * w, s[5] * h, s[6] * w, s[7] * h) }
    if (gp.closed) c.closePath()
}
// the box the line fills: [x0, y0, x1, y1]
function bounds(gp) {
    var g = build(gp, 1, 1), b = [9, 9, -9, -9]
    g.xs.forEach(function (x, i) { b[0] = Math.min(b[0], x); b[2] = Math.max(b[2], x); b[1] = Math.min(b[1], g.ys[i]); b[3] = Math.max(b[3], g.ys[i]) })
    return b
}

// where the number fits best: the box (x, y, w, h) with the most room round it, near the middle if it can be
function gap(gp) {
    if (!has(gp)) return [0.3, 0.35, 0.4, 0.34]
    var g = build(gp, 1, 1), P = [], best = null, bs = -9, i, W = 0.4, H = 0.34
    for (i = 0; i <= 40; ++i) { var p = g.at(i / 40); P.push(p); if (gp.pair) P.push(gp.pair === "y" ? [p[0], 1 - p[1]] : [1 - p[0], p[1]]) }
    for (var x = 0; x <= 12; ++x) for (var y = 0; y <= 12; ++y) {
        var bx = 0.02 + (0.96 - W) * x / 12, by = 0.04 + (0.94 - H) * y / 12, d = 9
        P.forEach(function (p) { var dx = Math.max(bx - p[0], 0, p[0] - bx - W), dy = Math.max(by - p[1], 0, p[1] - by - H); d = Math.min(d, Math.sqrt(dx * dx + dy * dy)) })
        var s = Math.min(d, 0.23) * 4 - 0.25 * Math.sqrt(Math.pow(bx + W / 2 - 0.5, 2) + Math.pow(by + H / 2 - 0.55, 2))
        if (s > bs) { bs = s; best = [r4(bx), r4(by), W, H] }
    }
    return best
}

// ---- changing it ----
function kindOf(gp, i) { return num(gp.pts[i][2], 0) }
function withKind(gp, i, k) {
    var o = clone(gp), n = o.pts.length, p = o.pts[i]
    if (k === 2 && kindOf(gp, i) !== 2) {        // its handles start where the curve is now
        var tmp = clone(gp); if (kindOf(gp, i) === 0) tmp.pts[i][2] = 1
        var a = gp.closed || i < n - 1 ? seg(tmp, i) : null, b = gp.closed || i > 0 ? seg(tmp, (i - 1 + n) % n) : null
        if (a) { p[5] = r4(a[2] - p[0]); p[6] = r4(a[3] - p[1]) }
        if (b) { p[3] = r4(b[4] - p[0]); p[4] = r4(b[5] - p[1]) }
        if (!a) { p[5] = -p[3]; p[6] = -p[4] } if (!b) { p[3] = -p[5]; p[4] = -p[6] }
    }
    p[2] = k
    return o
}
// stretched to fill the box, with room for the line and its numbers
function fitted(gp) {
    var o = clone(gp), b = bounds(gp), w = Math.max(0.001, b[2] - b[0]), h = Math.max(0.001, b[3] - b[1]), lo = 0.05, sp = 0.9
    var kx = w < 0.02 ? 1 : sp / w, ky = h < 0.02 ? 1 : sp / h
    o.pts.forEach(function (p) { p[0] = r4(w < 0.02 ? p[0] : lo + (p[0] - b[0]) * kx); p[1] = r4(h < 0.02 ? p[1] : lo + (p[1] - b[1]) * ky); p[3] = r4(num(p[3], 0) * kx); p[5] = r4(num(p[5], 0) * kx); p[4] = r4(num(p[4], 0) * ky); p[6] = r4(num(p[6], 0) * ky) })
    delete o.tx; delete o.tb; delete o.row
    return o
}
function allKind(gp, k) { var o = gp; for (var i = 0; i < gp.pts.length; ++i) o = withKind(o, i, k); return o }
// a new point on the line in the stretch after point i, at t along it; the shape stays as it was
function insert(gp, i, t) {
    var o = clone(gp), n = o.pts.length, j = (i + 1) % n, s = seg(gp, i), p = bez(s, t), th = num(o.pts[i][7], 1) * (1 - t) + num(o.pts[j][7], 1) * t
    if (straight(s)) { o.pts.splice(i + 1, 0, pt(p[0], p[1], 0, th)); return o }
    function mix(a, b) { return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t] }
    var A = [s[0], s[1]], B = [s[2], s[3]], C = [s[4], s[5]], D = [s[6], s[7]], ab = mix(A, B), bc = mix(B, C), cd = mix(C, D), abc = mix(ab, bc), bcd = mix(bc, cd)
    ;[i, j].forEach(function (q) { if (kindOf(gp, q) === 1) o.pts[q] = withKind(gp, q, 2).pts[q] })
    if (kindOf(o, i) === 2) { o.pts[i][5] = r4(ab[0] - A[0]); o.pts[i][6] = r4(ab[1] - A[1]) }
    if (kindOf(o, j) === 2) { o.pts[j][3] = r4(cd[0] - D[0]); o.pts[j][4] = r4(cd[1] - D[1]) }
    o.pts.splice(i + 1, 0, pt(p[0], p[1], 2, th, abc[0] - p[0], abc[1] - p[1], bcd[0] - p[0], bcd[1] - p[1]))
    return o
}
function remove(gp, i) { if (gp.pts.length <= (gp.closed ? 3 : 2)) return gp; var o = clone(gp); o.pts.splice(i, 1); return o }
// the nearest place on the line to x, y (shares; kx, ky: the box in pixels): { i, t, d }
function nearest(gp, x, y, kx, ky) {
    var b = { i: 0, t: 0, d: 1e9 }, m = gp.closed ? gp.pts.length : gp.pts.length - 1
    for (var i = 0; i < m; ++i) { var s = seg(gp, i); for (var j = 0; j <= 30; ++j) { var p = bez(s, j / 30), d = Math.sqrt(Math.pow((p[0] - x) * kx, 2) + Math.pow((p[1] - y) * ky, 2)); if (d < b.d) b = { i: i, t: j / 30, d: d } } }
    return b
}

// ---- today's gauges as points: each as Gauge.qml draws it in a box of w x h, so the shape looks the same the moment it is
// opened. style: the line style it goes on with; head, lw: what else it needs
function arcPts(cx, cy, r, a0, span, w, h, t0, t1) {     // an arc as points with handles, one every 45 degrees or so
    var n = Math.max(1, Math.ceil(Math.abs(span) / (Math.PI / 4) - 0.01)), d = span / n, k = 4 / 3 * Math.tan(d / 4) * r, out = []
    for (var i = 0; i <= n; ++i) {
        var a = a0 + d * i, x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r, tx = -Math.sin(a) * k, ty = Math.cos(a) * k
        out.push(pt(x / w, y / h, 2, num(t0, 1) + (num(t1, 1) - num(t0, 1)) * i / n, -tx / w, -ty / h, tx / w, ty / h))
    }
    return out
}
function line(P) { return P.map(function (p) { return pt(p[0], p[1], p[2] || 0, p[3]) }) }

// o: the item, w, h: its box in pixels. Returns { gp, set: more settings, drop: settings that end } or null (nothing runs along a line)
function convert(o, w, h) {
    var cl = o.cluster || {}, st = o.style || "dial", dv = cl.dialv || "", R, m = Math.min(w, h), set = {}, gp = {}, P = Math.PI
    function fr(x, y, ww, hh) { return [r4(x / w), r4(y / h), r4(ww / w), r4(hh / h)] }
    if (st === "arc" || (st === "dial" && dv === "arc")) {
        var sw = num(cl.seg_w, 1), lw = m * 0.085 * sw, r = m * 0.5 - lw / 2 - m * 0.03
        gp = { pts: arcPts(w / 2, h / 2, r, P * 0.75, P * 1.5, w, h), tx: fr(w / 2 - m * 0.3, h / 2 - m * 0.2, m * 0.6, m * 0.44) }
        set = { pathv: cl.arcv && cl.arcv !== "solid" ? cl.arcv : num(cl.seg_n, 0) > 0 ? "blocks" : "round", gp_w: r4(0.085 * sw / 0.075), gp_tick: "off", gp_num: "off" }
    } else if (st === "dial" && dv === "wing") {
        R = Math.min(w * 0.42, h * 0.78); var solid = !cl.wingv || cl.wingv === "solid", th = 0.15
        gp = { pts: arcPts(w / 2, h * 0.97, R, P * 1.12, P * 0.76, w, h, solid ? 0.333 : 1, solid ? 1.4 : 1), tx: fr(w * 0.3, h * 0.5, w * 0.4, h * 0.4) }
        if (o.type === "rpm" && cl.wingdir !== "ltr") gp.rev = true
        if (gp.rev && solid) { var a = gp.pts.map(function (p) { return p[7] }).reverse(); gp.pts.forEach(function (p, i) { p[7] = a[i] }) }
        set = { pathv: solid ? "even" : cl.wingv, gp_side: "in", gp_w: r4(R * th / m / 0.075) }
    } else if (st === "dial" && dv === "twin") {
        R = Math.min(w * 0.44, h * 0.46)
        gp = { pts: arcPts(w / 2, h / 2, R, P * 0.75, P * 0.5, w, h), pair: "x", tx: fr(w * 0.28, h * 0.3, w * 0.44, h * 0.4) }
        set = { pathv: !cl.twinv || cl.twinv === "solid" ? "round" : cl.twinv === "oppose" ? "even" : cl.twinv, gp_w: r4(R * 0.16 / m / 0.075), gp_tick: "off", gp_num: "off" }
    } else if (st === "dial" && dv === "step") {
        var l = Math.max(3, h * 0.07), p0 = l * 0.7, ty = l * 2.3 + h * 0.05, sb = cl.stepbar || "solid"
        gp = { pts: line([[p0 / w, (h - p0) / h], [0.34, ty / h], [(w - p0) / w, ty / h]]), tx: fr(w * 0.5, h * 0.42, w * 0.44, h * 0.46) }
        set = { pathv: ({ solid: "round", slits: "blocks", slant: "fins", hexes: "hexes" })[sb] || sb, gp_w: r4(l * (sb === "solid" ? 1 : 1.5) / m / 0.075), gp_tick: "off" }
    } else if (st === "dial" && dv === "") {     // a round dial: its scale as an arc, with the needle from the middle
        var f = cl.dialf || "full", a0 = f === "half" ? -P : f === "quarter" ? -P * 0.75 : P * 0.75, sp = f === "half" ? P : f === "quarter" ? P * 0.5 : P * 1.5
        gp = { pts: arcPts(w / 2, h / 2, m * 0.455, a0, sp, w, h), tx: fr(w / 2 - m * 0.2, h / 2 + m * 0.1, m * 0.4, m * 0.24) }
        set = { pathv: f.indexOf("ring") === 0 && f.length > 4 ? f.slice(4) : "ticks", gp_w: 0.8, gp_num: cl.scale === "numbers" || cl.scale === "wedge" ? "in" : "off", gp_tick: "off", gp_head: f === "marker" ? "arrow" : "needle", gp_hub: [0.5, 0.5] }
    } else if (["bar", "vbar", "segments"].indexOf(st) >= 0) {
        var up = st === "vbar" || cl.barup === true, b = st === "segments" ? "blocks" : cl.barv || "flat", grow = b === "ramp" || b === "tacho", s1 = ({ hex: "slant", chev: "slant", therm: "slant", tacho: "ramp", pointer: "ramp", fins: "slant", fade: "slant", blocks: "blocks", line: "line", slant: "slant", ramp: "ramp" })[b] || "flat"
        var bt = up ? ({ flat: Math.min(w * 0.4, h * 0.14), line: Math.min(w * 0.4, h * 0.22), blocks: Math.min(w * 0.5, h * 0.2) })[s1] || Math.min(w * 0.5, h * 0.3) : Math.min(h, w) * ({ flat: 0.3, slant: 0.36, ramp: 0.52, line: 0.34, blocks: 0.5 })[s1]
        var kd = ({ flat: "round", tube: "round", therm: "round", ramp: "even", tacho: "even", slant: "slash", hex: "point", pointer: "line", centre: "round" })[b] || b
        var inE = kd === "round" ? bt / 2 : kd === "point" ? bt * 0.75 : 0, y0 = grow ? h : h - bt * 0.5, gt = grow ? 0.12 : 1, gz = 1
        gp = { pts: up ? line([[grow ? 0.5 - bt / w / 2 : 0.5, (h * 0.8 - inE) / h, 0, gt], [grow ? 0.5 - bt / w / 2 : 0.5, (h * 0.21 + inE) / h, 0, gz]]) : line([[inE / w, y0 / h, 0, gt], [1 - inE / w, y0 / h, 0, gz]]), tx: up ? [0, 0, 1, 0.18] : [0, 0, 1, Math.min(0.5, Math.max(0.18, 1 - bt / h - 0.04))] }
        if (up) gp.tb = [0, 0.83, 1, 0.17]; else gp.row = true
        set = { pathv: kd, gp_w: r4(bt / m / 0.075),
                gp_num: cl.barmarks === "numbers" ? "out" : "off", gp_tick: cl.barmarks && cl.barmarks !== "none" ? "out" : "off" }
        if (b === "centre") set.gp_from = "centre"
        if (grow) set.gp_side = up ? "in" : "out"
        if (kd === "blocks" && !cl.seg_n) set.seg_n = 24
    } else return null
    return { gp: gp, set: set }
}
// ready-made starting points (shares of the box)
var starts = [
    { key: "hook", n: "Hockey stick", h: "Climbs, then runs along the top", a: 1.7, gp: { pts: line([[0.04, 0.95, 0, 0.6], [0.3, 0.24, 1], [0.44, 0.13, 1], [0.96, 0.13, 0, 1.3]]) } },
    { key: "sweep", n: "Sweeping wing", h: "A long curve that thickens", a: 1.9, gp: { pts: line([[0.03, 0.9, 1, 0.4], [0.2, 0.42, 1, 0.7], [0.52, 0.14, 1, 1.1], [0.97, 0.1, 1, 1.6]]) } },
    { key: "arch", n: "Arch", h: "Low and wide", a: 2.4, gp: { pts: line([[0.04, 0.88, 1], [0.24, 0.32, 1], [0.5, 0.15, 1], [0.76, 0.32, 1], [0.96, 0.88, 1]]) } },
    { key: "shoe", n: "Horseshoe", h: "Nearly all the way round", a: 1.05, gp: { pts: line([[0.27, 0.9, 1], [0.06, 0.5, 1], [0.27, 0.12, 1], [0.5, 0.05, 1], [0.73, 0.12, 1], [0.94, 0.5, 1], [0.73, 0.9, 1]]) } },
    { key: "pod", n: "Angular pod", h: "Straight edges round a middle", a: 1.35, gp: { pts: line([[0.24, 0.93], [0.05, 0.6], [0.2, 0.12], [0.8, 0.12], [0.95, 0.6], [0.76, 0.93]]) } },
    { key: "hex", n: "Hexagon", h: "Runs all the way round", a: 1.15, gp: { pts: line([[0.5, 0.96], [0.07, 0.73], [0.07, 0.27], [0.5, 0.04], [0.93, 0.27], [0.93, 0.73]]), closed: true } },
    { key: "chevron", n: "Chevron", h: "Two straight arms", a: 1.8, gp: { pts: line([[0.05, 0.9], [0.5, 0.14], [0.95, 0.9]]) } },
    { key: "stairs", n: "Steps", h: "Up in levels", a: 1.9, gp: { pts: line([[0.03, 0.9], [0.28, 0.9], [0.38, 0.62], [0.6, 0.62], [0.7, 0.32], [0.97, 0.32]]) } },
    { key: "edge", n: "Screen edge", h: "Up the side and over the top", a: 1.7, gp: { pts: line([[0.05, 0.95, 0], [0.05, 0.34, 1], [0.1, 0.14, 1], [0.24, 0.08, 1], [0.95, 0.08, 0]]) } },
    { key: "wave", n: "Wave", h: "An S on its side", a: 2.6, gp: { pts: line([[0.03, 0.72, 1], [0.27, 0.24, 1], [0.5, 0.5, 1], [0.73, 0.76, 1], [0.97, 0.28, 1]]) } },
    { key: "brackets", n: "Brackets", h: "One each side of the number", a: 1.7, gp: { pts: line([[0.28, 0.92], [0.05, 0.72], [0.05, 0.28], [0.28, 0.08]]), pair: "x" } },
    { key: "straight", n: "Straight line", h: "Start from two points", a: 3.4, gp: { pts: line([[0.04, 0.8], [0.96, 0.8]]) } } ]
