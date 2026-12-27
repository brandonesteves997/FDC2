// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// The Reverse camera in seven styles (PartKit.js "camera"): its shape, frame and guide lines, with a heading, the speed and
// the way the wheels point beside it.
KitWidget {
    id: w
    kind: "camera"
    readonly property string frame: g("frame")
    readonly property string shape: g("shape")
    readonly property bool bendOn: g("bend")
    onBendOnChanged: actOut("bend")
    KitPart {
        id: view
        kw: w; part: "view"
        readonly property real d: Math.min(width, height)
        readonly property real fw: w.shape === "round" ? d : width
        readonly property real fh: w.shape === "round" ? d : height
        readonly property real rad: w.shape === "round" ? d / 2 : w.shape === "mirror" ? height * 0.36 : Math.min(width, height) * 0.5 * Number(w.g("corner"))
        readonly property real rim: w.frame === "bezel" ? d * 0.045 : w.frame === "ring" ? d * 0.02 : 0
        readonly property real foot: w.frame === "bezel" ? d * 0.07 : 0
        Rectangle { visible: w.frame === "bezel"; anchors.fill: parent; radius: view.rad + view.rim; gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(w.panel, 1.7) } GradientStop { position: 1; color: Qt.lighter(w.panel, 1.15) } } border.color: Qt.lighter(w.panel, 2.4); border.width: Math.max(1, view.d * 0.005) }
        Item {
            id: pic
            x: (view.width - view.fw) / 2 + view.rim; y: (view.height - view.fh) / 2 + view.rim; width: view.fw - 2 * view.rim; height: view.fh - 2 * view.rim - view.foot
            CameraView { id: cam; acting: w.acting === "bend"; anchors.fill: parent; words: false; guides: w.g("guides"); bend: w.g("bend"); bumper: w.g("bumper"); flip: w.g("flip") }
            layer.enabled: Config.shaderMask && view.rad > 1
            layer.effect: ShaderEffect { property variant maskTex: maskSrc; property variant vigTex: maskSrc; fragmentShader: "qrc:/shaders/shapemask.frag.qsb" }
            Text { visible: !cam.live; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.82; text: "Test view, no camera connected"; color: "#8FA9B8"; font.pixelSize: Math.max(6, Math.min(parent.height * 0.05, parent.width * 0.04)) }
        }
        Item { id: maskBox; width: pic.width; height: pic.height; visible: Config.shaderMask && view.rad > 1; Rectangle { anchors.fill: parent; radius: Math.max(0, view.rad - view.rim); color: "white" } }
        ShaderEffectSource { id: maskSrc; sourceItem: maskBox; hideSource: true; visible: false; live: true }
        MadeOf { cfg: w.cfg; piece: "frame"; x: pic.x - view.rim; y: pic.y - view.rim; width: w.frame === "bezel" ? view.width : view.fw; height: w.frame === "bezel" ? view.height : view.fh; radius: view.rad + (w.frame === "bezel" ? view.rim : 0); base: w.panel; z: 2; enabled: false }
        Rectangle { visible: w.frame === "ring"; x: pic.x - view.rim; y: pic.y - view.rim; width: view.fw; height: view.fh; radius: view.rad; color: "transparent"; border.color: w.accent; border.width: view.rim }
        Repeater {                                 // corner marks
            model: w.frame === "corners" ? 4 : 0
            Item { required property int index
                   readonly property real l: view.d * 0.13
                   readonly property real t: Math.max(2, view.d * 0.012)
                   width: l; height: l; x: index % 2 ? view.width - l : 0; y: index > 1 ? view.height - l : 0
                   Rectangle { width: parent.l; height: parent.t; y: parent.index > 1 ? parent.l - parent.t : 0; color: w.accent }
                   Rectangle { width: parent.t; height: parent.l; x: parent.index % 2 ? parent.l - parent.t : 0; color: w.accent } }
        }
    }
    KitPart { kw: w; part: "title"; KitText { anchors.fill: parent; text: "Rear view"; look: "bold"; ink: w.dimText; side: w.across } }
    KitPart { kw: w; part: "speed"; KitText { anchors.fill: parent; look: "bold"; ink: w.dialText; text: Math.round(Vehicle.canStale ? 0 : Vehicle.speedMph * (Config.speedUnit === "kmh" ? 1.609344 : 1)) + (Config.speedUnit === "kmh" ? " km/h" : " mph") } }
    KitPart {                                      // the car from above, its front wheels turned as the steering is
        kw: w; part: "steer"
        Item {
            anchors.centerIn: parent; height: Math.min(parent.height, parent.width * 1.9); width: height / 1.9
            Rectangle { x: parent.width * 0.18; width: parent.width * 0.64; height: parent.height; radius: width * 0.32; color: "transparent"; border.color: w.dimText; border.width: Math.max(1.5, parent.width * 0.03) }
            Rectangle { x: parent.width * 0.28; y: parent.height * 0.34; width: parent.width * 0.44; height: parent.height * 0.32; radius: width * 0.2; color: w.fade(w.dimText, 0.25) }
            Repeater { model: 4; Rectangle { required property int index
                width: parent.width * 0.13; height: parent.height * 0.19; radius: width * 0.3; x: parent.width * (index % 2 ? 0.8 : 0.07); y: parent.height * (index < 2 ? 0.12 : 0.68); color: index < 2 ? w.accent : w.dimText
                rotation: index < 2 ? Math.max(-32, Math.min(32, Vehicle.steer / 14)) : 0 } }
        }
    }
}
