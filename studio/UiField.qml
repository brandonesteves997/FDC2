// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// a small labelled text box; done() on Enter or leaving the box
// plugin trial: one control height, a hover tip, and an optional validator / monospace for codes like #RRGGBB
Item {
    id: f
    property string label: ""
    property alias text: input.text
    property alias inputItem: input
    property string placeholder: ""
    property string suffix: ""
    property bool numeric: false
    property var validator: null            // any QML validator; numeric uses the built-in number one
    property bool mono: false
    property string tip: ""
    property real labelW: 0                  // > 0: label on the left
    signal done()
    signal edited()
    width: parent ? parent.width : 280
    readonly property bool above: label !== "" && labelW <= 0     // label over the box
    height: above ? S.ctrlH + 18 : S.ctrlH
    Text { visible: f.label !== ""; y: f.labelW > 0 ? (S.ctrlH - implicitHeight) / 2 : 0; text: f.label; color: f.labelW > 0 ? S.dim : S.text; font.pixelSize: S.fs }
    Rectangle {
        id: box
        x: Math.max(0, f.labelW); y: f.above ? 18 : 0
        width: parent.width - Math.max(0, f.labelW); height: S.ctrlH; radius: S.radius
        color: S.bg; border.color: input.activeFocus ? S.accent : (hov.containsMouse ? S.hover : S.line)
        TextInput {
            id: input
            anchors.fill: parent; anchors.leftMargin: S.sp2; anchors.rightMargin: S.sp2 + sfx.implicitWidth
            verticalAlignment: TextInput.AlignVCenter
            color: S.text; font.pixelSize: S.fs; font.family: f.mono ? "monospace" : Qt.application.font.family
            clip: true; selectByMouse: true; activeFocusOnTab: true
            Accessible.role: Accessible.EditableText; Accessible.name: f.label !== "" ? f.label : f.placeholder
            validator: f.validator !== null ? f.validator : (f.numeric ? numVal : null)
            onAccepted: { f.done(); focus = false }
            onActiveFocusChanged: if (!activeFocus) f.done()
            onTextEdited: f.edited()
        }
        Text { id: sfx; anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
               text: f.suffix; color: S.faint; font.pixelSize: S.fs }
        Text { visible: input.text === "" && !input.activeFocus; x: S.sp2; anchors.verticalCenter: parent.verticalCenter
               text: f.placeholder; color: S.faint; font.pixelSize: S.fs }
        RegularExpressionValidator { id: numVal; regularExpression: /^-?[0-9]*\.?[0-9]*$/ }
        MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
        UiTip { text: f.tip; hovered: hov.containsMouse && !input.activeFocus }
    }
}
