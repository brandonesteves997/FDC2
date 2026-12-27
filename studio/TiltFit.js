// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
.import "qrc:/FDC2/Tilt.js" as Tilt
// 3D tilt > Match lines on screen: where a leaned item's points show, and laying an item onto four corners.
// Lengths are in any one unit (the Studio uses the height of the screen), y down.

var CORNERS = [[-1, -1], [1, -1], [1, 1], [-1, 1]]            // top left, top right, bottom right, bottom left

// where the four corners of a w x h item centred on cx, cy show, turned by rot and leaned by lr, ud (radians): the
// turn comes first, then the lean, seen from 2.5 x its longer side (Tilt.js)
// (at: a point of the item instead, from -1, -1 its top left to 1, 1 its bottom right)
function at(cx, cy, w, h, rot, lr, ud, kx, ky) {
    var ca = Math.cos(lr), sa = Math.sin(lr), cb = Math.cos(ud), sb = Math.sin(ud), cr = Math.cos(rot), sr = Math.sin(rot)
    var px = kx * w / 2, py = ky * h / 2, x = px * cr - py * sr, y = px * sr + py * cr
    var z = Math.max(0.05, 1 + (sa * x - sb * ca * y) / (2.5 * Math.max(w, h)))
    return [cx + (ca * x + sa * sb * y) / z, cy + cb * y / z]
}
function corners(cx, cy, w, h, rot, lr, ud) { return CORNERS.map(function (k) { return at(cx, cy, w, h, rot, lr, ud, k[0], k[1]) }) }

// the same for an item as it stands (its fx: turned, leaned, or laid onto four corners)
function on(o, cx, cy, w, h, kx, ky) {
    var R = Math.PI / 180, r = Number((o.fx || {}).rot || 0) * R, q = Tilt.quad(o), t = Tilt.angles(o)
    if (!q) return at(cx, cy, w, h, r, t[0] * R, t[1] * R, kx, ky)
    var px = kx * w / 2, py = ky * h / 2, p = Tilt.warped(Tilt.warp(q), (px * Math.cos(r) - py * Math.sin(r)) / w + 0.5, (px * Math.sin(r) + py * Math.cos(r)) / h + 0.5)
    return [cx + (p[0] - 0.5) * w, cy + (p[1] - 0.5) * h]
}

// pin: a corner. a, b: the corners next to it. d: the corner across, or null while it has not been placed (then it is where a
// flat parallelogram has it). rot: the item's turn, so it stays the same way up. Returns the four corners as the item's top
// left, top right, bottom right, bottom left, or null when they fold over or lie on one line
function match(pin, a, b, d, rot) {
    var cross = (a[0] - pin[0]) * (b[1] - pin[1]) - (a[1] - pin[1]) * (b[0] - pin[0]), across = d || [a[0] + b[0] - pin[0], a[1] + b[1] - pin[1]]
    var ring = cross > 0 ? [pin, a, across, b] : [pin, b, across, a], up = (rot || 0) * Math.PI / 180, best = -9, out = null
    function unit(x, y) { var l = Math.hypot(x, y) || 1; return [x / l, y / l] }
    for (var k = 0; k < 4; ++k) {
        var c = [0, 1, 2, 3].map(function (i) { return ring[(i - k + 4) % 4] })
        var ex = unit(c[1][0] - c[0][0] + c[2][0] - c[3][0], c[1][1] - c[0][1] + c[2][1] - c[3][1]), ey = unit(c[3][0] - c[0][0] + c[2][0] - c[1][0], c[3][1] - c[0][1] + c[2][1] - c[1][1])
        var s = ex[0] * Math.cos(up) + ex[1] * Math.sin(up) - ey[0] * Math.sin(up) + ey[1] * Math.cos(up)
        if (s > best) { best = s; out = c }
    }
    return Tilt.convex([].concat.apply([], out)) ? out : null
}
// an item for the corners c: its box (round them all, in shares of a screen `ratio` wide and 1 high) and its fx.quad
function box(c, ratio) {
    var X = c.map(function (p) { return p[0] / ratio }), Y = c.map(function (p) { return p[1] })
    function r5(v) { return Math.round(v * 100000) / 100000 }
    var x = Math.max(0, Math.min.apply(null, X)), y = Math.max(0, Math.min.apply(null, Y)), w = Math.min(1, Math.max.apply(null, X)) - x, h = Math.min(1, Math.max.apply(null, Y)) - y
    w = r5(Math.max(0.06, w)); h = r5(Math.max(0.06, h)); x = r5(Math.min(1 - w, x)); y = r5(Math.min(1 - h, y))       // no item is smaller than this, or off the screen
    var q = []; for (var i = 0; i < 4; ++i) q.push(r5((X[i] - x) / w), r5((Y[i] - y) / h))
    return { x: x, y: y, w: w, h: h, quad: q }
}
