// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts

// The gear, in nine styles (PartKit.js "gear"). No car here reports it: Trip (tripstate.h) works it out from the revs and the
// speed, with each car's own gearing once it has been driven a little.
KitWidget {
    id: w
    kind: "gear"
    // the Studio, with nothing driving: third at half revs, so the styles can be judged
    readonly property bool demo: inStudio && Vehicle.rpm < 1
    readonly property string gear: acting === "neutral" ? "N" : demo ? "3" : Trip.gear
    readonly property string neutralAs: g("neutral")
    onNeutralAsChanged: actOut("neutral")
    readonly property bool warnOn: g("warn")
    onWarnOnChanged: actOut("limit")
    readonly property real rpm: acting === "limit" ? redAt : demo ? redAt * 0.72 : Vehicle.rpm
    readonly property int n: Trip.gearCount
    readonly property int num: parseInt(gear) || 0
    readonly property real redAt: { var r = Vehicles.ranges.rpm || {}; return r.danger > 0 ? r.danger : 6500 }
    readonly property real maxAt: { var r = Vehicles.ranges.rpm || {}; return r.max > 0 ? r.max : 7000 }
    readonly property bool hot: g("warn") && num > 0 && rpm > redAt * 0.94
    readonly property bool hint: g("hint") && num > 0 && num < n && (demo || rpm > redAt * 0.86)
    readonly property color ink: gear === "R" || hot ? redZone : dialText
    function say(x) { return x === "N" ? ({ N: "N", "0": "0", dash: "-" })[g("neutral")] : x }

    KitPart {                                      // the revs, round the outside
        id: ring
        kw: w; part: "ring"
        LevelView { cfg: w.cfg; inkPiece: "ring"; anchors.fill: parent; style: "ring"; movable: false; smooth_: false; value: Math.min(1, w.rpm / w.maxAt); fill: w.accent; track: w.dimColor; loud: w.redZone; loudAt: w.redAt / w.maxAt; thickK: Number(w.g("thick")); glow: w.glowK; glowInk: w.glowInk }
    }
    KitPart {                                      // the gate, on its own plate or on the top of a gear knob
        id: gate
        kw: w; part: "gate"
        readonly property real d: Math.min(width, height)
        MadeOf { id: gateMade; cfg: w.cfg; piece: w.g("knob") ? "knob" : "gate"; anchors.centerIn: parent; width: gate.d; height: width; radius: w.g("knob") ? width / 2 : width * 0.08; base: w.panel }
        Canvas {
            anchors.centerIn: parent; width: gate.d; height: gate.d
            readonly property string key: [gateMade.on, w.gear, w.n, w.g("knob"), w.g("neutral"), w.colourKey, Fonts.of(w.parent), w.hot, width].join("|")
            onKeyChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), S = width, knob = w.g("knob"), i; c.reset(); if (S < 12) return
                if (knob && !gateMade.on) {        // a turned ball with a flat top
                    var R = S / 2, gr = c.createRadialGradient(R * 0.7, R * 0.55, R * 0.1, R, R, R)
                    gr.addColorStop(0, "" + Qt.lighter(w.panel, 2.6)); gr.addColorStop(0.55, "" + Qt.lighter(w.panel, 1.3)); gr.addColorStop(1, "" + Qt.darker(w.panel, 1.8))
                    c.fillStyle = gr; c.beginPath(); c.arc(R, R, R * 0.98, 0, 6.2832); c.fill()
                    c.strokeStyle = "" + w.fade(w.dimText, 0.75); c.lineWidth = R * 0.05; c.beginPath(); c.arc(R, R, R * 0.8, 0, 6.2832); c.stroke()
                    c.fillStyle = "" + Qt.darker(w.panel, 1.25); c.beginPath(); c.arc(R, R, R * 0.76, 0, 6.2832); c.fill()
                }
                var k = knob ? 0.52 : 0.94, o = S * (1 - k) / 2, cols = Math.ceil(w.n / 2) + 1, L = S * k      // reverse has a slot of its own on the left
                var fs = L * (cols > 4 ? 0.13 : 0.15), top = o + fs * 1.5, bot = o + L - fs * 1.5, mid = (top + bot) / 2, cw = (L - fs) / (cols - 1)
                function X(col) { return o + fs / 2 + col * cw }
                var pos = { N: [cols > 3 ? 2 : 1, mid], R: [0, top] }
                for (i = 1; i <= w.n; ++i) pos["" + i] = [Math.ceil(i / 2), i % 2 ? top : bot]
                c.lineCap = "round"; c.lineJoin = "round"
                ;[[w.fade(w.dimText, 0.55), L * 0.075], [Qt.darker(w.dimColor, 1.5), L * 0.052]].forEach(function (st) {     // the slots, with a rim
                    c.strokeStyle = "" + st[0]; c.lineWidth = st[1]
                    c.beginPath(); c.moveTo(X(0), mid); c.lineTo(X(cols - 1), mid); c.stroke()
                    for (var j in pos) if (j !== "N") { c.beginPath(); c.moveTo(X(pos[j][0]), mid); c.lineTo(X(pos[j][0]), pos[j][1]); c.stroke() }
                })
                c.textAlign = "center"; c.textBaseline = "middle"; c.font = "bold " + Math.round(fs) + "px \"" + (Fonts.of(w.parent) || "sans-serif") + "\""
                for (var q in pos) if (q !== "N") { c.fillStyle = "" + (q === w.gear ? w.ink : w.dimText); c.fillText(q, X(pos[q][0]), pos[q][1] + (pos[q][1] < mid ? -fs * 0.95 : fs * 1.0)) }
                var at = pos[w.gear]
                if (at) { c.shadowColor = "" + w.accent; c.shadowBlur = L * 0.05; c.fillStyle = "" + (w.gear === "R" || w.hot ? w.redZone : w.accent); c.beginPath(); c.arc(X(at[0]), at[1], L * 0.062, 0, 6.2832); c.fill() }
            }
        }
    }
    KitPart { id: revs; kw: w; part: "revs"      // a row of lights that fills to the limit
        Row {
            anchors.fill: parent; spacing: width * 0.012
            Repeater { model: 12
                Rectangle { required property int index
                    readonly property real p: (index + 1) / 12
                    readonly property bool lit: w.rpm > w.redAt * (0.5 + 0.48 * p)
                    width: (revs.width - 11 * revs.width * 0.012) / 12; height: revs.height; radius: Math.min(width, height) * 0.3
                    color: !lit ? w.dimColor : p > 0.8 ? w.redZone : w.accent }
            }
        }
    }
    KitPart {                                      // R N 1 2 3 ...
        id: row
        kw: w; part: "row"
        readonly property var all: { var a = ["R", "N"]; for (var i = 1; i <= w.n; ++i) a.push("" + i); return a }
        readonly property real cw: width / all.length
        Rectangle {
            visible: w.g("rowmark") !== "dot" && row.all.indexOf(w.gear) >= 0
            readonly property bool line: w.g("rowmark") === "line"
            readonly property real s: Math.min(row.cw * 0.94, row.height)
            width: s; height: line ? Math.max(2, row.height * 0.07) : s; radius: line ? height / 2 : s * 0.24
            x: Math.max(0, row.all.indexOf(w.gear)) * row.cw + (row.cw - s) / 2; y: line ? row.height - height : (row.height - s) / 2
            color: w.gear === "R" || w.hot ? w.redZone : w.accent
            Behavior on x { enabled: !Config.reduceMotion; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }
        Repeater {
            model: row.all.length
            KitText { required property int index
                      readonly property string k: row.all[index] || ""
                      readonly property bool now: k === w.gear
                      x: index * row.cw; width: row.cw; height: row.height * (w.g("rowmark") === "line" ? 0.9 : 1); text: w.say(k); look: now ? "bold" : "plain"; fill: 0.62
                      ink: !now ? w.dimText : w.g("rowmark") === "fill" ? w.on(k === "R" || w.hot ? w.redZone : w.accent) : k === "R" || w.hot ? w.redZone : w.accent }
        }
    }
    KitPart {
        id: big
        kw: w; part: "gear"
        KitText { width: parent.width; height: parent.height; text: w.say(w.gear); look: w.digits; ink: w.ink; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk; fill: w.digits === "seg" || w.digits === "tiles" || w.digits === "drum" ? 0.95 : 1.08 }
        MenuIcon { visible: w.hint; name: "up"; color: w.accent; lineW: 3; width: Math.min(parent.width, parent.height) * 0.3; height: width; x: parent.width - width * 0.95; y: 0 }
    }
    KitPart { kw: w; part: "prev"; KitText { anchors.fill: parent; text: w.num > 1 ? "" + (w.num - 1) : w.num === 1 ? w.say("N") : ""; look: w.digits; ink: w.dimText; back: w.dimColor; ghost: w.unlit } }
    KitPart { kw: w; part: "next"; KitText { anchors.fill: parent; text: w.num > 0 && w.num < w.n ? "" + (w.num + 1) : w.gear === "N" ? "1" : ""; look: w.digits; ink: w.dimText; back: w.dimColor; ghost: w.unlit } }
    KitPart { kw: w; part: "label"
              KitText { anchors.fill: parent; ink: w.dimText
                        text: w.g("caption") === "est" ? "Gear (estimated)" : w.g("caption") === "learn" ? (Trip.learned >= w.n ? "Gear" : "Learning, " + Trip.learned + " of " + w.n) : "Gear" } }
}
