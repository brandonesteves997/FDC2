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
    readonly property real maxG: 1.0
    readonly property real total: Math.sqrt(lat * lat + lon * lon)
    // design (menu: Gauge design -> G-meter design) and text (menu: Text)
    readonly property var cl: cfg.cluster || ({})
    readonly property string design: cl.gdesign || "rings"
    readonly property var tx: cfg.txt || ({})
    readonly property bool tVal: tx.val !== false
    readonly property bool tLab: tx.lab !== false
    readonly property real tScale: tx.size > 0 ? tx.size : 1
    readonly property real tDx: tx.dx || 0
    readonly property real tDy: tx.dy || 0
    readonly property bool anyText: tVal || tLab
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
            var t = gf.trail.slice(-17)
            t.push([gf.lat, gf.lon])
            gf.trail = t
        }
    }

    Item {
        id: dial
        width: gf.d; height: gf.d
        anchors.horizontalCenter: parent.horizontalCenter
        y: gf.anyText ? gf.height * 0.02 : (gf.height - gf.d) / 2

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
                width: gf.d * 0.035; height: width; radius: width / 2
                x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
                y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
                color: gf.accent
                opacity: (index + 1) / (gf.trail.length + 1) * 0.5
            }
        }
        Rectangle {                                     // halo around the dot (radar / HUD)
            readonly property real k: Math.min(1, gf.total / gf.maxG)
            readonly property real ang: Math.atan2(gf.lon, gf.lat)
            visible: gf.design !== "rings"
            width: gf.d * 0.16; height: width; radius: width / 2
            x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
            y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
            color: Qt.rgba(gf.total > 0.8 ? gf.redZone.r : gf.accent.r, gf.total > 0.8 ? gf.redZone.g : gf.accent.g, gf.total > 0.8 ? gf.redZone.b : gf.accent.b, 0.22)
        }
        Rectangle {
            readonly property real k: Math.min(1, gf.total / gf.maxG)
            readonly property real ang: Math.atan2(gf.lon, gf.lat)
            width: gf.d * 0.085; height: width; radius: width / 2
            x: dial.width / 2 + Math.cos(ang) * k * dial.width * 0.5 - width / 2
            y: dial.height / 2 + Math.sin(ang) * k * dial.height * 0.5 - height / 2
            color: gf.total > 0.8 ? gf.redZone : gf.needle
        }
    }

    // text band under the dial: value (left) and label (right); both can be hidden, resized and nudged from the Text page
    FitText {
        visible: gf.tVal
        scale: gf.tScale
        transform: Translate { x: gf.tDx * gf.width; y: gf.tDy * gf.height }
        x: 0; width: gf.width * (gf.tLab ? 0.5 : 1.0)
        y: gf.height - gf.textH; height: gf.textH
        horizontalAlignment: gf.tLab ? Text.AlignRight : Text.AlignHCenter
        font.bold: true
        text: gf.total.toFixed(2) + " G"
        color: gf.dialText
    }
    FitText {
        visible: gf.tLab
        scale: gf.tx.lsize > 0 ? gf.tx.lsize : 1
        transform: Translate { x: (gf.tx.ldx || 0) * gf.width; y: (gf.tx.ldy || 0) * gf.height }       // the label has its own position
        x: gf.tVal ? gf.width * 0.5 + gf.width * 0.02 : 0; width: gf.tVal ? gf.width * 0.48 : gf.width
        y: gf.height - gf.textH; height: gf.textH * 0.8
        horizontalAlignment: gf.tVal ? Text.AlignLeft : Text.AlignHCenter
        text: Vehicle.gMeasured ? "measured" : "estimate"
        color: gf.dimText
    }
}
