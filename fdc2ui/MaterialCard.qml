// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Materials.js" as Mat

// A card made of a material (Materials.js): drawn once by the shader and kept, so a gauge moving on top of it costs nothing.
// mask: an item whose see-through part is the outside of the shape (a ShapeCard with alphaMask, or a cog)
Item {
    id: mc
    property Item mask: null
    property var fx: ({})                       // mat, mat_g, mat_b, mat_s, mat_edge, mat_sunk, rim, rim_w, fix, fix_n, fix_s, fix_in, seam, seam_in, drop, frame, lamp
    property color col: "#808080"
    property color rimCol: "#C9A25C"
    property color fixCol: "#B9BEC6"
    property color threadCol: Theme.accent
    property real turn: 0                       // degrees (cogs)
    property real sway: 0                       // the light moved by the car, degrees
    property bool band: false                   // only the rim, made of the material (see rimMade)
    property bool over: false                   // only the rim and screws: they lie over something else (CardLayers.js)
    property bool ink: false                    // laid over a drawing that has colours of its own (MadeInk.qml)
    property real inkCol: 0.5
    property bool lift: ink                     // a needle, a ring, a number: a dark picture is evened out so it can still be read
    readonly property var m: Mat.get(fx.mat || "") || Mat.list[0]
    readonly property real u: Math.max(8, Math.min(width, height))
    readonly property var rimDef: Mat.find(Mat.rims, fx.rim || "") || Mat.rims[0]
    readonly property bool hasRim: (fx.rim || "") !== "" || (fx.frame === true && !over)
    readonly property real rimPx: hasRim ? Math.max(2, u * Mat.num(fx, "rim_w", 0.07)) : 0
    readonly property real edgePx: ink ? Math.min(u * 0.05, u * 0.4 * Mat.num(fx, "mat_edge", 0.02)) : u * Mat.num(fx, "mat_edge", 0.02)
    readonly property real stitchPx: fx.seam === true ? Math.max(3, u * Mat.num(fx, "seam_in", 0.06)) : 0
    readonly property real dropK: Mat.num(fx, "drop", 0)
    readonly property real padPx: dropK > 0 ? Math.ceil(Math.max(6, Math.min(40, u * 0.12))) : 0
    readonly property real reachPx: Math.max(6, Math.min(u * 0.5, Math.max(rimPx * 1.4 + edgePx * 1.8 + 3, rimPx + stitchPx + 8)))
    readonly property real dpr: Screen.devicePixelRatio
    ShaderEffectSource { id: maskSrc; sourceItem: mc.mask; hideSource: true; visible: false; smooth: true; width: 1; height: 1 }
    ShaderEffect {
        id: field
        width: mc.width; height: mc.height; visible: false; blending: false
        property variant maskTex: maskSrc
        property real reach: mc.reachPx
        property size size: Qt.size(width, height)
        property real ink: mc.ink ? 1 : 0
        fragmentShader: "qrc:/shaders/edgefield.frag.qsb"
    }
    Image { id: own; visible: false; source: mc.m.own === true ? mc.fx.mat_url || Theme.pictures[mc.fx.mat_pic || ""] || "" : ""; sourceSize.width: 512; smooth: true; mipmap: true }
    // a texture set (made from a downloaded zip) has two more pictures beside its colour: bumps and roughness, metal and height
    readonly property bool hasSet: mc.m.own === true && (fx.mat_url ? /\/mat_[^/]*\/mat_[^/]*\.jpg$/.test("" + fx.mat_url) : Theme.pictures[(fx.mat_pic || "") + "__n"] !== undefined)
    function extra(k) { return !hasSet ? "" : fx.mat_url ? ("" + fx.mat_url).replace(/\.jpg$/, k + ".jpg") : Theme.pictures[fx.mat_pic + k] || "" }
    Image { id: ownN; visible: false; source: mc.extra("__n"); smooth: true; mipmap: true }
    Image { id: ownH; visible: false; source: mc.extra("__h"); smooth: true; mipmap: true }
    ShaderEffectSource { id: fieldSrc; sourceItem: field; hideSource: true; visible: false; smooth: true; width: 1; height: 1 }
    ShaderEffect {
        x: -mc.padPx; y: -mc.padPx; width: mc.width + 2 * mc.padPx; height: mc.height + 2 * mc.padPx
        layer.enabled: true; layer.smooth: true             // kept as drawn until something about it changes
        property variant fieldTex: fieldSrc
        property variant ownTex: mc.m.own === true && own.status === Image.Ready ? own : fieldSrc
        property variant normTex: maps > 0.5 ? ownN : fieldSrc
        property variant hgtTex: maps > 0.5 ? ownH : fieldSrc
        property variant inkTex: mc.ink ? maskSrc : fieldSrc
        property real ink: mc.ink ? 1 : 0
        property real inkCol: mc.inkCol
        property real lift: mc.lift ? 1 : 0
        property real band: mc.band ? mc.rimPx : 0
        property real over: mc.over ? 1 : 0
        property real maps: mc.hasSet && ownN.status === Image.Ready && ownH.status === Image.Ready ? 1 : 0
        property real reach: mc.reachPx
        property size size: Qt.size(mc.width, mc.height)
        property real pad: mc.padPx
        property real kind: mc.m.id
        property color col: mc.col
        property color rimCol: mc.rimCol
        property color fixCol: mc.fixCol
        property color threadCol: mc.threadCol
        property real rim: mc.band ? 0 : mc.rimPx
        property real rimKind: mc.rimDef.id
        property real edge: mc.band ? 0 : mc.edgePx
        property real sunk: mc.fx.mat_sunk === true ? 1 : 0
        // the pattern keeps its own scale on any card: big cards do not get giant threads
        property real grain: Math.max(2, Math.min(26, 5 + mc.u * 0.022) * mc.m.g * Mat.num(mc.fx, "mat_g", 1))
        property real shine: mc.m.s * Mat.num(mc.fx, "mat_s", 1)
        property real bump: mc.m.b * Mat.num(mc.fx, "mat_b", 1)
        property real shadow: mc.dropK
        property real lamp: (-125 + Mat.num(mc.fx, "lamp", 0) + mc.sway) * Math.PI / 180
        property real turn: mc.turn * Math.PI / 180
        property real fixKind: mc.rimMade && !mc.band ? 0 : (Mat.find(Mat.fixes, mc.fx.fix || "") || Mat.fixes[0]).id
        property real fixPlan: (Mat.find(Mat.plans, mc.fx.fix_n || "") || Mat.plans[0]).id
        property real fixSize: Math.max(2, mc.u * Mat.num(mc.fx, "fix_s", 0.025))
        property real fixIn: Math.max(2, mc.u * Mat.num(mc.fx, "fix_in", 0.06))
        property real stitch: mc.stitchPx
        property real hollow: mc.fx.frame === true && !mc.band ? 1 : 0
        property real unit: mc.u
        fragmentShader: "qrc:/shaders/material.frag.qsb"
    }
    // a rim made of a material (fx.rim_m): laid over the plain one, in the same shape, with the screws on top of it
    readonly property bool rimMade: hasRim && !!fx.rim_m && (fx.rim_m.mat || "") !== ""
    Loader { id: rimL; anchors.fill: parent; active: mc.rimMade && !mc.band; source: "MaterialCard.qml"
             onLoaded: { item.band = true; item.mask = Qt.binding(function () { return mc.mask }); item.turn = Qt.binding(function () { return mc.turn }); item.sway = Qt.binding(function () { return mc.sway })
                         item.col = Qt.binding(function () { return mc.rimCol }); item.rimCol = Qt.binding(function () { return mc.rimCol }); item.fixCol = Qt.binding(function () { return mc.fixCol })
                         item.fx = Qt.binding(function () { var r = mc.fx.rim_m || ({}), f = mc.fx
                             return { mat: r.mat, mat_pic: r.mat_pic, mat_url: r.mat_url, mat_g: r.mat_g, mat_b: r.mat_b, mat_s: r.mat_s, rim: f.rim, rim_w: f.rim_w, frame: f.frame, lamp: f.lamp, fix: f.fix, fix_n: f.fix_n, fix_s: f.fix_s, fix_in: f.fix_in } }) } }
}
