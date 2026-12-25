import QtQuick
import "VolDefaults.js" as VL

// The volume: nine styles (VolDefaults.js), drag or turn it, with mute, - and + and the number where wanted. In the Android
// app it is Android's own media volume (what Maps, Spotify and FDC2 play at); on FDC2 OS the sound mixer (Audio). In the
// Studio it moves a pretend level, never the PC's.
WidgetBase {
    id: w
    readonly property var cl: cfg.cluster || ({})
    function g(k) { return VL.get(cl, k) }
    readonly property string style: g("style")
    readonly property bool round: VL.round(cl)

    // ---- the level
    readonly property bool pretend: typeof Studio !== "undefined"
    readonly property bool android: !pretend && typeof Apps !== "undefined" && Apps.available
    property int demoVol: 60
    property bool demoMuted: false
    readonly property int vol: pretend ? demoVol : android ? Apps.volume : Audio.volume
    readonly property bool muted: pretend ? demoMuted : android ? Apps.volumeMuted : Audio.muted
    readonly property int loudest: Math.max(10, Number(g("max")))              // the loudest it goes: the full end of the scale
    property real held: -1                                                 // the level under the finger, 0..1 (-1 = not touched)
    readonly property real target: held >= 0 ? held : Math.max(0, Math.min(1, vol / loudest))
    property real shown: target
    Behavior on shown { enabled: w.held < 0 && !Config.reduceMotion; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    function setVol(v) {
        v = Math.max(0, Math.min(loudest, Math.round(v)))
        if (pretend) { demoVol = v; demoMuted = false }
        else if (android) Apps.setVolumePercent(v)
        else Audio.setVolume(v)
    }
    function nudge(dir) {
        var was = vol
        setVol(was + dir * Number(g("step")))
        // Android has only about 15 levels: a small step that rounds to the same one still moves by one
        if (android && Apps.volume === was && (dir < 0 ? was > 0 : was < loudest)) Apps.nudgeVolume(dir)
    }
    function toggleMute() { if (pretend) demoMuted = !demoMuted; else if (android) Apps.toggleVolumeMute(); else Audio.toggleMute() }
    // the head unit's own buttons and other apps change Android's volume too
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: w.android && w.visible && w.held < 0; onTriggered: Apps.refreshVolume() }
    // while dragging, the volume is set at most 12 times a second
    Timer { id: push; interval: 80; onTriggered: if (w.held >= 0) w.setVol(w.held * w.loudest) }

    // ---- where everything goes: one line of parts along the widget; a knob or ring in a tall box has its buttons under it
    readonly property bool flat: round || g("dir") === "auto" ? width >= height * 1.25 : g("dir") === "flat"
    readonly property bool inside: style === "bar"                         // the icon and number sit in the bar itself
    readonly property bool numIn: inside || round || style === "buttons"
    readonly property bool srcOn: g("src") && !android
    readonly property var parts: {
        var a = [], n = g("num") !== "off" && !numIn
        if (flat || round) { if (g("mute") && !inside) a.push("mute"); if (g("pm")) a.push("minus"); a.push("level"); if (g("pm")) a.push("plus"); if (n) a.push("num"); if (srcOn) a.push("src") }
        else { if (n) a.push("num"); if (g("pm")) a.push("plus"); a.push("level"); if (g("pm")) a.push("minus"); if (g("mute") && !inside) a.push("mute"); if (srcOn) a.push("src") }
        return a
    }
    readonly property bool under: round && !flat && parts.length > 1
    readonly property var wide: ({ mute: 1, minus: 1, plus: 1, num: flat || round ? 1.25 : 0.75, src: flat || round ? 1.9 : 0.75 })
    readonly property real sum: { var t = 0; parts.forEach(function (p) { if (p !== "level") t += w.wide[p] + 0.2 }); return t }
    readonly property real along: flat || under ? width : height
    readonly property real across: flat ? height : width
    // the buttons never take more than about half the length
    readonly property real bs: under ? Math.min(height * 0.24, width / Math.max(1, sum)) : Math.min(across * (round ? 0.5 : 0.82), along * (style === "buttons" ? 0.66 : flat ? 0.5 : 0.62) / Math.max(1, sum), along * (flat ? 0.16 : 0.2))
    function box(p) {
        if (under) {
            var lh = Math.min(width, height - bs * 1.12), y0 = (height - lh - bs * 1.12) / 2
            if (p === "level") return Qt.rect(0, y0, width, lh)
            var x = (width - (sum - 0.2) * bs) / 2
            for (var i = 0; i < parts.length && parts[i] !== p; ++i) if (parts[i] !== "level") x += (wide[parts[i]] + 0.2) * bs
            return Qt.rect(x, y0 + lh + bs * 0.12, wide[p] * bs, bs)
        }
        var len = along - sum * bs
        if (round) len = Math.min(len, across)
        var at = (along - len - sum * bs) / 2
        for (var j = 0; j < parts.length && parts[j] !== p; ++j) at += parts[j] === "level" ? len + 0.2 * bs : (wide[parts[j]] + 0.2) * bs
        var l = p === "level" ? len : wide[p] * bs, t = p === "level" ? across : ((p === "src" || p === "num") && !flat ? Math.min(across, bs * 2) : bs)
        return flat ? Qt.rect(at, (height - t) / 2, l, t) : Qt.rect((width - t) / 2, at, t, l)
    }
    // black or white, whichever reads better on a colour
    function on(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55 ? "#101418" : "#FFFFFF" }
    readonly property string words: muted ? "Off" : vol + (g("num") === "pct" ? "%" : "")
    readonly property string icon: muted || vol === 0 ? "mute" : vol < 45 ? "speakerlow" : "speaker"

    // ---- the level itself
    Item {
        id: lev
        readonly property rect b: w.box("level")
        x: b.x; y: b.y; width: b.width; height: b.height
        readonly property bool up: !w.flat && !w.round && w.style !== "buttons"
        readonly property real len: up ? height : width
        // the thickness of a straight level: never a slab, however big the box is
        readonly property real thick: Math.min((up ? width : height) * (w.g("marks") && VL.uses(w.cl, "marks") ? 0.72 : 1), len * (w.style === "slider" ? 0.16 : w.style === "bar" ? (up ? 0.26 : 0.17) : 0.3)) * Number(w.g("thick"))
        Canvas {
            id: cv
            readonly property real pad: Math.ceil(Math.min(lev.width, lev.height) * 0.12)       // room for the glow
            x: -pad; y: -pad; width: lev.width + 2 * pad; height: lev.height + 2 * pad
            visible: w.style !== "buttons"
            readonly property var key: [w.shown, w.muted, w.colourKey, JSON.stringify(w.cl), lev.width, lev.height, lev.up]
            onKeyChanged: requestPaint()
            onVisibleChanged: requestPaint()
            Component.onCompleted: requestPaint()
            function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
            // the colour at a point of the scale (0..1)
            function at(p) {
                if (w.muted) return w.dimText
                if (w.g("loud") && p * w.loudest > Number(w.g("loudat"))) return w.redZone
                return w.g("blend") ? mix(w.accent, w.redZone, p) : w.accent
            }
            function rr(c, x, y, ww, h, r) { c.beginPath(); c.roundedRect(x, y, ww, h, Math.min(r, ww / 2, h / 2), Math.min(r, ww / 2, h / 2)) }
            // the filled part of a shape: slices in the scale's colours (one piece when it is one colour)
            function pour(c, L, T, f) {
                if (!w.muted && (w.g("blend") || w.g("loud"))) {
                    var n = 60
                    for (var i = 0; i < n && i / n < f; ++i) { c.fillStyle = "" + at((i + 0.5) / n); c.fillRect(L * i / n, 0, Math.min(L / n + 0.6, L * f - L * i / n), T) }
                } else { c.fillStyle = "" + at(0); c.fillRect(0, 0, L * f, T) }
            }
            function glowOn(c, col, T) { var k = Number(w.g("glow")); if (k > 0 && !w.muted) { c.shadowColor = "" + col; c.shadowBlur = Math.min(pad, T * 0.5) * k } }
            function glowOff(c) { c.shadowBlur = 0; c.shadowColor = "transparent" }
            onPaint: {
                var c = getContext("2d"); c.reset()
                if (lev.width < 4 || lev.height < 4 || !visible) return
                c.save(); c.translate(pad, pad)
                if (w.round) dial(c); else line(c)
                c.restore()
            }
            function line(c) {
                var L = lev.len, X = lev.up ? lev.width : lev.height, T = lev.thick, f = w.shown, s = w.style, r = Number(w.g("round")), i
                if (lev.up) { c.translate(0, lev.height); c.rotate(-Math.PI / 2) }
                c.translate(0, (X - T) / 2)
                var hd = w.g("handle"), hr = hd === "none" ? 0 : T * (s === "slider" ? 0.5 : 0.58), tr = "" + w.dimColor
                if (s === "bar") {
                    c.fillStyle = tr; rr(c, 0, 0, L, T, r * T / 2); c.fill()
                    // the fill keeps the bar's own round end, so it reads as liquid in the pill and never as a cut block
                    if (f > 0) {
                        c.save(); rr(c, 0, 0, L, T, r * T / 2); c.clip(); rr(c, 0, 0, Math.max(T * Math.min(1, f * 6), L * f), T, r * T / 2); c.clip()
                        pour(c, L, T, Math.max(T / L * Math.min(1, f * 6), f)); c.restore()
                        if (Number(w.g("glow")) > 0) { glowOn(c, at(f), T); c.strokeStyle = "" + at(f); c.lineWidth = Math.max(1, T * 0.04); rr(c, 0, 0, Math.max(T, L * f), T, r * T / 2); c.stroke(); glowOff(c) }
                    }
                } else if (s === "slider") {
                    var t = Math.max(3, T * 0.24), y = (T - t) / 2, a = hr, b = L - hr
                    c.fillStyle = tr; rr(c, a, y, b - a, t, t / 2); c.fill()
                    if (f > 0) { glowOn(c, at(f), T); c.fillStyle = "" + at(f); if (Number(w.g("glow")) > 0) { rr(c, a, y, (b - a) * f, t, t / 2); c.fill() } glowOff(c)
                                 c.save(); c.translate(a, y); rr(c, 0, 0, b - a, t, t / 2); c.clip(); pour(c, b - a, t, f); c.restore() }
                } else if (s === "wedge") {
                    var q = T * 0.12 * r
                    var path = function () { c.beginPath(); c.moveTo(0, T * 0.86); c.lineTo(L - q, 0); c.quadraticCurveTo(L, 0, L, q * 1.4); c.lineTo(L, T - q); c.quadraticCurveTo(L, T, L - q, T); c.lineTo(q, T); c.quadraticCurveTo(0, T, 0, T * 0.86); c.closePath() }
                    c.fillStyle = tr; path(); c.fill()
                    if (Number(w.g("glow")) > 0 && f > 0) { c.save(); c.beginPath(); c.rect(-pad, -pad, L * f + pad, T + 2 * pad); c.clip(); glowOn(c, at(f), T); c.fillStyle = "" + at(f); path(); c.fill(); c.restore(); glowOff(c) }
                    c.save(); path(); c.clip(); pour(c, L, T, f); c.restore()
                } else {                                 // blocks, rising bars, sound wave: separate pieces
                    var n = Math.max(3, Math.round(Number(w.g("segs")))), st = L / n, bw = Math.max(1.5, st * (1 - Number(w.g("gap")))), lit = f * n
                    for (i = 0; i < n; ++i) {
                        var h = T, yy = 0
                        if (s === "steps") { h = T * (0.18 + 0.82 * i / (n - 1)); yy = T - h }
                        if (s === "wave") { var p = i / (n - 1); h = T * (0.22 + 0.78 * Math.abs(Math.sin(i * 1.37) * 0.55 + Math.sin(i * 0.53 + 0.8) * 0.45) * (0.45 + 0.55 * Math.sin(Math.PI * p))); yy = (T - h) / 2 }
                        var x = i * st + (st - bw) / 2, k = Math.max(0, Math.min(1, lit - i)), col = at((i + 0.5) / n)
                        c.fillStyle = tr; rr(c, x, yy, bw, h, r * bw / 2); c.fill()
                        if (k > 0.02) { c.globalAlpha = k; glowOn(c, col, T); c.fillStyle = "" + col; rr(c, x, yy, bw, h, r * bw / 2); c.fill(); glowOff(c); c.globalAlpha = 1 }
                    }
                }
                if (w.g("marks")) {
                    c.strokeStyle = "" + w.dimText; c.lineWidth = Math.max(1, T * 0.03)
                    var g0 = Math.min(T * 0.1, (X - T) / 2), g1 = Math.min(T * 0.32, Math.max((X - T) / 2, pad * 0.9)), a0 = s === "slider" ? hr : 0
                    if (g1 > g0 + 1) for (i = 0; i <= 10; ++i) { var mx = a0 + (L - 2 * a0) * i / 10; mx = Math.max(c.lineWidth / 2, Math.min(L - c.lineWidth / 2, mx))
                        c.beginPath(); c.moveTo(mx, T + g0); c.lineTo(mx, T + g0 + (g1 - g0) * (i % 5 === 0 ? 1 : 0.55)); c.stroke() }
                }
                if (hr > 0) {
                    var hx = s === "slider" ? hr + (L - 2 * hr) * f : Math.max(T / 2, Math.min(L - T / 2, L * f))
                    glowOn(c, w.needle, T); c.fillStyle = "" + (w.muted ? w.dimText : w.needle)
                    if (hd === "round") { c.beginPath(); c.arc(hx, T / 2, hr, 0, 6.2832); c.fill() }
                    else { var hw = Math.max(3, T * 0.16); rr(c, Math.max(0, Math.min(L - hw, hx - hw / 2)), T / 2 - hr, hw, hr * 2, hw / 2); c.fill() }
                    glowOff(c)
                }
            }
            function dial(c) {
                var D = Math.min(lev.width, lev.height), R = D / 2, cx = lev.width / 2, cy = lev.height / 2 + R * 0.06, a0 = 2.356, span = 4.712, f = w.shown, i, tr = "" + w.dimColor
                if (w.style === "ring") {
                    var t = R * 0.2 * Number(w.g("thick")), rr0 = R * 0.94 - t / 2, hd = w.g("handle")
                    c.lineCap = "round"; c.lineWidth = t; c.strokeStyle = tr; c.beginPath(); c.arc(cx, cy, rr0, a0, a0 + span); c.stroke()
                    if (f > 0.004) {
                        if (!w.muted && (w.g("blend") || w.g("loud"))) {
                            var n = 72, last = Math.max(1, Math.round(n * f))
                            c.lineCap = "butt"
                            for (i = 0; i < last; ++i) { c.strokeStyle = "" + at((i + 0.5) / n); c.beginPath(); c.arc(cx, cy, rr0, a0 + span * i / n, a0 + span * Math.min(f, (i + 1) / n) + (i < last - 1 ? 0.01 : 0)); c.stroke() }
                            for (i = 0; i < 2; ++i) { var ca = a0 + span * (i ? f : 0); c.fillStyle = "" + at(i ? f : 0); c.beginPath(); c.arc(cx + Math.cos(ca) * rr0, cy + Math.sin(ca) * rr0, t / 2, 0, 6.2832); c.fill() }
                        } else { glowOn(c, at(f), R * 0.5); c.strokeStyle = "" + at(f); c.beginPath(); c.arc(cx, cy, rr0, a0, a0 + span * f); c.stroke(); glowOff(c) }
                    }
                    if (hd !== "none") { var ha = a0 + span * f; c.save(); c.translate(cx + Math.cos(ha) * rr0, cy + Math.sin(ha) * rr0); c.rotate(ha); c.fillStyle = "" + (w.muted ? w.dimText : w.needle)
                        if (hd === "round") { c.beginPath(); c.arc(0, 0, t * 0.62, 0, 6.2832) } else rr(c, -t * 0.75, -t * 0.17, t * 1.5, t * 0.34, t * 0.17)
                        c.fill(); c.restore() }
                } else {                                 // knob: a ring of lights round a turned cap
                    var m = Math.max(5, Math.round(Number(w.g("segs")))), dr = Math.min(R * 0.055, R * 0.94 * span / m * 0.36)
                    for (i = 0; i < m; ++i) { var p = i / (m - 1), a = a0 + span * p, on = f > 0 && p <= f + 0.001, col = at(p)
                        if (on) glowOn(c, col, R * 0.4)
                        c.fillStyle = on ? "" + col : tr; c.beginPath(); c.arc(cx + Math.cos(a) * R * 0.92, cy + Math.sin(a) * R * 0.92, dr, 0, 6.2832); c.fill(); glowOff(c) }
                    var kr = R * 0.74, bd = w.dimColor
                    var gr = c.createLinearGradient(cx, cy - kr, cx, cy + kr); gr.addColorStop(0, "" + Qt.lighter(bd, 1.9)); gr.addColorStop(1, "" + Qt.darker(bd, 1.7))
                    c.fillStyle = gr; c.beginPath(); c.arc(cx, cy, kr, 0, 6.2832); c.fill()
                    gr = c.createLinearGradient(cx, cy - kr, cx, cy + kr); gr.addColorStop(0, "" + Qt.lighter(bd, 1.25)); gr.addColorStop(1, "" + Qt.darker(bd, 1.15))
                    c.fillStyle = gr; c.beginPath(); c.arc(cx, cy, kr * 0.9, 0, 6.2832); c.fill()
                    var pa = a0 + span * f
                    glowOn(c, w.needle, R * 0.4); c.strokeStyle = "" + (w.muted ? w.dimText : w.needle); c.lineCap = "round"; c.lineWidth = R * 0.07
                    c.beginPath(); c.moveTo(cx + Math.cos(pa) * kr * 0.6, cy + Math.sin(pa) * kr * 0.6); c.lineTo(cx + Math.cos(pa) * kr * 0.8, cy + Math.sin(pa) * kr * 0.8); c.stroke(); glowOff(c)
                }
            }
        }
        // the number in the middle: ring, knob, and big between the buttons with a fine level line under it
        FitText {
            visible: (w.round || w.style === "buttons") && (w.g("num") !== "off" || w.style === "buttons")
            readonly property real d: Math.min(lev.width, lev.height)
            width: w.round ? d * (w.style === "ring" ? 0.56 : 0.4) : lev.width; height: w.round ? d * (w.style === "ring" ? 0.32 : 0.24) : Math.min(lev.height * 0.72, lev.width * 0.6)
            x: (lev.width - width) / 2; y: (lev.height - height) / 2 + (w.round ? d * 0.03 : -lev.height * 0.05)
            horizontalAlignment: Text.AlignHCenter; font.bold: true; text: w.words; color: w.muted ? w.dimText : w.dialText
        }
        Rectangle {
            visible: w.style === "buttons"
            width: lev.width * 0.8; height: Math.max(3, lev.height * 0.045); radius: height / 2; x: lev.width * 0.1; y: lev.height - height * 1.6; color: w.dimColor
            Rectangle { width: parent.width * w.shown; height: parent.height; radius: height / 2; color: cv.at(w.shown) }
        }
        // turn, drag or tap
        MouseArea {
            id: ma
            enabled: w.style !== "buttons"
            anchors.centerIn: parent
            width: lev.up ? Math.max(lev.thick, w.bs) : parent.width; height: lev.up || w.round ? parent.height : Math.max(lev.thick, w.bs)
            preventStealing: true
            property real from: 0
            property real start: 0
            function pos(m) {
                var p = mapToItem(lev, m.x, m.y)
                if (!w.round) return lev.up ? 1 - p.y / lev.height : p.x / lev.width
                var a = Math.atan2(p.y - lev.height / 2, p.x - lev.width / 2) - 2.356
                while (a < 0) a += 2 * Math.PI
                return a > 4.712 ? (a > 5.5 ? 0 : 1) : a / 4.712               // the gap at the bottom belongs to the nearer end
            }
            function cl01(v) { return Math.max(0, Math.min(1, v)) }
            onPressed: (m) => { from = pos(m); start = w.target; w.held = w.g("touch") === "jump" ? cl01(from) : start; if (w.g("touch") === "jump") push.restart() }
            onPositionChanged: (m) => {
                var p = pos(m)
                if (w.round && Math.abs(p - from) > 0.5) return                 // over the gap: stay at the end it was at
                if (w.g("touch") === "jump") w.held = cl01(p)
                else { start = cl01(start + p - from); w.held = start }
                from = p
                if (!push.running) push.start()
            }
            onReleased: { push.stop(); var v = w.held * w.loudest; if (Math.round(v) !== w.vol) w.setVol(v); w.held = -1 }
            onCanceled: { push.stop(); w.held = -1 }
            Accessible.role: Accessible.Slider; Accessible.name: "Volume"
        }
    }
    // ---- in the bar: the icon (tap = mute) at the start and the number at the end
    readonly property real th: Math.min(lev.thick, lev.len * 0.3)
    Key {
        visible: w.inside && w.g("mute")
        look: "plain"; icon: w.icon; name: w.muted ? "Sound on" : "Mute"
        width: w.th; height: w.th
        x: lev.x + (lev.up ? (lev.width - width) / 2 : w.th * 0.12); y: lev.y + (lev.up ? lev.height - height - w.th * 0.12 : (lev.height - height) / 2)
        ink: w.shown * lev.len > w.th * 0.6 ? w.on(cv.at(0)) : w.textColor
        onPressed1: w.toggleMute()
    }
    FitText {
        visible: w.inside && w.g("num") !== "off"
        width: w.th * (lev.up ? 0.84 : 1.3); height: w.th * (lev.up ? 0.4 : 0.52)
        x: lev.x + (lev.up ? (lev.width - width) / 2 : lev.width - width - w.th * 0.3); y: lev.y + (lev.up ? w.th * 0.4 : (lev.height - height) / 2)
        horizontalAlignment: lev.up ? Text.AlignHCenter : Text.AlignRight; font.bold: true; text: w.words
        color: w.shown * lev.len > lev.len - w.th * 0.9 ? w.on(cv.at(w.shown)) : w.dialText
    }

    // ---- the parts beside the level
    component Key: Item {
        id: key
        property string icon: ""
        property string label: ""
        property string name: ""
        property string look: w.g("look")
        property color ink: w.textColor
        property bool repeats: false
        signal pressed1()
        scale: km.pressed && !Config.reduceMotion ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Rectangle {
            anchors.fill: parent; visible: key.look !== "plain" || km.pressed
            radius: Math.min(width, height) * 0.5 * (VL.uses(w.cl, "round") ? Math.max(0.3, Number(w.g("round"))) : 1)
            color: km.pressed ? Qt.rgba(w.accent.r, w.accent.g, w.accent.b, 0.35) : key.look === "fill" ? w.dimColor : "transparent"
            border.color: key.look === "outline" ? Qt.rgba(key.ink.r, key.ink.g, key.ink.b, 0.55) : "transparent"; border.width: Math.max(1, height * 0.035)
        }
        MenuIcon { visible: key.icon !== ""; name: key.icon; color: key.ink; anchors.centerIn: parent; width: Math.min(parent.width, parent.height) * 0.56; height: width; lineW: 2 }
        FitText { visible: key.label !== ""; anchors.centerIn: parent; width: parent.width * 0.84; height: parent.height * 0.4; horizontalAlignment: Text.AlignHCenter; font.bold: true; text: key.label; color: key.ink }
        MouseArea {
            id: km; anchors.fill: parent
            onPressed: { key.pressed1(); if (key.repeats) { again.interval = 420; again.restart() } }
            onReleased: again.stop(); onCanceled: again.stop()
        }
        Timer { id: again; repeat: true; onTriggered: { interval = 120; key.pressed1() } }
        Accessible.role: Accessible.Button; Accessible.name: name; Accessible.onPressAction: key.pressed1()
    }
    component Placed: Key {
        property string part: ""
        readonly property bool has: w.parts.indexOf(part) >= 0
        readonly property rect b: has ? w.box(part) : Qt.rect(0, 0, 1, 1)
        visible: has; x: b.x; y: b.y; width: b.width; height: b.height
    }
    Placed { part: "mute"; icon: w.icon; name: w.muted ? "Sound on" : "Mute"; onPressed1: w.toggleMute() }
    Placed { part: "minus"; icon: "minus"; name: "Quieter"; repeats: true; onPressed1: w.nudge(-1) }
    Placed { part: "plus"; icon: "plus"; name: "Louder"; repeats: true; onPressed1: w.nudge(1) }
    Placed { part: "src"; label: w.pretend ? "CarPlay" : Audio.sourceName; name: "Next source"; onPressed1: if (!w.pretend) Audio.nextSource() }
    FitText {
        readonly property bool has: w.parts.indexOf("num") >= 0
        readonly property rect b: has ? w.box("num") : Qt.rect(0, 0, 1, 1)
        visible: has; x: b.x; y: b.y + (b.height - height) / 2; width: b.width; height: b.height * (w.flat || w.round ? 0.6 : 0.8)
        horizontalAlignment: Text.AlignHCenter; font.bold: true; text: w.words; color: w.muted ? w.dimText : w.dialText
    }
}
