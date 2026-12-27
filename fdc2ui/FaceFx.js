// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// S3: shared drawing for a gauge face's own shape (so effects stay inside the element) and for cards.
//   geom(shape, w, h): centre / radius (round shapes) and bounding box of the face outline, matching Gauge.regionPath
//   arcBand(c, w, h, rev): the open arc's band (the arc gauge's own track, with round ends)
//   pattern(c, k, w, h, col, st): face patterns (grid, dots, lines, diag, cross, carbon, brushed, hex, checker)
//   glow(c, o): glow inside the outline, outside it (into whatever is behind), both, or from the centre out
// Colours are passed in as { r, g, b, a } (a QML color) and built with the rgba function the caller gives.

function geom(s, w, h) {
    var cx = w / 2, cy = h / 2, r = 0
    if (s === "circle") r = Math.min(w, h) * 0.47
    else if (s === "arc") r = Math.min(w, h) * 0.475
    else if (s === "twin") r = Math.min(w * 0.44, h * 0.46)
    else if (s === "wing") { r = Math.min(w * 0.42, h * 0.78); cy = h * 0.97 }
    else if (s === "semi") { r = Math.min(w * 0.47, h * 0.85); cy = h * 0.9 }
    if (r > 0) {
        var half = s === "wing" || s === "semi"
        return { round: true, cx: cx, cy: cy, r: r, x: cx - r, y: cy - r, w: 2 * r, h: half ? r : 2 * r }
    }
    var mg = Math.min(w, h) * 0.03
    return { round: false, cx: cx, cy: cy, r: 0, x: mg, y: mg, w: w - 2 * mg, h: h - 2 * mg }
}

// the arc gauge's band: radius 0.43 m, line 0.085 m, from 135 deg round 270 deg (as drawn by the arc gauge)
function arcBand(c, w, h, rev) {
    var m = Math.min(w, h), r = m * 0.43, lw = m * 0.085 * 1.2, cx = w / 2, cy = h / 2
    var a0 = Math.PI * 0.75, a1 = a0 + Math.PI * 1.5, ro = r + lw / 2, ri = r - lw / 2
    var ex = cx + r * Math.cos(a1), ey = cy + r * Math.sin(a1), sx = cx + r * Math.cos(a0), sy = cy + r * Math.sin(a0)
    if (!rev) {
        c.moveTo(cx + ro * Math.cos(a0), cy + ro * Math.sin(a0))
        c.arc(cx, cy, ro, a0, a1, false)
        c.arc(ex, ey, lw / 2, a1, a1 + Math.PI, false)
        c.arc(cx, cy, ri, a1, a0, true)
        c.arc(sx, sy, lw / 2, a0 + Math.PI, a0 + 2 * Math.PI, false)
    } else {
        c.moveTo(cx + ri * Math.cos(a0), cy + ri * Math.sin(a0))
        c.arc(sx, sy, lw / 2, a0 + Math.PI, a0, true)
        c.arc(cx, cy, ro, a0, a1, false)
        c.arc(ex, ey, lw / 2, a1, a1 + Math.PI, false)
        c.arc(cx, cy, ri, a1, a0, true)
    }
    c.closePath()
}

