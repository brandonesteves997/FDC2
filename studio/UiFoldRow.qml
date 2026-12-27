// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// The row that opens something. Three kinds, each with its own look, so it is plain what you are opening:
//   section   a settings group: a solid bar, arrow in front, bold name. Open: a blue bar on top of its own panel (UiSection)
//   sub       a group inside a section: no box, a line under it. Open: blue name, its settings behind a guide line (UiFold)
//   pick      a pick list: a dark field with the choice in it and an arrow button at the end (UiDropdown)
Rectangle {
    id: fr
    property string kind: "section"
    property string label: ""
    property string sub: ""                  // a second, quieter line
    property string value: ""                // what is chosen now, or how many there are
    property string tip: ""                  // (i) beside the name
    property bool open: false
    property bool enabledRow: true
    property int role: Accessible.Button
    property alias key: rk                   // the keyboard part, for a pick list's own keys
    property real lead: 0                    // room for something in front of the choice (a colour swatch)
    readonly property bool hovered: fm.containsMouse
    property bool byKey: false               // pressed from the keyboard, not the mouse
    property bool canBeOn: false             // something that can be switched on: a dot shows that it is
    readonly property bool quiet: ["", "Off", "None", "Flat", "Plain", "Standard", "No pattern", "0.0°", "100 %"].indexOf(value) >= 0
    readonly property bool pick: kind === "pick"
    signal pressed()
    // after opening: the row stays under the pointer when a good part of what came out can be seen; otherwise the page moves up just enough
    function reveal(group) { revealT.group = group; revealT.restart() }
    Timer { id: revealT; property Item group: null; interval: 60; onTriggered: {
        var p = group ? group.parent : null
        while (p && p.contentY === undefined) p = p.parent
        if (!p) return
        var y = group.mapToItem(p.contentItem, 0, 0).y, want = Math.min(y - 6, y + Math.min(group.height + 8, height + 190) - p.height), top = Math.max(0, p.contentHeight - p.height)
        if (want > p.contentY) revealA.go(p, Math.min(top, want))
    } }
    NumberAnimation { id: revealA; property: "contentY"; duration: 220; easing.type: Easing.OutCubic; function go(f, to_) { stop(); target = f; to = to_; start() } }
    width: parent ? parent.width : 280
    height: sub !== "" ? 50 : kind === "section" ? 40 : 34
    radius: S.radius
    color: fm.pressed ? S.btnPress : pick ? (fm.containsMouse ? S.black : S.bg) : kind === "sub" ? (fm.containsMouse ? S.btn : "transparent")
         : open ? S.accentDim : fm.containsMouse ? S.hover : S.row
    border.color: open ? S.accent : S.line; border.width: pick ? 1 : 0
    Rectangle { visible: fr.kind === "sub"; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: fr.open ? S.accent : S.line }
    Text { id: arrow; visible: !fr.pick; x: fr.kind === "sub" ? 4 : 10; width: 14; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
           text: "▾"; rotation: fr.open ? 0 : -90; color: fr.open ? S.accentHi : S.dim; font.pixelSize: S.fs }
    readonly property real textX: pick ? 12 : arrow.x + 22
    Text { id: fl; x: fr.textX; y: fr.sub !== "" ? 8 : (parent.height - height) / 2; text: fr.label; color: fr.pick ? S.dim : fr.kind === "sub" && fr.open ? S.accentHi : S.text
           font.pixelSize: S.fs; font.bold: fr.kind === "section"
           width: Math.min(implicitWidth, parent.width - x - (fr.pick ? 60 : 14) - (fr.tip !== "" ? 26 : 0)); elide: Text.ElideRight }
    Text { visible: fr.sub !== ""; x: fr.textX; y: 28; width: parent.width - x - 12; elide: Text.ElideRight; text: fr.sub; color: S.dim; font.pixelSize: S.fsSmall }
    readonly property real endX: pick ? boxed.x - S.sp2 : width - 12
    Rectangle { id: dot; visible: fr.canBeOn && !fr.quiet; width: 8; height: 8; radius: 4; color: S.ok; anchors.verticalCenter: fl.verticalCenter; x: fr.endX - vt.width - 14 }
    Text { id: vt; anchors.verticalCenter: fl.verticalCenter; x: fr.endX - width
           width: Math.min(implicitWidth, Math.max(0, fr.endX - fl.x - fl.width - fr.lead - (fr.tip !== "" ? 32 : 10) - (dot.visible ? 14 : 0))); elide: Text.ElideRight
           text: fr.value; color: fr.pick ? S.text : fr.quiet ? S.faint : S.accentHi; font.pixelSize: fr.pick ? S.fs : S.fsSmall; font.bold: fr.pick }
    readonly property real valueX: vt.x
    Rectangle { id: boxed; visible: fr.pick; width: 24; height: parent.height - 10; radius: 4; x: parent.width - width - 5; y: 5; color: fr.open ? S.accent : S.btn
                Text { anchors.centerIn: parent; text: fr.open ? "▴" : "▾"; color: fr.open ? S.bg : S.text; font.pixelSize: S.fs } }
    MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; enabled: fr.enabledRow; cursorShape: Qt.PointingHandCursor; onClicked: fr.pressed() }
    UiKey { id: rk; enabled: fr.enabledRow; name: fr.label + (fr.value !== "" ? ", " + fr.value : ""); role: fr.role; on: fr.role === Accessible.Button ? (fr.open ? "yes" : "no") : ""; onPress: { fr.byKey = true; fr.pressed(); fr.byKey = false } }
    UiInfo { visible: fr.tip !== ""; x: fl.x + fl.width + 8; anchors.verticalCenter: fl.verticalCenter; tip: fr.tip }
}
