// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Materials.js" as Mat
import "Made.js" as Made

// One piece of an item, made of a material with a rim and screws (Made.js). It lies over the plain drawing of that piece and
// is only there when the item asks for it. Give it a mask (an item whose see-through part is outside the piece), or a radius.
Item {
    id: mo
    property var cfg: ({})
    property string piece: ""
    property Item mask: null
    property real radius: 0
    property color base: "#808080"              // the piece's plain colour
    property bool pressed: false
    property bool lit: false                    // a button that is on: washed with litCol
    property color litCol: Theme.accent
    property real room: 0                       // px it may reach outside (nothing here: the user lays it out)
    readonly property var o: Made.of(cfg, piece)
    readonly property bool on: o !== null && width > 3 && height > 3
    readonly property bool own: (cfg.palette || "") !== "" && cfg.cols !== undefined && cfg.cols !== null
    function col(k, d) { return own && cfg.cols[k] !== undefined ? cfg.cols[k] : d }
    readonly property var def: o ? Mat.get(o.mat || "") : null
    readonly property color colour: { var c = col("mo_" + piece, o && o.mat_col ? o.mat_col : def && Made.keeps.indexOf(piece) < 0 ? def.col : base); return lit ? Qt.tint(c, Qt.rgba(litCol.r, litCol.g, litCol.b, 0.62)) : Qt.lighter(c, 1.0) }
    readonly property color rimColour: col("mor_" + piece, Mat.rimCol(o))
    readonly property color fixColour: col("mof_" + piece, "#B9BEC6")
    // a frame made of a material is a ring of it; made of a rim it is that rim
    readonly property bool hollow: Made.hollow.indexOf(piece) >= 0
    readonly property bool ring: hollow && o !== null && (o.mat || "") !== ""
    readonly property var fx: {
        if (!o) return ({})
        var f = {}; for (var k in o) f[k] = o[k]
        if (f.drop === undefined) f.drop = piece === "needle" || piece === "ball" || piece === "hands" ? 0.7 : 0
        if (ring) { delete f.rim; delete f.frame } else if (hollow) f.frame = true
        if (pressed) f.mat_sunk = true
        return f
    }
    readonly property real rimIn: on && (o.rim || "") !== "" ? Mat.num(o, "rim_w", 0.07) : 0        // how much of it the rim takes, each side
    visible: on
    Rectangle { id: box; anchors.fill: parent; visible: mo.on && mo.mask === null && !flat.visible; radius: Math.min(mo.radius, width / 2, height / 2); color: mo.ring ? "transparent" : "#FFFFFF"
                border.color: "#FFFFFF"; border.width: mo.ring ? Math.max(2, Math.min(width, height) * Mat.num(mo.o, "rim_w", 0.07)) : 0 }
    Loader {
        anchors.fill: parent; active: mo.on && Config.shaderMask
        sourceComponent: MaterialCard { lift: Made.keeps.indexOf(mo.piece) >= 0; mask: mo.mask !== null ? mo.mask : box; fx: mo.fx; col: mo.colour; rimCol: mo.rimColour; fixCol: mo.fixColour }
    }
    // a graphics driver without shaders: the same colours, lit from above
    Rectangle {
        id: flat
        anchors.fill: parent; visible: mo.on && !Config.shaderMask && mo.mask === null; radius: Math.min(mo.radius, width / 2, height / 2)
        gradient: Gradient { GradientStop { position: 0; color: mo.hollow ? "transparent" : Qt.lighter(mo.colour, 1.35) } GradientStop { position: 1; color: mo.hollow ? "transparent" : Qt.darker(mo.colour, 1.35) } }
        border.color: mo.ring ? mo.colour : mo.o && (mo.o.rim || "") !== "" ? mo.rimColour : "transparent"; border.width: Math.max(1, Math.min(width, height) * Mat.num(mo.o || ({}), "rim_w", 0.07))
    }
}
