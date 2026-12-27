// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A big, finger-sized slider (value 0..1). It never changes `value` itself:
// it only emits moved(v), and the owner sets `value` (so bindings stay intact).
//   hue: true  -> rainbow track;   otherwise the track fades from c0 to c1.
Item {
    id: s
    property real value: 0
    property bool hue: false
    property color c0: "black"
    property color c1: "white"
    signal moved(real v)

    readonly property real kd: height * 0.9               // knob diameter
    readonly property real span: Math.max(1, width - kd)  // distance the knob travels

    function mix(t) {
        return Qt.rgba(c0.r + (c1.r - c0.r) * t, c0.g + (c1.g - c0.g) * t,
                       c0.b + (c1.b - c0.b) * t, c0.a + (c1.a - c0.a) * t)
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: s.height * 0.5
        radius: height * 0.5
        border.color: Theme.outline
        border.width: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0 / 6; color: s.hue ? Qt.hsva(0.0 / 6, 1, 1, 1) : s.mix(0.0 / 6) }
            GradientStop { position: 1.0 / 6; color: s.hue ? Qt.hsva(1.0 / 6, 1, 1, 1) : s.mix(1.0 / 6) }
            GradientStop { position: 2.0 / 6; color: s.hue ? Qt.hsva(2.0 / 6, 1, 1, 1) : s.mix(2.0 / 6) }
            GradientStop { position: 3.0 / 6; color: s.hue ? Qt.hsva(3.0 / 6, 1, 1, 1) : s.mix(3.0 / 6) }
            GradientStop { position: 4.0 / 6; color: s.hue ? Qt.hsva(4.0 / 6, 1, 1, 1) : s.mix(4.0 / 6) }
            GradientStop { position: 5.0 / 6; color: s.hue ? Qt.hsva(5.0 / 6, 1, 1, 1) : s.mix(5.0 / 6) }
            GradientStop { position: 6.0 / 6; color: s.hue ? Qt.hsva(1, 1, 1, 1) : s.mix(1.0) }
        }
    }
    Rectangle {
        width: s.kd; height: s.kd
        radius: width / 2
        y: (s.height - height) / 2
        x: Math.max(0, Math.min(1, s.value)) * s.span
        color: "#FFFFFF"
        border.color: "#202020"
        border.width: Math.max(2, s.height * 0.06)
    }
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        function pos(mx) { s.moved(Math.max(0, Math.min(1, (mx - s.kd / 2) / s.span))) }
        onPressed: (mouse) => pos(mouse.x)
        onPositionChanged: (mouse) => pos(mouse.x)
    }
}
