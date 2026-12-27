// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// G-force circle. NO accelerometer is fitted, so both values are ESTIMATES from what the car reports:
// sideways g from road speed and steering angle (bicycle model, ~14:1 steering ratio, 2.5 m wheelbase),
// forward / back g from how fast road speed changes. The dot moves the way you feel pushed.
WidgetBase {
    id: gf
    property real lat: 0                 // + = pushed to the right
    property real lon: 0                 // + = accelerating
    property real lastV: 0
    property var trail: []
    readonly property real maxG: Number(cl.gf_max) > 0 ? Number(cl.gf_max) : 1.0          // the outer edge
    readonly property int tail: cl.gf_tail !== undefined && cl.gf_tail !== "" ? Math.round(Number(cl.gf_tail)) : 17
    readonly property real dotK: Number(cl.gf_dot) > 0 ? Number(cl.gf_dot) : 1
    readonly property string says: cl.gf_num || "total"        // total | both (sideways and forward) | peak
    readonly property bool hold: cl.gf_peak === true
    property real most: 0                 // the most so far, for the marker and the number
    property real topAng: 0
    readonly property string only: cl.only || ""
    readonly property real total: Math.sqrt(lat * lat + lon * lon)
    // design (menu: Gauge design -> G-meter design) and text (menu: Text)
    readonly property var cl: cfg.cluster || ({})
    readonly property string design: cl.gdesign || "rings"
    readonly property var tx: cfg.txt || ({})
    readonly property bool tVal: tx.val !== false && (only === "" || only === "value")
    readonly property bool tLab: tx.lab !== false && (only === "" || only === "label")
    readonly property real bodyS: only === "" || only === "body" ? (tx.bs > 0 ? tx.bs : 1) : 0
    readonly property real tScale: tx.size > 0 ? tx.size : 1
    readonly property real tDx: tx.dx || 0
    readonly property real tDy: tx.dy || 0
    readonly property bool anyText: (tx.val !== false) || (tx.lab !== false)
    readonly property real textH: anyText ? height * 0.14 : 0                 // text band under the dial, kept inside the widget
    readonly property real d: Math.max(10, Math.min(width, height - textH - height * 0.04))

    function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }

    Timer {
        interval: 50; repeat: true; running: gf.visible
        onTriggered: {
            var v = Vehicle.canStale ? 0 : Vehicle.speedMph
            var ms = v * 0.44704
            var dv = (v - gf.lastV) * 0.44704 / 0.05
            gf.lastV = v
            var ay, ax
            if (Vehicle.gMeasured) {           // S3m: the phone's own accelerometer (OBD-II), not an estimate
                ay = Vehicle.gLat; ax = Vehicle.gLong
            } else {
                var delta = (Vehicle.steer / 14.0) * Math.PI / 180
                ay = ms * ms * Math.tan(delta) / 2.5 / 9.81
                ax = dv / 9.81
            }
            gf.lat += (gf.clamp(-ay, -1.2, 1.2) - gf.lat) * 0.2      // felt force: opposite to the turn
            gf.lon += (gf.clamp(ax, -1.2, 1.2) - gf.lon) * 0.2
            if (gf.total > gf.most) { gf.most = gf.total; gf.topAng = Math.atan2(gf.lon, gf.lat) }
            var t = gf.tail < 1 ? [] : gf.trail.slice(-gf.tail)
            if (gf.tail > 0) t.push([gf.lat, gf.lon])
            gf.trail = t
        }
    }

    Item {
        id: dial
        width: gf.d; height: gf.d
        anchors.horizontalCenter: parent.horizontalCenter
        y: gf.anyText ? gf.height * 0.02 : (gf.height - gf.d) / 2
        transform: [ Scale { origin.x: dial.width / 2; origin.y: dial.height / 2; xScale: gf.bodyS; yScale: gf.bodyS }, Translate { x: (gf.tx.bx || 0) * gf.width; y: (gf.tx.by || 0) * gf.height } ]

        MadeOf { cfg: gf.cfg; piece: "dial"; anchors.fill: parent; radius: gf.design === "hud" || gf.design === "bars" ? width * 0.08 : width / 2; base: gf.dimColor }
        // ---- rings (the original look)
        Item {
            anchors.fill: parent
            visible: gf.design === "rings"
            Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.color: Theme.dimText; border.width: Math.max(1, gf.d * 0.012) }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: width; radius: width / 2; color: "transparent"
                        border.color: gf.dimColor; border.width: Math.max(1, gf.d * 0.008) }
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, gf.d * 0.006); color: gf.dimColor }
            Rectangle { anchors.centerIn: parent; height: parent.height; width: Math.max(1, gf.d * 0.006); color: gf.dimColor }
        }

        // ---- radar: dark disc, range rings, bearing lines, a sweeping arm and the dot as a blip
        Item {
            anchors.fill: parent
            visible: gf.design === "radar"
            Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.08)
                        border.color: gf.accent; border.width: Math.max(1, gf.d * 0.015) }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.667; height: width; radius: width / 2; color: "transparent"
                        border.color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.45); border.width: Math.max(1, gf.d * 0.007) }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.333; height: width; radius: width / 2; color: "transparent"
                        border.color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.45); border.width: Math.max(1, gf.d * 0.007) }
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, gf.d * 0.005); color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.4) }
            Rectangle { anchors.centerIn: parent; height: parent.height; width: Math.max(1, gf.d * 0.005); color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.4) }
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, gf.d * 0.004); rotation: 45; color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.18) }
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, gf.d * 0.004); rotation: -45; color: Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.18) }
            Canvas {                                    // the sweep: a wedge that fades behind the arm
                readonly property string colourKeyNow: gf.colourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: sweepCv
                anchors.fill: parent
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var cx = width / 2, r = width / 2 - 2, n = 18
                    for (var q = 0; q < n; ++q) {
                        var a1 = -q * 0.045, a0 = -(q + 1) * 0.045
                        c.fillStyle = Qt.rgba(gf.accent.r, gf.accent.g, gf.accent.b, 0.34 * (1 - q / n))
                        c.beginPath(); c.moveTo(cx, cx); c.arc(cx, cx, r, a0, a1); c.closePath(); c.fill()
                    }
                    c.strokeStyle = "" + gf.accent; c.lineWidth = Math.max(1.5, width * 0.012)
                    c.beginPath(); c.moveTo(cx, cx); c.lineTo(cx + r, cx); c.stroke()
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                Connections { target: gf; function onAccentChanged() { sweepCv.requestPaint() } }
                NumberAnimation on rotation { from: 0; to: 360; duration: 3600; loops: Animation.Infinite; running: gf.visible && gf.design === "radar" && !Config.reduceMotion }
            }
        }

        // ---- a heat plate: the ring fills with colour as the force rises
        Item {
            anchors.fill: parent; visible: gf.design === "heat"
            Repeater { model: 4; Rectangle { required property int index; readonly property real q: 1 - index * 0.25
                anchors.centerIn: parent; width: parent.width * q; height: width; radius: width / 2
                readonly property bool lit: gf.total / gf.maxG > q - 0.25
                color: Qt.rgba((q > 0.76 ? gf.redZone : gf.accent).r, (q > 0.76 ? gf.redZone : gf.accent).g, (q > 0.76 ? gf.redZone : gf.accent).b, lit ? 0.2 : 0.05); border.color: lit ? (q > 0.76 ? gf.redZone : gf.accent) : gf.dimColor; border.width: Math.max(1, gf.d * 0.008) } }
        }
        // ---- a ball in a glass bowl
        Item {
            anchors.fill: parent; visible: gf.design === "bowl"
            Rectangle { anchors.fill: parent; radius: width / 2; gradient: Gradient { GradientStop { position: 0; color: Qt.darker(gf.dimColor, 1.7) } GradientStop { position: 1; color: Qt.lighter(gf.dimColor, 1.15) } } border.color: Qt.lighter(gf.dimColor, 2.2); border.width: Math.max(2, gf.d * 0.035) }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.3; height: width; radius: width / 2; color: "transparent"; border.color: Qt.rgba(gf.dimText.r, gf.dimText.g, gf.dimText.b, 0.5); border.width: Math.max(1, gf.d * 0.01) }
            Rectangle { x: parent.width * 0.2; y: parent.height * 0.09; width: parent.width * 0.6; height: parent.height * 0.26; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.05) }
        }
        // ---- four bars: left, right, speeding up, braking
        Item {
            id: four
            anchors.fill: parent; visible: gf.design === "bars"
            Repeater { model: 4; Item { required property int index
                readonly property bool up: index > 1
                readonly property real v: Math.max(0, Math.min(1, (index === 0 ? -gf.lat : index === 1 ? gf.lat : index === 2 ? -gf.lon : gf.lon) / gf.maxG))
                readonly property real t: four.width * 0.14
                readonly property real l: four.width * 0.4
                width: up ? t : l; height: up ? l : t; x: up ? (four.width - t) / 2 : index === 0 ? 0 : four.width - l; y: up ? (index === 2 ? 0 : four.height - l) : (four.height - t) / 2
                Rectangle { anchors.fill: parent; radius: parent.t * 0.25; color: gf.dimColor }
                Rectangle { radius: parent.t * 0.25; color: parent.v > 0.8 ? gf.redZone : gf.accent
                    width: parent.up ? parent.width : parent.width * parent.v; height: parent.up ? parent.height * parent.v : parent.height
                    x: parent.index === 0 ? parent.width - width : 0; y: parent.index === 2 ? parent.height - height : 0 } } }
        }
        // ---- a racing target: cross hairs with figures on them
        Item {
            anchors.fill: parent; visible: gf.design === "target"
            Repeater { model: 3; Rectangle { required property int index; anchors.centerIn: parent; width: parent.width * (index + 1) / 3; height: width; radius: width / 2; color: "transparent"; border.color: index === 2 ? gf.dialText : gf.dimColor; border.width: Math.max(1, gf.d * (index === 2 ? 0.02 : 0.007)) } }
            Repeater { model: 24; Rectangle { required property int index; width: Math.max(1, gf.d * 0.008); height: gf.d * (index % 6 === 0 ? 0.07 : 0.035); x: parent.width / 2 - width / 2; y: 0; color: index % 6 === 0 ? gf.accent : gf.dimText; transform: Rotation { origin.x: width / 2; origin.y: gf.d / 2; angle: index * 15 } } }
            FitText { visible: gf.tLab; x: parent.width * 0.52; y: parent.height * 0.17; width: parent.width * 0.16; height: parent.height * 0.07; text: (gf.maxG * 0.667).toFixed(1); color: gf.dimText }
            FitText { visible: gf.tLab; x: parent.width * 0.52; y: parent.height * 0.34; width: parent.width * 0.16; height: parent.height * 0.07; text: (gf.maxG * 0.333).toFixed(1); color: gf.dimText }
        }
        Rectangle {                                     // the most so far
            visible: gf.hold && gf.most > 0.05
            readonly property real k: Math.min(1, gf.most / gf.maxG)
            width: gf.d * 0.06; height: width; radius: width / 2; color: "transparent"; border.color: gf.redZone; border.width: Math.max(1.5, gf.d * 0.012)
            x: dial.width / 2 + Math.cos(gf.topAng) * k * dial.width * 0.5 - width / 2; y: dial.height / 2 + Math.sin(gf.topAng) * k * dial.height * 0.5 - height / 2
        }

        // ---- HUD: corner brackets, fine crosshair and a small centre ring
        Item {
            anchors.fill: parent
            visible: gf.design === "hud"
            readonly property real bl: gf.d * 0.2
            readonly property real bt: Math.max(2, gf.d * 0.014)
            Rectangle { x: 0; y: 0; width: parent.bl; height: parent.bt; color: gf.accent }
            Rectangle { x: 0; y: 0; width: parent.bt; height: parent.bl; color: gf.accent }
            Rectangle { x: parent.width - parent.bl; y: 0; width: parent.bl; height: parent.bt; color: gf.accent }
            Rectangle { x: parent.width - parent.bt; y: 0; width: parent.bt; height: parent.bl; color: gf.accent }
            Rectangle { x: 0; y: parent.height - parent.bt; width: parent.bl; height: parent.bt; color: gf.accent }
            Rectangle { x: 0; y: parent.height - parent.bl; width: parent.bt; height: parent.bl; color: gf.accent }
            Rectangle { x: parent.width - parent.bl; y: parent.height - parent.bt; width: parent.bl; height: parent.bt; color: gf.accent }
            Rectangle { x: parent.width - parent.bt; y: parent.height - parent.bl; width: parent.bt; height: parent.bl; color: gf.accent }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: width; radius: width / 2; color: "transparent"
                        border.color: gf.dimColor; border.width: Math.max(1, gf.d * 0.008) }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.7; height: Math.max(1, gf.d * 0.005); color: gf.dimColor }
            Rectangle { anchors.centerIn: parent; height: parent.height * 0.7; width: Math.max(1, gf.d * 0.005); color: gf.dimColor }
        }

        // direction hints inside the disc (part of the label text, so they go when the label is hidden)
        FitText { visible: gf.tLab && gf.design === "radar"; x: dial.width * 0.4; y: dial.height * 0.03; width: dial.width * 0.2; height: dial.height * 0.08
                  horizontalAlignment: Text.AlignHCenter; text: "ACC"; color: gf.dimText }
        FitText { visible: gf.tLab && gf.design === "radar"; x: dial.width * 0.4; y: dial.height * 0.89; width: dial.width * 0.2; height: dial.height * 0.08
                  horizontalAlignment: Text.AlignHCenter; text: "BRK"; color: gf.dimText }

        Repeater {
            model: gf.trail
            delegate: Rectangle {
                required property int index
                required property var modelData
                readonly property real k: Math.min(1, Math.hypot(modelData[0], modelData[1]) / gf.maxG)
                readonly property real ang: Math.atan2(modelData[1], modelData[0])
                visible: gf.design !== "bars"
                width: gf.d * 0.035 * gf.dotK; height: width; radius: width / 2
                x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
                y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
                color: gf.accent
                opacity: (index + 1) / (gf.trail.length + 1) * 0.5
            }
        }
        Rectangle {                                     // halo around the dot (radar / HUD)
            readonly property real k: Math.min(1, gf.total / gf.maxG)
            readonly property real ang: Math.atan2(gf.lon, gf.lat)
            visible: gf.design === "radar" || gf.design === "hud"
            width: gf.d * 0.16; height: width; radius: width / 2
            x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
            y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
            color: Qt.rgba(gf.total > 0.8 ? gf.redZone.r : gf.accent.r, gf.total > 0.8 ? gf.redZone.g : gf.accent.g, gf.total > 0.8 ? gf.redZone.b : gf.accent.b, 0.22)
        }
        Rectangle {
            readonly property real k: Math.min(1, gf.total / gf.maxG)
            readonly property real ang: Math.atan2(gf.lon, gf.lat)
            visible: gf.design !== "bars"
            width: gf.d * (gf.design === "bowl" ? 0.17 : 0.085) * gf.dotK; height: width; radius: width / 2
            x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
            y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
            color: gf.total > 0.8 ? gf.redZone : gf.needle
            MadeOf { cfg: gf.cfg; piece: "ball"; anchors.fill: parent; radius: width / 2; base: parent.color }
        }
    }

    // text band under the dial: value (left) and label (right); both can be hidden, resized and nudged from the Text page
    MadeInk { cfg: gf.cfg; piece: "letters"; mask: valT; visible: valT.visible; x: valT.x + gf.tDx * gf.width; y: valT.y + gf.tDy * gf.height; width: valT.width; height: valT.height; scale: valT.scale }
    MadeInk { cfg: gf.cfg; piece: "letters"; mask: labT; visible: labT.visible; x: labT.x + (gf.tx.ldx || 0) * gf.width; y: labT.y + (gf.tx.ldy || 0) * gf.height; width: labT.width; height: labT.height; scale: labT.scale }
    FitText {
        id: valT
        visible: gf.tVal
        scale: gf.tScale
        transform: Translate { x: gf.tDx * gf.width; y: gf.tDy * gf.height }
        x: 0; width: gf.width * (gf.tLab ? 0.5 : 1.0)
        y: gf.height - gf.textH; height: gf.textH
        horizontalAlignment: gf.tLab ? Text.AlignRight : Text.AlignHCenter
        font.bold: true
        text: gf.says === "both" ? Math.abs(gf.lat).toFixed(2) + "  " + Math.abs(gf.lon).toFixed(2) : gf.says === "peak" ? gf.most.toFixed(2) + " G most" : gf.total.toFixed(2) + " G"
        color: gf.dialText
    }
    FitText {
        id: labT
        visible: gf.tLab
        scale: gf.tx.lsize > 0 ? gf.tx.lsize : 1
        transform: Translate { x: (gf.tx.ldx || 0) * gf.width; y: (gf.tx.ldy || 0) * gf.height }       // the label has its own position
        x: gf.tVal ? gf.width * 0.5 + gf.width * 0.02 : 0; width: gf.tVal ? gf.width * 0.48 : gf.width
        y: gf.height - gf.textH; height: gf.textH * 0.8
        horizontalAlignment: gf.tVal ? Text.AlignLeft : Text.AlignHCenter
        text: Vehicle.gMeasured ? "measured" : "estimate"
        color: gf.dimText
    }
    function partRects() {
        var out = [], w = Math.max(1, width), h = Math.max(1, height)
        function add(k, n, a, b) { out.push({ key: k, label: n, r: [Math.min(a.x, b.x) / w, Math.min(a.y, b.y) / h, Math.abs(b.x - a.x) / w, Math.abs(b.y - a.y) / h] }) }
        function txt(o, k, n) { if (!o.visible) return; var pw = Math.min(o.width, o.paintedWidth), x0 = o.horizontalAlignment === Text.AlignLeft ? 0 : o.horizontalAlignment === Text.AlignRight ? o.width - pw : (o.width - pw) / 2
                                add(k, n, o.mapToItem(gf, x0, 0), o.mapToItem(gf, x0 + pw, o.height)) }
        if (bodyS > 0) add("body", "G circle", dial.mapToItem(gf, 0, 0), dial.mapToItem(gf, dial.width, dial.height))
        txt(valT, "value", "Number"); txt(labT, "label", "Label")
        return out
    }
}
