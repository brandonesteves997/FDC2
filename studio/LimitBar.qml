// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H
import "qrc:/FDC2/Speeds.js" as Speeds

// How close the theme is to responding slowly: over OBD the car's readings, else what there is to draw (over OBD too, when
// that alone is over the limit). A theme built for All only shows the figure; one for OBD or the CAN bus says so when it goes over.
Item {
    id: lb
    property var load: ({ pct: 0, car: 0, screen: 0, by: "screen", n: { fast: 0, medium: 0, slow: 0 }, limit: "can" })
    property string src: "all"
    readonly property bool warns: src !== "all"
    readonly property bool over: warns && load.pct > 100
    readonly property color tone: !warns ? S.accent : over ? S.danger : load.pct > 80 ? S.warn : S.ok
    readonly property string why: load.by === "car" ? "readings from the car" : "drawing the screen"
    width: r.width; height: 24
    Row {
        id: r
        spacing: S.sp2
        anchors.verticalCenter: parent.verticalCenter
        Text { visible: lb.over; text: lb.load.by === "car" || lb.src === "can" ? "Over the limit: gauges may respond slower" : "Over the limit: a lot to draw"; color: S.danger; font.pixelSize: S.fsSmall; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "Theme limit"; color: S.dim; font.pixelSize: S.fsSmall; anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
            width: 140; height: 8; radius: 4; color: S.row; border.color: S.line; anchors.verticalCenter: parent.verticalCenter
            Rectangle { height: parent.height; radius: 4; color: lb.tone; width: lb.load.pct <= 0 ? 0 : Math.max(8, parent.width * Math.min(100, lb.load.pct) / 100)
                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
        }
        Text { width: 40; text: lb.load.pct + "%"; color: lb.over ? S.danger : S.text; font.pixelSize: S.fsSmall; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
    }
    Accessible.role: Accessible.ProgressBar
    Accessible.name: "Theme limit, " + load.pct + " %"
    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true }
    UiTip { hovered: lm.containsMouse
            text: "Now: " + lb.load.n.fast + " fast, " + lb.load.n.medium + " medium, " + lb.load.n.slow + " slow. The figure is for " + lb.why + (lb.src === "obd" && lb.load.by === "car" ? "; drawing the screen is " + lb.load.screen + "%" : "") + ". Best with up to " + Speeds.limitText(lb.load.limit) + ". " + H.tip("limitbar") }
}