// S3g: opt = { horizon: 0..1 (how far down the horizon sits), col2: the second colour (sky) } for persp / sunset
function perspGrid(c, w, h, hy, st, stroke) {
    var vx = w / 2, n = Math.ceil(w / st) + 4, rows = Math.max(4, Math.round((h - hy) / st * 1.6))
    c.strokeStyle = stroke
    for (var i = -n; i <= n; ++i) {                      // lines running to the vanishing point on the horizon
        c.beginPath(); c.moveTo(vx + i * st * 0.35, hy); c.lineTo(vx + i * st * 2.4, h); c.stroke()
    }
    for (var j = 1; j <= rows; ++j) {                    // cross lines, closer together towards the horizon
        var yy = hy + (h - hy) * Math.pow(j / rows, 2)
        c.beginPath(); c.moveTo(0, yy); c.lineTo(w, yy); c.stroke()
    }
    c.beginPath(); c.moveTo(0, hy); c.lineTo(w, hy); c.stroke()
}
function pattern(c, k, w, h, col, st, rgba, opt) {
    c.strokeStyle = rgba(col.r, col.g, col.b, col.a * 0.9); c.fillStyle = c.strokeStyle
    c.lineWidth = Math.max(1, st * 0.05)
    var x, y, r = Math.max(1.6, st * 0.11)
    var hz = opt && opt.horizon !== undefined ? Math.max(0.05, Math.min(0.95, opt.horizon)) : 0.55, c2 = opt && opt.col2 ? opt.col2 : null
    if (k === "persp") {                                 // S3g: a perspective grid running to the horizon, faint sky above
        var hyP = h * hz
        if (c2) { var sk = c.createLinearGradient(0, 0, 0, hyP); sk.addColorStop(0, rgba(c2.r, c2.g, c2.b, 0)); sk.addColorStop(1, rgba(c2.r, c2.g, c2.b, c2.a * col.a * 0.6))
                  c.fillStyle = sk; c.fillRect(0, 0, w, hyP) }
        perspGrid(c, w, h, hyP, st, rgba(col.r, col.g, col.b, col.a * 0.9))
        return
    }
    if (k === "sunset") {                                // S3g: sky, a striped setting sun on the horizon, grid below
        var hyS = h * hz, sky = c2 || { r: 0.55, g: 0.1, b: 0.55, a: 1 }
        var gs = c.createLinearGradient(0, 0, 0, hyS)
        gs.addColorStop(0, rgba(sky.r * 0.25, sky.g * 0.25, sky.b * 0.25, col.a * sky.a)); gs.addColorStop(1, rgba(sky.r, sky.g, sky.b, col.a * sky.a))   // S3g: the sky's own see-through
        c.fillStyle = gs; c.fillRect(0, 0, w, hyS)
        var sr = Math.min(w, hyS * 1.6) * 0.32, scx = w / 2
        // S3g: no clipping (a clip set inside a scaled canvas could shift the dial's own outline): the sun is a half
        // disc above the horizon, and its stripes are drawn in the sky's colour, each only as wide as the sun there
        var gsun = c.createLinearGradient(0, hyS - sr, 0, hyS), sun = opt && opt.sun ? opt.sun : { r: 1, g: 0.78, b: 0.3, a: 1 }
        gsun.addColorStop(0, rgba(Math.min(1, sun.r * 1.15 + 0.1), Math.min(1, sun.g * 1.15 + 0.1), Math.min(1, sun.b * 1.15 + 0.1), col.a * sun.a))
        gsun.addColorStop(1, rgba(sun.r * 0.85, sun.g * 0.6, sun.b * 0.7, col.a * sun.a))      // S3g: the sun's own see-through
        c.fillStyle = gsun; c.beginPath(); c.moveTo(scx - sr, hyS); c.arc(scx, hyS, sr, Math.PI, 0); c.closePath(); c.fill()
        c.fillStyle = gs
        for (var si = 0; si < 5; ++si) {
            var sy = hyS - sr * (0.08 + si * 0.11), sh = sr * (0.025 + si * 0.012), dy = hyS - (sy - sh)
            var hw = Math.sqrt(Math.max(0, sr * sr - dy * dy))
            c.fillRect(scx - hw, sy - sh, hw * 2, sh)
        }
        c.lineWidth = Math.max(1, st * 0.05)
        perspGrid(c, w, h, hyS, st, rgba(col.r, col.g, col.b, col.a * 0.8))
        return
    }
    if (k === "grid") {
        for (x = st; x < w; x += st) { c.beginPath(); c.moveTo(x, 0); c.lineTo(x, h); c.stroke() }
        for (y = st; y < h; y += st) { c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke() }
    } else if (k === "dots") {
        for (x = st; x < w; x += st) for (y = st; y < h; y += st) { c.beginPath(); c.arc(x, y, r * 1.2, 0, Math.PI * 2); c.fill() }
    } else if (k === "lines") {
        for (y = st * 0.5; y < h; y += st * 0.5) { c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke() }
    } else if (k === "diag") {
        for (x = -h; x < w; x += st * 0.7) { c.beginPath(); c.moveTo(x, h); c.lineTo(x + h, 0); c.stroke() }
    } else if (k === "cross") {
        var a = st * 0.18
        for (x = st; x < w; x += st) for (y = st; y < h; y += st) {
            c.beginPath(); c.moveTo(x - a, y); c.lineTo(x + a, y); c.moveTo(x, y - a); c.lineTo(x, y + a); c.stroke() }
    } else if (k === "carbon") {                      // carbon-fibre weave: small twill squares
        var cq = Math.max(3, st * 0.16), cx = 0, cy
        for (x = 0; x < w; x += cq, ++cx) { cy = 0; for (y = 0; y < h; y += cq, ++cy) {
            c.globalAlpha = ((cx + cy) % 2 === 0) ? 0.55 : 0.2
            c.fillRect(x, y, cq, cq * 0.5); c.globalAlpha = ((cx + cy) % 2 === 0) ? 0.2 : 0.55; c.fillRect(x, y + cq * 0.5, cq, cq * 0.5) } }
        c.globalAlpha = 1
    } else if (k === "brushed") {                     // brushed metal: many fine horizontal strokes of uneven strength
        for (y = 0; y < h; y += 2) { c.globalAlpha = 0.25 + 0.75 * (((y * 7919) % 13) / 13); c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke() }
        c.globalAlpha = 1
    } else if (k === "hex") {                         // hexagon mesh
        var hr = st * 0.5, hw = hr * 1.732, hrow = 0
        for (y = 0; y < h + hr; y += hr * 1.5, ++hrow)
            for (x = (hrow % 2) * hw * 0.5; x < w + hw; x += hw) {
                c.beginPath()
                for (var hi = 0; hi < 6; ++hi) { var ha = Math.PI / 6 + hi * Math.PI / 3; c.lineTo(x + hr * Math.cos(ha), y + hr * Math.sin(ha)) }
                c.closePath(); c.stroke() }
    } else if (k === "checker") {
        var q = st * 0.5, ix = 0, iy
        for (x = 0; x < w; x += q, ++ix) { iy = 0; for (y = 0; y < h; y += q, ++iy) if ((ix + iy) % 2 === 0) c.fillRect(x, y, q, q) }
    }
}

