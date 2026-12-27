// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S

// Help animation player (S2). Plays a short looping demo from HelpDemos.js on a 300 x 170 stage.
// A demo is { items: { key: { kind, x, y, w, h, ... } }, steps: [ [ms, { key: { prop: value } }], ... ] }.
// Each step changes some item properties; they glide to their new values over the step's time.
// kinds: screen, panel, card, gauge (style dial | bar | digits, value 0..1, flip), cursor (click), vline, hline,
//        zone, label, text, chip (lit), shape (shape key), icon (name, pack), swatch
Rectangle {
    id: dp
    property var demo: null
    property bool playing: visible && demo !== null
    property int step: -1
    property var st: ({})
    property int animMs: 400
    readonly property real k: Math.min(width / 300, height / 170)
    color: "#0D0F12"
    radius: S.radius
    border.color: S.line
    clip: true
    implicitWidth: 300; implicitHeight: 170

    function reset() {
        var s = {}, it = demo ? demo.items : {}
        for (var key in it) { var o = {}; for (var p in it[key]) o[p] = it[key][p]; s[key] = o }
        st = s; step = -1
    }
    function next() {
        if (!demo || !demo.steps || demo.steps.length === 0) return
        step = step + 1
        if (step >= demo.steps.length) { reset(); step = -1; tick.interval = 900; tick.restart(); return }
        var sp = demo.steps[step], patch = sp[1], s = {}
        animMs = Math.max(120, sp[0] * 0.85)
        for (var key in st) { var o = {}; for (var p in st[key]) o[p] = st[key][p]; s[key] = o }
        for (var pk in patch) { if (!s[pk]) s[pk] = {}; for (var q in patch[pk]) s[pk][q] = patch[pk][q] }
        st = s
        tick.interval = sp[0]; tick.restart()
    }
    onDemoChanged: { reset(); tick.interval = 700; if (playing) tick.restart() }
    onPlayingChanged: { if (playing) { reset(); tick.interval = 700; tick.restart() } else tick.stop() }
    Timer { id: tick; repeat: false; onTriggered: dp.next() }

    Item {
        id: stage
        width: 300; height: 170
        anchors.centerIn: parent
        scale: dp.k
        Repeater {
            model: dp.demo ? Object.keys(dp.demo.items) : []
            Item {
                id: el
                required property var modelData
                readonly property var d: dp.st[modelData] || ({})
                readonly property string kind: d.kind || ""
                x: d.x || 0; y: d.y || 0
                width: d.w || 0; height: d.h || 0
                opacity: d.o !== undefined ? d.o : 1
                z: d.z || (kind === "cursor" ? 100 : (kind === "label" ? 90 : 0))
                Behavior on x { NumberAnimation { duration: dp.animMs; easing.type: Easing.InOutQuad } }
                Behavior on y { NumberAnimation { duration: dp.animMs; easing.type: Easing.InOutQuad } }
                Behavior on width { NumberAnimation { duration: dp.animMs; easing.type: Easing.InOutQuad } }
                Behavior on height { NumberAnimation { duration: dp.animMs; easing.type: Easing.InOutQuad } }
                Behavior on opacity { NumberAnimation { duration: dp.animMs } }

                Rectangle {                          // screen, panel, card, zone, swatch, chip
                    visible: ["screen", "panel", "card", "zone", "swatch", "chip"].indexOf(el.kind) >= 0
                    anchors.fill: parent
                    radius: el.kind === "chip" ? height / 2 : (el.d.r !== undefined ? el.d.r : (el.kind === "card" ? 4 : 2))
                    color: el.kind === "screen" ? (el.d.col || "#000000") : (el.kind === "zone" ? Qt.rgba(0.24, 0.55, 0.99, el.d.lit ? 0.45 : 0.06)
                           : (el.kind === "chip" ? (el.d.lit ? S.accent : S.row) : (el.d.col || S.row)))
                    border.color: el.kind === "zone" ? (el.d.lit ? "#FFFFFF" : "#3D8BFD") : (el.d.sel ? S.accent : (el.d.line || S.line))
                    border.width: el.d.sel ? 2 : 1
                    Behavior on color { ColorAnimation { duration: dp.animMs } }
                    Text { visible: el.kind === "chip" || (el.d.text || "") !== ""; anchors.centerIn: parent; text: el.d.text || ""
                           color: S.text; font.pixelSize: el.d.fs || 9 }
                }
                Rectangle {                          // selection handles
                    visible: el.d.sel === true
                    anchors.fill: parent; color: "transparent"; border.color: S.accent; border.width: 2
                    Repeater {
                        model: [[0, 0], [1, 0], [0, 1], [1, 1]]
                        Rectangle {
                            required property var modelData
                            width: 5; height: 5; color: "#FFFFFF"
                            x: modelData[0] * el.width - 2.5; y: modelData[1] * el.height - 2.5
                        }
                    }
                }
                Canvas {                             // gauge
                    id: gauge2d
                    visible: el.kind === "gauge"
                    anchors.fill: parent
                    property real v: el.d.value !== undefined ? el.d.value : 0.4
                    property string style: el.d.style || "dial"
                    property bool flip: el.d.flip === true
                    property color col: el.d.col || S.accent
                    property bool round: el.d.round === true
                    Behavior on v { NumberAnimation { duration: dp.animMs; easing.type: Easing.InOutQuad } }
                    onVChanged: requestPaint()
                    onStyleChanged: requestPaint()
                    onFlipChanged: requestPaint()
                    onColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width, h = height, f = flip ? 1 - v : v
                        c.fillStyle = "#14171C"; c.strokeStyle = "#323840"; c.lineWidth = 1
                        c.beginPath(); c.rect(0.5, 0.5, w - 1, h - 1); c.fill(); c.stroke()
                        if (style === "bar") {
                            var bh = h * 0.28, by = h * 0.5 - bh / 2
                            c.fillStyle = "#2A2F37"; c.fillRect(w * 0.08, by, w * 0.84, bh)
                            c.fillStyle = "" + col
                            if (flip) c.fillRect(w * 0.92 - w * 0.84 * v, by, w * 0.84 * v, bh); else c.fillRect(w * 0.08, by, w * 0.84 * v, bh)
                        } else if (style === "digits") {
                            c.fillStyle = "" + col; c.font = "bold " + Math.round(h * 0.45) + "px sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"
                            c.fillText("" + Math.round(v * 160), w / 2, h / 2)
                        } else {
                            var cx = w / 2, cy = h * 0.6, R = Math.min(w, h) * 0.42
                            var a0 = Math.PI * 0.75, a1 = Math.PI * 2.25
                            c.strokeStyle = "#2A2F37"; c.lineWidth = Math.max(2, R * 0.12)
                            c.beginPath(); c.arc(cx, cy, R, a0, a1); c.stroke()
                            c.strokeStyle = "" + col
                            c.beginPath()
                            if (flip) c.arc(cx, cy, R, a1 - (a1 - a0) * v, a1); else c.arc(cx, cy, R, a0, a0 + (a1 - a0) * v)
                            c.stroke()
                            var an = flip ? a1 - (a1 - a0) * v : a0 + (a1 - a0) * v
                            c.strokeStyle = "#FF3B30"; c.lineWidth = Math.max(1.5, R * 0.06)
                            c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.cos(an) * R * 0.9, cy + Math.sin(an) * R * 0.9); c.stroke()
                        }
                    }
                }
                ShapeCard {                          // a card shape
                    visible: el.kind === "shape"
                    anchors.fill: parent
                    shape: el.d.shape || "rect"
                    fill: el.d.col || S.hover; stroke: S.dim; strokeW: 1
                }
                MenuIcon {                           // an icon
                    visible: el.kind === "icon"
                    anchors.fill: parent
                    name: el.d.name || "menu"; pack: el.d.pack || "line"; color: S.text
                }
                Rectangle {                          // guide lines
                    visible: el.kind === "vline" || el.kind === "hline"
                    width: el.kind === "vline" ? 1 : 300; height: el.kind === "vline" ? 170 : 1
                    x: el.kind === "vline" ? 0 : -el.x; y: el.kind === "vline" ? -el.y : 0
                    color: "#FF2FD0"
                }
                Rectangle {                          // label bubble
                    visible: el.kind === "label"
                    width: lt.implicitWidth + 12; height: lt.implicitHeight + 6; radius: 4
                    color: "#2B3139"; border.color: S.accent
                    Text { id: lt; anchors.centerIn: parent; text: el.d.text || ""; color: S.text; font.pixelSize: 10 }
                }
                Text {                               // plain text
                    visible: el.kind === "text"
                    text: el.d.text || ""; color: el.d.col || S.dim; font.pixelSize: el.d.fs || 10; font.bold: el.d.bold === true
                }
                Item {                               // mouse pointer, with a ring on a click
                    visible: el.kind === "cursor"
                    Rectangle { x: -7; y: -7; width: 14; height: 14; radius: 7; color: "transparent"; border.color: "#FFFFFF"; border.width: 2
                                opacity: el.d.click ? 0.9 : 0; scale: el.d.click ? 1.6 : 0.6
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                                Behavior on scale { NumberAnimation { duration: 180 } }
                    }
                    Canvas {
                        width: 14; height: 20
                        onPaint: { var c = getContext("2d"); c.reset(); c.fillStyle = "#FFFFFF"; c.strokeStyle = "#000000"; c.lineWidth = 1
                                   c.beginPath(); c.moveTo(1, 1); c.lineTo(1, 16); c.lineTo(5, 12); c.lineTo(8, 19); c.lineTo(10, 18); c.lineTo(7, 11); c.lineTo(12, 11); c.closePath(); c.fill(); c.stroke() }
                    }
                }
            }
        }
    }
}
