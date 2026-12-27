// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// A row of options to pick one from: [ Off | Hard | Soft ]. options = [{ k, n }]
// cfgFor: a function that says how the item looks with option k: { cfg: ... } (the item itself, drawn small) or { pic: ... }
// (a little diagram). The options are pictures then, so nobody has to guess what a word does.
Item {
    id: ch
    property string label: ""
    property var options: []
    property string current: ""
    property string tip: ""
    property string info: ""                 // a longer note, behind an (i) beside the name
    property var cfgFor: null
    signal picked(string k)
    width: parent ? parent.width : 280
    height: cfgFor !== null ? pics.height : (label !== "" ? 22 : 0) + flow.height
    // the pictures, made only when they are asked for and on show. By file name: written out here, Qt would count the whole
    // drawing code again for every choice in the panel, more than it can hold
    Loader {
        id: pics
        width: parent.width
        active: ch.cfgFor !== null && ch.visible; source: "UiTiles.qml"
        onLoaded: {
            item.label = Qt.binding(function () { return ch.label }); item.tip = Qt.binding(function () { return ch.tip })
            item.columns = Qt.binding(function () { return ch.options.length > 4 || ch.options.length === 3 ? 3 : 2 })
            item.options = Qt.binding(function () { return ch.options.map(function (o) { return Object.assign({ k: o.k, n: o.n }, ch.cfgFor(o.k)) }) })
            item.current = Qt.binding(function () { return ch.current })
            item.picked.connect(function (k) { ch.picked(k) })
        }
    }
    Text { id: chl; visible: ch.label !== "" && ch.cfgFor === null; text: ch.label; color: S.text; font.pixelSize: S.fs
           MouseArea { id: chh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
    UiInfo { visible: ch.info !== ""; x: chl.width + S.sp2; anchors.verticalCenter: chl.verticalCenter; tip: ch.info }
    UiTip { target: chl; text: ch.tip; hovered: chh.containsMouse }
    // the arrow keys move along the choices; Space or Enter picks one
    function goTo(j) { if (options.length === 0) return; var it = rep.itemAt((j + options.length) % options.length); if (it) it.keyItem.forceActiveFocus() }
    readonly property bool any: options.some(function (o) { return o.k === current })
    Flow {
        id: flow
        visible: ch.cfgFor === null
        y: ch.label !== "" ? 22 : 0
        width: parent.width
        spacing: 2
        Repeater {
            id: rep
            model: ch.options
            Rectangle {
                id: cell
                required property var modelData
                required property int index
                property alias keyItem: ckey
                readonly property bool on: modelData.k === ch.current
                height: S.ctrlH; width: Math.max(S.ctrlH, ltm.advanceWidth + S.sp4 + S.sp1); radius: S.radius
                color: on ? S.accent : (cm.pressed ? S.btnPress : (cm.containsMouse ? S.btnHover : S.btn))     // S3e: the button look
                TextMetrics { id: ltm; font.pixelSize: S.fs; font.bold: true; text: cell.modelData.n }      // room for the bold name, so picking one moves nothing
                Text { id: lt; anchors.centerIn: parent; text: parent.modelData.n; color: parent.on ? S.bg : S.text; font.pixelSize: S.fs; font.bold: parent.on }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: ch.picked(parent.modelData.k) }
                UiKey { id: ckey; roving: true; stop: cell.on || (!ch.any && cell.index === 0); onGo: (by) => ch.goTo(cell.index + by); onEdge: (by) => ch.goTo(by < 0 ? 0 : -1); name: parent.modelData.n; on: parent.on ? "yes" : "no"; role: Accessible.RadioButton; onPress: ch.picked(parent.modelData.k) }
            }
        }
    }
}
