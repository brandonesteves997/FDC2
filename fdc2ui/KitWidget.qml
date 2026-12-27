// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "PartKit.js" as K
import "Made.js" as Made

// The base of every item that can be taken apart (Clock, Trip info, Gear, Lap timer, Fault codes, Reverse camera): its settings,
// its background, and what its parts share. Parts are KitPart and KitText; their places and styles are in PartKit.js.
WidgetBase {
    id: w
    property string kind: cfg.type || ""
    readonly property var cl: cfg.cluster || ({})
    readonly property string one: K.only(kind, cl)
    function made(k) { return Made.of(cfg, k) !== null }
    readonly property bool inStudio: typeof Studio !== "undefined"
    function g(k) { return K.get(kind, cl, k) }
    function has(p) { return K.shows(kind, cl, p) }
    function rectOf(p) { return K.place(kind, cl, p) }
    // the Studio: a setting that only shows now and then (neutral, near the limit) is acted out for two seconds when it is changed
    property string acting: ""
    property bool ready_: false
    function actOut(what) { if (inStudio && ready_) { acting = what; actEnd.restart() } }
    Timer { id: actEnd; interval: 2000; onTriggered: w.acting = "" }
    Timer { interval: 300; running: true; onTriggered: w.ready_ = true }
    readonly property color panel: pc("trayBg", Theme.card)
    readonly property real cornerPx: Math.min(width, height) * 0.5 * Number(g("corner"))
    readonly property int across: ({ left: Text.AlignLeft, centre: Text.AlignHCenter, right: Text.AlignRight })[g("align") || "centre"]
    readonly property string digits: g("digits")
    readonly property real glowK: Number(g("glow") || 0)
    readonly property string glowInk: "" + pc("glow", "")
    readonly property bool unlit: g("ghost") === true
    function fade(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function on(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55 ? "#101418" : "#FFFFFF" }
    Rectangle {
        visible: (w.one === "" || w.one === "back") && w.g("back") !== "none"
        anchors.fill: parent; radius: w.cornerPx
        color: w.g("back") === "panel" ? w.panel : "transparent"
        border.color: w.fade(w.dimText, w.g("back") === "line" ? 0.6 : 0.28); border.width: w.g("back") === "line" ? Math.max(1, w.u * 0.012) : 1      // a thin edge, so a panel close to the theme's own colour can be seen
    }
    MadeOf { cfg: w.cfg; piece: "back"; anchors.fill: parent; radius: w.cornerPx; base: w.panel; enabled: false; opacity: w.one === "" || w.one === "back" ? 1 : 0 }
}
