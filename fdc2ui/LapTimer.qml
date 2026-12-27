// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Lap timer. Tap = start / stop. Double tap = reset to zero. Stopping a run files its time under PREVIOUS (the last two are kept).
WidgetBase {
    id: lt
    property bool running: false
    property real startMs: 0
    property real elapsed: 0
    property real prev1: -1
    property real prev2: -1

    function fmt(ms) {
        if (ms < 0) return "--:--.-"
        var t = Math.floor(ms / 100), tenth = t % 10, s = Math.floor(t / 10) % 60, m = Math.floor(t / 600)
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s + "." + tenth
    }
    function toggle() {
        if (running) {
            elapsed = Date.now() - startMs
            running = false
            prev2 = prev1; prev1 = elapsed
        } else {
            startMs = Date.now() - elapsed
            running = true
        }
    }
    function reset() { running = false; elapsed = 0 }

    Timer { interval: 50; repeat: true; running: lt.running; onTriggered: lt.elapsed = Date.now() - lt.startMs }
    Timer { id: oneTap; interval: 260; onTriggered: lt.toggle() }

    FitText {
        x: 0; y: lt.height * 0.06; width: lt.width; height: lt.height * 0.52
        horizontalAlignment: Text.AlignHCenter
        font.bold: true
        text: lt.fmt(lt.elapsed)
        color: lt.running ? lt.accent : lt.dialText
    }
    FitText {
        x: 0; y: lt.height * 0.60; width: lt.width; height: lt.height * 0.16
        horizontalAlignment: Text.AlignHCenter
        text: "PREV 1   " + lt.fmt(lt.prev1)
        color: lt.dimText
    }
    FitText {
        x: 0; y: lt.height * 0.77; width: lt.width; height: lt.height * 0.16
        horizontalAlignment: Text.AlignHCenter
        text: "PREV 2   " + lt.fmt(lt.prev2)
        color: lt.dimText
    }
    MouseArea {
        anchors.fill: parent
        onClicked: oneTap.restart()
        onDoubleClicked: { oneTap.stop(); lt.reset() }
    }
}
