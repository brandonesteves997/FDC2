// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "FaceFx.js" as FX

// S3: gauge edge shading. It follows the gauge FACE's own outline (a round dial fades in from its circle,
// an arc from its arc, a bar or number face from its box) and draws nothing outside it, so there is no
// square around a round dial. Drawn two ways:
//   tint  (alphaOut false): the face edge fades into a colour (black for Darken, or a picked colour)
//   alpha (alphaOut true):  a white mask with the face edge taken away; WidgetHost uses it with the
//                           shape-mask shader so the gauge fades see-through over whatever is behind it
// style: off | soft | strong | curved.  cl: the gauge design (vig_amt strength, vig_h / vig_v reach, or
// vig_split with vig_l, vig_r, vig_t, vig_b; 1 = standard). Side reaches fade those sides of the outline.
// faceShape: circle | arc | twin | wing | step | box (Gauge.bgShape). pathFn(c, w, h): draws the face outline
// (Gauge.regionPath). offX / offY / faceW / faceH: where the face sits in this canvas (default: all of it).
Canvas {
    id: es
    property string style: "off"
    property var cl: ({})
    property bool alphaOut: false
    property color tone: "#000000"
    property string faceShape: "box"
    property var pathFn: null
    property var geomFn: null                   // S3k: the face's box when it is not a standard one (the bars)
    property real offX: 0
    property real offY: 0
    property real faceW: 0
    property real faceH: 0
    property var redrawKey: null                // anything else that changes the outline (e.g. the gauge's Flip)
    readonly property string key: JSON.stringify([redrawKey, style, alphaOut, "" + tone, faceShape, offX, offY, faceW, faceH, pathFn !== null,
                                cl.vig_amt, cl.vig_h, cl.vig_v, cl.vig_split, cl.vig_l, cl.vig_r, cl.vig_t, cl.vig_b])
    onKeyChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()
    function n(k) { return cl && cl[k] !== undefined && cl[k] !== null && cl[k] !== "" ? Number(cl[k]) : 1 }
    function geom(w, h) { return geomFn ? geomFn(w, h) : FX.geom(faceShape, w, h) }
    onPaint: {
        var c = getContext("2d"); c.reset()
        if (width < 2 || height < 2) return
        if (alphaOut) {                                  // start fully shown, then take the face edge away
            c.fillStyle = "#FFFFFFFF"; c.fillRect(0, 0, width, height)
            if (style === "off") return
            c.globalCompositeOperation = "destination-out"
        }
        if (style === "off") return
        var w = faceW > 1 ? faceW : width, h = faceH > 1 ? faceH : height
        var amt = n("vig_amt"), split = cl && cl.vig_split === true, curved = style === "curved"
        // see-through reaches fully clear at the very edge sooner than a tint, so the fade is easy to see
        var dark = Math.min(1, (curved ? 0.55 : (style === "strong" ? 0.7 : 0.38)) * amt * (alphaOut ? 1.4 : 1))
        var cr = alphaOut ? 0 : tone.r, cg = alphaOut ? 0 : tone.g, cb = alphaOut ? 0 : tone.b
        function col(a) { return Qt.rgba(cr, cg, cb, a) }
        var f = geom(w, h)
        c.save()
        c.translate(offX, offY)
        if (pathFn) pathFn(c, w, h); else { c.beginPath(); c.rect(f.x, f.y, f.w, f.h) }
        c.clip()                                          // nothing outside the face
        if (curved || split) {                            // a band in from each side of the outline
            var base = curved ? 0.2 : 0.3
            var L = (split ? n("vig_l") : n("vig_h")) * base * f.w, R = (split ? n("vig_r") : n("vig_h")) * base * f.w
            var T = curved && !split ? 0 : (split ? n("vig_t") : n("vig_v")) * base * f.h
            var B = curved && !split ? 0 : (split ? n("vig_b") : n("vig_v")) * base * f.h
            function band(x0, y0, x1, y1, rx, ry, rw, rh) {
                if (rw < 1 || rh < 1) return
                var gb = c.createLinearGradient(x0, y0, x1, y1)
                gb.addColorStop(0, col(dark)); gb.addColorStop(1, col(0))
                c.fillStyle = gb; c.fillRect(rx, ry, rw, rh)
            }
            var x0 = f.x, y0 = f.y, x1 = f.x + f.w, y1 = f.y + f.h
            band(x0, 0, x0 + L, 0, x0, y0, L, f.h); band(x1, 0, x1 - R, 0, x1 - R, y0, R, f.h)
            band(0, y0, 0, y0 + T, x0, y0, f.w, T); band(0, y1, 0, y1 - B, x0, y1 - B, f.w, B)
        } else if (f.round) {                             // a ring in from the round edge
            var reach = Math.max(0.1, (n("vig_h") + n("vig_v")) / 2)
            var inner = f.r * Math.max(0, 1 - 0.45 * reach)
            var gr = c.createRadialGradient(f.cx, f.cy, inner, f.cx, f.cy, f.r)
            gr.addColorStop(0, col(0)); gr.addColorStop(1, col(dark))
            c.fillStyle = gr; c.fillRect(f.x - 2, f.y - 2, f.w + 4, (faceShape === "wing" ? f.r : f.h) + 4)
        } else {                                          // a box face: soft falloff stretched by the two reach sliders
            var sx = Math.max(0.2, n("vig_h")), sy = Math.max(0.2, n("vig_v"))
            c.save(); c.translate(f.cx, f.cy); c.scale(1 / sx, 1 / sy)
            var gb2 = c.createRadialGradient(0, 0, Math.min(f.w, f.h) * 0.3, 0, 0, Math.max(f.w, f.h) * 0.72)
            gb2.addColorStop(0, col(0)); gb2.addColorStop(1, col(dark))
            c.fillStyle = gb2; c.fillRect(-f.w / 2 * sx, -f.h / 2 * sy, f.w * sx, f.h * sy)
            c.restore()
        }
        c.restore()
        c.globalCompositeOperation = "source-over"
    }
}
