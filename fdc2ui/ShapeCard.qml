// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "FaceFx.js" as FX

// A card background in one of several OEM-style shapes (angular pods like the newer BMW / Audi
// clusters). Two modes:
//   normal : draws the card (fill + outline)
//   mask   : draws a cover over everything OUTSIDE the shape, so what is underneath (an app,
//            a gauge ...) only shows inside the shape. fade > 0 softens the edge inwards.
Canvas {
    id: sc
    property string shape: "rect"
    // S3: the card's own layers, kept inside its shape: { pat (face pattern name), tex ("scan"), fin ("soft" | "rich"),
    // glow ("soft" | "strong"), glowdir ("" in | out | both | centre) }
    property var layers: ({})
    onLayersChanged: requestPaint()
    property color patColour: Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)
    property color glowColour: Theme.accent
    // colours of the item's own for its layers (Colours tab): { pat, sky, sun, tex, fin, vig, glass, glow, shim }. One not given keeps its usual colour
    property var inks: ({})
    onGlowColourChanged: requestPaint()
    onPatColourChanged: requestPaint()
    onInksChanged: requestPaint()
    function ink(k, usual) { var v = inks ? inks[k] : undefined; return v === undefined || v === "" ? Qt.color("" + usual) : Qt.color("" + v) }
    function wash(k, usual, a) { var v = ink(k, usual); return Qt.rgba(v.r, v.g, v.b, v.a * a) }
    property real lastPad: 1                     // where the card was drawn (the light sweep follows it)
    // S3g: a light sweeping across the card now and then, kept inside its shape (its own small canvas, so the
    // card itself is not redrawn while it moves)
    readonly property string shimMode: sc.layers && sc.layers.shim ? sc.layers.shim : ""
    Loader { anchors.fill: parent; active: sc.shimMode !== "" && !sc.mask && !sc.alphaMask; sourceComponent: shimC }      // only a card that has it makes the canvas for it
    Component { id: shimC
    Canvas {
        id: shimCv
        readonly property string mode: sc.shimMode
        property real t: -1
        onTChanged: requestPaint()
        SequentialAnimation on t {
            running: sc.visible
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 1; duration: 1500; easing.type: Easing.InOutSine }
            PropertyAction { value: -1 }
            PauseAnimation { duration: 3200 }
        }
        onPaint: {
            var c = getContext("2d"); c.reset()
            if (t < 0 || mode === "") return
            var p = sc.fixPad >= 0 ? sc.fixPad : sc.lastPad, w = width - 2 * p, h = height - 2 * p
            if (w < 4 || h < 4) return
            c.save(); sc.trace(c, p, p, w, h); c.clip()
            var bw = Math.max(w, h) * 0.35, x0 = p - bw * 2 + t * (w + bw * 3)
            var g = c.createLinearGradient(x0, p, x0 + bw, p + h * 0.4)
            var a = mode === "bright" ? 0.32 : 0.16
            g.addColorStop(0, sc.wash("shim", "#FFFFFF", 0)); g.addColorStop(0.5, sc.wash("shim", "#FFFFFF", a)); g.addColorStop(1, sc.wash("shim", "#FFFFFF", 0))
            c.fillStyle = g; c.fillRect(p, p, w, h)
            c.restore()
        }
    }
    }
    function glowFor(c, pad, w, h, dirs) {
        var L = layers || ({})
        if (!L.glow) return
        var d = L.glowdir || "in"
        if (dirs.indexOf(d) < 0) return
        var part = d === "both" ? (dirs.indexOf("out") >= 0 ? "out" : "in") : d
        FX.glow(c, { dir: part, col: ink("glow", glowColour), a: (L.glow === "strong" ? 0.42 : 0.22) * ink("glow", glowColour).a, M: Math.max(3, pad),
                     g: { round: false, cx: pad + w / 2, cy: pad + h / 2, r: 0, x: pad, y: pad, w: w, h: h },
                     rgba: function (r, g, b, a) { return Qt.rgba(r, g, b, a) },
                     path: function (cc) { trace(cc, pad, pad, w, h) } })
    }
    function paintLayers(c, pad, w, h) {
        var L = layers || ({})
        lastPad = pad
        if (L.pat || L.tex || L.fin || L.glass || L.vig) {
            c.save(); trace(c, pad, pad, w, h); c.clip()
            if (L.pat) { c.save(); c.translate(pad, pad)
                         c.globalAlpha = L.pamt !== undefined ? Math.max(0, Math.min(1, L.pamt)) : 1
                         var ps = L.pscale !== undefined && L.pscale > 0 ? L.pscale : 1
                         // S3g: the size zooms around the card's centre, so the design stays put
                         c.translate(w / 2, h / 2); c.scale(ps, ps); c.translate(-w / (2 * ps), -h / (2 * ps))
                         FX.pattern(c, L.pat, w / ps, h / ps, ink("pat", patColour), Math.max(8, Math.min(w, h) / 12), function (r, g, b, a) { return Qt.rgba(r, g, b, a) },
                                    { horizon: 0.55, col2: ink("sky", Theme.secondary), sun: inks && inks.sun ? ink("sun", "#FFC74D") : undefined })
                         c.restore() }
            if (L.tex === "scan") { c.fillStyle = wash("tex", "#000000", 0.22); for (var y = pad; y < pad + h; y += 4) c.fillRect(pad, y, w, 2) }
            if (L.fin) {
                var gr = c.createLinearGradient(0, pad, 0, pad + h)
                gr.addColorStop(0, wash("fin", "#FFFFFF", L.fin === "rich" ? 0.16 : 0.07)); gr.addColorStop(0.45, wash("fin", "#FFFFFF", 0))
                gr.addColorStop(1, Qt.rgba(0, 0, 0, L.fin === "rich" ? 0.12 : 0.04))
                c.fillStyle = gr; c.fillRect(pad, pad, w, h)
            }
            if (L.vig) {                                        // S3g: edge shading, darker towards the card's edges
                var va = (L.vig === "strong" ? 0.62 : 0.36) * (L.vigamt !== undefined ? L.vigamt : 1)
                var vr = Math.sqrt(w * w + h * h) / 2
                var vg = c.createRadialGradient(pad + w / 2, pad + h / 2, vr * 0.35, pad + w / 2, pad + h / 2, vr)
                vg.addColorStop(0, wash("vig", "#000000", 0)); vg.addColorStop(1, wash("vig", "#000000", Math.min(0.95, va)))
                c.fillStyle = vg; c.fillRect(pad, pad, w, h)
            }
            if (L.glass) {                                      // S3g: glass reflection, a light sheet across the top left
                var ga = L.glass === "strong" ? 0.26 : 0.13
                var gg = c.createLinearGradient(pad, pad, pad + w * 0.6, pad + h * 0.9)
                gg.addColorStop(0, wash("glass", "#FFFFFF", ga)); gg.addColorStop(1, wash("glass", "#FFFFFF", ga * 0.25))
                c.beginPath(); c.moveTo(pad, pad); c.lineTo(pad + w * 0.78, pad); c.lineTo(pad + w * 0.38, pad + h); c.lineTo(pad, pad + h); c.closePath()
                c.fillStyle = gg; c.fill()
            }
            c.restore()
        }
        glowFor(c, pad, w, h, ["in", "both", "centre"])        // inside glows sit on the card
        trace(c, pad, pad, w, h)                                // the outline is stroked next
    }
    property color fill: Theme.card
    property color stroke: Theme.cardBorder
    property real strokeW: 1
    property real cornerScale: Theme.radius      // S3e: corner rounding (0..3); items set their own, otherwise the theme's
    property bool mask: false
    property real fixPad: -1                     // px kept free round the shape (-1: worked out from what is drawn)
    onFixPadChanged: requestPaint()
    // the point of the shape (set per item): size multiplies how deep it goes; ts / tip / te = where along the edge the point starts, where its tip is and where it ends (0..1 of the height)
    property var adjPts: []                       // free-form outline: flat [x0, y0, x1, y1 ...] as fractions of the card (set when the points were dragged)
    onAdjPtsChanged: requestPaint()
    property real adjSize: 1
    property bool adjSmooth: false                // S3e: the free-form outline drawn as one smooth curve through its points
    property real adjTs: 0
    property real adjTip: 0.5
    property real adjTe: 1
    onAdjSizeChanged: requestPaint()
    onAdjTsChanged: requestPaint()
    onAdjTipChanged: requestPaint()
    onAdjTeChanged: requestPaint()
    property string packOverride: ""                 // a fixed style (used by the style preview)
    readonly property string pk: packOverride !== "" ? packOverride : "oem"       // only the OEM button / badge shape is re-skinned by the icon pack
    onPkChanged: requestPaint()
    property bool alphaMask: false               // white shape with a soft alpha edge (feeds the shader mask)
    property bool fullRect: false                // S3 (alpha mask): no shape clip, the whole tile stays shown
    onFullRectChanged: requestPaint()
    property bool tint: false                    // S3: a colour band inside the shape edge, fading inwards (edge fade: Colour or Darken)
    onTintChanged: requestPaint()
    property real fade: 0                       // 0..1 (mask mode)
    property color maskColor: Theme.bg
    // S3: how far the soft edge reaches in from each side (left, right, top, bottom), 1 = standard
    property var edgeK: [1, 1, 1, 1]
    onEdgeKChanged: requestPaint()
    // S3: card effect: "" plain | gradient | glass | glow | neon | carbon | scan | bevel | inner | stripes
    property string fx: ""
    // S3g: a gradient of your own for the card fill: { stops: [[0, "#RRGGBB"], [1, "#RRGGBB"] ...], angle: degrees }
    // (0 = top to bottom, 90 = left to right). It replaces the card's fill colour.
    property var grad: null
    readonly property bool hasGrad: grad !== null && grad !== undefined && grad.stops !== undefined && grad.stops.length >= 2
    readonly property string gradKey: grad ? JSON.stringify(grad) : ""   // S3g: repaint only when the gradient itself changes
    // S3g: a picture filling the card's shape (Card tab > Card picture): { pic: name, s, x, y, r, a }
    property var pic: null
    readonly property string picSrc: pic && pic.url ? pic.url : pic && pic.pic ? (Theme.pictures[pic.pic] || "") : ""
    readonly property string picKey: pic ? JSON.stringify(pic) + "|" + picSrc + "|" + (probe.item ? probe.item.status : 0) : ""
    onPicKeyChanged: { if (picSrc !== "" && !isImageLoaded(picSrc)) loadImage(picSrc); requestPaint() }
    onImageLoaded: requestPaint()
    Loader { id: probe; active: sc.picSrc !== ""; visible: false; sourceComponent: Component { Image { source: sc.picSrc; asynchronous: false } } }
    function picNum(k, d) { var n = Number(pic ? pic[k] : undefined); return pic && pic[k] !== undefined && pic[k] !== "" && isFinite(n) ? n : d }
    function paintPic(c, x, y, w, h) {
        if (picSrc === "" || !isImageLoaded(picSrc) || isImageError(picSrc)) return
        var pw = Math.max(1, probe.item ? probe.item.implicitWidth : 1), ph = Math.max(1, probe.item ? probe.item.implicitHeight : 1)
        var k = Math.max(w / pw, h / ph) * picNum("s", 1)                 // covers the card at 100 %, keeping its shape
        c.save(); trace(c, x, y, w, h); c.clip()
        c.globalAlpha = picNum("a", 1)
        c.translate(x + w / 2 + picNum("x", 0) * w, y + h / 2 + picNum("y", 0) * h); c.rotate(picNum("r", 0) * Math.PI / 180)
        c.drawImage(picSrc, -pw * k / 2, -ph * k / 2, pw * k, ph * k)
        c.restore()
        trace(c, x, y, w, h)                                               // the outline is stroked on this path next
    }
    onGradKeyChanged: requestPaint()
    function gradFor(c, x, y, w, h) {
        var a = (Number(grad.angle) || 0) * Math.PI / 180, dx = Math.sin(a), dy = Math.cos(a)
        var half = (Math.abs(dx) * w + Math.abs(dy) * h) / 2, cx = x + w / 2, cy = y + h / 2
        var gr = c.createLinearGradient(cx - dx * half, cy - dy * half, cx + dx * half, cy + dy * half)
        for (var i = 0; i < grad.stops.length; ++i)
            gr.addColorStop(Math.max(0, Math.min(1, Number(grad.stops[i][0]))), "" + grad.stops[i][1])
        return gr
    }
    onFxChanged: requestPaint()
    onShapeChanged: requestPaint()
    onFillChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onMaskChanged: requestPaint()
    onFadeChanged: requestPaint()
    onAdjSmoothChanged: requestPaint()
    onCornerScaleChanged: requestPaint()
    onMaskColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // the outline turned round, left to right or upside down (only the outline: light, patterns and pictures stay as they are)
    property bool flipX: false
    property bool flipY: false
    onFlipXChanged: requestPaint()
    onFlipYChanged: requestPaint()
    // Builds the path of the shape inside the box (ox, oy, w, h).
    function trace(c, ox, oy, w, h) {
        var shape = sc.shape
        if (sc.pk === "cartoon" || sc.pk === "glass" || sc.pk === "realistic" || sc.pk === "neon") shape = "soft"
        else if (sc.pk === "blueprint" || sc.pk === "retro") shape = "rect2"
        function X(x) { return ox + (sc.flipX ? w - x : x) }
        function Y(y) { return oy + (sc.flipY ? h - y : y) }
        function M(x, y) { c.moveTo(X(x), Y(y)) }
        function L(x, y) { c.lineTo(X(x), Y(y)) }
        function Q(cx, cy, x, y) { c.quadraticCurveTo(X(cx), Y(cy), X(x), Y(y)) }
        function B(a, b, d, e, x, y) { c.bezierCurveTo(X(a), Y(b), X(d), Y(e), X(x), Y(y)) }
        var m = Math.min(w, h)
        var ps = sc.adjSize, ts = sc.adjTs * h, tp = sc.adjTip * h, te = sc.adjTe * h
        var k = Math.min(Math.min(h * 0.3, w * 0.18) * ps, m * 0.45)
        c.beginPath()
        if (sc.adjPts && sc.adjPts.length >= 6 && sc.shape !== "" && sc.adjSmooth) {
            // S3e: Smooth: a closed curve through every point (Catmull-Rom as Bezier), no sharp corners
            var np = Math.floor(sc.adjPts.length / 2)
            function PX(i) { i = (i + np) % np; return sc.adjPts[i * 2] * w }
            function PY(i) { i = (i + np) % np; return sc.adjPts[i * 2 + 1] * h }
            M(PX(0), PY(0))
            for (var si = 0; si < np; ++si)
                B(PX(si) + (PX(si + 1) - PX(si - 1)) / 6, PY(si) + (PY(si + 1) - PY(si - 1)) / 6,
                  PX(si + 1) - (PX(si + 2) - PX(si)) / 6, PY(si + 1) - (PY(si + 2) - PY(si)) / 6,
                  PX(si + 1), PY(si + 1))
        } else if (sc.adjPts && sc.adjPts.length >= 6 && sc.shape !== "") {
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
        } else if (shape === "octagon") {                // S3: more shapes
            var ko = Math.min(w, h) * 0.29 * ps
            M(ko, 0); L(w - ko, 0); L(w, ko); L(w, h - ko); L(w - ko, h); L(ko, h); L(0, h - ko); L(0, ko)
        } else if (shape === "chamfer") {                // small cut corners
            var kh = Math.min(w, h) * 0.14 * ps
            M(kh, 0); L(w - kh, 0); L(w, kh); L(w, h - kh); L(w - kh, h); L(kh, h); L(0, h - kh); L(0, kh)
        } else if (shape === "trapup") {                 // wider at the bottom
            var ku = Math.min(w * 0.22, h * 0.6) * ps
            M(ku, 0); L(w - ku, 0); L(w, h); L(0, h)
        } else if (shape === "trapdown") {               // wider at the top
            var kd = Math.min(w * 0.22, h * 0.6) * ps
            M(0, 0); L(w, 0); L(w - kd, h); L(kd, h)
        } else if (shape === "triangle") {
            M(w / 2, 0); L(w, h); L(0, h)
        } else if (shape === "shield") {
            var ks = Math.min(w, h) * 0.12
            M(ks, 0); L(w - ks, 0); L(w, ks); L(w, h * 0.55); Q(w, h * 0.85, w / 2, h); Q(0, h * 0.85, 0, h * 0.55); L(0, ks)
        } else if (shape === "tab") {                    // a folder tab on the top edge
            var kt = Math.min(h * 0.28, w * 0.2) * ps, tw = w * 0.42
            M(0, kt); L(w * 0.04, 0); L(tw, 0); L(tw + kt, kt); L(w, kt); L(w, h); L(0, h)
        } else if (shape === "ticket") {                 // round notches in both sides
            var rt = Math.min(h * 0.22, w * 0.12) * ps
            M(0, 0); L(w, 0); L(w, h / 2 - rt); Q(w - rt * 1.4, h / 2, w, h / 2 + rt); L(w, h); L(0, h); L(0, h / 2 + rt); Q(rt * 1.4, h / 2, 0, h / 2 - rt)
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
            var r = m * 0.06 * Math.min(cornerScale, 3)
            c.roundedRect(ox, oy, w, h, r, r)
        }
        c.closePath()
    }

    // one ring of the soft edge: t = 0 (outside) .. 1 (innermost); each side moves in by its own distance
    function edgeRect(w, h, span, t) {
        var k = edgeK && edgeK.length === 4 ? edgeK : [1, 1, 1, 1]
        var l = w * span * t * 0.5 * k[0], r = w * span * t * 0.5 * k[1], tp = h * span * t * 0.5 * k[2], b = h * span * t * 0.5 * k[3]
        var ww = Math.max(2, w - l - r), hh = Math.max(2, h - tp - b)
        return [Math.min(l, w - 2), Math.min(tp, h - 2), ww, hh]
    }

    function paintTint(c) {
        var w = width, h = height
        if (w < 4 || h < 4 || fade <= 0.01) return
        c.globalCompositeOperation = "source-over"
        var r0 = edgeRect(w, h, 0, 0)
        c.fillStyle = "" + maskColor
        trace(c, r0[0], r0[1], r0[2], r0[3])
        c.fill()
        c.globalCompositeOperation = "destination-out"        // clear the middle, softly towards the edge
        var n = 14, span = Math.min(0.48, fade * 0.5)
        for (var j = 0; j < n; ++j) {
            var r = edgeRect(w, h, span, j / (n - 1))
            c.fillStyle = "rgba(0,0,0," + (1 / (n - j)) + ")"
            trace(c, r[0], r[1], r[2], r[3])
            c.fill()
        }
        c.globalCompositeOperation = "source-over"
    }

    function paintAlpha(c) {
        var w = width, h = height
        if (w < 4 || h < 4) return
        if (fullRect) { c.fillStyle = "#FFFFFFFF"; c.fillRect(0, 0, w, h); return }
        c.globalCompositeOperation = "source-over"
        var n = fade > 0.01 ? 14 : 1
        var span = Math.min(0.48, fade * 0.5)
        for (var j = 0; j < n; ++j) {
            var r = edgeRect(w, h, span, n === 1 ? 0 : j / (n - 1))
            c.fillStyle = "rgba(255,255,255," + (1 / (n - j)) + ")"
            trace(c, r[0], r[1], r[2], r[3])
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
            var r = edgeRect(w, h, span, n === 1 ? 0 : j / (n - 1))
            c.fillStyle = "rgba(0,0,0," + (1 / (n - j)) + ")"
            trace(c, r[0], r[1], r[2], r[3])
            c.fill()
        }
        c.globalCompositeOperation = "source-over"
    }

    // S3: card effects. The path is set; this fills it (and may add a pattern or light over it).
    function paintFx(c, pad, w, h) {
        var f = fill, line = stroke, m = Math.min(w, h)
        function clipped(fn) { c.save(); trace(c, pad, pad, w, h); c.clip(); fn(); c.restore(); trace(c, pad, pad, w, h) }
        switch (fx) {
        case "gradient": {
            var g1 = c.createLinearGradient(0, pad, 0, pad + h)
            g1.addColorStop(0, "" + Qt.lighter(f, 1.8)); g1.addColorStop(0.55, "" + f); g1.addColorStop(1, "" + Qt.darker(f, 1.8))
            c.fillStyle = g1; c.fill(); break
        }
        case "glass": {
            c.fillStyle = "" + Qt.rgba(f.r, f.g, f.b, 0.35); c.fill()
            clipped(function () {
                var g2 = c.createLinearGradient(0, pad, 0, pad + h * 0.55)
                g2.addColorStop(0, "rgba(255,255,255,0.32)"); g2.addColorStop(1, "rgba(255,255,255,0.02)")
                c.fillStyle = g2; c.fillRect(pad, pad, w, h * 0.5)
            })
            break
        }
        case "glow": {
            c.shadowColor = "" + line; c.shadowBlur = m * 0.12; c.fillStyle = "" + f; c.fill(); c.fill()
            c.shadowBlur = 0; break
        }
        case "neon": {
            c.fillStyle = "" + Qt.rgba(f.r, f.g, f.b, 0.18); c.fill()
            c.shadowColor = "" + line; c.shadowBlur = m * 0.1; c.lineWidth = Math.max(1.5, m * 0.025); c.strokeStyle = "" + Qt.lighter(line, 1.4)
            c.stroke(); c.stroke(); c.shadowBlur = 0; break
        }
        case "carbon": {
            c.fillStyle = "" + f; c.fill()
            clipped(function () {
                var cell = Math.max(4, m * 0.06)
                for (var yy = pad; yy < pad + h; yy += cell)
                    for (var xx = pad; xx < pad + w; xx += cell) {
                        var odd = (Math.round((xx - pad) / cell) + Math.round((yy - pad) / cell)) % 2 === 0
                        var gc = odd ? c.createLinearGradient(xx, yy, xx + cell, yy) : c.createLinearGradient(xx, yy, xx, yy + cell)
                        gc.addColorStop(0, "rgba(255,255,255,0.10)"); gc.addColorStop(0.5, "rgba(0,0,0,0.25)"); gc.addColorStop(1, "rgba(255,255,255,0.06)")
                        c.fillStyle = gc; c.fillRect(xx, yy, cell, cell)
                    }
            })
            break
        }
        case "scan": {
            c.fillStyle = "" + f; c.fill()
            clipped(function () {
                var gap = Math.max(3, m * 0.035)
                c.fillStyle = "rgba(0,0,0,0.28)"
                for (var ys = pad; ys < pad + h; ys += gap) c.fillRect(pad, ys, w, gap * 0.45)
            })
            break
        }
        case "bevel": {
            c.fillStyle = "" + f; c.fill()
            clipped(function () {
                var bw = Math.max(2, m * 0.05)
                c.lineWidth = bw * 2
                c.strokeStyle = "rgba(255,255,255,0.22)"; c.beginPath(); c.moveTo(pad, pad + h); c.lineTo(pad, pad); c.lineTo(pad + w, pad); c.stroke()
                c.strokeStyle = "rgba(0,0,0,0.45)"; c.beginPath(); c.moveTo(pad + w, pad); c.lineTo(pad + w, pad + h); c.lineTo(pad, pad + h); c.stroke()
            })
            break
        }
        case "inner": {
            c.fillStyle = "" + f; c.fill()
            clipped(function () {
                c.shadowColor = "rgba(0,0,0,0.85)"; c.shadowBlur = m * 0.12
                c.lineWidth = m * 0.12; c.strokeStyle = "rgba(0,0,0,0.6)"
                trace(c, pad, pad, w, h); c.stroke(); c.shadowBlur = 0
            })
            break
        }
        case "stripes": {
            c.fillStyle = "" + f; c.fill()
            clipped(function () {
                var sw = Math.max(4, m * 0.12)
                c.strokeStyle = "" + Qt.rgba(line.r, line.g, line.b, 0.35); c.lineWidth = sw * 0.45
                for (var xs = pad - h; xs < pad + w + h; xs += sw) { c.beginPath(); c.moveTo(xs, pad + h); c.lineTo(xs + h, pad); c.stroke() }
            })
            break
        }
        default: c.fill()
        }
    }

    onPaint: {
        var c = getContext("2d"); c.reset()
        if (alphaMask) { paintAlpha(c); return }
        if (tint) { paintTint(c); return }
        if (mask) { paintMask(c); return }
        var pad = (pk === "cartoon" || pk === "retro") ? 4 : (pk === "realistic" || pk === "neon" ? 3 : 1)
        if (fx === "glow" || fx === "neon") pad = Math.max(pad, Math.min(width, height) * 0.07)     // room for the glow
        var lg = layers || ({})
        if (lg.glow && ["out", "both"].indexOf(lg.glowdir || "in") >= 0) pad = Math.max(pad, Math.min(width, height) * 0.08)  // room for an outward card glow
        if (fixPad >= 0) pad = fixPad
        var w = width - 2 * pad, h = height - 2 * pad
        if (w < 4 || h < 4) return
        glowFor(c, pad, w, h, ["out", "both"])                 // S3: an outward card glow goes behind the card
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
        if (hasGrad) { c.fillStyle = gradFor(c, pad, pad, w, h); c.fill() }    // S3g: your own gradient
        else if (fx !== "") paintFx(c, pad, w, h)                  // S3: card effects (the fill is part of the effect)
        else c.fill()
        c.shadowBlur = 0; c.shadowOffsetY = 0
        paintPic(c, pad, pad, w, h)                            // S3g: the card's picture, over its fill, under its effects
        paintLayers(c, pad, w, h)                              // S3: the card's own pattern, screen effect, finish, glow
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
