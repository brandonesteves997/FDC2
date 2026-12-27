// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// label                 (back to standard)  value
// [-]  =======o------------  [+]
// The one slider of the Studio. value is 0..1: moved(v) while it changes (show it live), released(v) when the change is
// finished (keep it, one Undo step).
//   from, to   what the two ends read, in the unit shown: the value can then be clicked and typed
//   stepBy     one press of - or +, in the unit shown (hold for more)
//   std        the standard value in the unit shown: an arrow brings it back, and a drag catches on it
//   place      for a scale that is not even: a function from the shown number to 0..1
//   exact      true while a step or a typed number is on its way: don't round it to a "catch" then
Item {
    id: sl
    property string label: ""
    property string valueText: ""
    property real value: 0
    property string tip: ""
    property real from: NaN
    property real to: NaN
    property real stepBy: 1
    property real std: NaN
    property var place: null
    property bool exact: false
    signal moved(real v)
    signal released(real v)
    width: parent ? parent.width : 280
    height: 54
    // S3b: while dragging, the knob follows the mouse at once (it no longer waits for the setting to come back),
    // and the scrolling panel cannot take the drag away
    property real dragV: 0
    property int holding: 0                  // -1 / 1 while - or + (or an arrow key) is held
    readonly property bool dragging: dragMa.pressed || holding !== 0
    readonly property real shown: dragging ? dragV : clamp(value)
    readonly property bool typed: !isNaN(from) && !isNaN(to) && to !== from
    readonly property real oneStep: typed ? Math.abs(stepBy / (to - from)) : 0.01
    readonly property real stdV: isNaN(std) || !typed ? -1 : spot(std)
    readonly property bool offStd: stdV >= 0 && Math.abs(clamp(value) - stdV) > oneStep * 0.5
    function clamp(v) { return Math.max(0, Math.min(1, v)) }
    function spot(x) { return clamp(place ? place(x) : (x - from) / (to - from)) }
    function setTo(v) { exact = true; v = clamp(v); moved(v); released(v); exact = false }
    function typeIn(t) {
        var m = ("" + t).replace(",", ".").match(/-?\d+(\.\d+)?/)
        if (m) setTo(spot(Number(m[0])))
    }
    function press(by, big) {                // one step (big: ten), kept back until let go so a held button is one Undo step
        if (holding === 0) dragV = clamp(value)
        holding = by
        exact = true
        dragV = clamp(dragV + by * oneStep * (big ? 10 : 1))
        moved(dragV)
        exact = false
    }
    function letGo() { if (holding === 0) return; again.stop(); var v = dragV; exact = true; released(v); exact = false; holding = 0 }
    onHoldingChanged: Studio.hold(holding !== 0)
    onVisibleChanged: if (!visible) { again.stop(); holding = 0 }
    Component.onDestruction: if (holding !== 0) Studio.hold(false)

    MouseArea { id: slh; x: 0; y: 0; width: parent.width; height: 20; hoverEnabled: true; acceptedButtons: Qt.NoButton }
    UiTip { text: sl.tip; hovered: slh.containsMouse && !pillMa.containsMouse && !backMa.containsMouse }
    Text { x: 0; y: 1; text: sl.label; color: S.text; font.pixelSize: S.fs; width: parent.width - pill.width - (back.visible ? 30 : 0) - 8; elide: Text.ElideRight }

    Text {                                   // back to the standard value
        id: back
        visible: sl.offStd && !entry.visible
        anchors.right: pill.left; anchors.rightMargin: 8; y: 0
        text: "↺"; color: backMa.containsMouse ? S.text : S.dim; font.pixelSize: S.fs + 1
        MouseArea { id: backMa; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sl.setTo(sl.stdV) }
        UiKey { anchors.margins: -4; name: sl.label + ": back to standard"; onPress: sl.setTo(sl.stdV) }
        UiTip { text: "Back to the standard value"; hovered: backMa.containsMouse }
    }
    Rectangle {
        id: pill
        anchors.right: parent.right; y: -1
        visible: sl.valueText !== "" || entry.visible; height: 22; radius: 11
        width: entry.visible ? 84 : Math.min(Math.max(52, vt.implicitWidth + 16), sl.width * 0.6)
        color: entry.visible ? S.bg : (pillMa.containsMouse ? S.hover : S.row); border.color: entry.visible ? S.accent : "transparent"
        Text { id: vt; visible: !entry.visible; anchors.centerIn: parent; width: Math.min(implicitWidth, sl.width * 0.6 - 12); elide: Text.ElideRight
               text: sl.valueText; color: S.text; font.pixelSize: S.fsSmall }
        MouseArea { id: pillMa; anchors.fill: parent; hoverEnabled: true; enabled: sl.typed && !entry.visible; cursorShape: Qt.IBeamCursor; onClicked: entry.start() }
        UiKey { id: pillKey; visible: sl.typed && !entry.visible; radius: 11; name: sl.label + ", type a value"; onPress: { entry.start(); entry.byKey = true } }
        UiTip { text: "Click to type a value"; hovered: pillMa.containsMouse }
        TextInput {
            id: entry
            property bool done: true
            property bool byKey: false
            visible: false
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter
            color: S.text; font.pixelSize: S.fsSmall; selectByMouse: true; clip: true
            validator: RegularExpressionValidator { regularExpression: /^[+-]?[0-9]*[.,]?[0-9]*$/ }
            Accessible.role: Accessible.EditableText; Accessible.name: sl.label
            function start() { byKey = false; var m = sl.valueText.match(/-?\d+(\.\d+)?/); text = m ? m[0] : ""; done = false; visible = true; forceActiveFocus(); selectAll() }
            function end(keep) { if (done) return; done = true; var t = text, had = activeFocus; visible = false; focus = false; if (had && byKey) pillKey.forceActiveFocus(); if (keep) sl.typeIn(t) }
            onAccepted: end(true)
            onActiveFocusChanged: if (!activeFocus) end(true)
            Keys.onShortcutOverride: (e) => { if (e.key === Qt.Key_Escape) e.accepted = true }      // not the window's Esc
            Keys.onEscapePressed: end(false)
        }
    }

    component Step: Rectangle {
        id: st
        property int by: 1
        y: 22; width: S.ctrlH; height: S.ctrlH; radius: S.radius
        color: stMa.pressed ? S.btnPress : (stMa.containsMouse ? S.btnHover : S.btn)
        Text { anchors.centerIn: parent; text: st.by < 0 ? "\u2212" : "+"; color: S.text; font.pixelSize: S.fs + 2 }
        MouseArea {
            id: stMa
            anchors.fill: parent; hoverEnabled: true; preventStealing: true
            onPressed: { sl.press(st.by, false); again.interval = 400; again.restart() }
            onReleased: sl.letGo()
            onCanceled: sl.letGo()
        }
        UiTip { text: st.by < 0 ? "A little less (hold for more)" : "A little more (hold for more)"; hovered: stMa.containsMouse && !stMa.pressed }
    }
    Timer { id: again; repeat: true; interval: 400; onTriggered: { interval = 60; sl.press(sl.holding, false) } }
    Step { x: 0; by: -1 }
    Step { x: sl.width - width; by: 1 }

    Item {
        id: track
        x: S.ctrlH + 20; y: 25; width: Math.max(20, parent.width - 2 * x); height: 26
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: parent.width + 20; height: 10; radius: 5; color: S.bg; border.color: S.line }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: sl.shown * parent.width + 10; height: 10; radius: 5; color: S.accent }
        Rectangle { visible: sl.stdV >= 0; anchors.verticalCenter: parent.verticalCenter; x: sl.stdV * parent.width - 1; width: 2; height: 18; color: S.faint }   // where standard is
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: sl.shown * parent.width - width / 2
                    width: dragMa.pressed ? 26 : 22; height: width; radius: width / 2; color: S.white; border.color: S.accent; border.width: 3 }
        UiKey {
            anchors.margins: -6; radius: 10
            name: sl.label + (sl.valueText !== "" ? ", " + sl.valueText : ""); role: Accessible.Slider; steps: true
            onStep: (by, big) => sl.press(by, big)
            onEdge: (by) => sl.setTo(by < 0 ? 0 : 1)
            Keys.onReleased: (e) => { if (!e.isAutoRepeat) sl.letGo() }
            onActiveFocusChanged: if (!activeFocus) sl.letGo()
        }
        MouseArea {
            id: dragMa
            anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4; anchors.leftMargin: -12; anchors.rightMargin: -12
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            // S3u: calmer sliders. Grabbing the knob no longer makes it jump to the pointer: it moves by how far you
            // drag (a tap on the track still goes there). Hold Shift for fine moves (a fifth of the speed).
            // Ctrl + mouse wheel steps it (as - and +); the wheel alone scrolls the panel as normal.
            property real lastX: 0
            property real raw: 0
            function there(mx) { return sl.clamp((mx - 12) / track.width) }      // 12: the grab margin
            function caught(v, fine) { return !fine && sl.stdV >= 0 && Math.abs(v - sl.stdV) * track.width < 4 ? sl.stdV : v }
            onPressed: (mouse) => {
                var knobX = sl.shown * track.width + 12
                raw = Math.abs(mouse.x - knobX) <= 16 ? sl.shown : there(mouse.x)     // on the knob: stay put
                sl.dragV = raw
                lastX = mouse.x
                sl.moved(sl.dragV)
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return
                var fine = (mouse.modifiers & Qt.ShiftModifier) !== 0
                raw = sl.clamp(raw + (mouse.x - lastX) / track.width * (fine ? 0.2 : 1))
                lastX = mouse.x
                var v = caught(raw, fine)
                if (Math.abs(v - sl.dragV) > 0.0002) { sl.dragV = v; sl.moved(v) }
            }
            onReleased: sl.released(sl.dragV)
            onWheel: (wheel) => {
                if (!(wheel.modifiers & Qt.ControlModifier)) { wheel.accepted = false; return }
                sl.setTo(sl.shown + ((wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x) > 0 ? 1 : -1) * sl.oneStep)
            }
        }
    }
}
