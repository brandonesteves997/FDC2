// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// S3g: a gradient of your own: 2 to 5 colours, each at a place along it, and a direction (or from the centre).
// grad = { stops: [[0, "#RRGGBB"], [1, "#RRGGBB"] ...], angle: degrees, radial: bool } or null (no gradient).
// Used for a card's fill (Card tab) and a round dial's centre (Style tab).
Column {
    id: ge
    property var grad: null
    property bool radialOption: false          // offer "From the centre" (round dial centres)
    property color startA: "#2A3442"
    property color startB: "#0B0F14"
    signal edited(var g)                       // the new gradient, or null to remove it
    spacing: S.sp2

    readonly property bool on: grad !== null && grad !== undefined && grad.stops !== undefined && grad.stops.length >= 2
    property int openStop: -1
    function copy() { return JSON.parse(JSON.stringify(grad)) }
    function sorted(g) { g.stops.sort(function (a, b) { return Number(a[0]) - Number(b[0]) }); return g }

    UiSwitch {
        label: "Gradient"; tip: H.tip("gradient")
        hint: ge.on ? "On: set its colours and direction below" : "Off"
        checked: ge.on
        onToggled: (v) => ge.edited(v ? { stops: [[0, "" + ge.startA], [1, "" + ge.startB]], angle: 0 } : null)
    }
    UiChoice {
        visible: ge.on && ge.radialOption
        width: ge.width; label: "Shape"; tip: H.tip("gradient")
        options: [{ k: "line", n: "Straight" }, { k: "radial", n: "From the centre" }]
        current: ge.on && ge.grad.radial === true ? "radial" : "line"
        onPicked: (k) => { var g = ge.copy(); g.radial = k === "radial"; ge.edited(g) }
    }
    UiSlider { id: dirSl; from: 0; to: 360; stepBy: 1; std: 0;
        visible: ge.on && !(ge.grad.radial === true)
        width: ge.width; label: "Direction"; tip: H.tip("gradient")
        value: ge.on ? ((Number(ge.grad.angle) || 0) % 360) / 360 : 0
        valueText: ge.on ? Math.round((Number(ge.grad.angle) || 0) % 360) + "°" : ""
        onReleased: (x) => { var g = ge.copy(); g.angle = (dirSl.exact ? Math.round(x * 360) : Math.round(x * 360 / 15) * 15) % 360; ge.edited(g) }
    }
    Repeater {
        model: ge.on ? ge.grad.stops : []
        Column {
            id: st
            required property var modelData
            required property int index
            width: ge.width; spacing: S.sp1
            Row {
                width: parent.width; spacing: S.sp2
                Rectangle {
                    width: S.ctrlH; height: S.ctrlH; radius: S.radius; color: st.modelData[1]; border.color: S.line
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: ge.openStop = ge.openStop === st.index ? -1 : st.index }
                    UiKey { name: "Colour " + (st.index + 1); onPress: sm.clicked(null) }
                    UiTip { text: H.tip("gradient"); hovered: sm.containsMouse }
                }
                UiSlider { from: 0; to: 100; stepBy: 1;
                    width: parent.width - S.ctrlH * 2 - S.sp2 * 2
                    label: "Colour " + (st.index + 1) + " at"; tip: H.tip("gradient")
                    value: Number(st.modelData[0]); valueText: Math.round(Number(st.modelData[0]) * 100) + " %"
                    onReleased: (x) => { var g = ge.copy(); g.stops[st.index][0] = Math.round(x * 100) / 100; ge.openStop = -1; ge.edited(ge.sorted(g)) }
                }
                UiButton {
                    icon: "✕"; tip: H.tip("gradient"); visible: ge.grad.stops.length > 2
                    onClicked: { var g = ge.copy(); g.stops.splice(st.index, 1); ge.openStop = -1; ge.edited(g) }
                }
            }
            ColourPicker {
                visible: ge.openStop === st.index
                value: st.modelData[1]
                onPicked: (c) => { var g = ge.copy(); g.stops[st.index][1] = "" + c; ge.edited(g) }
            }
        }
    }
    UiButton {
        visible: ge.on && ge.grad.stops.length < 5
        icon: "+"; label: "Add a colour"; tip: H.tip("gradient")
        onClicked: { var g = ge.copy(); g.stops.push([0.5, "" + Theme.accent]); ge.edited(ge.sorted(g)) }
    }
}
