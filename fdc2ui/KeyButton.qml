// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A small touch button of a widget: an icon or a word, in three looks. Shared by the Volume widget and the Music player.
Item {
    id: key
    property string icon: ""
    property string label: ""
    property string name: ""
    property string look: "plain"               // plain (icon only) | outline | fill
    property color ink: Theme.text
    property color fill: Theme.track            // the filled look
    property color accent: Theme.accent         // while pressed
    property real corner: 1                     // 1 = round
    property real iconK: 0.56
    property bool repeats: false
    property var cfg: ({})                      // the item it belongs to: what its buttons are made of
    signal pressed1()
    scale: km.pressed && !Config.reduceMotion ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    Rectangle {
        anchors.fill: parent; visible: key.look !== "plain" || km.pressed
        radius: Math.min(width, height) * 0.5 * key.corner
        color: km.pressed ? Qt.rgba(key.accent.r, key.accent.g, key.accent.b, 0.35) : key.look === "fill" ? key.fill : "transparent"
        border.color: key.look === "outline" ? Qt.rgba(key.ink.r, key.ink.g, key.ink.b, 0.55) : "transparent"; border.width: Math.max(1, height * 0.035)
    }
    MadeOf { id: made; cfg: key.cfg; piece: "keys"; anchors.fill: parent; radius: Math.min(width, height) * 0.5 * key.corner; base: key.fill; pressed: km.pressed; lit: km.pressed; litCol: key.accent }
    MenuIcon { visible: key.icon !== ""; name: key.icon; color: key.ink; anchors.centerIn: parent; width: Math.min(parent.width, parent.height) * key.iconK; height: width; lineW: 2 }
    FitText { visible: key.label !== ""; anchors.centerIn: parent; width: parent.width * 0.84; height: parent.height * 0.4; horizontalAlignment: Text.AlignHCenter; font.bold: true; text: key.label; color: key.ink }
    MouseArea {
        id: km; anchors.fill: parent
        onPressed: { key.pressed1(); if (key.repeats) { again.interval = 420; again.restart() } }
        onReleased: again.stop(); onCanceled: again.stop()
    }
    Timer { id: again; repeat: true; onTriggered: { interval = 120; key.pressed1() } }
    Accessible.role: Accessible.Button; Accessible.name: name; Accessible.onPressAction: key.pressed1()
}
