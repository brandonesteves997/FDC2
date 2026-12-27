// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "PathShape.js" as PS
import "GaugeStyles.js" as GS

// A gauge along a line of your own (cluster.gp, PathShape.js): every line style, its scale, its head and its number.
Item {
    id: r
    property var g
    readonly property var cl: g.cl
    readonly property var gp: g.gp
    readonly property real m: Math.min(width, height)
    readonly property real lw: Math.max(2, m * 0.075 * g.num(cl.gp_w, 1))
    readonly property string form: { var k = cl.pathv || "round"; return GS.has(k) ? k : "round" }
    readonly property var geos: { var a = [], k = r.key; if (!PS.has(gp) || width < 6 || height < 6) return a; a.push(PS.build(gp, width, height)); if (gp.pair) a.push(PS.build(PS.mirrored(gp, gp.pair), width, height)); return a }
    readonly property int grow: cl.gp_side === "out" ? 1 : cl.gp_side === "in" ? -1 : 0       // where the thickness goes
    readonly property string key: JSON.stringify([gp, width, height])
    readonly property string look: JSON.stringify([form, cl.gp_w, cl.gp_tick, cl.gp_num, cl.gp_turn, cl.gp_skip, cl.gp_from, cl.gp_track, cl.gp_ends, cl.gp_head, cl.gp_hub, cl.gp_fill, cl.gp_numsz, cl.gp_side])
    // how many steps the scale has: as many as there is room for, unless the Data tab says
    readonly property int steps: {
        var d = g.lv("divs", 0); if (d > 0) return Math.round(d); if (g.evenRpm) return g.nLab(6)
        var L = geos.length ? geos[0].len : 1, fs = Math.max(7, m * 0.08), span = g.maxV - g.spec.min, room = Math.max(2, Math.floor(L / (fs * 3.2))), best = 0
        ;[1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000].forEach(function (s) { var n = span / s; if (n <= Math.min(12, room) && n > best && Math.abs(n - Math.round(n)) < 0.001) best = Math.round(n) })
        return best > 1 ? best : Math.max(2, Math.min(6, room))
    }
    Canvas {
        id: cv
        anchors.fill: parent
        readonly property string k: [r.key, r.look, r.steps, g.gaugeColourKey, Math.round(g.dfrac * 1500), g.stale, g.swKey, g.segKey, g.styleKey, g.limKey, g.glowOn, g.pGlow, g.pDepth, g.mirrorX, g.mirrorY].join("|")
        onKChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset()
            var G = r.geos, w = width, h = height, cl = r.cl, f = g.stale ? 0 : g.dfrac, lw = r.lw
            if (G.length === 0) return
            var redF = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / (g.maxV - g.spec.min) : 2
            var from = cl.gp_from === "centre" ? 0.5 : cl.gp_from === "zero" ? Math.max(0, Math.min(1, -g.spec.min / (g.maxV - g.spec.min))) : 0
            G.forEach(function (o, gi) {
                var side = PS.outside(o), line = { corners: o.corners, dist: o.dist, closed: o.closed, len: o.len, flip: side < 0, side: r.grow, at: o.at, w: o.w, track: cl.gp_track || "", from: from }
                if (cl.gp_fill === true) { c.beginPath(); PS.trace(c, gi ? PS.mirrored(r.gp, r.gp.pair) : r.gp, w, h); c.closePath(); c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.28); c.fill() }
                GS.draw(c, Qt, g, line, lw, r.form, true)
                if (cl.gp_ends === true && !r.gp.closed) {                       // both ends fade away
                    c.save(); c.globalCompositeOperation = "destination-out"; c.lineCap = "butt"; c.lineWidth = lw * 4 * Math.max(o.w(0), 1)
                    for (var i = 0; i < 14; ++i) [0, 1].forEach(function (e) {
                        var a = o.at(e ? 1 - i * 0.012 : i * 0.012), b = o.at(e ? 1 - (i + 1) * 0.012 : (i + 1) * 0.012); c.strokeStyle = Qt.rgba(0, 0, 0, 1 - i / 14)
                        c.beginPath(); c.moveTo(i ? a[0] : a[0] - (b[0] - a[0]) * 3, i ? a[1] : a[1] - (b[1] - a[1]) * 3); c.lineTo(b[0], b[1]); c.stroke() })
                    c.restore()
                }
                // the scale: its numbers go outside when they all fit there, else inside (unless one is picked)
                var n = r.steps, fs = Math.max(7, r.m * 0.08 * g.num(cl.gp_numsz, 1)), u, p, j, turn = cl.gp_turn === true, box = c, hasT = cl.gp_tick !== "off"
                c.font = (cl.gp_num === "on" ? "bold " : "") + Math.round(fs) + "px \"" + g.fam + "\""; c.textAlign = "center"; c.textBaseline = "middle"
                function off(p, d) { return [p[0] + p[3] * side * d, p[1] - p[2] * side * d] }        // d pixels to the outside
                function rim(u, s) { return lw * o.w(u) * (0.5 + s * r.grow * 0.5) }                 // how far the band reaches: s 1 = outside, -1 = inside
                function label(j, s, tk) {                                                            // number j on side s: its text and its box
                    var u = j / n, p = o.at(u), v = g.spec.min + (g.maxV - g.spec.min) * u, t = g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : g.maxV - g.spec.min < 6 ? v.toFixed(1) : "" + Math.round(v)
                    var tw = c.measureText(t).width, ax = Math.abs(p[2]), ay = Math.abs(p[3]), hw = turn ? (ax * tw + ay * fs) / 2 : tw / 2, hh = turn ? (ay * tw + ax * fs) / 2 : fs * 0.42
                    var ext = turn ? fs * 0.5 : ay * tw * 0.5 + ax * fs * 0.42
                    var q = s === 0 ? off(p, (rim(u, 1) - rim(u, -1)) / 2) : off(p, s * (rim(u, s) + (tk ? r.m * 0.057 : 0) + r.m * 0.025 + ext))
                    return { u: u, p: p, t: t, x: q[0], y: q[1], w: hw, h: hh, over: Math.max(hw - q[0], q[0] + hw - w, hh - q[1], q[1] + hh - h) }
                }
                var pickN = cl.gp_num || "", pickT = cl.gp_tick || "", ns = pickN === "on" ? 0 : pickN === "in" ? -1 : 1, most
                function worst(s) { most = -9; for (var j = 0; j <= n; ++j) most = Math.max(most, label(j, s, hasT && pickT !== "over").over); return most }
                var wo = pickN === "" ? worst(1) : 0; if (wo > 1 && worst(-1) < wo) ns = -1
                else if (pickN === "off" && pickT === "") { most = 0; for (j = 0; j <= n * 2; ++j) { var tq = off(o.at(j / n / 2), rim(j / n / 2, 1) + r.m * 0.057); most = Math.max(most, -tq[0], -tq[1], tq[0] - w, tq[1] - h) } if (most > 1) ns = -1 }
                var tick = pickT !== "" ? pickT : ns < 0 ? "in" : ns === 0 ? "over" : "out"
                if (tick !== "off") for (var t = 0; t <= n * 2; ++t) {
                    u = t / n / 2; p = o.at(u); var big = t % 2 === 0, len = r.m * (big ? 0.045 : 0.026)
                    if (r.gp.closed && t === n * 2 || tick === "over" && big && ns === 0 && pickN !== "off") continue
                    var a = tick === "in" ? [-rim(u, -1) - r.m * 0.012 - len, -rim(u, -1) - r.m * 0.012] : tick === "over" ? [-rim(u, -1) * (big ? 1 : 0.5), rim(u, 1) * (big ? 1 : 0.5)] : [rim(u, 1) + r.m * 0.012, rim(u, 1) + r.m * 0.012 + len], q = off(p, a[0]), z = off(p, a[1])
                    c.strokeStyle = "" + (tick === "over" ? g.markEdge : u >= redF - 1e-6 ? g.redZone : u <= f + 1e-6 ? g.tickColor : g.dimColor); c.lineWidth = Math.max(1, r.m * (big ? 0.014 : 0.008)); c.lineCap = "butt"
                    c.beginPath(); c.moveTo(q[0], q[1]); c.lineTo(z[0], z[1]); c.stroke()
                }
                if (pickN !== "off") {                                                                // the two ends first, then what fits between them
                    var order = [0].concat(r.gp.closed ? [] : [n]), put = []
                    for (j = 1; j < n; ++j) order.push(j)
                    if (g.tVal && g.tDx === 0 && g.tDy === 0 && !r.row) {                              // and nothing under the big number
                        var len = Math.max(2, ("" + Math.round(g.maxV)).length), px = Math.min(h * r.nh * 0.85, w * r.box[2] / (len * 0.68))
                        put.push({ x: w * (r.box[0] + r.box[2] / 2), y: h * (r.box[1] + r.nh / 2), w: len * px * 0.34, h: px * 0.42 })
                    }
                    function clear_(b) {                                                              // off the line itself: a sharp corner can fold back over it
                        for (var i = 0; i <= 60; ++i) { var q = o.at(i / 60), dx = Math.max(0, Math.abs(q[0] - b.x) - b.w), dy = Math.max(0, Math.abs(q[1] - b.y) - b.h); if (Math.sqrt(dx * dx + dy * dy) < rim(i / 60, ns) * 0.9) return false }
                        return true
                    }
                    order.forEach(function (j) {
                        if (cl.gp_skip === true && j % 2 === 1) return
                        var b = label(j, ns, tick === (ns < 0 ? "in" : "out"))
                        b.x = Math.max(b.w, Math.min(w - b.w, b.x)); b.y = Math.max(b.h, Math.min(h - b.h, b.y))
                        if (put.some(function (q) { return Math.abs(q.x - b.x) < q.w + b.w + fs * 0.15 && Math.abs(q.y - b.y) < q.h + b.h })) return
                        if (ns !== 0 && j !== 0 && j !== n && !clear_(b)) return
                        put.push(b)
                        var sft = (ns < 0 ? -1 : 1) * g.numOutBy * r.m, bq = o.at(b.u), away = off(bq, sft)
                        c.save(); c.translate(b.x + away[0] - bq[0] + g.numDx * w, b.y + away[1] - bq[1] + g.numDy * h); c.scale(g.mirrorX, g.mirrorY)
                        if (turn) { var ang = Math.atan2(b.p[3] * g.mirrorY, b.p[2] * g.mirrorX); if (Math.cos(ang) < -0.01) ang += Math.PI; c.rotate(ang) }
                        if (ns === 0) { c.lineWidth = Math.max(2, fs * 0.22); c.lineJoin = "round"; c.strokeStyle = "" + g.markEdge; c.strokeText(b.t, 0, 0) }
                        c.fillStyle = "" + (b.u >= redF - 1e-6 ? g.redZone : g.labelColor); c.fillText(b.t, 0, 0); c.restore()
                    })
                }
                // the head: what marks the value
                var hd = cl.gp_head || "off"
                if (hd === "off" || g.stale) return
                p = o.at(f); var mid = off(p, (rim(f, 1) - rim(f, -1)) / 2), k = lw * o.w(f) / 2, x, y; p = [mid[0], mid[1], p[2], p[3]]; var hot = "" + g.hubColor
                c.lineCap = "round"; c.fillStyle = hot; c.strokeStyle = hot
                if (hd === "line") { x = off(p, -k * 1.5); y = off(p, k * 1.5); c.lineWidth = Math.max(2, r.m * 0.022); c.beginPath(); c.moveTo(x[0], x[1]); c.lineTo(y[0], y[1]); c.stroke() }
                else if (hd === "dot") { c.beginPath(); c.arc(p[0], p[1], k * 1.25, 0, 6.2832); c.fillStyle = "" + g.markEdge; c.fill(); c.beginPath(); c.arc(p[0], p[1], k * 0.95, 0, 6.2832); c.fillStyle = hot; c.fill() }
                else if (hd === "blob") { var gr = c.createRadialGradient(p[0], p[1], 0, p[0], p[1], k * 3.2), n0 = g.hubColor; gr.addColorStop(0, Qt.rgba(1, 1, 1, 0.95)); gr.addColorStop(0.22, Qt.rgba(n0.r, n0.g, n0.b, 0.9)); gr.addColorStop(1, Qt.rgba(n0.r, n0.g, n0.b, 0)); c.fillStyle = gr; c.beginPath(); c.arc(p[0], p[1], k * 3.2, 0, 6.2832); c.fill() }
                else if (hd === "arrow") { x = off(p, -k * 1.15); var b1 = off(p, -k * 1.15 - r.m * 0.09); c.beginPath(); c.moveTo(x[0], x[1]); c.lineTo(b1[0] + p[2] * r.m * 0.04, b1[1] + p[3] * r.m * 0.04); c.lineTo(b1[0] - p[2] * r.m * 0.04, b1[1] - p[3] * r.m * 0.04); c.closePath(); c.fill() }
                else if (hd === "needle") {
                    var hb = cl.gp_hub && cl.gp_hub.length === 2 ? cl.gp_hub : [0.5, 0.62], hx = hb[0] * w, hy = hb[1] * h, dx = p[0] - hx, dy = p[1] - hy, dl = Math.sqrt(dx * dx + dy * dy) || 1, nw = Math.max(1.5, r.m * 0.018)
                    if (gi) { if (r.gp.pair === "y") hy = h - hy; else hx = w - hx; dx = p[0] - hx; dy = p[1] - hy; dl = Math.sqrt(dx * dx + dy * dy) || 1 }
                    c.beginPath(); c.moveTo(hx - dy / dl * nw, hy + dx / dl * nw); c.lineTo(p[0] - dy / dl * nw * 0.35, p[1] + dx / dl * nw * 0.35); c.lineTo(p[0] + dy / dl * nw * 0.35, p[1] - dx / dl * nw * 0.35); c.lineTo(hx + dy / dl * nw, hy - dx / dl * nw); c.closePath(); c.fill()
                    c.fillStyle = "" + g.hubColor; c.beginPath(); c.arc(hx, hy, r.m * 0.04, 0, 6.2832); c.fill()
                }
            })
        }
    }
    // the number and its label: where the shape says (gp.tx, and gp.tb for a label of its own; gp.row: side by side, as on a
    // bar), else in the widest gap
    readonly property var box: gp && gp.tx && gp.tx.length === 4 ? gp.tx : PS.gap(gp)
    readonly property var lbox: gp && gp.tx && gp.tb && gp.tb.length === 4 ? gp.tb : [box[0], box[1] + box[3] * 0.74, box[2], box[3] * 0.26]
    readonly property bool row: gp !== undefined && gp !== null && gp.row === true && gp.tx !== undefined
    readonly property real nh: row || (gp && gp.tx && gp.tb) ? box[3] : box[3] * 0.7
    // side by side they share one size: the one both fit at
    TextMetrics { id: lm; font.pixelSize: 100; text: g.tLab ? g.labelOut : "" }
    TextMetrics { id: vm; font.pixelSize: 100; font.bold: true; text: g.tVal ? g.valueText + " " + g.unitText : "" }
    readonly property real rowPx: Math.max(6, Math.min(height * box[3] * 0.86, width * 0.97 * 100 / Math.max(1, lm.advanceWidth + vm.advanceWidth + (g.tLab && g.tVal ? 35 : 0))))
    FitText {
        visible: g.tVal; scale: g.tScale; offX: g.tDx * g.width; offY: g.tDy * g.height
        width: r.row ? Math.min(r.width, vm.advanceWidth * r.rowPx / 100 + 2) : r.width * r.box[2]; height: r.height * r.nh
        x: r.row ? r.width - width : r.width * r.box[0]; y: r.height * r.box[1]
        font.pixelSize: r.row ? r.rowPx : Math.max(8, height)
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: r.row ? Text.AlignRight : Text.AlignHCenter; font.bold: true; text: r.row ? g.valueText + " " + g.unitText : g.valueText; color: g.valueColor; opacity: g.flash
    }
    FitText {
        isLabel: true; visible: g.tLab; scale: g.tScale; offX: g.tDx * g.width; offY: g.tDy * g.height
        x: r.row ? 0 : r.width * r.lbox[0]; y: r.height * (r.row ? r.box[1] : r.lbox[1]); width: r.row ? Math.min(r.width, lm.advanceWidth * r.rowPx / 100 + 2) : r.width * r.lbox[2]; height: r.height * (r.row ? r.box[3] : r.lbox[3])
        font.pixelSize: r.row ? r.rowPx : Math.max(8, height)
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: r.row ? Text.AlignLeft : Text.AlignHCenter; text: r.row ? g.labelOut : g.labelOut + "  " + g.labUnit; color: g.labelColor
    }
}
