.pragma library
// 3D tilt > Match lines on screen: works out the turn, the two leans and the size of an item from a pin on a corner of
// something drawn in the picture and the two edges that leave it (and, if it is placed, the corner across).
// It is Tilt.matrix() run backwards: the item's corners are leaned exactly as the head unit does it, and the angles are
// moved until they land on the pins. Lengths are in any one unit (the Studio uses the height of the screen), y down.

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

function solve(A, b) {                                        // A x = b, by elimination
    var n = b.length, i, j, k
    for (i = 0; i < n; ++i) {
        var p = i
        for (j = i + 1; j < n; ++j) if (Math.abs(A[j][i]) > Math.abs(A[p][i])) p = j
        if (Math.abs(A[p][i]) < 1e-14) return null
        var t = A[i]; A[i] = A[p]; A[p] = t; t = b[i]; b[i] = b[p]; b[p] = t
        for (j = i + 1; j < n; ++j) {
            var f = A[j][i] / A[i][i]
            for (k = i; k < n; ++k) A[j][k] -= f * A[i][k]
            b[j] -= f * b[i]
        }
    }
    for (i = n - 1; i >= 0; --i) { for (j = i + 1; j < n; ++j) b[i] -= A[i][j] * b[j]; b[i] /= A[i][i] }
    return b
}

// from a start, moves the seven numbers (centre, turn, leans, log sizes) until the corners land on the pins. Several
// answers can fit three pins, so a small pull towards the lean the item has now picks the nearest one (the simplest, when
// it stands straight).
function fitFrom(v, q, use, size, l0, u0) {
    var PULL = 0.004, LIM = 80 * Math.PI / 180
    function res(v) {
        var c = corners(v[0], v[1], Math.exp(v[5]), Math.exp(v[6]), v[2], v[3], v[4]), r = []
        for (var i = 0; i < 4; ++i) if (use[i]) r.push((c[i][0] - q[i][0]) / size, (c[i][1] - q[i][1]) / size)
        r.push(PULL * (v[3] - l0), PULL * (v[4] - u0))
        return r
    }
    function sum(r) { return r.reduce(function (a, x) { return a + x * x }, 0) }
    function miss(r) { return sum(r.slice(0, r.length - 2)) }
    var r = res(v), cost = sum(r), mu = 1e-3, n = v.length
    for (var it = 0; it < 80; ++it) {
        var J = [], i, j, k
        for (j = 0; j < n; ++j) { var w = v.slice(); w[j] += 1e-6; var rr = res(w); J.push(rr.map(function (x, m) { return (x - r[m]) / 1e-6 })) }
        var N = [], g = []
        for (j = 0; j < n; ++j) {
            N.push([]); g.push(0)
            for (k = 0; k < n; ++k) { var s = 0; for (i = 0; i < r.length; ++i) s += J[j][i] * J[k][i]; N[j].push(s) }
            for (i = 0; i < r.length; ++i) g[j] -= J[j][i] * r[i]
        }
        var moved = false
        for (var t = 0; t < 12 && !moved; ++t) {
            var step = solve(N.map(function (row, a) { return row.map(function (x, b2) { return a === b2 ? x * (1 + mu) + mu * 1e-6 : x }) }), g.slice())
            if (step) {
                var nv = v.map(function (x, a) { return x + step[a] })
                nv[3] = Math.max(-LIM, Math.min(LIM, nv[3])); nv[4] = Math.max(-LIM, Math.min(LIM, nv[4]))
                var nr = res(nv), nc = sum(nr)
                if (nc < cost) { var gain = cost - nc; v = nv; r = nr; cost = nc; mu = Math.max(1e-9, mu / 6); moved = true; if (gain < 1e-14) return { v: v, cost: cost, miss: miss(r) } }
            }
            if (!moved) mu *= 6
        }
        if (!moved) break
    }
    return { v: v, cost: cost, miss: miss(r) }
}

