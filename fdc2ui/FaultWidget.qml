// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts

// Fault codes: the engine light's stored codes and what each means, in nine styles (PartKit.js "dtc"). Vehicle.dtcs is read by
// the OBD adapter. Clearing turns the engine light off, so it always asks first.
KitWidget {
    id: w
    kind: "dtc"
    readonly property bool live: !inStudio && Vehicle.avail.dtc === true && typeof Obd !== "undefined" && Obd.connected
    readonly property var codes: {
        var c = Vehicle.dtcs || []
        return inStudio && c.length === 0 && !Trip.showEmpty ? [{ code: "P0171", text: "System too lean, bank 1" }, { code: "P0420", text: "Catalyst efficiency low, bank 1" }, { code: "P0301", text: "Cylinder 1 misfire" }] : c
    }
    readonly property int n: codes.length
    readonly property bool known: inStudio || live || n > 0
    readonly property bool away: g("quiet") && !inStudio && n === 0
    property bool asking: false
    opacity: away ? 0 : 1
    function ask() { if (live && n > 0) { asking = true; back.restart() } }
    Timer { id: back; interval: 8000; onTriggered: w.asking = false }
    MouseArea {
        anchors.fill: parent; enabled: w.live && w.g("hold") && !w.asking && !w.away; pressAndHoldInterval: 2000
        onClicked: Obd.readCodes()
        onPressAndHold: w.ask()
    }
    KitPart {                                      // a hand-held code reader
        id: frame
        kw: w; part: "frame"
        Rectangle { anchors.fill: parent; radius: Math.min(width, height) * 0.12; gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(w.panel, 1.9) } GradientStop { position: 1; color: Qt.lighter(w.panel, 1.2) } }
                    border.color: Qt.lighter(w.panel, 2.6); border.width: Math.max(1, width * 0.01) }
        MadeOf { cfg: w.cfg; piece: "reader"; anchors.fill: parent; radius: Math.min(width, height) * 0.12; base: Qt.lighter(w.panel, 1.5) }
        Rectangle { x: parent.width * 0.1; y: parent.height * 0.085; width: parent.width * 0.8; height: parent.height * 0.49; radius: width * 0.03; color: "#0C1512"; border.color: Qt.darker(w.panel, 1.6); border.width: Math.max(1, width * 0.02) }
        Repeater { model: 3; Rectangle { required property int index; x: parent.width * (0.42 + index * 0.06); y: parent.height * 0.615; width: parent.width * 0.035; height: width; radius: width / 2; color: index === 0 && w.n > 0 ? w.redZone : index === 2 && w.n === 0 ? "#46C28A" : w.dimColor } }
        Rectangle { x: parent.width * 0.36; y: parent.height * 0.93; width: parent.width * 0.28; height: parent.height * 0.02; radius: height / 2; color: Qt.darker(w.panel, 1.3) }
    }
    KitPart {
        kw: w; part: "icon"
        readonly property real s: Math.min(width, height)
        readonly property bool ok: w.n === 0 && w.known && w.g("okicon")
        MenuIcon { anchors.centerIn: parent; width: parent.s; height: width; name: parent.ok ? "check" : "enginel"; lineW: parent.ok ? 2.4 : 1.6; color: w.n > 0 ? w.redZone : parent.ok ? "#46C28A" : w.dimText }
    }
    KitPart { kw: w; part: "count"; KitText { anchors.fill: parent; text: w.known ? "" + w.n : "-"; look: w.digits; ink: w.n > 0 ? w.redZone : w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk } }
    KitPart { kw: w; part: "head"
              KitText { anchors.fill: parent; look: "bold"; side: w.across; ink: w.n > 0 ? w.redZone : w.dialText
                        text: !w.known ? "Not connected" : w.has("count") ? (w.n === 1 ? "Fault code" : "Fault codes") : w.n === 0 ? "No fault codes" : w.n + (w.n === 1 ? " fault code" : " fault codes") } }
    KitPart {
        id: list
        kw: w; part: "list"
        visible: on && !w.asking
        clip: true
        readonly property int fits: Math.round(Number(w.g("rows")))
        readonly property bool more: w.n > fits
        readonly property int shown: Math.min(w.n, more ? Math.max(1, fits - (fits > 1 ? 1 : 0)) : fits)
        readonly property real rh: height / fits
        readonly property bool mean: w.g("meaning")
        readonly property string rb: w.g("rowback")
        Repeater {
            model: list.shown
            Item {
                id: cr
                required property int index
                readonly property var c: w.codes[index] || ({ code: "", text: "" })
                y: index * list.rh; width: list.width; height: list.rh
                Rectangle { visible: list.rb === "tile" || (list.rb === "stripe" && cr.index % 2 === 0); anchors.fill: parent; anchors.bottomMargin: list.rb === "tile" ? parent.height * 0.1 : 0; radius: height * 0.18; color: w.fade(w.dimColor, 0.6) }
                KitText { x: list.rb !== "none" ? parent.width * 0.025 : 0; width: list.mean ? parent.width * 0.24 : parent.width - 2 * x; height: parent.height; text: cr.c.code; look: w.digits; back: w.dimColor; ink: w.accent; ghost: w.unlit; glow: w.glowK; glowInk: w.glowInk; side: list.mean ? Text.AlignLeft : w.across; fill: 0.66 }
                Text { font.family: Fonts.of(parent) || Qt.application.font.family; visible: list.mean; x: parent.width * 0.3; width: parent.width * 0.69; height: parent.height; text: cr.c.text; color: w.dimText; wrapMode: Text.WordWrap; elide: Text.ElideRight; maximumLineCount: 2
                       font.pixelSize: Math.max(6, Math.min(parent.height * 0.46, width * 0.075)); fontSizeMode: Text.Fit; minimumPixelSize: Math.max(5, Math.round(parent.height * 0.26)); verticalAlignment: Text.AlignVCenter }
            }
        }
        KitText { visible: list.more && list.fits > 1; y: list.shown * list.rh; width: parent.width; height: list.rh; text: "and " + (w.n - list.shown) + " more"; ink: w.dimText; side: list.mean ? Text.AlignLeft : w.across; fill: 0.5 }
        KitText { visible: w.n === 0; anchors.centerIn: parent; width: parent.width; height: Math.min(parent.height, list.rh); text: w.known ? "All clear" : "Connect the OBD adapter"; ink: w.dimText; fill: 0.6; side: w.across }
    }
    KitPart { kw: w; part: "hint"; visible: on && !w.asking && w.known; KitText { anchors.fill: parent; text: w.n > 0 && w.g("hold") ? "Tap to read again, hold to clear" : w.g("hold") ? "Tap to read again" : ""; ink: w.dimText; side: w.across } }
    component Key: KitPart {
        id: ky
        property string icon: ""
        property string name: ""
        signal hit()
        KeyButton { anchors.centerIn: parent; readonly property bool wide: parent.width > parent.height * 2
                    width: wide ? parent.width : Math.min(parent.width, parent.height * 1.6); height: wide ? parent.height : Math.min(parent.height, width); cfg: w.cfg; corner: 0.5; icon: wide ? "" : ky.icon; label: wide ? ky.name : ""; name: ky.name
                    look: w.g("look"); ink: w.textColor; fill: w.dimColor; accent: w.accent; onPressed1: ky.hit() }
    }
    Key { kw: w; part: "read"; icon: "reset"; name: "Read again"; opacity: w.inStudio || w.live ? 1 : 0.4; onHit: if (w.live) Obd.readCodes() }
    Key { kw: w; part: "clear"; icon: "trash"; name: "Clear"; opacity: w.inStudio || (w.live && w.n > 0) ? 1 : 0.4; onHit: w.ask() }
    Rectangle {                                    // are you sure
        visible: w.asking
        anchors.fill: parent; radius: w.cornerPx; color: w.panel
        KitText { x: parent.width * 0.05; y: parent.height * 0.1; width: parent.width * 0.9; height: parent.height * 0.3; text: "Clear the codes? The engine light goes off."; ink: w.dialText; look: "bold"; fill: 0.6 }
        KeyButton { x: parent.width * 0.05; y: parent.height * 0.5; width: parent.width * 0.43; height: parent.height * 0.36; corner: 0.4; look: "outline"; label: "Clear"; name: "Clear the codes"; ink: w.redZone; accent: w.redZone; onPressed1: { w.asking = false; Obd.clearCodes() } }
        KeyButton { x: parent.width * 0.52; y: parent.height * 0.5; width: parent.width * 0.43; height: parent.height * 0.36; corner: 0.4; look: "fill"; label: "Keep them"; name: "Keep the codes"; ink: w.textColor; fill: w.dimColor; accent: w.accent; onPressed1: w.asking = false }
    }
}
