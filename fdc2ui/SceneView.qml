// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Scenes.js" as Scenes

// A moving scene (item type "scene"): drawn live, and it moves with the car.
// cluster: { sc: which, sc_by: "speed" | "revs" | "steady", sc_rate, sc_rain, sc_x, sc_y, sc_zoom, sc_turn }
Item {
    id: v
    property var cfg: ({})
    property color colA: "#5B3BD6"
    property color colB: "#FF4FA3"
    property color colC: "#28E0FF"
    property real speed: 0          // mph
    property real revs: 0           // 0..1
    property real steer: 0          // -1..1
    property bool still: false
    property bool hidden: false     // everything that shows it is covered (WidgetHost.qml)
    property real fps: 30
    property real detail: 0.62      // share of the item's pixels each way; finds its own level below
    readonly property var cl: cfg.cluster || ({})
    readonly property var s: Scenes.get(cl.sc || "city")
    function num(k, d) { var x = Number(cl[k]); return cl[k] !== undefined && cl[k] !== "" && isFinite(x) ? x : d }
    readonly property string by: cl.sc_by || "speed"
    readonly property real want: (by === "steady" ? 14 : by === "revs" ? 4 + revs * 46 : 5 + speed * 0.62) * num("sc_rate", 1)
    property real pace: want
    property real way: 0
    property real time: 0
    property real bend: 0
    property real held: 0
    property real slow: 0
    OnBeat {
        running: !v.still && !v.hidden && v.visible && v.width > 4
        onTick: (dt) => {
            v.held += dt
            // a slow graphics driver: draw it smaller instead of slowing everything down
            v.slow = v.slow * 0.94 + dt * 0.06
            if (v.slow > 0.06 && v.detail > 0.24) { v.detail = Math.max(0.24, v.detail * 0.86); v.slow = 0.03 }
            if (v.held < 0.9 / v.fps) return
            var h = v.held; v.held = 0
            v.pace += (v.want - v.pace) * Math.min(1, h * 1.6); v.bend += ((v.cl.sc_turn === false ? 0 : v.steer) - v.bend) * Math.min(1, h * 2)
            v.way = (v.way + v.pace * h) % 100000; v.time = (v.time + h) % 3600
        }
    }
    Loader { anchors.fill: parent; active: v.own; sourceComponent: OwnScene { scene: v.cl.sc_own; way: v.way; time: v.time; bend: v.bend } }
    readonly property bool own: v.cl.sc === "own" && v.cl.sc_own !== undefined
    ShaderEffect {
        anchors.fill: parent; visible: !v.own
        blending: false
        layer.enabled: true; layer.smooth: true
        layer.textureSize: Qt.size(Math.max(8, Math.round(width * v.detail)), Math.max(8, Math.round(height * v.detail)))
        property real way: v.way
        property real time: v.time
        property real pace: v.pace
        property real rain: v.num("sc_rain", 0)
        property real bend: v.bend
        property point eye: Qt.point(0.5 + v.num("sc_x", 0), v.s.eye + v.num("sc_y", 0))
        property real zoom: v.num("sc_zoom", 1)
        property real aspect: v.height > 0 ? v.width / v.height : 1.6
        property color colA: v.colA
        property color colB: v.colB
        property color colC: v.colC
        fragmentShader: "qrc:/shaders/scene_" + v.s.k + ".frag.qsb"
    }
}