// pin: the corner. a, b: the far ends of its two edges. d: the corner across, or null when it has not been placed.
// now: the item's { rot, lr, ud } in degrees: it stays the same way up, and of two leans that fit, the nearer one is used
// (other: true = the other one). Returns null when the lines are too short or run along each other, else
// { rot, lr, ud (degrees), cx, cy, w, h, d (where the corner across comes out), off (how far the pins are missed by,
//   part of the shape's size), two (there is another lean that fits as well) }
function match(pin, a, b, d, now, other) {
    var ux = a[0] - pin[0], uy = a[1] - pin[1], vx = b[0] - pin[0], vy = b[1] - pin[1]
    var lu = Math.hypot(ux, uy), lv = Math.hypot(vx, vy), cross = ux * vy - uy * vx
    if (lu < 1e-4 || lv < 1e-4 || Math.abs(cross) < 0.06 * lu * lv) return null
    var across = d || [a[0] + b[0] - pin[0], a[1] + b[1] - pin[1]]
    var ring = cross > 0 ? [pin, a, across, b] : [pin, b, across, a]      // clockwise from the pin
    var up = Math.round((now.rot || 0) / 90) * Math.PI / 2, best = -9, k0 = 0, k, i
    function unit(x, y) { var l = Math.hypot(x, y) || 1; return [x / l, y / l] }
    for (k = 0; k < 4; ++k) {                                  // which corner is the pin on? the one that keeps the item upright
        var c = [0, 1, 2, 3].map(function (i) { return ring[(i - k + 4) % 4] })
        var ex = unit(c[1][0] - c[0][0] + c[2][0] - c[3][0], c[1][1] - c[0][1] + c[2][1] - c[3][1])
        var ey = unit(c[3][0] - c[0][0] + c[2][0] - c[1][0], c[3][1] - c[0][1] + c[2][1] - c[1][1])
        var s = ex[0] * Math.cos(up) + ex[1] * Math.sin(up) - ey[0] * Math.sin(up) + ey[1] * Math.cos(up)
        if (s > best) { best = s; k0 = k }
    }
    var q = [0, 1, 2, 3].map(function (i) { return ring[(i - k0 + 4) % 4] })
    var use = [0, 1, 2, 3].map(function (i) { return d ? true : (i - k0 + 4) % 4 !== 2 })
    var size = Math.max(lu, lv)
    var w0 = (Math.hypot(q[1][0] - q[0][0], q[1][1] - q[0][1]) + Math.hypot(q[2][0] - q[3][0], q[2][1] - q[3][1])) / 2
    var h0 = (Math.hypot(q[3][0] - q[0][0], q[3][1] - q[0][1]) + Math.hypot(q[2][0] - q[1][0], q[2][1] - q[1][1])) / 2
    var rot0 = Math.atan2(q[1][1] - q[0][1] + q[2][1] - q[3][1], q[1][0] - q[0][0] + q[2][0] - q[3][0])
    var cx = (q[0][0] + q[1][0] + q[2][0] + q[3][0]) / 4, cy = (q[0][1] + q[1][1] + q[2][1] + q[3][1]) / 4
    var out = [], l0 = (now.lr || 0) * Math.PI / 180, u0 = (now.ud || 0) * Math.PI / 180
    ;[[l0 + 0.01, u0 + 0.01], [-l0 - 0.01, -u0 - 0.01], [0.4, 0.4], [-0.4, -0.4], [0.4, -0.4], [-0.4, 0.4], [0.02, 0.01]].forEach(function (s) {
        var f = fitFrom([cx, cy, rot0, s[0], s[1], Math.log(w0), Math.log(h0)], q, use, size, l0, u0)
        for (var i = 0; i < out.length; ++i) if (Math.abs(out[i].v[3] - f.v[3]) < 0.02 && Math.abs(out[i].v[4] - f.v[4]) < 0.02) return
        out.push(f)
    })
    out.sort(function (x, y) { return x.miss - y.miss })
    var lo = out[0].miss, fits = out.filter(function (f) { return f.miss < lo * 1.35 + 2e-6 })
    var D = 180 / Math.PI
    function far(f) { return Math.hypot(f.v[3] * D - (now.lr || 0), f.v[4] * D - (now.ud || 0)) }
    fits.sort(function (x, y) { return far(x) - far(y) })
    // the other lean: one that goes the opposite way (none for something seen straight on)
    var a0 = fits[0].v[3], b0 = fits[0].v[4]
    var others = Math.hypot(a0, b0) * D < 1 ? [] : fits.filter(function (f) { return f.v[3] * a0 + f.v[4] * b0 < 0 && Math.hypot(f.v[3], f.v[4]) * D > 1 })
    others.sort(function (x, y) { return Math.hypot(x.v[3], x.v[4]) - Math.hypot(y.v[3], y.v[4]) })
    var v = (other && others.length ? others[0] : fits[0]).v, w = Math.exp(v[5]), h = Math.exp(v[6])
    var c4 = corners(v[0], v[1], w, h, v[2], v[3], v[4]), off = 0
    for (i = 0; i < 4; ++i) if (use[i]) off = Math.max(off, Math.hypot(c4[i][0] - q[i][0], c4[i][1] - q[i][1]) / size)
    function r1(x) { return Math.round(x * 10) / 10 + 0 }
    return { rot: r1(((v[2] * D + 540) % 360 + 360) % 360 - 180), lr: r1(v[3] * D), ud: r1(v[4] * D), cx: v[0], cy: v[1], w: w, h: h,
             d: c4[(k0 + 2) % 4], off: off, two: others.length > 0 }
}
