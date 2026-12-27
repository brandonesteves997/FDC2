// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Zone picker (S2): the whole screen in miniature with its zones. Hover a zone to light it (its name and size
// show underneath), click to put the item there at the zone's size. The zone the item sits in now is tinted.
// The larger zones (full-height sides, centre stage, whole screen) overlap the small ones, so they are buttons.
Column {
    id: zp
    property real aspect: 3.5
    property real mmW: 340                     // the item area in mm (for the size readout)
    property real mmH: 95
    property var item: null                    // the selected item (its place is drawn filled)
    property var others: []                    // every item (drawn faint)
    signal picked(var zone)
    spacing: S.sp2
    width: parent ? parent.width : 300
    readonly property var all: M.zones(aspect)
    readonly property var small: all.filter(function (z) { return z.n !== "Full height" && z.n !== "Centre stage" && z.n !== "Whole screen" })
    readonly property var big: all.filter(function (z) { return z.n === "Full height" || z.n === "Centre stage" || z.n === "Whole screen" })
    readonly property var now: item ? M.bestZone(item, aspect) : null
    property var hover: null
    readonly property color acc: S.accent      // the kit accent, for the see-through zone fills
    function zname(z) { return z.n === "Full height" ? z.g + ", full height" : (z.g === "Centre" ? z.n : z.g + " - " + z.n.toLowerCase()) }
    function same(a, b) { return a !== null && b !== null && a.g === b.g && a.n === b.n }

    Rectangle {
        id: mini
        width: parent.width; height: Math.max(70, width / Math.max(1, zp.aspect))
        color: S.black; border.color: S.line; radius: S.radius
        Repeater {
            model: zp.others
            Rectangle {
                required property var modelData
                visible: modelData.id !== "viewport" && (!zp.item || modelData.id !== zp.item.id)
                x: modelData.x * mini.width; y: modelData.y * mini.height; width: modelData.w * mini.width; height: modelData.h * mini.height
                color: S.row; radius: 1
            }
        }
        Repeater {
            model: zp.small
            Rectangle {
                id: zr
                required property var modelData
                readonly property bool lit: zp.same(zp.hover, modelData)
                readonly property bool cur: zp.same(zp.now, modelData)
                x: modelData.x * mini.width + 1; y: modelData.y * mini.height + 1
                width: modelData.w * mini.width - 2; height: modelData.h * mini.height - 2
                radius: 2
                color: lit ? Qt.rgba(zp.acc.r, zp.acc.g, zp.acc.b, 0.55) : (cur ? Qt.rgba(zp.acc.r, zp.acc.g, zp.acc.b, 0.22) : Qt.rgba(1, 1, 1, 0.03))
                border.color: lit ? S.white : (cur ? S.accent : S.accentDim); border.width: lit ? 2 : 1
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: { if (containsMouse) zp.hover = zr.modelData; else if (zp.same(zp.hover, zr.modelData)) zp.hover = null }
                            onClicked: zp.picked(zr.modelData) }
            }
        }
        Rectangle {                                // a big zone being hovered (from the buttons)
            visible: zp.hover !== null && zp.big.some(function (b) { return zp.same(b, zp.hover) })
            x: zp.hover ? zp.hover.x * mini.width : 0; y: zp.hover ? zp.hover.y * mini.height : 0
            width: zp.hover ? zp.hover.w * mini.width : 0; height: zp.hover ? zp.hover.h * mini.height : 0
            color: Qt.rgba(zp.acc.r, zp.acc.g, zp.acc.b, 0.35); border.color: S.white; border.width: 2; radius: 2
        }
        Rectangle {                                // where the item is now
            visible: zp.item !== null
            x: zp.item ? zp.item.x * mini.width : 0; y: zp.item ? zp.item.y * mini.height : 0
            width: zp.item ? zp.item.w * mini.width : 0; height: zp.item ? zp.item.h * mini.height : 0
            color: Qt.rgba(1, 1, 1, 0.18); border.color: S.white; border.width: 1; radius: 1
            enabled: false
        }
    }
    // what the mouse is on, or where the item is now
    Rectangle {
        width: parent.width; height: 38; radius: S.radius; color: S.bg; border.color: zp.hover ? S.accent : S.line
        Column {
            x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: S.fs; color: S.text
                   text: zp.hover ? zp.zname(zp.hover) : (zp.now ? "Now in: " + zp.zname(zp.now) : "Not in a zone (placed by hand)") }
            Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: S.fsSmall; color: S.faint
                   text: zp.hover ? Math.round(Math.max(0.06, zp.hover.w) * zp.mmW) + " x " + Math.round(Math.max(0.06, zp.hover.h) * zp.mmH) + " mm, click to move and fit the item here"
                                  : "Click a zone to put the item there" }
        }
    }
    Flow {
        width: parent.width; spacing: S.sp1
        Repeater {
            model: zp.big
            Rectangle {
                id: bz
                required property var modelData
                readonly property bool cur: zp.same(zp.now, modelData)
                height: S.ctrlH; width: bt.implicitWidth + S.sp4; radius: S.radius
                color: cur ? S.accent : (bm.pressed ? S.btnPress : (bm.containsMouse ? S.btnHover : S.btn))   // S3e: the button look
                Text { id: bt; anchors.centerIn: parent; color: bz.cur ? S.bg : S.text; font.pixelSize: S.fsSmall; font.bold: bz.cur; text: zp.zname(bz.modelData) }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true
                            onContainsMouseChanged: { if (containsMouse) zp.hover = bz.modelData; else if (zp.same(zp.hover, bz.modelData)) zp.hover = null }
                            onClicked: zp.picked(bz.modelData) }
                UiKey { name: bz.modelData.n || "Zone"; onPress: bm.clicked(null) }
                UiTip { text: H.tipWith("zonebig", zp.zname(bz.modelData)); hovered: bm.containsMouse }
            }
        }
    }
}
