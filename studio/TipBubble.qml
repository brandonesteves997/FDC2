// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import "UiStyle.js" as S

// The one hover-tip bubble (UiTip.qml asks for it). A tip comes up when the mouse has stayed on a control for half a second, or at
// once when another was up just before. It goes when the mouse leaves, on a click, when its control goes away or the window loses
// focus, and in any case after long enough to read it.
Rectangle {
    id: bubble
    property var who: null                       // the UiTip it is for
    property real since: 0
    readonly property string text: who ? who.text : ""
    // "... Key: F" or "... (Ctrl+Z)" at the end shows as a key cap
    readonly property var cap: text.match(/^([\s\S]*?)\s*(?:Key: ([^.]+)\.?|\(((?:Ctrl|Shift|Alt)\+[^)]+)\)\.?)\s*$/)
    visible: false
    z: 10000
    width: Math.min(300, tm.width + 2) + 20 + capBox.room
    height: tt.implicitHeight + 14
    radius: 5
    color: S.tipBg; border.color: S.line
    Component.onCompleted: S.tips = bubble
    Component.onDestruction: if (S.tips === bubble) S.tips = null
    function begin(t) {
        if (who !== t) { hide(); who = t; since = Date.now() }
        if (visible) return
        if (Studio.lastPress() >= since - 400) return            // a click means the control is known
        wait.interval = Date.now() - S.lastTip < 400 ? 30 : 550; wait.restart()
    }
    function end(t) { if (who === t) { hide(); who = null } }
    function hide() { wait.stop(); later.stop(); if (visible) { S.lastTip = Date.now(); visible = false } }
    // a mouse area can still say "hovered" after the mouse has moved on: the real place of the mouse is asked too
    function real_() { return who !== null && who.hovered && who.visible && who.target && Studio.mouseIn(who.target) }
    Timer { id: wait; interval: 550; onTriggered: if (bubble.real_() && Studio.lastPress() < bubble.since - 400) bubble.place() }
    Timer { id: later; interval: Math.max(4000, bubble.text.length * 55); onTriggered: bubble.hide() }
    Timer { interval: 150; repeat: true; running: bubble.visible; onTriggered: if (!bubble.real_()) bubble.hide() }
    Connections { target: Studio; enabled: bubble.visible; function onPointerDown() { bubble.hide() } }
    Connections { target: bubble.Window.window; function onActiveChanged() { if (bubble.Window.window && !bubble.Window.window.active) bubble.hide() } }
    function place() {
        var t = who.target, p = t.mapToItem(parent, 0, 0), W = parent.width, H = parent.height
        var by = p.y + t.height + 6
        if (by + height > H - 6) by = p.y - height - 6
        x = Math.max(6, Math.min(W - width - 6, p.x + t.width / 2 - width / 2)); y = Math.max(6, by)
        visible = true
        later.restart()
    }
    TextMetrics { id: tm; font.pixelSize: S.fs; text: bubble.cap ? bubble.cap[1] : bubble.text }
    Rectangle {
        id: capBox
        readonly property real room: bubble.cap !== null ? width + 8 : 0
        visible: bubble.cap !== null
        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
        width: capT.implicitWidth + 12; height: 20; radius: 4; color: S.bg; border.color: S.line
        Text { id: capT; anchors.centerIn: parent; text: bubble.cap ? (bubble.cap[2] || bubble.cap[3] || "") : ""; color: S.dim; font.pixelSize: S.fsSmall }
    }
    Text { id: tt; x: 10; y: 7; width: parent.width - 20 - capBox.room; wrapMode: Text.WordWrap; text: bubble.cap ? bubble.cap[1] : bubble.text; color: S.text; font.pixelSize: S.fs }
}
