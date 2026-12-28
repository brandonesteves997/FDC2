// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Short messages at the top of the screen (the way Sonner does toasts): up to three in a stack, the newest in front,
// each gone after about 3 seconds. Swipe one up to dismiss it.
//   show("Theme removed")
//   show("Importing halo", { id: "imp", kind: "loading" })        stays until the same id is shown again:
//   show("halo imported",  { id: "imp", kind: "ok" })             the same message changes to the result
// kind: "" | "loading" | "ok" | "error"
Item {
    id: ts
    property real u: 100
    readonly property int count: lm.count
    property int nextId: 0
    property int sceneTurn: 0                // as SideMenu's
    ListModel { id: lm }

    function show(text, opt) {
        var o = opt || {}, id = o.id || ("t" + nextId++), i
        var row = { tid: id, text: text, kind: o.kind || "", born: Date.now() }
        for (i = 0; i < lm.count; ++i)
            if (lm.get(i).tid === id) { lm.set(i, row); return }
        lm.insert(0, row)
        while (lm.count > 3) lm.remove(lm.count - 1)
    }
    function drop(id) { for (var i = 0; i < lm.count; ++i) if (lm.get(i).tid === id) { lm.remove(i); return } }

    Repeater {
        model: lm
        delegate: Rectangle {
            id: card
            required property int index
            required property string tid
            required property string text
            required property string kind
            required property double born
            z: 10 - index
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(ts.width, line.width + ts.u * 0.09); height: ts.u * 0.095
            radius: height * 0.3
            scale: 1 - index * 0.05
            y: index * ts.u * 0.022 + swipe
            opacity: (index === 0 ? 1 : 0.75) * (1 - Math.min(1, -swipe / (ts.u * 0.12)))
            color: Theme.panel
            border.width: 2
            border.color: kind === "error" ? Theme.error : Theme.accent
            property real swipe: 0
            Accessible.role: Accessible.AlertMessage; Accessible.name: text
            Behavior on scale { enabled: !Config.reduceMotion; NumberAnimation { duration: 160 } }
            Timer {
                interval: card.kind === "error" ? 5000 : 3000
                running: card.kind !== "loading"
                onTriggered: ts.drop(card.tid)
            }
            onBornChanged: swipe = 0
            Row {
                id: line
                anchors.centerIn: parent
                spacing: ts.u * 0.018
                Item {
                    visible: card.kind !== ""
                    width: visible ? ts.u * 0.042 : 0; height: ts.u * 0.042
                    anchors.verticalCenter: parent.verticalCenter
                    MenuIcon {
                        anchors.fill: parent; lineW: 2.6
                        visible: card.kind !== "loading"
                        name: card.kind === "error" ? "close" : "check"
                        color: card.kind === "error" ? Theme.error : Theme.accent
                    }
                    MenuIcon {
                        anchors.fill: parent; lineW: 2.6
                        visible: card.kind === "loading"
                        name: "recirc"; color: Theme.accent
                        RotationAnimator on rotation { running: card.kind === "loading" && !Config.reduceMotion; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, ts.width - ts.u * 0.17)
                    fontSizeMode: Text.HorizontalFit; minimumPixelSize: Math.round(ts.u * 0.024); elide: Text.ElideRight
                    font.pixelSize: Math.max(15, ts.u * 0.036); font.bold: true
                    color: Theme.text
                    text: card.text
                }
            }
            DragHandler {
                target: null
                xAxis.enabled: ts.sceneTurn !== 0; yAxis.enabled: ts.sceneTurn === 0
                readonly property var glass: activeTranslation
                onGlassChanged: card.swipe = Math.min(0, ts.sceneTurn === 90 ? -glass.x : ts.sceneTurn === 270 ? glass.x : glass.y)
                onActiveChanged: if (!active) { if (card.swipe < -ts.u * 0.04) ts.drop(card.tid); else card.swipe = 0 }
            }
        }
    }
}
