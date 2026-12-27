// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick3D
import FDC2
import FDC2Car3D
import "UiStyle.js" as S
import "ModelActions.js" as A
import "qrc:/FDC2/ZcBehaviour.js" as Behaviour

// The Model editor's 3D view: the model as it will move, turned with the mouse. Everything about the model comes from st (ModelEd.state)
// and meshes (its drawn parts); test holds the pretend car's values.
View3D {
    id: v
    property var st: ({})
    property var meshes: []
    property var test: ({ speed: 0, rpm: 800 })
    property int sel: -1                       // the part in hand
    property int over: -1                      // the part under the mouse
    property var picked: []                    // pieces picked for a new part
    property string pickedFile: ""
    property bool showDot: true                // where the part in hand turns
    property bool running: true
    property var cutPlane: null                // { axis, at }
    property real yaw: 32
    property real pitch: 14
    property real far: 6
    property vector3d look: Qt.vector3d(0, 0.8, 0)
    property var frames: []
    property var whole: null
    property var memory: ({})
    property var ran: ({})                     // how long each value has been at full
    readonly property var parts: (st && st.parts) || []
    readonly property bool jointed: ModelEd.kind === "model"

    camera: cam
    environment: SceneEnvironment { backgroundMode: SceneEnvironment.Color; clearColor: S.canvas; antialiasingMode: SceneEnvironment.MSAA; antialiasingQuality: SceneEnvironment.High }
    Node { position: v.look; eulerRotation: Qt.vector3d(-v.pitch, v.yaw, 0)
        PerspectiveCamera { id: cam; z: v.far; fieldOfView: 32; clipNear: Math.max(0.01, v.far * 0.02); clipFar: v.far * 12 + 40 }
        DirectionalLight { eulerRotation: Qt.vector3d(-25, 25, 0); brightness: 0.75; ambientColor: Qt.rgba(0.30, 0.32, 0.36, 1) } }
    DirectionalLight { eulerRotation: Qt.vector3d(-50, -30, 0); brightness: 0.9 }
    // the ground: a metre grid, with an arrow for the way it drives
    Node {
        Model { source: "#Rectangle"; eulerRotation.x: -90; y: -0.004; scale: Qt.vector3d(0.12, 0.12, 0.12); pickable: false
                materials: DefaultMaterial { lighting: DefaultMaterial.NoLighting; diffuseColor: "#10151C"; cullMode: Material.NoCulling } }
        Repeater3D { model: 13; Model { required property int index; source: "#Cube"; position: Qt.vector3d(index - 6, 0, 0); scale: Qt.vector3d(0.00012, 0.00004, 0.12); materials: lineMat } }
        Repeater3D { model: 13; Model { required property int index; source: "#Cube"; position: Qt.vector3d(0, 0, index - 6); scale: Qt.vector3d(0.12, 0.00004, 0.00012); materials: lineMat } }
        Model { source: "#Cone"; position: Qt.vector3d(0, 0.01, 4.6); eulerRotation.x: 90; scale: Qt.vector3d(0.003, 0.004, 0.0003); materials: DefaultMaterial { lighting: DefaultMaterial.NoLighting; diffuseColor: S.accent } }
    }
    DefaultMaterial { id: lineMat; lighting: DefaultMaterial.NoLighting; diffuseColor: "#26303D" }

    // ---- the pretend car
    function raw(n) { var x = Number(v.test[n]); return isNaN(x) ? (n === "coolant" ? 88 : n === "oil" ? 95 : n === "fuel" ? 62 : 0) : x }
    function value(n, r) { return A.level(raw(n), n, r || null) }
    property var wants: ({})
    function turns(n, r) { var k = n + "|" + (r ? r.from + "|" + r.to : ""); if (!v.wants[k]) v.wants[k] = { n: n, r: r || null }; return v.ran[k] || 0 }
    property real last: 0
    function tick() {
        if (!v.st || !v.st.parts) { v.frames = []; return }
        var now = Date.now(), dt = Math.min(0.1, v.last ? (now - v.last) / 1000 : 0.033); v.last = now
        for (var k in v.wants) v.ran[k] = ((v.ran[k] || 0) + dt * v.value(v.wants[k].n, v.wants[k].r)) % 100000
        // the joints: every part but the body, the roof and the wheels
        var js = v.parts.filter(function (p) { return p.role === "part" }), spec = { parts: js.map(function (p) { return Object.assign({}, p, { parent: v.jointed ? p.parent : "" }) }), states: v.st.states || [], rules: v.st.rules || [], centre: v.st.centre || [0, 1, 0], whole: v.st.whole }
        var fr = Behaviour.step(spec, v.memory, v.raw("speed"), v.value, dt, v.turns), out = [], j = 0
        v.whole = v.memory.whole || null
        for (var i = 0; i < v.parts.length; ++i) {
            var p = v.parts[i]
            if (p.role === "part") { var f = fr[j++]; out.push({ p: f.p, q: f.q, s: f.size, shown: f.visible, glow: f.glow, tint: f.tint, tintCol: f.tintCol, spine: f.spine || [] }) }
            else if (p.role === "wheel") {
                var st = p.wheel[0] === "f" ? -v.raw("steer") * 28 : 0
                out.push({ p: p.pivot, q: Behaviour.mul(Behaviour.axis(1, st), Behaviour.axis(0, (v.turns("speed", null) * 3.47 % 1) * 360)), s: [1, 1, 1], shown: true, glow: -1, tint: -1, tintCol: "", spine: [] })
            } else out.push({ p: p.role === "roof" ? [0, -0.6 * v.raw("roof"), -0.8 * v.raw("roof")] : [0, 0, 0], q: [1, 0, 0, 0], s: [1, 1, 1], shown: p.role !== "roof" || v.raw("roof") < 0.95, glow: -1, tint: -1, tintCol: "", spine: [] })
        }
        v.frames = out
    }
    function restart() { memory = ({}); wants = ({}); tick() }
    onStChanged: tick()
    Timer { interval: 25; repeat: true; running: v.visible && v.running; onTriggered: v.tick() }

    // ---- a material's look: its own settings, else what its name means (the same as on a theme)
    readonly property var looks: ({ paint: ["solidPaint", 0.35, 0.3], roof: ["solidRoof", 0, 0.85], wheels: ["solidWheels", 0.35, 0.3], rims: ["solidWheels", 0.35, 0.3], tyres: ["solidTyres", 0, 0.85], brakes: ["solidBrakes", 0, 0.5],
        glass: ["solidGlass", 0, 0.05], interior: ["solidInterior", 0, 0.85], seats: ["solidSeats", 0, 0.85], trim: ["solidTrim", 0, 0.5], chrome: ["solidChrome", 0.7, 0.2], exhaust: ["solidExhaust", 0, 0.5], mirror: ["solidMirrors", 0.35, 0.3] })
    readonly property var lamps: ({ headlights: "#FFF4D6", taillights: "#FF2A1E", indicatorsl: "#FF9A1E", indicatorsr: "#FF9A1E", reverselamps: "#FFFFFF" })
    function own(what, m, def) { var o = (st[what] || {})[m]; return o !== undefined && o !== "" ? o : def }
    function colourOf(m) { return own("colours", m, lamps[m] || (looks[m] ? "" + Theme[looks[m][0]] : ModelEd.kind === "model" ? "" + Theme.solidTrim : "#8a8f99")) }
    function roughOf(m) { return Number(own("rough", m, looks[m] ? looks[m][2] : 0.5)) }
    function metalOf(m) { return Number(own("metal", m, looks[m] ? looks[m][1] : 0)) }
    function alphaOf(m) { return Number(own("alpha", m, m === "glass" ? 0.35 : m === "headlights" ? 0.55 : 1)) }
    function litOf(m) { return (m === "headlights" && raw("lights")) || (m === "taillights" && (raw("brake") > 0.1 || raw("lights"))) || (m === "indicatorsl" && raw("left")) || (m === "indicatorsr" && raw("right")) || (m === "reverselamps" && raw("reverse")) }
    function glowOf(m) { return litOf(m) ? 1 : Number(own("glow", m, 0)) }
    function url(f) { return f === "" ? "" : "file:///" + f.replace(/^\//, "") }

    component Skin: Model {
        id: sk
        property string file
        property string mat
        property var f: null
        property bool mine: false
        property bool hot: false
        readonly property var mp: (v.st.maps || {})[mat] || null
        readonly property string pic: mp && mp.file ? ModelEd.mapPath(mp.file) : ""
        readonly property bool bumps: mp !== null && mp.bumps === true
        function side(k) { return sk.pic === "" ? "" : v.url(sk.pic.replace(/\.(\w+)$/, k + ".$1")) }
        readonly property real gl: f && f.glow >= 0 ? f.glow : v.glowOf(mat)
        readonly property color base: v.colourOf(mat)
        readonly property color col: f && f.tint >= 0 ? Qt.tint(base, (function (c) { return Qt.rgba(c.r, c.g, c.b, sk.f.tint) })(Qt.lighter(f.tintCol || "" + Theme.accent, 1))) : base
        geometry: CarMesh { part: sk.file; style: 0; spine: sk.f && sk.f.spine ? sk.f.spine : [] }
        Texture { id: a; source: v.url(sk.pic); tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
        Texture { id: b; source: sk.bumps ? sk.side("__n") : ""; tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
        Texture { id: c; source: sk.bumps ? sk.side("__r") : ""; tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
        materials: PrincipledMaterial {
            baseColor: sk.col; metalness: v.metalOf(sk.mat); roughness: v.roughOf(sk.mat); cullMode: Material.NoCulling
            baseColorMap: sk.pic !== "" ? a : null; normalMap: sk.bumps && sk.pic !== "" ? b : null; roughnessMap: sk.bumps && sk.pic !== "" ? c : null; roughnessChannel: Material.G; metalnessMap: sk.bumps && sk.pic !== "" ? c : null; metalnessChannel: Material.B
            opacity: v.alphaOf(sk.mat); alphaMode: opacity < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Default
            readonly property real hi: sk.mine ? 0.20 : sk.hot ? 0.10 : 0        // the part in hand has a blue sheen
            emissiveFactor: Qt.vector3d(sk.col.r * sk.gl + 0.30 * hi, sk.col.g * sk.gl + 0.62 * hi, sk.col.b * sk.gl + 1.0 * hi)
        }
    }
    Node {                                     // the whole model's own actions
        readonly property var at: v.st.whole && v.st.whole.pivot ? v.st.whole.pivot : [0, 0, 0]
        readonly property var w: v.whole
        position: w ? Qt.vector3d(at[0] + w.move[0], at[1] + w.move[1], at[2] + w.move[2]) : Qt.vector3d(at[0], at[1], at[2])
        eulerRotation: w ? Qt.vector3d(w.rot[0], w.rot[1], w.rot[2]) : Qt.vector3d(0, 0, 0)
        scale: w ? Qt.vector3d(w.size[0], w.size[1], w.size[2]) : Qt.vector3d(1, 1, 1)
        visible: w ? w.visible : true
        Node {
            position: Qt.vector3d(-parent.at[0], -parent.at[1], -parent.at[2])
            Repeater3D {
                model: v.meshes.length
                delegate: Component { Node {
                    id: pn
                    required property int index
                    readonly property var f: v.frames[index] || null
                    visible: f ? f.shown : true
                    position: f ? Qt.vector3d(f.p[0], f.p[1], f.p[2]) : Qt.vector3d(0, 0, 0)
                    rotation: f ? Qt.quaternion(f.q[0], f.q[1], f.q[2], f.q[3]) : Qt.quaternion(1, 0, 0, 0)
                    scale: f ? Qt.vector3d(f.s[0], f.s[1], f.s[2]) : Qt.vector3d(1, 1, 1)
                    Repeater3D { model: v.meshes[pn.index] || []
                                 delegate: Component { Skin { required property var modelData; file: modelData.file; mat: modelData.mat; f: pn.f; mine: pn.index === v.sel && v.picked.length === 0; hot: pn.index === v.over } } }
                } }
            }
            Model { visible: v.pickedFile !== ""; geometry: CarMesh { part: v.pickedFile; style: 0 }
                    materials: DefaultMaterial { lighting: DefaultMaterial.NoLighting; diffuseColor: "#FFB52E"; opacity: 0.55; cullMode: Material.NoCulling; depthDrawMode: Material.NeverDepthDraw } }
        }
    }
    Model {                                    // where a cut would go
        visible: v.cutPlane !== null; source: "#Rectangle"; scale: Qt.vector3d(0.05, 0.05, 0.05)
        position: v.cutPlane ? Qt.vector3d(v.cutPlane.axis === 0 ? v.cutPlane.at : v.look.x, v.cutPlane.axis === 1 ? v.cutPlane.at : v.look.y, v.cutPlane.axis === 2 ? v.cutPlane.at : v.look.z) : Qt.vector3d(0, 0, 0)
        eulerRotation: v.cutPlane && v.cutPlane.axis === 0 ? Qt.vector3d(0, 90, 0) : v.cutPlane && v.cutPlane.axis === 1 ? Qt.vector3d(-90, 0, 0) : Qt.vector3d(0, 0, 0)
        materials: DefaultMaterial { lighting: DefaultMaterial.NoLighting; diffuseColor: "#4C9AFF"; opacity: 0.28; cullMode: Material.NoCulling; depthDrawMode: Material.NeverDepthDraw }
    }

    // ---- for the window: where things are on the screen
    readonly property vector3d dot: { var f = frames[sel], p = sel >= 0 ? parts[sel] : null; return f && p && p.role !== "body" && p.role !== "roof" ? Qt.vector3d(f.p[0], f.p[1], f.p[2]) : Qt.vector3d(0, 0, 0) }
    readonly property bool hasDot: showDot && sel >= 0 && parts[sel] !== undefined && (parts[sel].role === "part" || parts[sel].role === "wheel")
    function onScreen(p) { yaw; pitch; far; look; if (!camera || width < 2) return Qt.vector3d(-99, -99, 0); return mapFrom3DScene(p) }
    function ray(x, y) { var a = mapTo3DScene(Qt.vector3d(x, y, 0)), b = mapTo3DScene(Qt.vector3d(x, y, 10)); var d = b.minus(a); return { o: a, d: d.normalized() } }
    function at(x, y) { var r = ray(x, y); return ModelEd.pick(r.o, r.d, frames) }
    function box(rect) { return ModelEd.inBox(rect, cam.scenePosition, cam.sceneRotation, cam.fieldOfView, Qt.size(width, height), frames) }
    function fit(z) { var c = [0, 1, 2].map(function (i) { return (z.lo[i] + z.hi[i]) / 2 }), d = Math.max(0.2, Math.hypot(z.hi[0] - z.lo[0], z.hi[1] - z.lo[1], z.hi[2] - z.lo[2])); look = Qt.vector3d(c[0], c[1], c[2]); far = d * 1.75 }
}
