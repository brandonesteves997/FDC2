// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// S3: what a soft edge fades into: See-through (default: whatever is behind shows through), a Colour
// (a theme colour, which follows colour sets and night, or any colour from the wheel) or Darken.
// Used by gauge Edge shading and by card and shape soft edges.
Column {
    id: ft
    property string tone: ""                 // "" see-through | "colour" | "dark"
    property string col: ""                  // theme colour name (bg, card, accent, text, panel) or "#rrggbb"
    property string label: "Fade into"
    signal chosen(string tone, string col)   // store it
    signal picking(string tone, string col)  // show it live (dragging on the wheel)
    width: parent ? parent.width : 280
    spacing: S.sp2
    property bool wheelOpen: false
    readonly property var roles: [ { k: "bg", n: "Background" }, { k: "card", n: "Card" }, { k: "accent", n: "Accent" },
                                   { k: "text", n: "Text" }, { k: "panel", n: "Panel" } ]
    function colourOf(c) {
        if (!c) return Theme.bg
        if (c.charAt(0) === "#") return c
        return Theme[c] !== undefined ? Theme[c] : Theme.bg
    }
    readonly property bool custom: col.charAt(0) === "#"

    UiChoice {
        label: ft.label; tip: H.tip("edgefade")
        options: [ { k: "", n: "See-through" }, { k: "colour", n: "Colour" }, { k: "dark", n: "Darken" } ]
        current: ft.tone
        onPicked: (k) => { ft.wheelOpen = false; ft.chosen(k, k === "colour" ? (ft.col || "bg") : "") }
    }
    Flow {
        visible: ft.tone === "colour"
        width: parent.width; spacing: S.sp1
        Repeater {
            model: ft.roles
            Rectangle {
                required property var modelData
                readonly property bool on: !ft.custom && (ft.col || "bg") === modelData.k
                height: S.ctrlH; width: rn.implicitWidth + 40; radius: S.radius
                color: rma.containsMouse ? S.btnHover : S.btn
                border.color: on ? S.accent : S.line; border.width: on ? 2 : 1
                Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 4
                            color: Theme[parent.modelData.k] !== undefined ? Theme[parent.modelData.k] : S.black; border.color: S.line }
                Text { id: rn; x: 32; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.n; color: S.text; font.pixelSize: S.fs }
                MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { ft.wheelOpen = false; ft.chosen("colour", parent.modelData.k) } }
                UiKey { name: parent.modelData.n; on: parent.on ? "yes" : "no"; onPress: rma.clicked(null) }
                UiTip { text: H.tipWith("fadecolour", parent.modelData.n); hovered: rma.containsMouse }
            }
        }
        Rectangle {                           // any colour: opens the colour wheel
            height: S.ctrlH; width: an.implicitWidth + 40; radius: S.radius
            color: ama.containsMouse ? S.btnHover : S.btn
            border.color: ft.custom || ft.wheelOpen ? S.accent : S.line; border.width: ft.custom ? 2 : 1
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; border.color: S.line
                        visible: !ft.custom
                        gradient: Gradient { orientation: Gradient.Horizontal
                                  GradientStop { position: 0; color: "#FF0000" } GradientStop { position: 0.33; color: "#00FF00" }
                                  GradientStop { position: 0.66; color: "#0000FF" } GradientStop { position: 1; color: "#FF00FF" } } }
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; border.color: S.line
                        visible: ft.custom; color: ft.custom ? ft.col : "transparent" }
            Text { id: an; x: 32; anchors.verticalCenter: parent.verticalCenter; text: "Any colour"; color: S.text; font.pixelSize: S.fs }
            MouseArea { id: ama; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ft.wheelOpen = !ft.wheelOpen }
            UiKey { name: "Any colour"; onPress: ama.clicked(null) }
            UiTip { text: H.tip("fadeany"); hovered: ama.containsMouse }
        }
    }
    Text {
        visible: ft.tone === "colour"
        width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
        text: ft.custom ? "Fading into " + ft.col + " (stays the same in every colour set)"
                        : "Fading into the theme's " + (ft.col || "bg") + " colour (follows colour sets and night)"
    }
    ColourPicker {
        visible: ft.tone === "colour" && ft.wheelOpen
        alphaOn: false
        value: ft.colourOf(ft.col)
        onChanging: (c) => ft.picking("colour", "" + c)
        onPicked: (c) => ft.chosen("colour", "" + c)
    }
}
