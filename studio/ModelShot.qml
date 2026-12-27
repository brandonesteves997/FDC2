// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick3D
import FDC2
import FDC2Car3D
import "UiStyle.js" as S

// One model standing still, for its picture in the Model editor's list. what: ModelEd.atRest()
View3D {
    id: v
    property var what: null
    readonly property var info: what ? what.info : ({})
    readonly property var lo: what ? what.lo : [0, 0, 0]
    readonly property var hi: what ? what.hi : [1, 1, 1]
    readonly property var named: ({ paint: "solidPaint", roof: "solidRoof", wheels: "solidWheels", rims: "solidWheels", tyres: "solidTyres", brakes: "solidBrakes", glass: "solidGlass", interior: "solidInterior", seats: "solidSeats", trim: "solidTrim", chrome: "solidChrome", exhaust: "solidExhaust", mirror: "solidMirrors" })
    function colourOf(m) { return (info.colours || {})[m] || (named[m] ? "" + Theme[named[m]] : /light|lamp/.test(m) ? "#FFF4D6" : "#8a8f99") }
    function num(k, m, d) { var o = (info[k] || {})[m]; return o === undefined ? d : Number(o) }
    environment: SceneEnvironment { backgroundMode: SceneEnvironment.Color; clearColor: S.bg; antialiasingMode: SceneEnvironment.MSAA }
    camera: cam
    Node { position: Qt.vector3d((v.lo[0] + v.hi[0]) / 2, (v.lo[1] + v.hi[1]) / 2, (v.lo[2] + v.hi[2]) / 2); eulerRotation: Qt.vector3d(-14, 32, 0)
        PerspectiveCamera { id: cam; readonly property real d: Math.max(0.1, Math.hypot(v.hi[0] - v.lo[0], v.hi[1] - v.lo[1], v.hi[2] - v.lo[2])); z: d * 1.75; fieldOfView: 32; clipNear: d * 0.05; clipFar: d * 6 }
        DirectionalLight { eulerRotation: Qt.vector3d(-25, 25, 0); brightness: 0.8; ambientColor: Qt.rgba(0.32, 0.34, 0.38, 1) } }
    DirectionalLight { eulerRotation: Qt.vector3d(-50, -30, 0); brightness: 0.9 }
    Repeater3D { model: v.what ? v.what.bins : []
        delegate: Component { Model { id: m; required property var modelData; readonly property var mp: (v.info.maps || {})[modelData.mat] || null
            position: Qt.vector3d(modelData.at[0], modelData.at[1], modelData.at[2]); geometry: CarMesh { part: m.modelData.file; style: 0 }
            Texture { id: t; source: m.mp ? "file:///" + (v.what.dir + "/" + m.mp.file).replace(/^\//, "") : ""; tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat }
            materials: PrincipledMaterial { baseColor: v.colourOf(m.modelData.mat); baseColorMap: m.mp ? t : null; metalness: v.num("metal", m.modelData.mat, 0.1); roughness: v.num("rough", m.modelData.mat, 0.5); cullMode: Material.NoCulling
                opacity: v.num("alpha", m.modelData.mat, m.modelData.mat === "glass" ? 0.35 : 1); alphaMode: opacity < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Default; emissiveFactor: { var g = v.num("glow", m.modelData.mat, 0); return Qt.vector3d(baseColor.r * g, baseColor.g * g, baseColor.b * g) } } } } }
}
