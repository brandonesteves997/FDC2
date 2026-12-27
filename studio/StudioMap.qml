// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// "Where it is" picture for the Help tab (S2): the Studio window in miniature with the tool's place lit.
Rectangle {
    id: sm
    property string area: ""
    color: "#0D0F12"; radius: S.radius; border.color: S.line
    implicitWidth: 300; implicitHeight: 150
    readonly property real k: Math.min(width / 300, height / 150)
    // every area as [x, y, w, h, caption] on a 300 x 150 drawing
    readonly property var areas: ({
        "top.name": [2, 2, 66, 11, "Top bar: the theme"], "top.testdrive": [112, 2, 45, 11, "Top bar: Edit / Test Drive"],
        "top.preview": [159, 2, 26, 11, "Top bar: Preview"], "top.history": [226, 2, 21, 11, "Top bar: Undo / Redo"],
        "top.save": [249, 2, 22, 11, "Top bar: Save"], "top.help": [273, 2, 22, 11, "Top bar: Help"],
        "bar.view": [76, 108, 36, 11, "Under the canvas: Day / Night"], "bar.fit": [114, 108, 42, 11, "Under the canvas: Fit / Real size"],
        "bar.snap": [158, 108, 19, 11, "Under the canvas: Snap"], "bar.zones": [178, 108, 21, 11, "Under the canvas: Zones"],
        "theme": [230, 16, 68, 118, "Right panel: Theme tab"], "theme.for": [232, 28, 64, 34, "Right panel: Theme tab, Screen and car"],
        "layers": [230, 16, 68, 118, "Right panel: Layers tab"],
        "right.tester": [230, 40, 68, 26, "Right panel: under the preview"],
        "td.toolbar": [72, 16, 226, 10, "Test Drive: the bar above the view"], "td.view": [72, 27, 156, 77, "Test Drive: the head-unit view"],
        "td.drives": [72, 106, 156, 28, "Test Drive: drives, under the view"], "td.controls": [230, 16, 68, 118, "Test Drive: right panel, Controls"],
        "td.checks": [230, 16, 68, 118, "Test Drive: right panel, Checks"],
        "left.parts": [2, 16, 66, 118, "Left panel: Parts tab"], "left.file": [2, 16, 66, 118, "Left panel: File tab"],
        "left.help": [2, 16, 66, 118, "Left panel: Help tab"], "left.edge": [66, 16, 6, 118, "Panel edges and the fold arrows"],
        "canvas": [72, 16, 156, 88, "The canvas"],
        "right": [230, 16, 68, 118, "Right panel: Design tab"], "right.tabs": [230, 40, 68, 94, "Right panel: Design, the item's tabs"],
        "right.tools": [230, 25, 68, 16, "Right panel: Design, tools at the top"], "right.edge": [228, 16, 6, 118, "Panel edge"] })
    readonly property var a: areas[area] || null
    Item {
        width: 300; height: 150; anchors.centerIn: parent; scale: sm.k
        Rectangle { x: 0; y: 0; width: 300; height: 14; color: "#1A1D22" }                       // top bar
        Repeater {
            model: [[4, 60], [113, 21], [135, 21], [160, 24], [227, 9], [237, 9], [250, 20], [274, 20]]     // name; Edit, Test Drive, Preview; Undo, Redo, Save, Help
            Rectangle { required property var modelData; x: modelData[0]; y: 3; width: modelData[1]; height: 8; radius: 1; color: "#2B3139" }
        }
        Rectangle { x: 0; y: 15; width: 70; height: 120; color: "#1A1D22" }                     // left panel
        Repeater {
            model: 3
            Rectangle { required property int index; x: 2 + index * 22; y: 17; width: 20; height: 6; color: "#2B3139" }
        }
        Repeater {
            model: 6
            Rectangle { required property int index; x: 4 + (index % 2) * 32; y: 28 + Math.floor(index / 2) * 30; width: 28; height: 26; radius: 2; color: "#252A31" }
        }
        Rectangle { x: 72; y: 15; width: 156; height: 90; color: "#06080B" }                    // canvas
        Rectangle { x: 80; y: 45; width: 140; height: 32; color: "#000000"; border.color: "#323840" }
        Rectangle { x: 72; y: 106; width: 156; height: 29; color: "#121418" }                   // how the canvas shows it
        Repeater {
            model: [[77, 16], [94, 16], [115, 19], [135, 19], [159, 17], [179, 19]]                        // Day, Night, Fit, Real size, Snap, Zones
            Rectangle { required property var modelData; x: modelData[0]; y: 109; width: modelData[1]; height: 8; radius: 1; color: "#2B3139" }
        }
        Rectangle { x: 230; y: 15; width: 70; height: 120; color: "#1A1D22" }                   // right panel
        Repeater {
            model: 3                                                                              // Theme, Design, Layers
            Rectangle { required property int index; x: 232 + index * 22; y: 17; width: 20; height: 6; color: "#2B3139" }
        }
        Repeater {
            model: 5
            Rectangle { required property int index; x: 234; y: 44 + index * 16; width: 62; height: 10; radius: 2; color: "#252A31" }
        }
        Rectangle { x: 0; y: 136; width: 300; height: 14; color: "#1A1D22" }                    // status line
        Rectangle {                                 // the lit area
            visible: sm.a !== null
            x: sm.a ? sm.a[0] - 1 : 0; y: sm.a ? sm.a[1] - 1 : 0; width: sm.a ? sm.a[2] + 2 : 0; height: sm.a ? sm.a[3] + 2 : 0
            color: Qt.rgba(0.24, 0.55, 0.99, 0.35); border.color: "#FFFFFF"; border.width: 1.5; radius: 2
            SequentialAnimation on opacity {
                loops: Animation.Infinite; running: sm.visible && sm.a !== null
                NumberAnimation { to: 0.45; duration: 700 }
                NumberAnimation { to: 1; duration: 700 }
            }
        }
        Text { x: 6; y: 138; text: sm.a ? sm.a[4] : ""; color: S.text; font.pixelSize: 8 }
    }
}
