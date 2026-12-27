// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A scene made of your own pictures (the scenes folder): layers on top of each other, each moving in its own way with the car.
// scene: { colour, layers: [{ pic, does: still | side | towards | rise, pace, y, h, see }] }   pic: a picture of the theme
Item {
    id: o
    property var scene: ({})
    property real way: 0            // the road covered (SceneView)
    property real bend: 0
    property real time: 0
    clip: true
    Rectangle { anchors.fill: parent; color: o.scene.colour || "#05070B" }
    Repeater {
        model: (o.scene.layers || []).slice(0, 12)
        Item {
            id: ly
            required property var modelData
            readonly property string src: modelData.url || Theme.pictures[modelData.pic || ""] || ""
            readonly property string does: modelData.does || "still"
            readonly property real pace: modelData.pace !== undefined ? Number(modelData.pace) : 0.5
            readonly property real lh: o.height * (modelData.h !== undefined ? Number(modelData.h) : 1)
            readonly property real p: does === "still" ? 0 : ((o.way * 0.012 * pace) % 1 + 1) % 1
            x: 0; y: o.height * (modelData.y !== undefined ? Number(modelData.y) : 0); width: o.width; height: lh; opacity: modelData.see !== undefined ? Number(modelData.see) : 1
            // sideways: the picture follows itself; it also slides with the corners, more the quicker it moves
            Image { visible: ly.does !== "towards"; source: ly.src; height: parent.height; width: Math.max(parent.width, height * (implicitWidth / Math.max(1, implicitHeight))); sourceSize.height: Math.max(8, Math.round(parent.height)); smooth: true
                    id: one; x: ly.does === "side" ? -ly.p * width - o.bend * o.width * 0.06 * ly.pace : -o.bend * o.width * 0.04; y: ly.does === "rise" ? ly.p * ly.lh : 0 }
            Image { visible: ly.does === "side" || ly.does === "rise"; source: ly.src; height: one.height; width: one.width; sourceSize.height: one.sourceSize.height; smooth: true
                    x: ly.does === "side" ? one.x + one.width : one.x; y: ly.does === "rise" ? one.y - ly.lh : 0 }
            // towards you: three copies growing out of the middle, one after another
            Repeater { model: ly.does === "towards" ? 3 : 0
                Image { required property int index; readonly property real q: (ly.p + index / 3) % 1
                        anchors.centerIn: parent; anchors.horizontalCenterOffset: -o.bend * o.width * 0.12 * (1 - q); source: ly.src; width: parent.width; height: parent.height; fillMode: Image.PreserveAspectFit; sourceSize.width: Math.max(8, Math.round(parent.width)); smooth: true
                        scale: 0.05 + 3 * q * q; opacity: Math.min(1, q * 5) * Math.min(1, (1 - q) * 4); z: q } }
        }
    }
}
