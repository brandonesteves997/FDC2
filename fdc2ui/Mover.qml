// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Moves.js" as Mv

// Works out one item's Movement (Moves.js): how far it is turned, moved, grown and faded right now. WidgetHost applies it.
Item {
    id: m
    property var mv: ({})
    property real w: 100
    property real h: 100
    visible: false
    readonly property string does: mv.does || ""
    readonly property string by: mv.by || "revs"
    readonly property real amt: mv.amt !== undefined && mv.amt !== "" ? Number(mv.amt) : 1
    readonly property int dir: mv.rev === true ? -1 : 1
    readonly property real redAt: { var r = Vehicles.ranges.rpm || {}; return r.danger > 0 ? r.danger : 6500 }
    readonly property bool hears: by === "music" && typeof Spectrum !== "undefined"
    onHearsChanged: if (hears) Spectrum.attach("mv" + m, ""); else if (typeof Spectrum !== "undefined") Spectrum.detach("mv" + m)
    Component.onCompleted: if (hears) Spectrum.attach("mv" + m, "")
    Component.onDestruction: if (typeof Spectrum !== "undefined") Spectrum.detach("mv" + m)
    // the reading, 0..1 (steering, cornering and braking go -1..1)
    property bool hold: false                   // the Studio with nothing driving: an item that fades in still shows
    readonly property real raw: {
        if (hold && (does === "fade" || does === "dim")) return does === "fade" ? 1 : 0
        switch (by) {
        case "revs": return Math.min(1.1, Vehicle.rpm / redAt)
        case "speed": return Math.min(1.2, Vehicle.speedMph / 100)
        case "throttle": return Vehicle.throttle / 100
        case "steer": return Math.max(-1, Math.min(1, Vehicle.steer / 180))
        case "corner": return Math.max(-1, Math.min(1, Vehicle.gLat))
        case "push": return Math.max(-1, Math.min(1, Vehicle.gLong * 1.6))
        case "red": return Math.max(0, Math.min(1, (Vehicle.rpm / redAt - 0.82) / 0.18))
        case "music": return hears ? Math.min(1, Spectrum.level * 1.4) : 0
        }
        return 1
    }
    property real v: raw
    Behavior on v { SmoothedAnimation { velocity: -1; duration: 180 } }
    property real t: 0
    property real way: 0
    property real shx: 0
    property real shy: 0
    FrameAnimation {
        running: Mv.ticks.indexOf(m.does) >= 0
        property real held: 0
        onTriggered: {
            held += Math.min(0.1, frameTime); if (held < 0.02) return
            var h = held; held = 0; m.t = (m.t + h) % 3600
            if (m.does === "spin") m.way = (m.way + h * m.v * m.amt * (m.by === "always" ? 60 : 360)) % 360
            if (m.does === "beat") m.way = (m.way + h * (m.by === "always" || m.by === "music" ? 1.2 : 0.6 + Math.abs(m.v) * 3)) % 1
            if (m.does === "shake") { var k = Math.min(m.w, m.h) * 0.02 * m.amt * Math.abs(m.v); m.shx = (Math.random() * 2 - 1) * k; m.shy = (Math.random() * 2 - 1) * k }
        }
    }
    readonly property real turn: does === "spin" ? way * dir : does === "swing" ? v * 90 * amt * dir : does === "sway" ? Math.sin(t * Math.PI * 1.6) * 12 * amt * Math.abs(v) * dir : 0
    readonly property real dx: does === "slide" ? v * w * 0.5 * amt * dir : does === "shake" ? shx : 0
    readonly property real dy: does === "rise" ? -v * h * 0.5 * amt * dir : does === "shake" ? shy : 0
    readonly property real size: does === "grow" ? Math.max(0.1, 1 + Math.abs(v) * 0.4 * amt * dir) : does === "beat" ? 1 + 0.12 * amt * Math.abs(by === "always" ? 1 : v) * Math.pow(Math.max(0, Math.sin(way * Math.PI * 2)), 3) : 1
    readonly property real show: does === "fade" ? Math.min(1, Math.max(0, 1 - amt) + Math.abs(v)) : does === "dim" ? Math.max(Math.max(0, 1 - amt), 1 - Math.abs(v)) : 1
}
