// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Soft-top and window buttons. They send I-Bus commands to the GM5 (through
// "Commands"); the state line shows what the car reports back.
WidgetBase {
    id: rp

    readonly property var topNames: ["closed", "open", "opening", "closing"]
    readonly property var moveNames: ["", "up", "down"]

    component Btn: Rectangle {
        id: btn
        property string label: ""
        signal clicked()
        radius: Math.min(height * 0.5, height * 0.18 * Theme.radius)
        color: ma.pressed ? rp.accent : Theme.roofPanel
        border.color: Theme.outline
        border.width: 1
        FitText {
            anchors.fill: parent
            anchors.margins: parent.height * 0.18
            horizontalAlignment: Text.AlignHCenter
            font.bold: true
            text: btn.label
            color: ma.pressed ? Theme.onAccent : rp.textColor
        }
        MouseArea { id: ma; anchors.fill: parent; onClicked: btn.clicked() }
    }

    FitText {
        id: stateText
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: parent.height * 0.17
        color: rp.dimText
        text: "Roof " + (rp.topNames[Vehicle.top] || "?")
              + "   Win D " + (rp.moveNames[Vehicle.winDriver] || "-")
              + "  P " + (rp.moveNames[Vehicle.winPass] || "-")
    }

    Grid {
        id: grid
        anchors { left: parent.left; right: parent.right; top: stateText.bottom; bottom: parent.bottom
                  topMargin: rp.height * 0.03 }
        columns: 2
        spacing: rp.height * 0.03
        readonly property real cw: (width - spacing) / 2
        readonly property real ch: (height - 2 * spacing) / 3

        Btn { width: grid.cw; height: grid.ch; label: "ROOF OPEN";  onClicked: Commands.roof(true) }
        Btn { width: grid.cw; height: grid.ch; label: "ROOF CLOSE"; onClicked: Commands.roof(false) }
        Btn { width: grid.cw; height: grid.ch; label: "DRIVER ▲";   onClicked: Commands.window(1, 1) }
        Btn { width: grid.cw; height: grid.ch; label: "DRIVER ▼";   onClicked: Commands.window(1, 2) }
        Btn { width: grid.cw; height: grid.ch; label: "PASS ▲";     onClicked: Commands.window(2, 1) }
        Btn { width: grid.cw; height: grid.ch; label: "PASS ▼";     onClicked: Commands.window(2, 2) }
    }
}
