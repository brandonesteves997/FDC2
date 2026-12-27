// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Park Distance Control: 4 rear sensor bars, shown over the centre viewport
// while reverse is engaged. Closer obstacle = taller, redder bar (0..150 cm).
Item {
    id: pdc
    readonly property real u: Math.max(1, Math.min(width, height))

    Rectangle {
        anchors.fill: parent
        radius: Math.min(pdc.u * 0.04 * Theme.radius, pdc.u * 0.1)
        color: Theme.panel
        border.color: Theme.accent
        border.width: 2
    }

    FitText {
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: pdc.u * 0.03 }
        width: parent.width * 0.7
        height: pdc.u * 0.09
        horizontalAlignment: Text.AlignHCenter
        text: "PARK DISTANCE"
        color: Theme.text
    }

    Row {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: pdc.u * 0.05 }
        spacing: pdc.u * 0.06
        Repeater {
            model: 4
            delegate: Column {
                required property int index
                readonly property real dist: Vehicle.pdc[index] === undefined ? 255 : Vehicle.pdc[index]
                spacing: pdc.u * 0.015
                Item {
                    width: pdc.u * 0.13
                    height: pdc.u * 0.5
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(pdc.u * 0.02, parent.height * (1 - Math.min(dist, 150) / 150))
                        radius: width * 0.1
                        color: dist < 30 ? Theme.error : (dist < 60 ? Theme.warning : Theme.good)
                    }
                }
                FitText {
                    width: pdc.u * 0.13
                    height: pdc.u * 0.07
                    horizontalAlignment: Text.AlignHCenter
                    text: dist >= 255 ? "--" : dist
                    color: Theme.text
                }
            }
        }
    }
}
