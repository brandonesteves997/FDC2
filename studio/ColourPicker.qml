// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// Colour picker: saturation / brightness square, hue strip, see-through strip and a hex box.
// S3v: and a pipette: press it, then click anywhere on the Studio (the canvas, a picture, the panels) to use that colour.
// changing(c) while dragging (show it live), picked(c) when let go or typed (store it).
Column {
    id: cp
    property color value: "#ff0000"
    property bool alphaOn: true
    signal changing(color c)
    signal picked(color c)
    spacing: S.sp2
    width: parent ? parent.width : 260

    property real h: 0
    property real s: 1
    property real v: 1
    property real a: 1
    property bool dragging: false
    property color typed: "#000000"          // a typed hex code, read as a colour
    function load() { if (dragging) return; var c = value; h = Math.max(0, c.hsvHue); s = c.hsvSaturation; v = c.hsvValue; a = c.a; hex.text = hexOf(c) }
    onValueChanged: load()
    Component.onCompleted: load()
    function now() { return Qt.hsva(h, s, v, a) }
    function hexOf(c) {
        function h2(x) { var t = Math.round(x * 255).toString(16); return t.length < 2 ? "0" + t : t }
        return "#" + (alphaOn && c.a < 0.999 ? h2(c.a) : "") + h2(c.r) + h2(c.g) + h2(c.b)
    }
    // S3g: while dragging, the picker's own square, slider and box follow the mouse at once, but the colour is only
    // sent to the screen about 12 times a second (redrawing the screen on every mouse move made the picker lag and
    // freeze without a graphics card). Letting go always sends the final colour.
    function emitNow(done) {
        var c = now(); hex.text = hexOf(c)
        if (done) { live.stop(); live.pending = false; cp.picked(c); return }
        if (!live.running) { cp.changing(c); live.start() } else live.pending = true
    }
    Timer { id: live; interval: 85; property bool pending: false
            onTriggered: if (pending) { pending = false; cp.changing(cp.now()); live.start() } }

    Rectangle {                               // saturation (x) and brightness (y)
        id: sq
        width: parent.width; height: Math.round(width * 0.55); radius: 4
        color: Qt.hsva(cp.h, 1, 1, 1)
        Rectangle { anchors.fill: parent; radius: 4
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#FFFFFFFF" } GradientStop { position: 1; color: "#00FFFFFF" } } }
        Rectangle { anchors.fill: parent; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#FF000000" } } }
        Rectangle { x: cp.s * sq.width - 7; y: (1 - cp.v) * sq.height - 7; width: 14; height: 14; radius: 7
                    color: "transparent"; border.color: "#FFFFFF"; border.width: 2 }
        MouseArea {
            anchors.fill: parent
            function at(m) { cp.s = Math.max(0, Math.min(1, m.x / sq.width)); cp.v = Math.max(0, Math.min(1, 1 - m.y / sq.height)) }
            onPressed: (m) => { cp.dragging = true; at(m); cp.emitNow(false) }
            onPositionChanged: (m) => { if (pressed) { at(m); cp.emitNow(false) } }
            onReleased: (m) => { at(m); cp.dragging = false; cp.emitNow(true) }
        }
    }
    Rectangle {                               // hue
        id: hue
        width: parent.width; height: 14; radius: 7
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.000; color: "#FF0000" } GradientStop { position: 0.167; color: "#FFFF00" }
            GradientStop { position: 0.333; color: "#00FF00" } GradientStop { position: 0.500; color: "#00FFFF" }
            GradientStop { position: 0.667; color: "#0000FF" } GradientStop { position: 0.833; color: "#FF00FF" }
            GradientStop { position: 1.000; color: "#FF0000" }
        }
        Rectangle { x: cp.h * hue.width - 4; y: -2; width: 8; height: 18; radius: 3; color: "transparent"; border.color: "#FFFFFF"; border.width: 2 }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            function at(m) { cp.h = Math.max(0, Math.min(0.999, m.x / hue.width)) }
            onPressed: (m) => { cp.dragging = true; at(m); cp.emitNow(false) }
            onPositionChanged: (m) => { if (pressed) { at(m); cp.emitNow(false) } }
            onReleased: (m) => { at(m); cp.dragging = false; cp.emitNow(true) }
        }
    }
    Rectangle {                               // see-through
        id: alp
        visible: cp.alphaOn
        width: parent.width; height: 14; radius: 7
        color: "#404040"
        Rectangle { anchors.fill: parent; radius: 7
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.hsva(cp.h, cp.s, cp.v, 0) } GradientStop { position: 1; color: Qt.hsva(cp.h, cp.s, cp.v, 1) } } }
        Rectangle { x: cp.a * alp.width - 4; y: -2; width: 8; height: 18; radius: 3; color: "transparent"; border.color: "#FFFFFF"; border.width: 2 }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            function at(m) { cp.a = Math.max(0, Math.min(1, m.x / alp.width)) }
            onPressed: (m) => { cp.dragging = true; at(m); cp.emitNow(false) }
            onPositionChanged: (m) => { if (pressed) { at(m); cp.emitNow(false) } }
            onReleased: (m) => { at(m); cp.dragging = false; cp.emitNow(true) }
        }
    }
    Row {
        spacing: S.sp2
        Rectangle { width: S.ctrlH; height: S.ctrlH; radius: S.radius; color: cp.now(); border.color: S.line }
        // plugin trial: the kit's UiField, in monospace with the hex-code check
        UiField {
            id: hex
            width: 120; mono: true
            tip: H.tip("hexcode")
            validator: RegularExpressionValidator { regularExpression: /^#?([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/ }
            property bool touched: false
            onEdited: touched = true
            onDone: {
                if (!touched || !hex.inputItem.acceptableInput) return
                touched = false
                cp.typed = text.charAt(0) === "#" ? text : "#" + text; var c = cp.typed; cp.h = Math.max(0, c.hsvHue); cp.s = c.hsvSaturation; cp.v = c.hsvValue; cp.a = c.a; cp.picked(c)
            }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; visible: cp.alphaOn; text: Math.round(cp.a * 100) + " %"; color: S.dim; font.pixelSize: S.fs }
        UiButton {
            visible: typeof Studio !== "undefined"
            width: S.ctrlH; Accessible.name: "Pick a colour off the screen"
            // the sight, drawn: not every computer has a letter for it
            Item { anchors.centerIn: parent; width: 16; height: 16; readonly property color c: cp.waiting ? S.bg : S.text
                   Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "transparent"; border.color: parent.c; border.width: 1.5 }
                   Repeater { model: 4; Rectangle { required property int index; color: parent.c; width: index < 2 ? 5 : 1.5; height: index < 2 ? 1.5 : 5
                              x: index === 0 ? 0 : index === 1 ? 11 : 7.25; y: index === 2 ? 0 : index === 3 ? 11 : 7.25 } } }
            tip: H.tip("pipette")
            active: cp.waiting
            onClicked: { cp.waiting = true; Studio.startPipette(cp) }
        }
    }
    // S3v: waiting for the pipette's click (only this picker takes the colour)
    property bool waiting: false
    Connections {
        target: cp.waiting && typeof Studio !== "undefined" ? Studio : null
        function onPipetted(c) {
            cp.waiting = false
            if (c === "") return
            var col = Qt.lighter(c, 1.0)                          // (keeps the see-through it had: cp.a stays)
            cp.h = Math.max(0, col.hsvHue); cp.s = col.hsvSaturation; cp.v = col.hsvValue
            hex.text = cp.hexOf(cp.now()); cp.picked(cp.now())
        }
    }
}
