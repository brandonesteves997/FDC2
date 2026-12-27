// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// S3v: one 3D tilt for every item (gauges, buttons, cards, pictures, widgets ...), always around the item's centre.
// Two angles, each -85 to 85 degrees (85 is practically edge-on):
//   lr: turn left / right. Positive: the right side goes away, the left side comes towards you.
//   ud: tilt up / down. Positive: the top goes away (leans back), the bottom comes towards you.
// Kept in the item's fx as tiltlr and tiltud. Older themes are read too: a card's ctilt (left/right, ctiltdeg), a
// gauge's own tilt (cluster.tilt left/right, tiltdeg) and the buttons' lean (cluster.btilt slight/strong, btiltdeg).

var MAX = 85

function num(v) { return v !== undefined && v !== null && v !== "" && !isNaN(Number(v)) ? Number(v) : undefined }
function clamp(a) { return Math.max(-MAX, Math.min(MAX, a)) }

// [lr, ud] in degrees for an item (its cfg), new settings first, else what an older theme had
function angles(cfg) {
    cfg = cfg || {}
    var fx = cfg.fx || {}, cl = cfg.cluster || {}
    var lr = num(fx.tiltlr), ud = num(fx.tiltud)
    if (lr === undefined) {
        if (fx.ctilt === "left" || fx.ctilt === "right") lr = (fx.ctilt === "left" ? -1 : 1) * (num(fx.ctiltdeg) || 16)
        else if (cl.tilt === "left" || cl.tilt === "right") lr = (cl.tilt === "left" ? -1 : 1) * (num(cl.tiltdeg) || 16)
        else lr = 0
    }
    if (ud === undefined) {
        if (cfg.type === "controls" && (cl.btilt === "slight" || cl.btilt === "strong")) ud = num(cl.btiltdeg) || (cl.btilt === "strong" ? 28 : 14)
        else ud = 0
    }
    return [clamp(lr), clamp(ud)]
}

// an item laid onto four corners instead (Studio: 3D tilt > Match lines on screen): fx.quad = where its top left, top right,
// bottom right and bottom left go, each x, y in shares of its own box. It then sits exactly on them, whatever their shape;
// the two angles are not used.
function quad(cfg) {
    var q = cfg && cfg.fx ? cfg.fx.quad : null
    if (!q || q.length !== 8) return null
    var o = []; for (var i = 0; i < 8; ++i) { var v = Number(q[i]); if (isNaN(v)) return null; o.push(v) }
    return convex(o) ? o : null
}
function convex(q) {                             // four corners that go round the same way with no fold in them
    for (var i = 0; i < 4; ++i) {
        var a = i * 2, b = (i + 1) % 4 * 2, c = (i + 2) % 4 * 2, ux = q[b] - q[a], uy = q[b + 1] - q[a + 1], vx = q[c] - q[b], vy = q[c + 1] - q[b + 1]
        if (ux * vy - uy * vx < 0.02 * Math.sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy)) + 1e-9) return false
    }
    return true
}
// the eight numbers that take a flat unit square onto q: x' = (a x + b y + c) / (g x + h y + 1), y' = (d x + e y + f) / the same
function warp(q) {
    var dx1 = q[2] - q[4], dx2 = q[6] - q[4], dx3 = q[0] - q[2] + q[4] - q[6], dy1 = q[3] - q[5], dy2 = q[7] - q[5], dy3 = q[1] - q[3] + q[5] - q[7]
    var n = dx1 * dy2 - dx2 * dy1, g = (dx3 * dy2 - dx2 * dy3) / n, h = (dx1 * dy3 - dx3 * dy1) / n
    return [q[2] - q[0] + g * q[2], q[6] - q[0] + h * q[6], q[0], q[3] - q[1] + g * q[3], q[7] - q[1] + h * q[7], q[1], g, h]
}
function warped(k, x, y) { var z = k[6] * x + k[7] * y + 1; return [(k[0] * x + k[1] * y + k[2]) / z, (k[3] * x + k[4] * y + k[5]) / z] }
function quadMatrix(Qt, w, h, q) {
    if (!(w > 0 && h > 0)) return Qt.matrix4x4()
    var k = warp(q)
    return Qt.matrix4x4(k[0], k[1] * w / h, 0, k[2] * w,  k[3] * h / w, k[4], 0, k[5] * h,  0, 0, 1, 0,  k[6] / w, k[7] / h, 0, 1)
}
// for a sub menu round a button on four corners: the lean at the button's middle, without the far end blowing up
function quadPlane(Qt, cx, cy, w, h, rot, q) {
    var k = warp(q), z = (k[6] + k[7]) / 2 + 1, m = warped(k, 0.5, 0.5), r = rot * Math.PI / 180
    var a = (k[0] - k[6] * m[0]) / z, b = (k[1] - k[7] * m[0]) / z * w / h, c = (k[3] - k[6] * m[1]) / z * h / w, d = (k[4] - k[7] * m[1]) / z
    var to = Qt.matrix4x4(1, 0, 0, cx + (m[0] - 0.5) * w, 0, 1, 0, cy + (m[1] - 0.5) * h, 0, 0, 1, 0, 0, 0, 0, 1), from = Qt.matrix4x4(1, 0, 0, -cx, 0, 1, 0, -cy, 0, 0, 1, 0, 0, 0, 0, 1)
    return to.times(Qt.matrix4x4(a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)).times(Qt.matrix4x4(Math.cos(r), -Math.sin(r), 0, 0, Math.sin(r), Math.cos(r), 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)).times(from)
}

