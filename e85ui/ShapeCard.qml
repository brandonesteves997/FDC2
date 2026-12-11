import QtQuick

// A card background in one of several OEM-style shapes (angular pods like the newer BMW / Audi
// clusters). Two modes:
//   normal : draws the card (fill + outline)
//   mask   : draws a cover over everything OUTSIDE the shape, so what is underneath (CarPlay,
//            a gauge ...) only shows inside the shape. fade > 0 softens the edge inwards.
Canvas {
    id: sc
    property string shape: "rect"
    property color fill: Theme.card
    property color stroke: Theme.cardBorder
    property real strokeW: 1
    property bool mask: false
    // the point of the shape (set per item): size multiplies how deep it goes; ts / tip / te = where along the edge the point starts, where its tip is and where it ends (0..1 of the height)
    property var adjPts: []                       // free-form outline: flat [x0, y0, x1, y1 ...] as fractions of the card (set when the points were dragged)
    onAdjPtsChanged: requestPaint()
    property real adjSize: 1
    property real adjTs: 0
    property real adjTip: 0.5
    property real adjTe: 1
    onAdjSizeChanged: requestPaint()
    onAdjTsChanged: requestPaint()
    onAdjTipChanged: requestPaint()
    onAdjTeChanged: requestPaint()
    property string packOverride: ""                 // a fixed style (used by the style preview)
    readonly property string pk: (shape === "notch" && !mask && !alphaMask) ? (packOverride !== "" ? packOverride : Config.iconPack) : "oem"       // only the OEM button / badge shape is re-skinned by the icon pack
    onPkChanged: requestPaint()
    property bool alphaMask: false               // white shape with a soft alpha edge (feeds the shader mask)
    property real fade: 0                       // 0..1 (mask mode)
    property color maskColor: Theme.bg
    onShapeChanged: requestPaint()
    onFillChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onMaskChanged: requestPaint()
    onFadeChanged: requestPaint()
    onMaskColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // Builds the path of the shape inside the box (ox, oy, w, h).
    function trace(c, ox, oy, w, h) {
        var shape = sc.shape
        if (sc.pk === "cartoon" || sc.pk === "glass" || sc.pk === "realistic" || sc.pk === "neon") shape = "soft"
        else if (sc.pk === "blueprint" || sc.pk === "retro") shape = "rect2"
        function M(x, y) { c.moveTo(ox + x, oy + y) }
        function L(x, y) { c.lineTo(ox + x, oy + y) }
        function Q(cx, cy, x, y) { c.quadraticCurveTo(ox + cx, oy + cy, ox + x, oy + y) }
        function B(a, b, d, e, x, y) { c.bezierCurveTo(ox + a, oy + b, ox + d, oy + e, ox + x, oy + y) }
        var m = Math.min(w, h)
        var ps = sc.adjSize, ts = sc.adjTs * h, tp = sc.adjTip * h, te = sc.adjTe * h
        var k = Math.min(Math.min(h * 0.3, w * 0.18) * ps, m * 0.45)
        c.beginPath()
        if (sc.adjPts && sc.adjPts.length >= 6 && sc.shape !== "") {
            M(sc.adjPts[0] * w, sc.adjPts[1] * h)
            for (var pi = 2; pi + 1 < sc.adjPts.length; pi += 2) L(sc.adjPts[pi] * w, sc.adjPts[pi + 1] * h)
        } else if (shape === "slant") {
            k = Math.min(Math.min(h * 0.45, w * 0.2) * ps, w * 0.45)
            M(k, 0); L(w, 0); L(w - k, h); L(0, h)
        } else if (shape === "slantr") {
            k = Math.min(Math.min(h * 0.45, w * 0.2) * ps, w * 0.45)
            M(0, 0); L(w - k, 0); L(w, h); L(k, h)
        } else if (shape === "podv") {
            var kv = Math.min(Math.min(h * 0.18, w * 0.3) * ps, h * 0.45)
            M(w / 2, 0); L(w, kv); L(w, h - kv); L(w / 2, h); L(0, h - kv); L(0, kv)
        } else if (shape === "notchr") {
            M(0, 0); L(w - k, 0); L(w, k); L(w, h); L(k, h); L(0, h - k)
        } else if (shape === "chevr") {              // arrow pointing right: the point starts at ts, its tip is at tp, it ends at te
            var kc = Math.min(Math.min(w * 0.3, h * 0.5) * ps, w * 0.8)
            M(0, 0); L(w - kc, 0); L(w - kc, ts); L(w, tp); L(w - kc, te); L(w - kc, h); L(0, h)
        } else if (shape === "chevl") {
            var kl = Math.min(Math.min(w * 0.3, h * 0.5) * ps, w * 0.8)
            M(kl, 0); L(w, 0); L(w, h); L(kl, h); L(kl, te); L(0, tp); L(kl, ts)
        } else if (shape === "cap") {
            var rc = Math.min(Math.min(w * 0.5, h * 0.35) * ps, Math.min(w, h) * 0.5)
            M(0, h); L(0, rc); Q(0, 0, rc, 0); L(w - rc, 0); Q(w, 0, w, rc); L(w, h)
        } else if (shape === "cup") {
            var ru = Math.min(Math.min(w * 0.5, h * 0.35) * ps, Math.min(w, h) * 0.5)
            M(0, 0); L(w, 0); L(w, h - ru); Q(w, h, w - ru, h); L(ru, h); Q(0, h, 0, h - ru)
        } else if (shape === "diamond") {
            M(w / 2, 0); L(w, h / 2); L(w / 2, h); L(0, h / 2)
        } else if (shape === "oval") {
            var kx = w / 2 * 0.5523, ky = h / 2 * 0.5523
            M(w / 2, 0)
            B(w / 2 + kx, 0, w, h / 2 - ky, w, h / 2)
            B(w, h / 2 + ky, w / 2 + kx, h, w / 2, h)
            B(w / 2 - kx, h, 0, h / 2 + ky, 0, h / 2)
            B(0, h / 2 - ky, w / 2 - kx, 0, w / 2, 0)
        } else if (shape === "halfl") {                  // flat on the right, rounded on the left
            var rl = Math.min(h / 2, w * 0.9)
            M(w, 0); L(w, h); L(rl, h); Q(0, h, 0, h / 2); Q(0, 0, rl, 0)
        } else if (shape === "halfr") {                  // flat on the left, rounded on the right
            var rr = Math.min(h / 2, w * 0.9)
            M(0, 0); L(w - rr, 0); Q(w, 0, w, h / 2); Q(w, h, w - rr, h); L(0, h)
        } else if (shape === "vcutr") {                  // V cut into the right side (a diamond tip fits in)
            var kr = Math.min(Math.min(w * 0.4, h * 0.5) * ps, w * 0.8)
            M(0, 0); L(w, 0); L(w, ts); L(w - kr, tp); L(w, te); L(w, h); L(0, h)
        } else if (shape === "vcutl") {                  // V cut into the left side
            var kq = Math.min(Math.min(w * 0.4, h * 0.5) * ps, w * 0.8)
            M(0, 0); L(w, 0); L(w, h); L(0, h); L(0, te); L(kq, tp); L(0, ts)
        } else if (shape === "pod") {
            M(k, 0); L(w - k, 0); L(w - k, ts); L(w, tp); L(w - k, te); L(w - k, h); L(k, h); L(k, te); L(0, tp); L(k, ts)
        } else if (shape === "notch") {
            M(k, 0); L(w, 0); L(w, h - k); L(w - k, h); L(0, h); L(0, k)
        } else if (shape === "soft") {
            var rs = Math.min(w, h) * (sc.pk === "cartoon" ? 0.42 : 0.26)
            c.roundedRect(ox, oy, w, h, rs, rs)
        } else if (shape === "rect2") {
            c.rect(ox, oy, w, h)
        } else if (shape === "pill") {
            c.roundedRect(ox, oy, w, h, m / 2, m / 2)
        } else {
            var r = m * 0.06 * Math.min(Theme.radius, 3)
            c.roundedRect(ox, oy, w, h, r, r)
        }
        c.closePath()
    }

    function paintAlpha(c) {
        var w = width, h = height
        if (w < 4 || h < 4) return
        c.globalCompositeOperation = "source-over"
        var n = fade > 0.01 ? 14 : 1
        var span = Math.min(0.48, fade * 0.5)
        for (var j = 0; j < n; ++j) {
            var s = n === 1 ? 1 : 1 - span * (j / (n - 1))
            var ww = w * s, hh = h * s
            c.fillStyle = "rgba(255,255,255," + (1 / (n - j)) + ")"
            trace(c, (w - ww) / 2, (h - hh) / 2, ww, hh)
            c.fill()
        }
    }

    function paintMask(c) {
        var w = width, h = height
        if (w < 4 || h < 4) return
        c.globalCompositeOperation = "source-over"
        c.fillStyle = "" + maskColor
        c.fillRect(0, 0, w, h)
        c.globalCompositeOperation = "destination-out"       // cut the shape out of the cover
        var n = fade > 0.01 ? 14 : 1
        var span = Math.min(0.48, fade * 0.5)                // how far inwards the soft edge reaches
        for (var j = 0; j < n; ++j) {
            var s = n === 1 ? 1 : 1 - span * (j / (n - 1))
            var ww = w * s, hh = h * s
            c.fillStyle = "rgba(0,0,0," + (1 / (n - j)) + ")"
            trace(c, (w - ww) / 2, (h - hh) / 2, ww, hh)
            c.fill()
        }
        c.globalCompositeOperation = "source-over"
    }

    onPaint: {
        var c = getContext("2d"); c.reset()
        if (alphaMask) { paintAlpha(c); return }
        if (mask) { paintMask(c); return }
        var pad = (pk === "cartoon" || pk === "retro") ? 4 : (pk === "realistic" || pk === "neon" ? 3 : 1)
        var w = width - 2 * pad, h = height - 2 * pad
        if (w < 4 || h < 4) return
        if (pk === "cartoon" || pk === "retro") {                    // hard offset shadow behind the button
            trace(c, pad + 2, pad + 2, w, h)
            c.fillStyle = pk === "cartoon" ? "#101018" : "rgba(0,0,0,0.75)"
            c.fill()
        }
        trace(c, pad, pad, w, h)
        if (pk === "realistic") { c.shadowColor = "rgba(0,0,0,0.7)"; c.shadowBlur = 5; c.shadowOffsetY = 2 }
        var g = c.createLinearGradient(0, pad, 0, h + pad)
        if (pk === "realistic") { g.addColorStop(0, "" + Qt.lighter(fill, 1.7)); g.addColorStop(0.5, "" + fill); g.addColorStop(1, "" + Qt.darker(fill, 1.5)) }
        else if (pk === "glass") { g.addColorStop(0, Qt.rgba(1, 1, 1, 0.30)); g.addColorStop(1, Qt.rgba(fill.r, fill.g, fill.b, 0.30)) }
        else if (pk === "neon") { g.addColorStop(0, Qt.rgba(fill.r, fill.g, fill.b, 0.30)); g.addColorStop(1, Qt.rgba(fill.r, fill.g, fill.b, 0.12)) }
        else if (pk === "blueprint") { g.addColorStop(0, Qt.rgba(fill.r, fill.g, fill.b, 0.10)); g.addColorStop(1, Qt.rgba(fill.r, fill.g, fill.b, 0.10)) }
        else if (pk === "cartoon" || pk === "retro") { g.addColorStop(0, "" + fill); g.addColorStop(1, "" + fill) }
        else { g.addColorStop(0, "" + Qt.lighter(fill, 1.25)); g.addColorStop(1, "" + fill) }
        c.fillStyle = g
        c.fill()
        c.shadowBlur = 0; c.shadowOffsetY = 0
        if (pk === "realistic") {                                    // top bevel highlight
            c.save(); trace(c, pad, pad, w, h); c.clip()
            c.fillStyle = "rgba(255,255,255,0.10)"; c.fillRect(pad, pad, w, h * 0.45); c.restore()
            trace(c, pad, pad, w, h)
        }
        if (pk === "neon") { c.shadowColor = "" + stroke; c.shadowBlur = 8 }
        if (pk === "blueprint") c.setLineDash([4, 3])
        c.lineWidth = pk === "cartoon" ? Math.max(2.4, strokeW * 2.2) : (pk === "retro" ? Math.max(2, strokeW * 1.6) : (pk === "blueprint" ? Math.max(0.8, strokeW * 0.7) : strokeW))
        c.strokeStyle = pk === "cartoon" ? "#101018" : (pk === "glass" ? "rgba(255,255,255,0.55)" : "" + stroke)
        c.stroke()
        c.shadowBlur = 0
        if (pk === "blueprint") c.setLineDash([])
    }
}
