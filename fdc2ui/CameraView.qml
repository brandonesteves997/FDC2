// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Rear camera picture + parking guide lines. Until a real camera is connected (Phase 5, USB capture box) it draws a
// TEST VIEW of a road behind the car so the guide lines and the layout can be checked. The guide lines bend with the
// steering wheel: red = very close, amber = near, green = clear.
Item {
    id: cv
    readonly property real u: Math.max(1, Math.min(width, height))
    property bool acting: false                    // the Studio: the wheel turned, to show the lines bend
    readonly property real steer: acting ? 0.6 : Math.max(-1, Math.min(1, Vehicle.steer / 360))
    property string guides: Config.cameraGuides ? "bands" : "off"     // bands | thin | dots | off
    property bool bend: true                       // the lines follow the steering
    property bool bumper: true
    property bool words: true
    property bool flip: false                      // left and right swapped, as in a mirror
    onGuidesChanged: cnv.requestPaint()
    onBendChanged: cnv.requestPaint()
    onBumperChanged: cnv.requestPaint()
    property bool live: false                      // becomes true when a real video feed is attached

    Rectangle { anchors.fill: parent; color: "#06090C" }
    Canvas {
        id: cnv
        anchors.fill: parent
        transform: Scale { origin.x: cnv.width / 2; xScale: cv.flip ? -1 : 1 }
        onPaint: {
            var c = getContext("2d")
            c.reset()
            var w = width, h = height, hz = h * 0.42, cx = w / 2
            if (!cv.live) {
                var sky = c.createLinearGradient(0, 0, 0, hz)
                sky.addColorStop(0, "#0B1722"); sky.addColorStop(1, "#1C2D3B")
                c.fillStyle = sky; c.fillRect(0, 0, w, hz)
                var gr = c.createLinearGradient(0, hz, 0, h)
                gr.addColorStop(0, "#1A2127"); gr.addColorStop(1, "#0C1013")
                c.fillStyle = gr; c.fillRect(0, hz, w, h - hz)
                c.fillStyle = "#222B33"                       // road
                c.beginPath(); c.moveTo(cx - w * 0.03, hz); c.lineTo(cx + w * 0.03, hz); c.lineTo(w * 0.98, h); c.lineTo(w * 0.02, h); c.closePath(); c.fill()
                c.strokeStyle = "#566370"; c.lineWidth = Math.max(2, w * 0.004)   // lane edges and centre dashes
                for (var s = -1; s <= 1; s += 2) {
                    c.beginPath(); c.moveTo(cx + s * w * 0.03 * 0.7, hz); c.lineTo(cx + s * w * 0.46, h); c.stroke()
                }
                for (var k = 0; k < 6; ++k) {
                    var t0 = Math.pow(k / 6, 1.6), t1 = Math.pow((k + 0.5) / 6, 1.6)
                    c.beginPath(); c.moveTo(cx, hz + (h - hz) * t0); c.lineTo(cx, hz + (h - hz) * t1); c.stroke()
                }
            }
            if (cv.guides !== "off") {
                var st = cv.bend ? cv.steer : 0
                function pt(side, d) {                       // d: 0 at the bumper .. 1 at the horizon
                    var y = h - (h - hz) * d * 0.9
                    var half = w * 0.36 * (1 - d * 0.7)
                    var bend = st * w * 0.34 * d * d
                    return [cx + side * half + bend, y]
                }
                var bands = [[0, 0.22, "#FF3B30"], [0.22, 0.5, "#FFB000"], [0.5, 0.85, "#34C759"]]
                c.lineCap = "round"; c.lineJoin = "round"
                for (var b = 0; b < bands.length; ++b) {
                    c.strokeStyle = bands[b][2]
                    c.lineWidth = (cv.guides === "thin" ? Math.max(1, cv.u * 0.005) : Math.max(3, cv.u * 0.014)) * (1 - bands[b][0] * 0.4)
                    if (cv.guides === "dots") {
                        c.fillStyle = bands[b][2]
                        for (var e = -1; e <= 1; e += 2) for (var j = 0; j < 5; ++j) { var q = pt(e, bands[b][0] + (bands[b][1] - bands[b][0]) * j / 5); c.beginPath(); c.arc(q[0], q[1], Math.max(1.5, cv.u * 0.012 * (1 - bands[b][0] * 0.5)), 0, 6.2832); c.fill() }
                        continue
                    }
                    for (var sd = -1; sd <= 1; sd += 2) {
                        c.beginPath()
                        for (var i = 0; i <= 8; ++i) {
                            var p = pt(sd, bands[b][0] + (bands[b][1] - bands[b][0]) * i / 8)
                            if (i) c.lineTo(p[0], p[1]); else c.moveTo(p[0], p[1])
                        }
                        c.stroke()
                    }
                    var l = pt(-1, bands[b][1]), r = pt(1, bands[b][1])      // cross bar at the end of each band
                    c.beginPath(); c.moveTo(l[0], l[1]); c.lineTo(r[0], r[1]); c.stroke()
                }
            }
            c.fillStyle = "#05070A"                          // the car's own bumper along the bottom
            if (cv.bumper) c.fillRect(0, h - h * 0.05, w, h * 0.05)
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: cv
            function onSteerChanged() { cnv.requestPaint() }
            function onLiveChanged() { cnv.requestPaint() }
        }
        Connections {
            target: Config
            function onSettingsChanged() { cnv.requestPaint() }
        }
    }
    FitText {
        visible: cv.words
        x: cv.u * 0.04; y: cv.u * 0.03
        width: cv.width * 0.4; height: cv.u * 0.07
        font.bold: true
        text: "REAR VIEW"
        color: "#9FB6C6"
    }
    FitText {
        visible: cv.words && !cv.live
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: cv.u * 0.07 }
        width: cv.width * 0.7; height: cv.u * 0.05
        horizontalAlignment: Text.AlignHCenter
        text: "TEST VIEW  -  no camera connected"
        color: "#668899"
    }
}
