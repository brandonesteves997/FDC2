// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts

// Trip info: distance, time, average and top speed, fuel and range, in nine styles (PartKit.js "obc"). Over the CAN bus the
// car's own trip computer gives average speed, fuel used and range; the rest FDC2 works out (Trip, tripstate.h).
KitWidget {
    id: w
    kind: "obc"
    readonly property bool mph: Config.speedUnit !== "kmh"
    readonly property bool fromCar: Vehicle.source !== "obd"
    // the car's text ("34.2 mpg") as a number and a unit, or null
    function said(t) { var m = ("" + (t || "")).trim().match(/^([\d.,]+)\s*(.*)$/); return m ? [m[1], m[2]] : null }
    readonly property bool demo: inStudio && Trip.km < 0.05          // the Studio, before a pretend drive: a made-up trip
    function read(k) {
        var t, v
        if (demo) return mph ? ({ dist: ["47.2", "mi"], time: ["1:12", "h"], avg: ["39", "mph"], top: ["68", "mph"], cons: ["34.6", "mpg"], range: ["286", "mi"], temp: ["14", "°C"] })[k] || ["", ""]
                             : ({ dist: ["76.0", "km"], time: ["1:12", "h"], avg: ["63", "km/h"], top: ["109", "km/h"], cons: ["8.2", "l/100"], range: ["460", "km"], temp: ["14", "°C"] })[k] || ["", ""]
        switch (k) {
        case "dist": v = Trip.km * (mph ? 0.621371 : 1); return [v < 100 ? v.toFixed(1) : "" + Math.round(v), mph ? "mi" : "km"]
        case "time": v = Math.floor(Trip.seconds / 60); return [Math.floor(v / 60) + ":" + (v % 60 < 10 ? "0" : "") + v % 60, "h"]
        case "avg": t = fromCar ? said(Vehicle.obcSpeed) : null; return t ? t : [Trip.avgKmh < 0 ? "--" : "" + Math.round(Trip.avgKmh * (mph ? 0.621371 : 1)), mph ? "mph" : "km/h"]
        case "top": return ["" + Math.round(Trip.topKmh * (mph ? 0.621371 : 1)), mph ? "mph" : "km/h"]
        case "cons": t = fromCar ? said(Vehicle.obcCons) : null; return t ? t : [Trip.l100 < 0 ? "--" : (mph ? 282.481 / Trip.l100 : Trip.l100).toFixed(1), mph ? "mpg" : "l/100"]
        case "range": t = fromCar ? said(Vehicle.obcRange) : null; return t ? t : [Trip.rangeKm < 0 ? "--" : "" + Math.round(Trip.rangeKm * (mph ? 0.621371 : 1)), mph ? "mi" : "km"]
        case "temp": return [Vehicle.ibusStale || Vehicle.avail.extTemp === false ? "--" : "" + Vehicle.extTemp, "°C"]
        }
        return ["", ""]
    }
    readonly property var names: ({ dist: "Distance", time: "Time", avg: "Average", top: "Top speed", cons: "Fuel used", range: "Range", temp: "Outside" })
    readonly property var icons: ({ dist: "nav", time: "clock", avg: "speed", top: "rpm", cons: "fuel", range: "obc", temp: "coolant" })
    readonly property string cell: g("cell")

    // readings with boxes of one height share the size of the one that fits least
    readonly property var all: [rDist, rTime, rAvg, rTop, rCons, rRange, rTemp]
    function sizeOf(h) { var m = 1e6; all.forEach(function (r) { if (r.on && r.fig.height > 2 && Math.abs(r.fig.height - h) < h * 0.05) m = Math.min(m, r.fig.fits) }); return m < 1e6 ? m : 0 }

    MouseArea {
        anchors.fill: parent; enabled: w.g("hold") && !w.inStudio; pressAndHoldInterval: 1000
        onPressAndHold: { Trip.reset(); blink.restart() }
    }
    SequentialAnimation { id: blink; NumberAnimation { target: w; property: "opacity"; to: 0.25; duration: 120 } NumberAnimation { target: w; property: "opacity"; to: 1; duration: 180 } }

    component Reading: KitPart {
        id: rd
        property alias fig: fig
        readonly property var v: on ? w.read(part) : ["", ""]
        readonly property string back: w.g("cellback")
        readonly property real pad: back === "panel" || w.made("cells") ? Math.min(width, height) * 0.12 : back === "slant" ? height * 0.35 : 0
        readonly property bool stack: w.cell === "stack"
        readonly property bool lab: w.g("labels")
        readonly property bool ic: w.g("icons")
        Rectangle { visible: rd.back === "panel"; anchors.fill: parent; radius: Math.min(width, height) * 0.5 * Number(w.g("corner")); color: w.panel }
        MadeOf { cfg: w.cfg; piece: "cells"; anchors.fill: parent; radius: Math.min(width, height) * 0.5 * Number(w.g("corner")); base: w.panel }
        Rectangle { visible: rd.back === "line"; y: parent.height - height; width: parent.width; height: Math.max(1, w.u * 0.006); color: w.dimColor }
        Item {                                     // slanted, with a stripe of the main colour
            visible: rd.back === "slant"; anchors.fill: parent; clip: true
            Rectangle { x: parent.height * 0.12; width: parent.width - parent.height * 0.24; height: parent.height; color: w.panel; transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.2, 0, rd.height * 0.1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) } }
            Rectangle { x: parent.height * 0.12; width: parent.height * 0.09; height: parent.height; color: w.accent; transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.2, 0, rd.height * 0.1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) } }
        }
        Item {
            id: box
            x: rd.pad; y: rd.back === "slant" ? 0 : rd.pad; width: parent.width - 2 * rd.pad; height: parent.height - 2 * y
            readonly property real lh: rd.stack ? (rd.lab || rd.ic ? height * 0.3 : 0) : height       // the name's line
            readonly property real is_: rd.ic ? (rd.stack ? lh * 0.95 : height * 0.62) : 0
            readonly property bool wide: w.cell === "wide"
            // the name: above (stack), left (row) or after the number (wide)
            readonly property real nameW: rd.stack ? Math.min(width - is_ * 1.3, nm.implicitWidth) : wide ? width * 0.26 : width * (rd.ic ? 0.36 : 0.44)
            readonly property real nx: !rd.stack ? 0 : w.across === Text.AlignLeft ? 0 : w.across === Text.AlignRight ? width - nameW - is_ * 1.3 : (width - (rd.lab ? nameW : 0) - is_ * (rd.lab ? 1.3 : 1)) / 2
            MenuIcon { visible: rd.ic && !box.wide; name: w.icons[rd.part] || ""; color: w.accent; width: box.is_; height: box.is_; x: box.nx; y: (box.lh - height) / 2; lineW: 1.7 }
            Text { font.family: Fonts.of(parent) || Qt.application.font.family;
                id: nm
                visible: rd.lab
                x: box.wide ? parent.width - width : box.nx + box.is_ * 1.3; width: box.nameW; height: box.wide ? parent.height * 0.4 : box.lh; y: box.wide ? parent.height * 0.12 : 0
                text: w.names[rd.part] || ""; color: w.dimText; font.pixelSize: Math.max(5, rd.stack ? box.lh * 0.78 : box.height * (box.wide ? 0.26 : 0.52)); fontSizeMode: Text.HorizontalFit; minimumPixelSize: 4; verticalAlignment: Text.AlignVCenter
            }
            Item {
                id: num
                x: rd.stack ? 0 : box.wide ? 0 : (rd.lab ? box.nameW + box.is_ * 1.3 : box.is_ * 1.4); y: rd.stack ? box.lh : 0
                width: rd.stack ? parent.width : box.wide ? parent.width * (rd.lab || w.g("units") ? 0.72 : 1) : parent.width - x; height: parent.height - y
                readonly property real uw: w.g("units") && !box.wide ? Math.min(width * 0.4, height * 0.62 * (0.25 + 0.36 * rd.v[1].length)) : 0
                KitText { id: fig; most: w.sizeOf(height); width: parent.width - parent.uw; height: parent.height; text: rd.v[0]; look: w.digits; ink: w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk; fill: rd.stack ? 0.86 : 0.8
                          side: rd.stack ? (w.across === Text.AlignHCenter ? Text.AlignRight : w.across) : !rd.lab && !box.wide ? Text.AlignLeft : Text.AlignRight
                          // centred: the number and its unit together
                          x: rd.stack && w.across === Text.AlignHCenter ? -(parent.width - parent.uw - used) / 2 : 0 }
                Text { font.family: Fonts.of(parent) || Qt.application.font.family; visible: parent.uw > 0; text: rd.v[1]; color: w.dimText; height: parent.height * 0.92
                       x: fig.side === Text.AlignLeft ? Math.min(fig.used + parent.height * 0.12, parent.width - parent.uw) : fig.x + fig.width + parent.height * 0.1
                       width: parent.uw; font.pixelSize: Math.max(5, parent.height * 0.4); fontSizeMode: Text.HorizontalFit; minimumPixelSize: 4; verticalAlignment: Text.AlignBottom }
            }
            Text { font.family: Fonts.of(parent) || Qt.application.font.family; visible: box.wide && w.g("units"); x: parent.width - width; width: parent.width * 0.26; y: parent.height * 0.52; height: parent.height * 0.36; text: rd.v[1]; color: w.dimText; font.pixelSize: Math.max(5, parent.height * 0.26); fontSizeMode: Text.HorizontalFit; minimumPixelSize: 4 }
        }
    }
    Reading { id: rDist; kw: w; part: "dist" }
    Reading { id: rTime; kw: w; part: "time" }
    Reading { id: rAvg; kw: w; part: "avg" }
    Reading { id: rTop; kw: w; part: "top" }
    Reading { id: rCons; kw: w; part: "cons" }
    Reading { id: rRange; kw: w; part: "range" }
    Reading { id: rTemp; kw: w; part: "temp" }
    KitPart { kw: w; part: "title"; KitText { anchors.fill: parent; text: "This trip"; look: "bold"; ink: w.dimText; side: Text.AlignLeft } }
    KitPart { kw: w; part: "reset"
              KeyButton { anchors.centerIn: parent; width: Math.min(parent.width, parent.height); height: width; cfg: w.cfg; icon: "reset"; name: "Start a new trip"; look: w.g("look"); ink: w.textColor; fill: w.dimColor; accent: w.accent; onPressed1: if (!w.inStudio) Trip.reset() } }
}
