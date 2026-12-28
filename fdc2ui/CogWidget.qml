// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Cogs.js" as Cogs
import "Materials.js" as Mat

// A cog wheel, turning with the engine or the road. cluster: { cg_style, cg_teeth, cg_arms, cg_mat, cg_g, cg_b, cg_s, cg_drop,
// cg_edge, cg_by: revs | speed | steady | still, cg_rate, cg_ccw, cg_phase, cg_hub: "" | cap | jewel, cg_spring }
Item {
    id: w
    property var cfg: ({})
    readonly property var cl: cfg.cluster || ({})
    readonly property var d: Cogs.get(cl.cg_style || "spoke")
    readonly property string mat: cl.cg_mat || "spun"
    readonly property bool own: cl.cg_style === "own"
    function num(k, x) { return Mat.num(cl, k, x) }
    function pc(k, x) { return (cfg.palette || "") !== "" && cfg.cols && cfg.cols[k] !== undefined ? cfg.cols[k] : x }
    readonly property color metal: pc("cogMetal", cl.cg_col ? cl.cg_col : Mat.get(mat) ? Mat.get(mat).col : "#A7ADB6")
    readonly property color hubCol: pc("cogHub", cl.cg_hub === "jewel" ? "#D3123A" : "#C9A25C")
    readonly property int teeth: d.teeth > 0 ? Math.round(num("cg_teeth", d.teeth)) : 0
    readonly property int arms: d.arms > 0 ? Math.round(num("cg_arms", d.arms)) : 0
    readonly property string by: cl.cg_by || "revs"
    readonly property bool still: cfg.id === "tile" || Config.reduceMotion || by === "still"
    // turns a second; the more teeth, the slower, so two cogs whose teeth are the same size run together
    readonly property real want: (by === "steady" ? 0.12 : by === "speed" ? 0.02 + Vehicle.speedMph * 0.008 : 0.02 + Vehicle.rpm / 1000 * 0.11) * num("cg_rate", 1) * (d.teeth > 0 ? 30 / Math.max(4, teeth) : 1) * (cl.cg_ccw === true ? -1 : 1)
    property real pace: want
    property real at: 0
    property real beat: 0
    OnBeat {
        running: !w.still && w.visible
        onTick: (dt) => { var h = Math.min(0.1, dt)
                       w.pace += (w.want - w.pace) * Math.min(1, h * 4)
                       if (w.d.swing) w.beat = (w.beat + h * (1.2 + Math.abs(w.pace) * 1.6)) % 1000; else w.at = (w.at + w.pace * h) % 1 }
    }
    readonly property real angle: num("cg_phase", 0) + (d.swing ? 125 * Math.sin(beat * Math.PI * 2) : at * 360)
    // On a phone or head unit the cog is drawn once and turned as a picture: drawing its metal anew for every step is far too much for a
    // head unit's graphics chip, and everything else on the screen stutters with it. The shadow stays where it is (a picture of its own).
    readonly property bool once: (Vehicle.easy || Qt.platform.os === "android") && !still
    readonly property real drawnAt: once ? num("cg_phase", 0) : angle
    readonly property real size: Math.min(width, height)
    Item {
        anchors.centerIn: parent; width: w.size; height: width
        Image {                                  // your own shape (the cogs folder): a picture, see-through round it
            id: ownShp
            anchors.fill: parent; source: w.own ? w.cl.cg_url || Theme.pictures[w.cl.cg_pic || ""] || "" : ""; sourceSize: Qt.size(Math.max(8, Math.round(width)), Math.max(8, Math.round(width))); fillMode: Image.PreserveAspectFit; smooth: true
            visible: w.own; rotation: Config.materials ? 0 : w.angle
        }
        Canvas {
            id: shp
            anchors.fill: parent; visible: !Config.materials && !w.own
            rotation: Config.materials ? 0 : w.angle
            readonly property string key: [w.d.k, w.teeth, w.arms, width, Config.materials].join("|")
            onKeyChanged: requestPaint()
            onPaint: { var c = getContext("2d"); c.reset(); if (width < 6) return; c.translate(width / 2, height / 2); Cogs.draw(c, w.d.k, width / 2 - 1, w.teeth, w.arms)
                       if (!Config.materials) { c.globalCompositeOperation = "source-in"; var g = c.createLinearGradient(-width / 2, -width / 2, width / 2, width / 2); g.addColorStop(0, "" + Qt.lighter(w.metal, 1.5)); g.addColorStop(0.5, "" + w.metal); g.addColorStop(1, "" + Qt.darker(w.metal, 1.9)); c.fillStyle = g; c.fillRect(-width / 2, -width / 2, width, width) } }
        }
        Item {                                   // the shadow of a cog that is turned as a picture
            anchors.fill: parent; visible: w.once && Config.materials && !w.own && opacity > 0
            opacity: Math.min(1, w.num("cg_drop", 1)) * 0.34
            Canvas {
                readonly property real off: w.size * 0.03
                anchors.fill: parent; anchors.leftMargin: off * 0.7; anchors.rightMargin: -off * 0.7; anchors.topMargin: off; anchors.bottomMargin: -off
                rotation: w.angle
                readonly property string key: w.once ? shp.key : ""
                onKeyChanged: requestPaint()
                onPaint: { var c = getContext("2d"); c.reset(); if (width < 6 || !w.once) return; c.translate(width / 2, height / 2); c.scale(1.015, 1.015); Cogs.draw(c, w.d.k, width / 2 - 2, w.teeth, w.arms)
                           c.globalCompositeOperation = "source-in"; c.fillStyle = "#000000"; c.fillRect(-width / 2, -height / 2, width, height) }
            }
        }
        Loader { anchors.fill: parent; active: Config.materials
                 sourceComponent: MaterialCard { rotation: w.angle - w.drawnAt; mask: w.own ? ownShp : shp; col: w.metal; turn: w.drawnAt
                                                 fx: ({ mat: w.mat, mat_pic: w.cl.cg_mpic || "", mat_url: w.cl.cg_murl || "", mat_g: w.num("cg_g", 1), mat_b: w.num("cg_b", 1), mat_s: w.num("cg_s", 1), mat_edge: w.num("cg_edge", 0.03), drop: w.once && !w.own ? 0 : w.num("cg_drop", 1), lamp: w.num("cg_lamp", 0) }) } }
        Canvas {                                 // the hairspring of a balance wheel
            anchors.centerIn: parent; width: parent.width * 0.62; height: width; visible: w.d.swing === true && w.cl.cg_spring !== false
            readonly property real breathe: 1 + 0.10 * Math.sin(w.beat * Math.PI * 2)
            scale: breathe; onWidthChanged: requestPaint(); readonly property color ink: w.hubCol; onInkChanged: requestPaint()
            onPaint: { var c = getContext("2d"); c.reset(); if (width < 6) return; c.translate(width / 2, width / 2); c.strokeStyle = "" + Qt.lighter(ink, 1.15); c.lineWidth = Math.max(1, width * 0.011); c.beginPath()
                       for (var i = 0; i <= 420; ++i) { var a = i / 420 * Math.PI * 13, r = width * (0.09 + 0.39 * i / 420); c.lineTo(Math.cos(a) * r, Math.sin(a) * r) } c.stroke() }
        }
        Canvas {                                 // the middle: a cap, or a ruby in a gold cup
            anchors.centerIn: parent; width: parent.width * (w.cl.cg_hub === "jewel" ? 0.17 : 0.2); height: width; visible: (w.cl.cg_hub || "") !== ""
            readonly property string key: "" + w.hubCol + w.cl.cg_hub + width; onKeyChanged: requestPaint()
            onPaint: { var c = getContext("2d"); c.reset(); var r = width / 2; if (r < 2) return
                       function ball(x, k, col) { var g = c.createRadialGradient(r * 0.72, r * 0.62, r * 0.04, r, r, x); g.addColorStop(0, "#FFFFFF"); g.addColorStop(0.28, "" + Qt.lighter(col, 1.35)); g.addColorStop(0.72, "" + col); g.addColorStop(1, "" + Qt.darker(col, 2.6)); c.fillStyle = g; c.beginPath(); c.arc(r, r, x * k, 0, Math.PI * 2); c.fill() }
                       if (w.cl.cg_hub === "jewel") { ball(r, 0.98, Qt.color("#D9B061")); ball(r * 0.68, 1, w.hubCol); c.fillStyle = "rgba(0,0,0,0.55)"; c.beginPath(); c.arc(r, r, r * 0.16, 0, Math.PI * 2); c.fill() } else ball(r, 0.98, w.hubCol) }
        }
    }
}
