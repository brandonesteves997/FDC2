// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A finger-sized level bar (value 0..1), horizontal or vertical, in the menu look:
// accent fill, 10 notch marks. It never changes `value` itself, it emits moved(v).
Item {
    id: vb
    property real value: 0
    property bool vertical: false
    property bool dim: false                  // e.g. muted
    property color fillColor: Theme.accent    // the volume widget can give its own colours
    property color trackColor: Theme.track
    signal moved(real v)
    signal released()

    Rectangle {
        id: trk
        anchors.fill: parent
        radius: Math.min(width, height) * 0.22
        color: vb.trackColor
        border.color: Theme.outline
        border.width: 1
    }
    Rectangle {
        radius: trk.radius
        color: vb.dim ? Theme.dimText : vb.fillColor
        x: 0
        y: vb.vertical ? parent.height * (1 - Math.max(0, Math.min(1, vb.value))) : 0
        width: vb.vertical ? parent.width : parent.width * Math.max(0, Math.min(1, vb.value))
        height: vb.vertical ? parent.height * Math.max(0, Math.min(1, vb.value)) : parent.height
        Behavior on width { NumberAnimation { duration: 70 } }
        Behavior on height { NumberAnimation { duration: 70 } }
    }
    Repeater {
        model: 9
        Rectangle {
            color: Theme.bg
            opacity: 0.55
            x: vb.vertical ? 0 : vb.width * (index + 1) / 10 - 1
            y: vb.vertical ? vb.height * (index + 1) / 10 - 1 : 0
            width: vb.vertical ? vb.width : 2
            height: vb.vertical ? 2 : vb.height
        }
    }
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        function pos(m) {
            var t = vb.vertical ? 1 - m.y / Math.max(1, vb.height) : m.x / Math.max(1, vb.width)
            vb.moved(Math.max(0, Math.min(1, t)))
        }
        onPressed: (mouse) => pos(mouse)
        onPositionChanged: (mouse) => pos(mouse)
        onReleased: vb.released()
    }
}
