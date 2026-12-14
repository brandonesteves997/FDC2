import QtQuick
import "ZcSlots.js" as Z

// Model widget: a model (the Z4 as standard) driving along a ground with an edging and props beside it, all from the
// models folder and drawn by ZScene.qml (Qt Quick 3D). This item works out the motion (chase camera, folding roof,
// DSC slide, brakes) and draws the effects behind the scene (speed lines, tyre smoke, ground ring). Drag to orbit,
// double-tap to reset.
WidgetBase {
    id: zc
    property real steerSign: 1          // set to -1 if left/right come out mirrored
    property real yaw: 2.5
    property real pitch: 0.38
    property real spin: 0
    property real road: 0
    property real turn: 0               // -1 left .. +1 right (smoothed)
    property real slide: 0              // body angle, radians
    property real slideV: 0
    property real fold: Vehicle.top === 1 ? 1 : 0   // 0 roof up .. 1 stowed
    property real held: 0               // ticks left before the camera takes over again
    property var smoke: []
    property real t: 0                  // animation clock
    property real bkI: 0                // brake intensity 0..1 (smoothed, from pedal + how hard speed is falling)
    property real bkHeat: 0             // slow-cooling disc heat 0..1
    property real bkSharp: 0            // sharpness of the stop 0..1 (drives the front/rear bias)
    property real hb: 0                 // handbrake light 0..1 (smoothed)
    property real lastV: 0
    property real dist: 0               // distance driven (for lamp posts, trees, speed lines)
    property real speedK: 0             // 0 standing .. 1 at 120 mph (smoothed)
    property real rpmSpin: 0            // turns with the engine's revs (a model's Tie_rpm_spin parts)
    // A model part named Tie_<value>_<action> follows one of these (see the model README): 0 .. 1, steer -1 .. 1
    function tieValue(v) {
        switch (v) {
        case "speed": return speedK
        case "rpm": return Math.min(1, Math.max(0, Vehicle.rpm / 7000))
        case "throttle": return Math.min(1, Math.max(0, Vehicle.throttle / 100))
        case "steer": return turn
        case "brake": return bkI
        case "handbrake": return hb
        case "lights": return headOn ? 1 : 0
        case "highbeam": return Vehicle.highBeam ? 1 : 0
        case "left": return leftOn ? 1 : 0
        case "right": return rightOn ? 1 : 0
        case "reverse": return reverseOn ? 1 : 0
        case "roof": return fold
        case "doors": return (Vehicle.doorDriver || Vehicle.doorPass) ? 1 : 0
        case "doorleft": return Vehicle.doorPass ? 1 : 0      // right-hand drive: the left door is the passenger's
        case "doorright": return Vehicle.doorDriver ? 1 : 0
        case "dsc": return Vehicle.dscActive ? 1 : 0
        }
        return 0
    }
    // S2: the road and glow settings belong to the theme (this item's cluster: zc_speed_lines, zc_lamp_posts,
    // zc_trees, zc_kerbs, zc_scan, zc_glow). The car's Widgets menu can change them for this theme without
    // touching the theme file (Config.widgetOverrides).
    readonly property var zcl: (cfg && cfg.cluster) ? cfg.cluster : ({})
    readonly property var zov: {
        var all = Config.widgetOverrides, th = all ? all[Layouts.activeKey] : undefined
        return (th && cfg && th[cfg.id]) ? th[cfg.id] : ({})
    }
    function zfx(k, def) { return Z.get(zcl, zov, k) === true }
    readonly property bool fxSpeed: zfx("speed_lines", false)
    readonly property bool fxScan: zfx("scan", false) && !Config.reduceMotion
    readonly property bool fxGlow: zfx("glow", true)
    // S3: Intensity (zc_intensity, 0..2, standard 1) scales how far the car reacts: how much it turns and slides,
    // how hard the brakes glow and how far the camera swings. How it works does not change.
    readonly property real kI: zov.intensity !== undefined ? Number(zov.intensity) : (zcl.zc_intensity !== undefined ? Number(zcl.zc_intensity) : 1)
    // S3: the Studio's item preview can drive it with test values (cfg.ztest: speed mph, steer degrees, brake)
    readonly property var zt: (cfg && cfg.ztest) ? cfg.ztest : null
    function vSpeed() { return zt ? (zt.speed || 0) : (Vehicle.canStale ? 0 : Vehicle.speedMph) }
    function vSteer() { return zt ? (zt.steer || 0) : Vehicle.steer }
    function vBrake() { return zt ? zt.brake === true : Vehicle.brake }
    readonly property color line: zc.carLines
    // The scene's five slots (see ZcSlots.js): which item from the models folder, on or off, its look; edging and props
    // also a side, props a spacing. The car's Widgets menu can override them for this theme.
    function zget(k) { return Z.get(zcl, zov, k) }
    function findItem(list, id) { return (list || []).find(m => m.id === id) || null }
    readonly property var modelItem: findItem(typeof CarModels !== "undefined" ? CarModels : [], zget("model"))
    readonly property int modelLook: Z.lookIndex(zget("model_look"))
    readonly property bool groundOn: zget("ground_on") === true
    readonly property var groundItem: findItem(typeof SceneGrounds !== "undefined" ? SceneGrounds : [], zget("ground"))
    readonly property int groundLook: Z.lookIndex(zget("ground_look"))
    readonly property bool edgingOn: zget("edging_on") === true
    readonly property var edgingItem: findItem(typeof SceneEdgings !== "undefined" ? SceneEdgings : [], zget("edging"))
    readonly property int edgingLook: Z.lookIndex(zget("edging_look"))
    readonly property string edgingSide: zget("edging_side")
    readonly property bool prop1On: zget("prop1_on") === true
    readonly property var prop1Item: findItem(typeof SceneProps !== "undefined" ? SceneProps : [], zget("prop1"))
    readonly property int prop1Look: Z.lookIndex(zget("prop1_look"))
    readonly property string prop1Side: zget("prop1_side")
    readonly property real prop1Spacing: zget("prop1_spacing") !== "" ? Number(zget("prop1_spacing")) : (prop1Item && prop1Item.spacing !== undefined ? Number(prop1Item.spacing) : 10)
    readonly property bool prop2On: zget("prop2_on") === true
    readonly property var prop2Item: findItem(typeof SceneProps !== "undefined" ? SceneProps : [], zget("prop2"))
    readonly property int prop2Look: Z.lookIndex(zget("prop2_look"))
    readonly property string prop2Side: zget("prop2_side")
    readonly property real prop2Spacing: zget("prop2_spacing") !== "" ? Number(zget("prop2_spacing")) : (prop2Item && prop2Item.spacing !== undefined ? Number(prop2Item.spacing) : 10)
    readonly property real spinDeg: spin * 180 / Math.PI
    readonly property real steerDeg: -turn * 0.5 * 180 / Math.PI
    readonly property bool headOn: Vehicle.lowBeam || Vehicle.highBeam
    readonly property bool tailOn: vBrake() || Vehicle.lowBeam
    readonly property bool reverseOn: Vehicle.reverse
    readonly property bool leftOn: Vehicle.leftInd
    readonly property bool rightOn: Vehicle.rightInd
    readonly property real frontGlow: Math.min(1, (bkI * 1.8 + bkHeat * 0.5) * (0.6 + 0.2 * bkSharp))
    readonly property real rearGlow: Math.max(hb, Math.min(1, (bkI * 1.8 + bkHeat * 0.5) * (0.4 - 0.2 * bkSharp)))
    // S3: a still preview (cfg.still: the Studio's gallery and tiles) is drawn once, not 30 times a second
    readonly property bool still: cfg && cfg.still === true
    Component.onCompleted: if (still) stillPaint.start()
    Timer { id: stillPaint; interval: 60; onTriggered: cv.requestPaint() }
    Timer {
        // pauses while something is dragged on the Studio's canvas, so the drag stays smooth
        interval: 33; repeat: true; running: zc.visible && !zc.still && !(typeof Studio !== "undefined" && Studio.interacting === true)
        onTriggered: {
            var v = zc.vSpeed()
            var dir = Vehicle.reverse ? -1 : 1
            zc.spin = (zc.spin + dir * v * 0.006) % (2 * Math.PI)
            zc.road = ((zc.road + dir * v * 0.006) % 1 + 1) % 1
            zc.t += 0.033
            // brake model: deceleration from the speed drop (1 g is about 22 mph/s)
            var dec = Math.max(0, (zc.lastV - v) / 0.033); zc.lastV = v
            var sharp = Math.min(1, dec / 18)
            zc.bkSharp += (sharp - zc.bkSharp) * 0.25
            var want_b = zc.vBrake() ? Math.min(1, Math.max(0.3, zc.bkSharp) * zc.kI) : 0
            zc.bkI += (want_b - zc.bkI) * (want_b > zc.bkI ? 0.35 : 0.12)
            zc.bkHeat = Math.max(0, Math.min(1, zc.bkHeat + zc.bkI * 0.012 - 0.004))
            zc.hb += ((Vehicle.handbrake ? 1 : 0) - zc.hb) * 0.2
            zc.speedK += (Math.min(1, v / 120) - zc.speedK) * 0.12
            zc.rpmSpin = (zc.rpmSpin + Vehicle.rpm * 0.0009) % (2 * Math.PI)
            zc.dist = ((zc.dist + dir * v * 0.006) % 100000 + 100000) % 100000   // wraps rarely: props and road pieces jump when it does
            var t = Math.max(-1, Math.min(1, zc.steerSign * zc.vSteer() / 360 * zc.kI))
            zc.turn += (t - zc.turn) * 0.15
            var pace = Math.min(v / 70, 1.4)
            var want = zc.turn * Math.min(pace, 1) * 0.18
            if (Vehicle.dscActive)
                want += zc.turn * pace * (0.5 + Vehicle.rpm / 7000) * (0.7 + Vehicle.throttle / 200) * 1.1
            want = Math.max(-0.95, Math.min(0.95, want * zc.kI))
            zc.slideV = zc.slideV * 0.82 + (want - zc.slide) * 0.055   // springy: overshoots, then catches
            zc.slide += zc.slideV
            // roof: about 6 s either way
            var goal = (Vehicle.top === 1 || Vehicle.top === 2) ? 1 : 0
            zc.fold += Math.max(-0.0055, Math.min(0.0055, goal - zc.fold))
            // camera
            if (zc.held > 0) zc.held--
            else {
                var moving = v > 3
                var roofBusy = Vehicle.top >= 2
                var cy = roofBusy && !moving ? 2.0 : (moving ? Math.PI : 2.5)
                var d = Math.atan2(Math.sin(cy - zc.yaw), Math.cos(cy - zc.yaw))
                zc.yaw += d * 0.06 * Math.max(0.3, Math.min(1.6, zc.kI))
                zc.pitch += ((moving ? 0.30 : 0.40) - zc.pitch) * 0.06
            }
            // tyre smoke
            var s = zc.smoke.filter(function(q) { return ++q.age < 22 })
            if (Vehicle.dscActive && v > 8)
                [-.92, .92].forEach(function(x) {
                    var dz = -1.25 - 1.35
                    s.push({ x: x + dz * Math.sin(-zc.slide), z: 1.35 + dz * Math.cos(zc.slide), age: 0 })
                })
            zc.smoke = s
            cv.requestPaint()
        }
    }

    Canvas {
        id: cv
        anchors.fill: parent
        onPaint: {
            var c = getContext("2d"); c.reset()
            var cy = Math.cos(zc.yaw), sy = Math.sin(zc.yaw), cp = Math.cos(zc.pitch), sp = Math.sin(zc.pitch)
            var s = Math.min(width / 4.6, height / 3.0)
            var ca = Math.cos(zc.slide), sa = Math.sin(-zc.slide)
            var onCar = false
            var v = zc.vSpeed()
            var lastK = 1
            function W(x, y, z) {
                if (onCar) { var dz = z - 1.35; x += dz * sa; z = 1.35 + dz * ca }
                return [x, y, z]
            }
            function V(w) {
                var rx = w[0] * cy + w[2] * sy, rz = -w[0] * sy + w[2] * cy
                var ry = (w[1] - 0.6) * cp - rz * sp, d = rz * cp + (w[1] - 0.6) * sp
                var k = s * 7 / Math.max(1.5, 7 - d)
                lastK = k
                return [width / 2 + rx * k, height * 0.56 - ry * k, d]
            }
            function P(x, y, z) { return V(W(x, y, z)) }
            var col = "" + zc.line
            var marks = "" + zc.roadMarks
            c.lineJoin = "round"; c.lineCap = "round"
            function trace(pts) {
                c.beginPath()
                for (var i = 0; i < pts.length; i++) {
                    var p = P(pts[i][0], pts[i][1], pts[i][2])
                    if (i) c.lineTo(p[0], p[1]); else c.moveTo(p[0], p[1])
                }
            }
            function L(pts, a, w, k, m) { trace(pts); c.strokeStyle = k || col; c.lineWidth = w || 1; c.globalAlpha = a * (m === undefined ? 1 : m); c.stroke() }
            function F(pts, a, k) { trace(pts); c.closePath(); c.fillStyle = k || col; c.globalAlpha = a; c.fill() }
            function both(pts, a, w, k) { L(pts, a, w, k); L(pts.map(function(p) { return [-p[0], p[1], p[2]] }), a, w, k) }
            function ringZ(cx, cyy, cz, r, a, w, k) {
                var q = []; for (var m = 0; m <= 16; m++) q.push([cx + r * Math.cos(m * Math.PI / 8), cyy + r * Math.sin(m * Math.PI / 8), cz])
                L(q, a, w, k)
            }
            function dot(x, y, z, r, a, k) {
                var p = P(x, y, z); c.fillStyle = k; c.globalAlpha = a
                c.beginPath(); c.arc(p[0], p[1], Math.max(1, r * lastK), 0, 7); c.fill()
            }
            // many polylines in ONE stroke: fast, and lets a glow pass and a bright pass share the same path
            function batch(lines, a, w, k, mul) {
                a = a * (mul === undefined ? 1 : mul)
                c.beginPath()
                for (var q = 0; q < lines.length; q++)
                    for (var m = 0; m < lines[q].length; m++) {
                        var p = P(lines[q][m][0], lines[q][m][1], lines[q][m][2])
                        if (m) c.lineTo(p[0], p[1]); else c.moveTo(p[0], p[1])
                    }
                c.strokeStyle = k || col; c.lineWidth = w; c.globalAlpha = a; c.stroke()
            }
            function glowLines(lines, w, k, m) { if (zc.fxGlow) batch(lines, .13, w * 4.2, k, m); batch(lines, .95, w, k, m) }
            function mirror(pts) { return pts.map(function(p) { return [-p[0], p[1], p[2]] }) }
            var i, j, n

            // ------------------------------------------------------------ effects (the road and scenery are 3D now: ZScene.qml)
            function bend(z) { return z > 0 ? -zc.turn * z * z * 0.035 : 0 }
            var hl = []
            for (i = -10; i <= 10; i++) hl.push([i * 1.1 + bend(13) * 0.5, .25 + .35 * Math.sin(i * 1.3 + 1) * Math.cos(i * .7), 13.5])
            L(hl, .28, 1.2, marks)
            if (zc.fxSpeed && v > 8) {
                var sl = Math.min(3.2, v / 25), sa2 = Math.min(1, v / 60)
                for (i = 0; i < 18; i++) {
                    var lx = (((i * 53) % 100) / 100 - .5) * 8, ly = .1 + ((i * 37) % 100) / 100 * 1.9
                    if (Math.abs(lx) < 1.5 && ly < 1.4) lx += lx < 0 ? -2 : 2
                    var lz = ((i * 1.9 - zc.dist * 4) % 14 + 14) % 14 - 2
                    L([[lx + bend(lz), ly, lz], [lx + bend(lz), ly, lz + sl]], .6 * sa2 * (1 - lz / 15), 1.4, marks)
                }
            }
            zc.smoke.forEach(function(q) {
                var p = P(q.x, .15 + q.age * .02, q.z - q.age * .09)
                c.fillStyle = "#c8c8d0"; c.globalAlpha = .22 * (1 - q.age / 22)
                c.beginPath(); c.arc(p[0], p[1], s * (.08 + q.age * .018), 0, 7); c.fill()
            })

            // ------------------------------------------------------------ hologram stage: ground ring and corner markers (they stay put while the car slides)
            var gr = []
            for (i = 0; i <= 40; i++) gr.push([1.3 * Math.cos(i * Math.PI / 20), 0.005, 0.05 + 2.55 * Math.sin(i * Math.PI / 20)])
            L(gr, .35, 1.2, col)
            ;[[-1.55, -2.75], [1.55, -2.75], [-1.55, 2.85], [1.55, 2.85]].forEach(function(q) {
                L([[q[0] - .16, 0.005, q[1]], [q[0] + .16, 0.005, q[1]]], .7, 1.4, col)
                L([[q[0], 0.005, q[1] - .16], [q[0], 0.005, q[1] + .16]], .7, 1.4, col)
            })
        }
    }

    // the 3D scene, with the same camera as the canvas: its centre is at 56 % of the height. Builds without Qt Quick 3D
    // (the Pi image until it is added) have no ZScene.qml: they show the effects only.
    Loader {
        id: sceneView
        width: parent.width; height: parent.height; y: parent.height * 0.06
        Component.onCompleted: setSource("ZScene.qml", { car: zc })
    }

    MouseArea {
        anchors.fill: parent
        enabled: !Layouts.editing
        preventStealing: true
        property real px
        property real py
        onPressed: (m) => { px = m.x; py = m.y; zc.held = 150 }
        onPositionChanged: (m) => {
            zc.yaw += (m.x - px) * 0.01
            zc.pitch = Math.max(0.05, Math.min(1.5, zc.pitch + (m.y - py) * 0.008))
            px = m.x; py = m.y; zc.held = 150
        }
        onDoubleClicked: zc.held = 0
    }
}