// the same lean, and the item's turn, for something bigger that belongs to it (a sub menu round its button): about the
// point cx, cy, for a drawing up to `far` away from it. The viewer steps back for the bigger drawing, so it lies in the
// button's own plane without the far end blowing up.
function plane(Qt, cx, cy, far, rot, lr, ud) {
    if (rot === 0 && lr === 0 && ud === 0) return Qt.matrix4x4()
    var a = lr * Math.PI / 180, b = ud * Math.PI / 180, r = rot * Math.PI / 180, d = 5 * Math.max(1, far)
    var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b)
    var lean = Qt.matrix4x4(ca, sa * sb, 0, 0,  0, cb, 0, 0,  0, 0, 1, 0,  sa / d, -sb * ca / d, 0, 1)
    var turn = Qt.matrix4x4(Math.cos(r), -Math.sin(r), 0, 0,  Math.sin(r), Math.cos(r), 0, 0,  0, 0, 1, 0,  0, 0, 0, 1)
    var to = Qt.matrix4x4(1, 0, 0, cx, 0, 1, 0, cy, 0, 0, 1, 0, 0, 0, 0, 1), from = Qt.matrix4x4(1, 0, 0, -cx, 0, 1, 0, -cy, 0, 0, 1, 0, 0, 0, 0, 1)
    return to.times(lean).times(turn).times(from)
}

// the 2D perspective transform for a w x h item turned lr and tilted ud around its centre. The viewer stands
// 2.5 x the item's longer side away, so a small item and a big one lean alike (Qt's own Rotation always uses 1024 px,
// which looks flat on small items and wild on big ones). Returns a Qt matrix4x4.
function matrix(Qt, w, h, lr, ud) {
    if (!(w > 0 && h > 0) || (lr === 0 && ud === 0)) return Qt.matrix4x4()
    var a = lr * Math.PI / 180, b = ud * Math.PI / 180
    var d = 2.5 * Math.max(w, h)
    var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b)
    var cx = w / 2, cy = h / 2
    // about the centre (x, y measured from it):  X = x cos a + y sin a sin b,  Y = y cos b,
    // Z (towards the viewer) = -x sin a + y sin b cos a,  seen at  d / (d - Z)
    var m = Qt.matrix4x4(ca, sa * sb, 0, 0,
                         0,  cb,      0, 0,
                         0,  0,       1, 0,
                         sa / d, -sb * ca / d, 0, 1)
    var to = Qt.matrix4x4(1, 0, 0, cx, 0, 1, 0, cy, 0, 0, 1, 0, 0, 0, 0, 1)
    var from = Qt.matrix4x4(1, 0, 0, -cx, 0, 1, 0, -cy, 0, 0, 1, 0, 0, 0, 0, 1)
    return to.times(m).times(from)
}

// where a part [x0, y0, x1, y1] (shares of a w x h item) lands once the item leans: the box round it, in the same shares
function leanBox(p, w, h, lr, ud) {
    var a = lr * Math.PI / 180, b = ud * Math.PI / 180, d = 2.5 * Math.max(w, h), ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b), o = [1e9, 1e9, -1e9, -1e9]
    ;[[p[0], p[1]], [p[2], p[1]], [p[2], p[3]], [p[0], p[3]]].forEach(function (q) {
        var x = (q[0] - 0.5) * w, y = (q[1] - 0.5) * h, z = 1 + (x * sa - y * sb * ca) / d, X = (x * ca + y * sa * sb) / z / w + 0.5, Y = y * cb / z / h + 0.5
        o = [Math.min(o[0], X), Math.min(o[1], Y), Math.max(o[2], X), Math.max(o[3], Y)] })
    return o
}
