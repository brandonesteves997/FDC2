// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A strip of widgets sharing the space by weight.
//   vertical: true  -> widgets stacked top-to-bottom (left / right wings)
//   vertical: false -> widgets side by side (top / bottom strips)
// In Edit Layout mode it also draws its outline, and tapping its empty area
// emits tapped() (Main opens the "what goes here?" picker for this region).
Item {
    id: reg
    property var model: []
    property bool vertical: true
    property var editor: null          // edit controller owned by Main.qml
    property bool editing: false
    property string regionName: ""
    property bool selected: false      // the picker is open for this (empty) area
    signal tapped()

    readonly property real gap: Math.min(width, height) * 0.03
    readonly property int count: model ? model.length : 0
    readonly property real total: {
        var s = 0
        for (var i = 0; i < count; i++)
            s += model[i].weight
        return s > 0 ? s : 1
    }
    readonly property real avail: Math.max(1, (vertical ? height : width) - gap * Math.max(0, count - 1))

    function offsetOf(idx) {
        var s = 0
        for (var i = 0; i < idx; i++)
            s += model[i].weight
        return s
    }

    Rectangle {
        visible: reg.editing
        anchors.fill: parent
        color: reg.selected ? Theme.veil : "transparent"
        border.color: reg.selected ? Theme.accent : Theme.outline
        border.width: reg.selected ? 3 : 1
        radius: Math.min(width, height) * 0.03 * Theme.radius
    }

    // tap on empty area of the region (cards sit above this and take their own taps)
    MouseArea {
        anchors.fill: parent
        enabled: reg.editing
        onClicked: reg.tapped()
    }

    FitText {
        visible: reg.editing && reg.count === 0
        anchors.centerIn: parent
        width: parent.width * 0.8
        height: Math.min(parent.height, parent.width) * 0.2
        horizontalAlignment: Text.AlignHCenter
        color: Theme.dimText
        text: "tap here to add a widget (" + reg.regionName + ")"
    }

    Repeater {
        id: rep
        model: reg.model
        delegate: WidgetHost {
            required property var modelData
            required property int index
            cfg: modelData
            editor: reg.editor
            readonly property real pos: reg.avail * reg.offsetOf(index) / reg.total + reg.gap * index
            readonly property real len: reg.avail * modelData.weight / reg.total
            x: reg.vertical ? 0 : pos
            y: reg.vertical ? pos : 0
            width: reg.vertical ? reg.width : len
            height: reg.vertical ? len : reg.height
        }
    }
}
