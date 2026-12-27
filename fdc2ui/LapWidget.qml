// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts

// The Lap timer: laps, best, last and how far ahead or behind you are, in nine styles (PartKit.js "laptimer"). One stopwatch
// (Laps, tripstate.h) runs for every item, so a timer split into its parts stays together.
KitWidget {
    id: w
    kind: "laptimer"
    // the Studio shows made-up laps until it is started
    readonly property bool demo: inStudio && Laps.untouched && !Trip.showEmpty
    readonly property var laps: demo ? [92480, 91950, 93210, 91630, 94020, 95140] : Laps.laps
    readonly property int count: demo ? 6 : Laps.count
    readonly property real best: demo ? 91630 : Laps.best
    readonly property real last: laps.length > 0 ? laps[0] : -1
    property real ms: demo ? 47260 : 0
    Timer { interval: 50; repeat: true; running: w.visible && Laps.running; onTriggered: w.ms = Laps.elapsed() }
    function fresh() { ms = demo ? 47260 : Laps.elapsed() }
    onDemoChanged: fresh()
    Component.onCompleted: fresh()
    Connections { target: Laps; function onChanged() { w.fresh() } }
    readonly property int dec: parseInt(g("dec"))
    function two(n) { return (n < 10 ? "0" : "") + n }
    function fmt(t) {
        if (t < 0) return "-:--" + (dec ? "." + "--".slice(0, dec) : "")
        var f = Math.pow(10, dec), v = Math.floor(t / 1000 * f + 1e-6), s = Math.floor(v / f), m = Math.floor(s / 60)
        return m + ":" + two(s % 60) + (dec ? "." + ("0" + (v % f)).slice(-dec) : "")
    }
    // against the best or the last lap: over a finished lap, or how far through it this one is
    readonly property real mark: g("against") === "last" ? last : best
    readonly property real gap_: demo ? -320 : mark < 0 ? 0 : ms > mark ? ms - mark : (laps.length > 1 ? last - (g("against") === "last" ? laps[1] : laps.slice(1).reduce(function (a, b) { return Math.min(a, b) }, 1e12)) : 0)
    readonly property bool known: demo || (mark >= 0 && (ms > mark || laps.length > 1))
    readonly property color gapInk: !known ? dimText : gap_ > 0 ? redZone : accent
    function gapText() { return !known ? "--" : (gap_ > 0 ? "+" : "-") + (Math.abs(gap_) / 1000).toFixed(2) }
    function tapped() { if (inStudio) return; if (Laps.running) Laps.lap(); else Laps.toggle() }

    KitPart {                                      // a stopwatch
        id: dial
        kw: w; part: "dial"
        readonly property real d: Math.min(width, height / 1.14)
        Item {
            id: body
            x: (parent.width - width) / 2; y: (parent.height - dial.d * 1.14) / 2 + dial.d * 0.14; width: dial.d; height: dial.d
            Rectangle { x: parent.width * 0.44; y: -parent.height * 0.13; width: parent.width * 0.12; height: parent.height * 0.13; radius: width * 0.2; color: Qt.lighter(w.dimColor, 1.6) }
            Rectangle { x: parent.width * 0.41; y: -parent.height * 0.14; width: parent.width * 0.18; height: parent.height * 0.07; radius: height * 0.4; color: Laps.running ? w.accent : Qt.lighter(w.dimColor, 2) }
            Rectangle { x: parent.width * 0.83; y: parent.height * 0.045; width: parent.width * 0.1; height: parent.height * 0.1; radius: width * 0.25; rotation: 42; color: Qt.lighter(w.dimColor, 1.6) }
            MadeOf { id: caseMade; cfg: w.cfg; piece: "stopwatch"; anchors.fill: parent; radius: width / 2; base: w.dimColor }
            Canvas {
                anchors.fill: parent
                readonly property string key: [w.colourKey, Fonts.of(w.parent), caseMade.on, width].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"), R = width / 2, i; c.reset(); if (R < 8) return
                    c.translate(R, R)
                    var gr = c.createLinearGradient(0, -R, 0, R); gr.addColorStop(0, "" + Qt.lighter(w.dimColor, 2.4)); gr.addColorStop(1, "" + Qt.darker(w.dimColor, 1.3))
                    if (!caseMade.on) { c.fillStyle = gr; c.beginPath(); c.arc(0, 0, R * 0.99, 0, 6.2832); c.fill() }
                    c.fillStyle = "" + w.panel; c.beginPath(); c.arc(0, 0, R * 0.89, 0, 6.2832); c.fill()
                    c.textAlign = "center"; c.textBaseline = "middle"; c.font = "bold " + Math.round(R * 0.12) + "px \"" + (Fonts.of(w.parent) || "sans-serif") + "\""
                    for (i = 0; i < 60; ++i) {
                        c.save(); c.rotate(i * Math.PI / 30); c.fillStyle = "" + (i % 5 === 0 ? w.dialText : w.dimText)
                        c.fillRect(-R * (i % 5 ? 0.006 : 0.013), -R * 0.86, R * (i % 5 ? 0.012 : 0.026), R * (i % 5 ? 0.06 : 0.1)); c.restore()
                        if (i % 5 === 0) { var a = i * Math.PI / 30; c.fillStyle = "" + w.dialText; c.fillText("" + (i === 0 ? 60 : i), Math.sin(a) * R * 0.65, -Math.cos(a) * R * 0.65) }
                    }
                }
            }
            Rectangle {
                x: parent.width / 2 - width / 2; y: parent.height * 0.1; width: Math.max(1.5, dial.d * 0.012); height: parent.height * 0.5; radius: width / 2; color: w.needle
                transform: Rotation { origin.x: dial.d * 0.006; origin.y: dial.d * 0.4; angle: (w.ms / 1000 % 60) * 6 }
            }
            Rectangle { anchors.centerIn: parent; width: dial.d * 0.055; height: width; radius: width / 2; color: w.needle }
        }
    }
    KitPart {                                      // this lap against the best: green side ahead, red side behind
        id: bar
        kw: w; part: "bar"
        Rectangle { anchors.fill: parent; radius: height / 2; color: w.dimColor }
        Rectangle {
            readonly property real k: w.known ? Math.max(-1, Math.min(1, w.gap_ / 2000)) : 0
            height: parent.height; radius: height / 2; width: Math.max(0, Math.abs(k) * parent.width / 2); x: k > 0 ? parent.width / 2 - width : parent.width / 2
            color: w.gapInk
        }
        Rectangle { x: parent.width / 2 - width / 2; y: -parent.height * 0.2; width: Math.max(2, parent.height * 0.12); height: parent.height * 1.4; color: w.dialText }
    }
    KitPart {
        id: list
        kw: w; part: "list"
        clip: true
        readonly property real rh: Math.max(8, Math.min(height / Math.max(3, Math.floor(height / Math.max(1, width * 0.13))), height / 3))
        Repeater {
            model: Math.max(0, Math.min(w.laps.length, Math.floor(list.height / list.rh + 0.01)))
            Item {
                id: lr
                required property int index
                readonly property real t: w.laps[index] || 0
                readonly property bool isBest: t === w.best
                y: index * list.rh; width: list.width; height: list.rh
                Rectangle { anchors.fill: parent; visible: w.g("rowback") && lr.index % 2 === 0; color: w.fade(w.dimColor, 0.55); radius: height * 0.15 }
                Rectangle { visible: lr.isBest; width: Math.max(2, height * 0.12); height: parent.height; color: w.accent }
                KitText { x: parent.width * 0.05; width: parent.width * 0.2; height: parent.height; text: "" + (w.count - lr.index); ink: w.dimText; side: Text.AlignLeft; fill: 0.62 }
                KitText { x: parent.width * 0.26; width: parent.width * 0.4; height: parent.height; text: w.fmt(lr.t); look: "bold"; ink: lr.isBest ? w.accent : w.dialText; side: Text.AlignRight; fill: 0.64 }
                KitText { x: parent.width * 0.7; width: parent.width * 0.26; height: parent.height; text: lr.isBest ? "Best" : "+" + ((lr.t - w.best) / 1000).toFixed(2); ink: lr.isBest ? w.accent : w.dimText; side: Text.AlignRight; fill: 0.56 }
            }
        }
    }
    MouseArea {
        id: tap
        anchors.fill: parent; enabled: w.g("tap") && !w.inStudio && (w.one === "" || w.one === "time" || w.one === "dial"); pressAndHoldInterval: 900
        onClicked: once.restart()
        onDoubleClicked: { once.stop(); if (Laps.running) Laps.toggle() }
        onPressAndHold: Laps.reset()
        Timer { id: once; interval: 260; onTriggered: w.tapped() }
    }
    KitPart { kw: w; part: "time"; KitText { anchors.fill: parent; text: w.fmt(w.ms); look: w.digits; ink: w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk; side: w.across; fill: w.digits === "seg" || w.digits === "tiles" || w.digits === "drum" ? 0.92 : 1 } }
    KitPart { kw: w; part: "lap"; KitText { anchors.fill: parent; text: "Lap " + (w.count + 1); look: "bold"; ink: w.dimText; side: w.across } }
    KitPart { kw: w; part: "delta"; KitText { anchors.fill: parent; text: w.gapText(); look: w.digits; ink: w.gapInk; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk; side: w.across } }
    component Named: KitPart {
        id: nm
        property string name: ""
        property real t: -1
        readonly property bool lab: w.g("labels")
        readonly property bool stack: w.g("cell") === "stack"
        KitText { visible: nm.lab; text: nm.name; ink: w.dimText; width: nm.stack ? parent.width : parent.width * 0.32; height: nm.stack ? parent.height * 0.36 : parent.height; side: nm.stack ? w.across : Text.AlignLeft; fill: nm.stack ? 0.92 : 0.7 }
        KitText { x: nm.lab && !nm.stack ? parent.width * 0.34 : 0; y: nm.lab && nm.stack ? parent.height * 0.4 : 0; width: parent.width - x; height: parent.height - y; text: w.fmt(nm.t); look: w.digits; ink: nm.part === "best" ? w.accent : w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk
                  side: nm.stack || !nm.lab ? w.across : w.across === Text.AlignLeft ? Text.AlignRight : Text.AlignLeft; fill: nm.stack ? 0.9 : 0.86 }
    }
    Named { kw: w; part: "best"; name: "Best"; t: w.best }
    Named { kw: w; part: "last"; name: "Last"; t: w.last }
    component Key: KitPart {
        id: ky
        property string icon: ""
        property string name: ""
        property bool main: false
        signal hit()
        KeyButton { anchors.centerIn: parent; readonly property bool wide: parent.width > parent.height * 1.5
                    width: wide ? parent.width : Math.min(parent.width, parent.height); height: wide ? parent.height : width; cfg: w.cfg; corner: wide ? 0.4 : 1; icon: ky.icon; name: ky.name
                    look: ky.main ? w.g("play") : w.g("look"); ink: ky.main && look === "fill" ? w.on(w.accent) : w.textColor; fill: ky.main ? w.accent : w.dimColor; accent: w.accent; onPressed1: if (!w.inStudio) ky.hit() }
    }
    Key { kw: w; part: "reset"; icon: "reset"; name: "Clear the laps"; onHit: Laps.reset() }
    Key { kw: w; part: "lapb"; icon: "flag"; name: "New lap"; onHit: Laps.lap() }
    Key { kw: w; part: "start"; icon: Laps.running ? "mpause" : "mplay"; name: Laps.running ? "Stop" : "Start"; main: true; onHit: Laps.toggle() }
}