// o: { dir: in | out | both | centre, col, a (0..1), g (geom), M (room outside, px), path(c) (begins the outline), rgba }
function glow(c, o) {
    var col = o.col, a = o.a, f = o.g, M = Math.max(2, o.M)
    function cc(x) { return o.rgba(col.r, col.g, col.b, Math.max(0, Math.min(1, x))) }
    var dir = o.dir || "in"
    if (dir === "out" || dir === "both") {             // out from the edge into what is behind
        // S3e: built from a few soft strokes, widest and faintest first. The old version used the canvas's blurred
        // shadow, which on a PC drawing without a graphics card took so long the Studio froze.
        c.save(); c.lineJoin = "round"
        var passes = 6
        for (var pi = passes; pi >= 1; --pi) {
            var t = pi / passes
            c.lineWidth = Math.max(2, M * 1.7 * t)
            c.strokeStyle = cc(a * 0.55 * (1.15 - t))
            o.path(c); c.stroke()
        }
        c.lineWidth = Math.max(2, M * 0.16); c.strokeStyle = cc(a * 1.4)
        o.path(c); c.stroke()
        c.restore()
        c.save(); c.globalCompositeOperation = "destination-out"; c.fillStyle = "#000000"; o.path(c); c.fill(); c.restore()   // nothing inside
    }
    if (dir === "in" || dir === "both") {              // from the edge inwards, inside the element only
        c.save(); o.path(c); c.clip()
        if (f.round) {
            var gr = c.createRadialGradient(f.cx, f.cy, f.r * 0.6, f.cx, f.cy, f.r)
            gr.addColorStop(0, cc(0)); gr.addColorStop(1, cc(a * 1.4))
            c.fillStyle = gr; c.fillRect(f.x - 2, f.y - 2, f.w + 4, f.round && f.h < f.w ? f.h + 4 : f.h + 4)
        } else {
            // S3u: soft strokes along the element's own outline, clipped inside it, so the glow hugs every edge of
            // any shape (slant, pill, hexagon ...), not the box around it
            var d = Math.min(f.w, f.h) * 0.24, np = 16
            c.lineJoin = "round"
            for (var qi = np; qi >= 1; --qi) {
                var q = qi / np
                c.lineWidth = Math.max(2, 2 * d * q)
                c.strokeStyle = cc(a * 0.2 * (1.05 - q))
                o.path(c); c.stroke()
            }
        }
        c.restore()
    }
    if (dir === "centre") {                            // from the middle out, inside the element only
        c.save(); o.path(c); c.clip()
        var R = Math.max(f.w, f.h) * 0.62
        var gc = c.createRadialGradient(f.cx, f.cy, 0, f.cx, f.cy, R)
        gc.addColorStop(0, cc(a * 1.3)); gc.addColorStop(1, cc(0))
        c.fillStyle = gc; c.fillRect(f.x - 2, f.y - 2, f.w + 4, f.h + 4)
        c.restore()
    }
}
