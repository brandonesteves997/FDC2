// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Near the limit: a glow that comes in from the edges of the screen, and a faint tint that deepens (Gauge.qml > rlLevel).
Item {
    id: lg
    property real level: 0
    property bool edge: false
    property bool tint: false
    property bool pulse: false
    property color col: "#FF2A2A"
    property real reach: 0.12                   // how far the glow comes in, as a share of the shorter side
    property real beat: 1
    enabled: false
    function a(k) { return Qt.rgba(col.r, col.g, col.b, k) }
    SequentialAnimation on beat {               // slower than three times a second
        running: lg.pulse && lg.visible && !Config.reduceMotion; loops: Animation.Infinite
        NumberAnimation { to: 0.45; duration: 220; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 220; easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) lg.beat = 1
    }
    readonly property real d: Math.min(width, height) * reach * (0.6 + 0.4 * level)
    Item {
        anchors.fill: parent; visible: lg.edge; opacity: lg.level * lg.beat
        Rectangle { width: parent.width; height: lg.d; gradient: Gradient { GradientStop { position: 0; color: lg.a(0.85) } GradientStop { position: 0.35; color: lg.a(0.32) } GradientStop { position: 1; color: lg.a(0) } } }
        Rectangle { width: parent.width; height: lg.d; y: parent.height - height; gradient: Gradient { GradientStop { position: 0; color: lg.a(0) } GradientStop { position: 0.65; color: lg.a(0.32) } GradientStop { position: 1; color: lg.a(0.85) } } }
        Rectangle { height: parent.height; width: lg.d; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: lg.a(0.85) } GradientStop { position: 0.35; color: lg.a(0.32) } GradientStop { position: 1; color: lg.a(0) } } }
        Rectangle { height: parent.height; width: lg.d; x: parent.width - width; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: lg.a(0) } GradientStop { position: 0.65; color: lg.a(0.32) } GradientStop { position: 1; color: lg.a(0.85) } } }
    }
    Canvas {                                    // painted once; only how strong it is changes
        anchors.fill: parent; visible: lg.tint; opacity: lg.level
        readonly property string key: [lg.col, width, height, visible].join("|")
        onKeyChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"), w = width, h = height, R = Math.sqrt(w * w + h * h) / 2; c.reset(); if (!visible || R < 4) return
            var gr = c.createRadialGradient(w / 2, h / 2, R * 0.2, w / 2, h / 2, R)
            gr.addColorStop(0, lg.a(0.05)); gr.addColorStop(0.6, lg.a(0.18)); gr.addColorStop(1, lg.a(0.42)); c.fillStyle = gr; c.fillRect(0, 0, w, h)
        }
    }
}
