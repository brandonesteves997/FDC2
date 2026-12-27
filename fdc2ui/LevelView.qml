// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A level from 0 to 1, drawn in one of the Volume widget's designs (bar, slider, blocks, steps, wedge, wave, knob, ring) and
// moved by finger. The Volume widget and the Music player's scrub bar are both this.
Item {
    id: lev
    property string style: "slider"
    property real value: 0                     // from outside; while a finger is on it, held shows instead
    property real held: -1
    readonly property real target: held >= 0 ? held : Math.max(0, Math.min(1, value))
    property real shown: 0
    // it only glides over a real jump: small steps (a song playing) are just taken, so nothing is animated for them
    property bool glide: false
    onTargetChanged: { glide = Math.abs(target - shown) > 0.02; shown = target }
    Component.onCompleted: { glide = false; shown = target }
    property bool smooth_: true
    Behavior on shown { enabled: lev.glide && lev.smooth_ && lev.held < 0 && !Config.reduceMotion; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    property bool up: false                    // stands upright
    readonly property bool round: style === "knob" || style === "ring"
    property bool off: false                   // muted, or nothing playing: drawn grey
    property color fill: Theme.accent
    property color track: Theme.track
    property color knob: Theme.needle          // the handle or pointer
    property color dimInk: Theme.dimText
    property color loud: Theme.redZone         // what it blends or changes into
    property real thickK: 1
    property real corner: 1
    property real glow: 0
    property string glowInk: ""                // the glow's own colour ("": the colour of what glows)
    property real gap: 0.3
    property int segs: 16
    property string handle: "none"             // none | round | bar
    property bool marks: false
    property bool blend: false
    property real loudAt: 1                    // from here on in the loud colour (1 = never)
    readonly property string look: [fill, track, knob, dimInk, loud, thickK, corner, glow, glowInk, gap, segs, handle, marks, blend, loudAt].join("|")
    readonly property real len: up ? height : width
    readonly property real travel: round ? Math.min(width, height) * 2.2 : len
    // the thickness of a straight level: never a slab, however big the box is
    property real slim: style === "slider" ? 0.16 : style === "bar" ? (up ? 0.26 : 0.17) : 0.3
    readonly property real thick: Math.min((up ? width : height) * (marks && !round ? 0.72 : 1), len * slim) * thickK
    function at(p) { return cv.at(p) }         // the colour at a point of the scale
    // ---- touch
    property string touch: "jump"              // jump: to the finger | drag: only moves from where it was
    property bool movable: true
    property bool rimOnly: false               // a ring round other things: only the ring itself takes the finger
    property real grab: 0                      // at least this thick to the finger
    signal dragged(real v)
    signal dropped(real v)

    property var cfg: ({})                      // the item it belongs to: what its knob or its case is made of
    MadeOf {                                    // the cap of a knob
        id: capMade
        readonly property real d: Math.min(lev.width, lev.height)
        cfg: lev.cfg; piece: "knob"; visible: on && lev.style === "knob"; enabled: false
        width: d * 0.74; height: width; radius: width / 2; x: (lev.width - width) / 2; y: (lev.height - height) / 2 + d * 0.03; base: lev.track
    }
    MadeOf {                                    // the case a straight level lies in
        readonly property real t: lev.thick * (lev.style === "slider" ? 1.35 : 1.5)
        cfg: lev.cfg; piece: "casing"; visible: on && !lev.round && lev.style !== "buttons"; enabled: false
        readonly property real over: Math.min(lev.thick * 0.3, 14)
        width: lev.up ? t : lev.len + 2 * over; height: lev.up ? lev.len + 2 * over : t; radius: Math.min(width, height) / 2 * Math.max(0.2, lev.corner); x: (lev.width - width) / 2; y: (lev.height - height) / 2; base: lev.track
    }
    property string inkPiece: "level"
    MadeInk { x: cv.x; y: cv.y; width: cv.width; height: cv.height; cfg: lev.cfg; piece: lev.inkPiece; mask: cv; visible: cv.visible }
    Canvas {
        id: cv
        readonly property real pad: Math.ceil(Math.min(lev.width, lev.height) * 0.12)       // room for the glow
        x: -pad; y: -pad; width: lev.width + 2 * pad; height: lev.height + 2 * pad
        visible: lev.style !== "buttons"
        readonly property string key: [Math.round(lev.shown * lev.travel), lev.off, lev.style, lev.look, lev.width, lev.height, lev.up, capMade.on].join("|")
        function again() { if (visible && width > 1 && height > 1) requestPaint() }
        onKeyChanged: again()
        onVisibleChanged: again()
        Component.onCompleted: again()
        function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
        // the colour at a point of the scale (0..1)
        function at(p) {
            if (lev.off) return lev.dimInk
            if (lev.loudAt < 1 && p > lev.loudAt) return lev.loud
            return lev.blend ? mix(lev.fill, lev.loud, p) : lev.fill
        }
        function rr(c, x, y, ww, h, r) { c.beginPath(); c.roundedRect(x, y, ww, h, Math.min(r, ww / 2, h / 2), Math.min(r, ww / 2, h / 2)) }
        // the filled part of a shape: slices in the scale's colours (one piece when it is one colour)
        function pour(c, L, T, f) {
            if (!lev.off && (lev.blend || lev.loudAt < 1)) {
                var n = 60
                for (var i = 0; i < n && i / n < f; ++i) { c.fillStyle = "" + at((i + 0.5) / n); c.fillRect(L * i / n, 0, Math.min(L / n + 0.6, L * f - L * i / n), T) }
            } else { c.fillStyle = "" + at(0); c.fillRect(0, 0, L * f, T) }
        }
        function glowOn(c, col, T) { var k = Number(lev.glow); if (k > 0 && !lev.off) { c.shadowColor = lev.glowInk !== "" ? lev.glowInk : "" + col; c.shadowBlur = Math.min(pad, T * 0.5) * k } }
        function glowOff(c) { c.shadowBlur = 0; c.shadowColor = "transparent" }
        onPaint: {
            var c = getContext("2d"); c.reset()
            if (lev.width < 4 || lev.height < 4 || !visible) return
            c.save(); c.translate(pad, pad)
            if (lev.round) dial(c); else line(c)
            c.restore()
        }
        function line(c) {
            var L = lev.len, X = lev.up ? lev.width : lev.height, T = lev.thick, f = lev.shown, s = lev.style, r = Number(lev.corner), i
            if (lev.up) { c.translate(0, lev.height); c.rotate(-Math.PI / 2) }
            c.translate(0, (X - T) / 2)
            var hd = lev.handle, hr = hd === "none" ? 0 : T * (s === "slider" ? 0.5 : 0.58), tr = "" + lev.track
            if (s === "bar") {
                c.fillStyle = tr; rr(c, 0, 0, L, T, r * T / 2); c.fill()
                // the fill keeps the bar's own round end, so it reads as liquid in the pill and never as a cut block
                if (f > 0) {
                    c.save(); rr(c, 0, 0, L, T, r * T / 2); c.clip(); rr(c, 0, 0, Math.max(T * Math.min(1, f * 6), L * f), T, r * T / 2); c.clip()
                    pour(c, L, T, Math.max(T / L * Math.min(1, f * 6), f)); c.restore()
                    if (Number(lev.glow) > 0) { glowOn(c, at(f), T); c.strokeStyle = "" + at(f); c.lineWidth = Math.max(1, T * 0.04); rr(c, 0, 0, Math.max(T, L * f), T, r * T / 2); c.stroke(); glowOff(c) }
                }
            } else if (s === "slider") {
                var t = Math.max(3, T * 0.24), y = (T - t) / 2, a = hr, b = L - hr
                c.fillStyle = tr; rr(c, a, y, b - a, t, t / 2); c.fill()
                if (f > 0) { glowOn(c, at(f), T); c.fillStyle = "" + at(f); if (Number(lev.glow) > 0) { rr(c, a, y, (b - a) * f, t, t / 2); c.fill() } glowOff(c)
                             c.save(); c.translate(a, y); rr(c, 0, 0, b - a, t, t / 2); c.clip(); pour(c, b - a, t, f); c.restore() }
            } else if (s === "wedge") {
                var q = T * 0.12 * r
                var path = function () { c.beginPath(); c.moveTo(0, T * 0.86); c.lineTo(L - q, 0); c.quadraticCurveTo(L, 0, L, q * 1.4); c.lineTo(L, T - q); c.quadraticCurveTo(L, T, L - q, T); c.lineTo(q, T); c.quadraticCurveTo(0, T, 0, T * 0.86); c.closePath() }
                c.fillStyle = tr; path(); c.fill()
                if (Number(lev.glow) > 0 && f > 0) { c.save(); c.beginPath(); c.rect(-pad, -pad, L * f + pad, T + 2 * pad); c.clip(); glowOn(c, at(f), T); c.fillStyle = "" + at(f); path(); c.fill(); c.restore(); glowOff(c) }
                c.save(); path(); c.clip(); pour(c, L, T, f); c.restore()
            } else {                                 // blocks, rising bars, sound wave: separate pieces
                var n = Math.max(3, Math.round(Number(lev.segs))), st = L / n, bw = Math.max(1.5, st * (1 - Number(lev.gap))), lit = f * n
                for (i = 0; i < n; ++i) {
                    var h = T, yy = 0
                    if (s === "steps") { h = T * (0.18 + 0.82 * i / (n - 1)); yy = T - h }
                    if (s === "wave") { var p = i / (n - 1); h = T * (0.22 + 0.78 * Math.abs(Math.sin(i * 1.37) * 0.55 + Math.sin(i * 0.53 + 0.8) * 0.45) * (0.45 + 0.55 * Math.sin(Math.PI * p))); yy = (T - h) / 2 }
                    var x = i * st + (st - bw) / 2, k = Math.max(0, Math.min(1, lit - i)), col = at((i + 0.5) / n)
                    c.fillStyle = tr; rr(c, x, yy, bw, h, r * bw / 2); c.fill()
                    if (k > 0.02) { c.globalAlpha = k; glowOn(c, col, T); c.fillStyle = "" + col; rr(c, x, yy, bw, h, r * bw / 2); c.fill(); glowOff(c); c.globalAlpha = 1 }
                }
            }
            if (lev.marks) {
                c.strokeStyle = "" + lev.dimInk; c.lineWidth = Math.max(1, T * 0.03)
                var g0 = Math.min(T * 0.1, (X - T) / 2), g1 = Math.min(T * 0.32, Math.max((X - T) / 2, pad * 0.9)), a0 = s === "slider" ? hr : 0
                if (g1 > g0 + 1) for (i = 0; i <= 10; ++i) { var mx = a0 + (L - 2 * a0) * i / 10; mx = Math.max(c.lineWidth / 2, Math.min(L - c.lineWidth / 2, mx))
                    c.beginPath(); c.moveTo(mx, T + g0); c.lineTo(mx, T + g0 + (g1 - g0) * (i % 5 === 0 ? 1 : 0.55)); c.stroke() }
            }
            if (hr > 0) {
                var hx = s === "slider" ? hr + (L - 2 * hr) * f : Math.max(T / 2, Math.min(L - T / 2, L * f))
                glowOn(c, lev.knob, T); c.fillStyle = "" + (lev.off ? lev.dimInk : lev.knob)
                if (hd === "round") { c.beginPath(); c.arc(hx, T / 2, hr, 0, 6.2832); c.fill() }
                else { var hw = Math.max(3, T * 0.16); rr(c, Math.max(0, Math.min(L - hw, hx - hw / 2)), T / 2 - hr, hw, hr * 2, hw / 2); c.fill() }
                glowOff(c)
            }
        }
        function dial(c) {
            var D = Math.min(lev.width, lev.height), R = D / 2, cx = lev.width / 2, cy = lev.height / 2 + R * 0.06, a0 = 2.356, span = 4.712, f = lev.shown, i, tr = "" + lev.track
            if (lev.style === "ring") {
                var t = R * 0.2 * Number(lev.thickK), rr0 = R * 0.94 - t / 2, hd = lev.handle
                c.lineCap = "round"; c.lineWidth = t; c.strokeStyle = tr; c.beginPath(); c.arc(cx, cy, rr0, a0, a0 + span); c.stroke()
                if (f > 0.004) {
                    if (!lev.off && (lev.blend || lev.loudAt < 1)) {
                        var n = 72, last = Math.max(1, Math.round(n * f))
                        c.lineCap = "butt"
                        for (i = 0; i < last; ++i) { c.strokeStyle = "" + at((i + 0.5) / n); c.beginPath(); c.arc(cx, cy, rr0, a0 + span * i / n, a0 + span * Math.min(f, (i + 1) / n) + (i < last - 1 ? 0.01 : 0)); c.stroke() }
                        for (i = 0; i < 2; ++i) { var ca = a0 + span * (i ? f : 0); c.fillStyle = "" + at(i ? f : 0); c.beginPath(); c.arc(cx + Math.cos(ca) * rr0, cy + Math.sin(ca) * rr0, t / 2, 0, 6.2832); c.fill() }
                    } else { glowOn(c, at(f), R * 0.5); c.strokeStyle = "" + at(f); c.beginPath(); c.arc(cx, cy, rr0, a0, a0 + span * f); c.stroke(); glowOff(c) }
                }
                if (hd !== "none") { var ha = a0 + span * f; c.save(); c.translate(cx + Math.cos(ha) * rr0, cy + Math.sin(ha) * rr0); c.rotate(ha); c.fillStyle = "" + (lev.off ? lev.dimInk : lev.knob)
                    if (hd === "round") { c.beginPath(); c.arc(0, 0, t * 0.62, 0, 6.2832) } else rr(c, -t * 0.75, -t * 0.17, t * 1.5, t * 0.34, t * 0.17)
                    c.fill(); c.restore() }
            } else {                                 // knob: a ring of lights round a turned cap
                var m = Math.max(5, Math.round(Number(lev.segs))), dr = Math.min(R * 0.055, R * 0.94 * span / m * 0.36)
                for (i = 0; i < m; ++i) { var p = i / (m - 1), a = a0 + span * p, on = f > 0 && p <= f + 0.001, col = at(p)
                    if (on) glowOn(c, col, R * 0.4)
                    c.fillStyle = on ? "" + col : tr; c.beginPath(); c.arc(cx + Math.cos(a) * R * 0.92, cy + Math.sin(a) * R * 0.92, dr, 0, 6.2832); c.fill(); glowOff(c) }
                var kr = R * 0.74, bd = lev.track
                var gr = c.createLinearGradient(cx, cy - kr, cx, cy + kr); gr.addColorStop(0, "" + Qt.lighter(bd, 1.9)); gr.addColorStop(1, "" + Qt.darker(bd, 1.7))
                if (!capMade.on) { c.fillStyle = gr; c.beginPath(); c.arc(cx, cy, kr, 0, 6.2832); c.fill() }
                gr = c.createLinearGradient(cx, cy - kr, cx, cy + kr); gr.addColorStop(0, "" + Qt.lighter(bd, 1.25)); gr.addColorStop(1, "" + Qt.darker(bd, 1.15))
                if (!capMade.on) { c.fillStyle = gr; c.beginPath(); c.arc(cx, cy, kr * 0.9, 0, 6.2832); c.fill() }
                var pa = a0 + span * f
                glowOn(c, lev.knob, R * 0.4); c.strokeStyle = "" + (lev.off ? lev.dimInk : lev.knob); c.lineCap = "round"; c.lineWidth = R * 0.07
                c.beginPath(); c.moveTo(cx + Math.cos(pa) * kr * 0.6, cy + Math.sin(pa) * kr * 0.6); c.lineTo(cx + Math.cos(pa) * kr * 0.8, cy + Math.sin(pa) * kr * 0.8); c.stroke(); glowOff(c)
            }
        }
    }
    MouseArea {
        id: ma
        enabled: lev.movable && lev.style !== "buttons"
        anchors.centerIn: parent
        width: lev.up ? Math.max(lev.thick, lev.grab) : parent.width; height: lev.up || lev.round ? parent.height : Math.max(lev.thick, lev.grab)
        preventStealing: true
        property real from: 0
        property real start: 0
        function pos(m) {
            var p = mapToItem(lev, m.x, m.y)
            if (!lev.round) return lev.up ? 1 - p.y / lev.height : p.x / lev.width
            var a = Math.atan2(p.y - lev.height / 2, p.x - lev.width / 2) - 2.356
            while (a < 0) a += 2 * Math.PI
            return a > 4.712 ? (a > 5.5 ? 0 : 1) : a / 4.712               // the gap at the bottom belongs to the nearer end
        }
        function cl01(v) { return Math.max(0, Math.min(1, v)) }
        onPressed: (m) => {
            if (lev.rimOnly && lev.round && Math.hypot(m.x - width / 2, m.y - height / 2) < Math.min(width, height) * 0.36) { m.accepted = false; return }
            from = pos(m); start = lev.target; lev.held = lev.touch === "jump" ? cl01(from) : start
            if (lev.touch === "jump") lev.dragged(lev.held)
        }
        onPositionChanged: (m) => {
            var p = pos(m)
            if (lev.round && Math.abs(p - from) > 0.5) return                 // over the gap: stay at the end it was at
            if (lev.touch === "jump") lev.held = cl01(p)
            else { start = cl01(start + p - from); lev.held = start }
            from = p
            lev.dragged(lev.held)
        }
        onReleased: { var v = lev.held; lev.dropped(v); lev.held = -1 }
        onCanceled: lev.held = -1
    }
}
