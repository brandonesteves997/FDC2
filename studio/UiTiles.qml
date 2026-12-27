// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S

// S3: a choice shown as pictures. Each option is a small live preview (the real drawing code) with its name under it,
// so you can see what you are picking. options = [{ k, n, cfg }] where cfg is a WidgetHost cfg; or
// [{ k, n, card: { shape, fx } }] for a bare card; or [{ k, n, anim }] for a warning effect.
// Click previews or uses it as the panel decides (picked(k)); current = the one in use, trying = the one previewed.
Item {
    id: tl
    property string label: ""
    property string tip: ""
    property var options: []
    property string current: ""
    property string trying: ""
    property int columns: 3
    property bool lift: false                 // a lighter backing, for a dark card whose outline has to be seen
    property real tileAspect: 0.62            // picture height / width
    signal picked(string k)
    // room for a second line under every tile as soon as one name needs it
    FontMetrics { id: cm; font.pixelSize: S.fsSmall; font.bold: true }
    readonly property bool twoLines: { var w = (width - (columns - 1) * S.sp2) / columns - 6
                                       return options.some(function (o) { return cm.advanceWidth("" + o.n) > w }) }
    readonly property real capH: twoLines ? 36 : 22
    // pointing at a picture shows it big in the preview at the top (the Inspector's peek), without using it
    property var home: null
    function findHome() { for (var p = tl.parent; p; p = p.parent) if (p.peek !== undefined) return p; return null }
    function peekAt(o) { if (!home) home = findHome(); if (home) home.peek = o && o.cfg ? { n: o.n, cfg: o.cfg } : null }
    property var pointed: null
    Timer { id: peekIn; interval: 180; onTriggered: tl.peekAt(tl.pointed) }
    onVisibleChanged: if (!visible && pointed) { pointed = null; peekIn.stop(); peekAt(null) }
    Component.onDestruction: if (pointed && home) home.peek = null
    width: parent ? parent.width : 280
    height: (label !== "" ? 22 : 0) + grid.height
    Text { id: tll; visible: tl.label !== ""; text: tl.label; color: S.text; font.pixelSize: S.fs
           MouseArea { id: tlh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
    UiTip { target: tll; text: tl.tip; hovered: tlh.containsMouse }
    // the arrow keys move along the choices; Space or Enter picks one
    function goTo(j) { if (options.length === 0) return; var it = rep.itemAt((j + options.length) % options.length); if (it) it.keyItem.forceActiveFocus() }
    readonly property bool any: options.some(function (o) { return o.k === current })
    Grid {
        id: grid
        y: tl.label !== "" ? 22 : 0
        width: parent.width
        columns: tl.columns; spacing: S.sp2
        Repeater {
            id: rep
            model: tl.options
            Rectangle {
                id: tile
                required property var modelData
                required property int index
                property alias keyItem: ckey
                readonly property bool now: modelData.k === tl.current
                readonly property bool tryNow: tl.trying !== "" && modelData.k === tl.trying
                width: (grid.width - (tl.columns - 1) * S.sp2) / tl.columns
                height: width * tl.tileAspect + tl.capH
                radius: S.radius
                color: now ? S.accentDim : (tm.containsMouse ? S.hover : S.row)
                border.color: tryNow ? S.warn : (now ? S.accent : S.line); border.width: now || tryNow ? 2 : 1
                Rectangle {
                    x: 4; y: 4; width: parent.width - 8; height: parent.height - tl.capH - 4; radius: 3
                    color: tl.lift ? Qt.tint(Theme.bg, Qt.rgba(0.5, 0.55, 0.62, 0.45)) : Theme.bg; clip: true
                    Loader {
                        // aspect: the shape it is drawn for, when it should not be stretched over the tile
                        readonly property real asp: tile.modelData.aspect || 0
                        readonly property real fw: parent.width - 2 * S.sp1
                        readonly property real fh: parent.height - 2 * S.sp1
                        width: asp > 0 ? Math.min(fw, fh * asp) : fw; height: asp > 0 ? width / asp : fh; anchors.centerIn: parent
                        active: tile.modelData.cfg !== undefined
                        asynchronous: true
                        source: "TileHost.qml"      // by its file name: written in here, every picture list would count as thousands more objects in the whole Studio
                        onLoaded: item.cfg = Qt.binding(function () { return tile.modelData ? tile.modelData.cfg || ({}) : ({}) })
                    }
                    // a little diagram of which way something opens
                    Item {
                        visible: tile.modelData.pic !== undefined
                        anchors.centerIn: parent; width: Math.min(parent.width, parent.height * 1.5) * 0.9; height: width / 1.5
                        readonly property string d: tile.modelData.pic || ""
                        Rectangle { id: pb; width: parent.width * 0.24; height: parent.height * 0.3; radius: 3; color: S.accent
                                    x: parent.d === "r" ? 0 : parent.d === "l" ? parent.width - width : (parent.width - width) / 2; y: parent.d === "u" ? parent.height - height : parent.d === "d" ? 0 : (parent.height - height) / 2 }
                        Repeater { model: parent.d === "best" ? 4 : 1
                            Rectangle { required property int index; readonly property string w: parent.d === "best" ? "rlud"[index] : parent.d; readonly property bool all: parent.d === "best"
                                color: "transparent"; border.color: S.text; border.width: 1.5; radius: 3; opacity: all ? 0.6 : 1
                                width: w === "l" || w === "r" ? parent.width * (all ? 0.3 : 0.6) : parent.width * (all ? 0.24 : 0.5); height: w === "u" || w === "d" ? parent.height * (all ? 0.26 : 0.58) : parent.height * (all ? 0.3 : 0.8)
                                x: w === "r" ? parent.width - width : w === "l" ? 0 : (parent.width - width) / 2; y: w === "d" ? parent.height - height : w === "u" ? 0 : (parent.height - height) / 2 } }
                    }
                    ShapeCard {
                        visible: tile.modelData.card !== undefined
                        anchors.fill: parent; anchors.margins: S.sp2
                        shape: tile.modelData.card ? (tile.modelData.card.shape || "rect") : "rect"
                        fx: tile.modelData.card ? (tile.modelData.card.fx || "") : ""
                        fill: tile.modelData.card && tile.modelData.card.fill ? tile.modelData.card.fill : Theme.card
                        stroke: Theme.accent
                    }
                    // a warning effect, acted out on a little bar
                    Item {
                        id: fxDemo
                        visible: tile.modelData.anim !== undefined
                        anchors.fill: parent
                        readonly property string a: tile.modelData.anim || ""
                        property real o: 1
                        property real sc: 1
                        property real dx: 0
                        property real gl: 0
                        Rectangle {
                            anchors.centerIn: parent; width: parent.width * 0.62 + 8; height: parent.height * 0.42 + 8; radius: 6
                            color: "transparent"; border.color: S.danger; border.width: 3; opacity: fxDemo.gl
                        }
                        Rectangle {
                            anchors.centerIn: parent; anchors.horizontalCenterOffset: fxDemo.dx
                            width: parent.width * 0.62; height: parent.height * 0.42; radius: 4
                            color: S.danger; opacity: fxDemo.o; scale: fxDemo.sc
                        }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "flash"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "o"; to: 0.2; duration: 260 } NumberAnimation { target: fxDemo; property: "o"; to: 1; duration: 260 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "strobe"; loops: Animation.Infinite
                            PropertyAction { target: fxDemo; property: "o"; value: 0.08 } PauseAnimation { duration: 55 }
                            PropertyAction { target: fxDemo; property: "o"; value: 1 } PauseAnimation { duration: 75 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "pulse"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "sc"; to: 1.12; duration: 380 } NumberAnimation { target: fxDemo; property: "sc"; to: 1; duration: 380 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "glow"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "gl"; to: 1; duration: 450 } NumberAnimation { target: fxDemo; property: "gl"; to: 0.1; duration: 450 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "shake"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "dx"; to: 4; duration: 35 } NumberAnimation { target: fxDemo; property: "dx"; to: -4; duration: 70 }
                            NumberAnimation { target: fxDemo; property: "dx"; to: 0; duration: 35 } PauseAnimation { duration: 140 } }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - tl.capH + 3
                    // S3u: a long name shrinks to fit before it is cut short (four "Vertical ladder..." tiles looked the same)
                    width: parent.width - 6; height: tl.capH - 6; elide: Text.ElideRight; wrapMode: Text.WordWrap; maximumLineCount: 2; lineHeight: 0.9; horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.Fit; minimumPixelSize: 10
                    text: tile.modelData.n; color: S.text; font.pixelSize: S.fsSmall; font.bold: tile.now
                }
                UiTick { visible: tile.now }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: { peekIn.stop(); tl.pointed = null; tl.peekAt(null); tl.picked(tile.modelData.k) }
                            onContainsMouseChanged: { if (containsMouse) { tl.pointed = tile.modelData; peekIn.restart() } else if (tl.pointed === tile.modelData) { tl.pointed = null; peekIn.stop(); tl.peekAt(null) } } }
                UiKey { id: ckey; roving: true; stop: tile.now || (!tl.any && tile.index === 0); onGo: (by) => tl.goTo(tile.index + by); onEdge: (by) => tl.goTo(by < 0 ? 0 : -1); name: tile.modelData.n; on: tile.now ? "yes" : "no"; role: Accessible.RadioButton; onPress: tl.picked(tile.modelData.k) }
                UiTip { text: tile.modelData.h ? (tile.modelData.h === "Standard" ? tile.modelData.n : tile.modelData.h) : tile.modelData.n; hovered: tm.containsMouse }
            }
        }
    }
}
