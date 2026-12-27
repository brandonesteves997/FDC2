// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// label ............ [ o] switch
Item {
    id: sw
    property string label: ""
    property string hint: ""
    property bool checked: false
    property string tip: ""
    signal toggled(bool on)
    width: parent ? parent.width : 280
    height: Math.max(32, words.height + (hint !== "" ? 8 : 0))
    Column {
        id: words
        anchors.left: parent.left; anchors.right: knob.left; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
        Text { width: parent.width; wrapMode: Text.WordWrap; text: sw.label; color: S.text; font.pixelSize: S.fs }
        Text { visible: sw.hint !== ""; width: parent.width; wrapMode: Text.WordWrap; text: sw.hint; color: S.faint; font.pixelSize: S.fsSmall }
    }
    Rectangle {
        id: knob
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 42; height: 22; radius: 11
        color: sw.checked ? S.accent : S.line
        Rectangle { width: 18; height: 18; radius: 9; y: 2; x: sw.checked ? parent.width - 20 : 2; color: S.white
                    Behavior on x { NumberAnimation { duration: 120 } } }
    }
    MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; onClicked: sw.toggled(!sw.checked) }
    UiKey { name: sw.label; on: sw.checked ? "yes" : "no"; onPress: sw.toggled(!sw.checked) }
    UiTip { text: sw.tip; hovered: swm.containsMouse }
}
