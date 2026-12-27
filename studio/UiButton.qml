// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// S3e: the Studio's one button. No outline: a soft fill that brightens on hover and press; accent when it is the
// main action (primary) or on (active); red-tinted for removing (danger). icon: a glyph before the label, or alone
// (a square button, e.g. the nudge arrows).
Rectangle {
    id: b
    property string label: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool active: false
    property bool warn: false
    property real maxW: 1000                 // a longer name is cut short (the top bar)
    property bool tight: false               // the top bar's closer spacing
    property string tip: ""
    signal clicked()
    readonly property bool iconOnly: label === "" && icon !== ""
    height: S.ctrlH
    width: iconOnly ? S.ctrlH + S.sp2 : Math.min(maxW, Math.max(tight ? 48 : 56, row.implicitWidth + (tight ? S.sp4 + S.sp1 : S.sp6)))
    radius: S.radius
    color: !enabled ? S.btn : warn ? S.warn
         : (primary || active) ? (ma.pressed ? S.accentDim : (ma.containsMouse ? S.accentHi : S.accent))
         : danger ? (ma.pressed || ma.containsMouse ? S.btnDangerHover : S.btnDanger)
         : (ma.pressed ? S.btnPress : (ma.containsMouse ? S.btnHover : S.btn))
    opacity: enabled ? 1 : 0.5
    scale: ma.pressed ? 0.97 : 1             // gives a little under the mouse
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: S.sp2
        Text { visible: b.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: b.icon
               color: b.danger ? S.danger : ((b.primary || b.active) && b.enabled ? S.bg : S.text); font.pixelSize: S.fs }
        Text { visible: b.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: b.label
               width: Math.min(implicitWidth, b.maxW - S.sp4); elide: Text.ElideRight
               color: b.danger ? S.danger : ((b.primary || b.active || b.warn) && b.enabled ? S.bg : S.text); font.pixelSize: S.fs; font.bold: b.primary }      // (not when on: the wider letters moved its neighbours)
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
    UiKey { name: b.label !== "" ? b.label.replace("  ▾", "").replace("▶ ", "").replace(/^\?$/, "Help") : b.tip; on: b.active ? "yes" : ""; onPress: b.clicked() }
    UiTip { text: b.tip; hovered: ma.containsMouse }
}
