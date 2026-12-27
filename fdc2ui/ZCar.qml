// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "ZcSlots.js" as Z

// Model widget: a model (the Ronin as standard) driving along a ground with an edging and props beside it, all from the
// models folder and drawn by ZScene.qml (Qt Quick 3D). This item works out the motion (chase camera, folding roof,
// DSC slide, brakes) and draws the effects behind the scene (speed lines, tyre smoke, ground ring). Drag to orbit (the
// follow camera takes over again after 5 s); press and hold still for 3 s to lock the view where it is; double-tap to
// unlock and go back to following.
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
    property bool camLock: false        // the view stays where it was left until a double-tap (press and hold 3 s)
    readonly property bool fixedView: (cfg && cfg.cluster || ({})).zc_fixed === true     // the view and the model hold still, whatever the car does; only the model's own parts move
    readonly property bool frontView: fixedView && (cfg.cluster || ({})).zc_front === true       // seen from in front: the road runs away behind the model
    readonly property real stillPitch: ((cfg && cfg.cluster || ({})).zc_height !== undefined && (cfg.cluster).zc_height !== "" ? Number(cfg.cluster.zc_height) : 17) * Math.PI / 180
    readonly property real stillYaw: frontView ? 0 : Math.PI
    readonly property real roadBend: Number((cfg && cfg.cluster || ({})).zc_bend || 0)            // the road curves all the time: -1 left .. 1 right
    onFixedViewChanged: if (fixedView) { yaw = stillYaw; pitch = stillPitch } else held = 0
    property real holdK: 0              // 0 .. 1 while a finger is held still on the scene (locks at 1)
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
    property real yawK: 0               // how fast it is turning: -1 hard left .. +1 hard right (from speed and steering)
    property real leanK: 0              // sideways force in a bend: -1 .. +1 (grows with speed squared)
    property real pitchK: 0             // +1 speeding up hard .. -1 slowing hard (from the change in speed)
    // ---- DRIVERS: what a part, a scroll or a whole item can follow (see the README tables) ----
    // rawValue gives a driver in its own units (mph, rpm, bar, degrees C, per cent; the rest 0 .. 1, or -1 .. 1 for the
    // four that go both ways). driveValue turns that into 0 .. 1 (-1 .. 1) over a range { from, to } in the same units:
    // the item's own range from its behaviour.json, else the standard one below. Any driver can drive any action.
    readonly property var driverUnits: ({ speed: [0, 120], rpm: [0, 7000], throttle: [0, 100], boost: [0, 1.5],
                                          coolant: [40, 120], oil: [40, 140], fuel: [0, 100] })
    readonly property var signedDrivers: ({ steer: true, yaw: true, lean: true, pitch: true })
    function rawValue(v) {
        switch (v) {
        case "speed": return speedK * 120                  // smoothed
        case "rpm": return Vehicle.rpm
        case "throttle": return Vehicle.throttle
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
        case "yaw": return yawK
        case "lean": return leanK
        case "pitch": return pitchK
        case "boost": return Vehicle.boostFitted ? Vehicle.boost : 0
        case "coolant": return Vehicle.coolant
        case "oil": return Vehicle.oil
        case "fuel": return Vehicle.fuel
        case "sport": return Vehicle.sport ? 1 : 0
        case "fog": return Vehicle.fogLight ? 1 : 0
        case "cruise": return Vehicle.cruise ? 1 : 0
        case "locked": return Vehicle.locked ? 1 : 0
        case "running": return Vehicle.ignition === 2 || Vehicle.rpm > 300 ? 1 : 0
        case "night": return Vehicle.dimmer > 0 ? 1 : 0
        case "parking": {                                  // the nearest parking sensor: 0 clear (1.5 m or more) .. 1 touching
            var near = 255
            for (var i = 0; i < (Vehicle.pdc || []).length; ++i) near = Math.min(near, Number(Vehicle.pdc[i]))
            return near >= 150 ? 0 : 1 - near / 150
        }
        case "dscoff": return Vehicle.dscOff ? 1 : 0
        case "dsc": return Vehicle.dscActive ? 1 : 0
        }
        return 0
    }
    // r: { from, to } in the driver's own units, or null for the standard range. For the four both-ways drivers "to"
    // is the value (0 .. 1) that counts as full, so a smaller one makes the part swing further.
    function driveValue(v, r) {
        var raw = rawValue(v)
        if (signedDrivers[v]) {
            var full = (r && r.to !== undefined && Number(r.to) !== 0) ? Math.abs(Number(r.to)) : 1
            return Math.max(-1, Math.min(1, raw / full))
        }
        var u = driverUnits[v] || [0, 1]
        var from = (r && r.from !== undefined) ? Number(r.from) : u[0]
        var to = (r && r.to !== undefined) ? Number(r.to) : u[1]
        if (to === from) return raw >= to ? 1 : 0
        return Math.max(0, Math.min(1, (raw - from) / (to - from)))
    }
    function tieValue(v) { return driveValue(v, null) }    // the standard range (kept for older callers)

    // Running totals of drivers that turn a part or scroll an item (key: driver | from | to | wrap). Speed and rpm on
    // their standard ranges keep the old totals (spin, rpmSpin, dist); any other driver or range is totalled here.
    property var integ: ({})
    property var wantInteg: ({})                           // asked for by the scene; totalled from the next tick
    readonly property real turnWrap: 628.3185307179587     // 100 turns: a rotation that wraps here does not jump
    function integral(v, r, wrap) {
        var k = v + "|" + (r && r.from !== undefined ? r.from : "") + "|" + (r && r.to !== undefined ? r.to : "") + "|" + wrap
        if (wantInteg[k] === undefined) wantInteg[k] = { v: v, r: r || null, wrap: wrap }
        var x = integ[k]
        return x === undefined ? 0 : x
    }
    function spinAngle(v, r) {                             // radians
        if (!r && v === "speed") return spin
        if (!r && v === "rpm") return rpmSpin
        return integral(v, r, turnWrap)
    }
    function fullSeconds(v, r) {                           // how long it has been at full, in seconds (half as fast at half): what spins and swings run on
        return integral(v, r, 100000) / (v === "rpm" ? 6.3 : 0.72) * 0.033
    }
    function scrollDist(v, r) {                            // metres along the road
        if (!v || (v === "speed" && !r)) return dist
        return integral(v, r, 100000)
    }
    // S2: the road and glow settings belong to the theme (this item's cluster: zc_glow and the slots, see ZcSlots.js).
    // The car's Widgets menu can change them for this theme without touching the theme file (Config.widgetOverrides).
    readonly property var zcl: (cfg && cfg.cluster) ? cfg.cluster : ({})
    readonly property var zov: {
        var all = Config.widgetOverrides, th = all ? all[Layouts.activeKey] : undefined
        return (th && cfg && th[cfg.id]) ? th[cfg.id] : ({})
    }
    function zfx(k, def) { return Z.get(zcl, zov, k) === true }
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
    readonly property bool modelOn: zget("model_on") === true            // S3u: Style tab > Model switch
    // a car that is not on this device: the one that comes with FDC2 takes its place
    function carItem(id) { var l = typeof CarModels !== "undefined" ? CarModels : []; return findItem(l, id) || findItem(l, "folder:ronin") }
    readonly property var modelItem: carItem(zget("model"))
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
    readonly property bool prop1Left: zget("prop1_left") === true
    readonly property bool prop1Right: zget("prop1_right") === true
    readonly property bool prop1Repeat: zget("prop1_repeat") !== "" ? zget("prop1_repeat") === true : !(prop1Item && prop1Item.repeat === false)
    readonly property real prop1Spacing: zget("prop1_spacing") !== "" ? Number(zget("prop1_spacing")) : (prop1Item && prop1Item.spacing !== undefined ? Number(prop1Item.spacing) : 10)
    readonly property bool prop2On: zget("prop2_on") === true
    readonly property var prop2Item: findItem(typeof SceneProps !== "undefined" ? SceneProps : [], zget("prop2"))
    readonly property int prop2Look: Z.lookIndex(zget("prop2_look"))
    readonly property bool prop2Left: zget("prop2_left") === true
    readonly property bool prop2Right: zget("prop2_right") === true
    readonly property bool prop2Repeat: zget("prop2_repeat") !== "" ? zget("prop2_repeat") === true : !(prop2Item && prop2Item.repeat === false)
    readonly property real prop2Spacing: zget("prop2_spacing") !== "" ? Number(zget("prop2_spacing")) : (prop2Item && prop2Item.spacing !== undefined ? Number(prop2Item.spacing) : 10)
    readonly property bool fx1On: zget("fx1_on") === true
    readonly property var fx1Item: findItem(typeof SceneFx !== "undefined" ? SceneFx : [], zget("fx1"))
    readonly property int fx1Look: Z.lookIndex(zget("fx1_look"))
    readonly property real fx1Spacing: zget("fx1_spacing") !== "" ? Number(zget("fx1_spacing")) : (fx1Item && fx1Item.length !== undefined ? Number(fx1Item.length) : 14)
    readonly property bool fx2On: zget("fx2_on") === true
    readonly property var fx2Item: findItem(typeof SceneFx !== "undefined" ? SceneFx : [], zget("fx2"))
    readonly property int fx2Look: Z.lookIndex(zget("fx2_look"))
    readonly property real fx2Spacing: zget("fx2_spacing") !== "" ? Number(zget("fx2_spacing")) : (fx2Item && fx2Item.length !== undefined ? Number(fx2Item.length) : 14)
    // Placement: every slot can be moved, turned and resized on the widget, from the widget's centre point (the ground
    // under the middle of the car). The theme's values first, else the item's own default (its model.json "place").
    readonly property var placeModel: Z.place(zcl, zov, "model", modelItem)
    readonly property var scenePlace: Z.place(zcl, zov, "scene", null)        // S3u: the whole scene together
    readonly property var placeGround: Z.place(zcl, zov, "ground", groundItem)
    readonly property var placeEdging: Z.place(zcl, zov, "edging", edgingItem)
    readonly property var placeProp1Left: Z.place(zcl, zov, "prop1_left", prop1Item)
    readonly property var placeProp1Right: Z.place(zcl, zov, "prop1_right", prop1Item)
    readonly property var placeProp2Left: Z.place(zcl, zov, "prop2_left", prop2Item)
    readonly property var placeProp2Right: Z.place(zcl, zov, "prop2_right", prop2Item)
    readonly property var placeFx1: Z.place(zcl, zov, "fx1", fx1Item)
    readonly property var placeFx2: Z.place(zcl, zov, "fx2", fx2Item)
    // Stacked copies (ZcSlots.js "Stacking"): stackOf gives the keys of a slot's copies ("ground", "ground-2" ...), and
    // slotState everything the scene needs to draw one copy: its item, look, on, side(s), repeat, spacing and placement.
    function stackOf(base) { return Z.stackKeys(zcl, zov, base) }
    function listOf(s) {
        switch (s ? s.list : "") {
        case "CarModels": return typeof CarModels !== "undefined" ? CarModels : []
        case "SceneGrounds": return typeof SceneGrounds !== "undefined" ? SceneGrounds : []
        case "SceneEdgings": return typeof SceneEdgings !== "undefined" ? SceneEdgings : []
        case "SceneFx": return typeof SceneFx !== "undefined" ? SceneFx : []
        }
        return typeof SceneProps !== "undefined" ? SceneProps : []
    }
    // the colours this copy of a model has of its own: { paint: "#rrggbb", ... } (empty: the model's or the theme's)
    function colsOf(key, item) {
        var out = {}
        Z.materials(item).forEach(function (m) { var v = zget(key + "_col_" + m.k); if (v !== "" && v !== undefined) out[m.k] = v })
        return out
    }
    function slotState(key) {
        var base = Z.baseOf(key), s = Z.slot(base)
        var item = base === "model" ? carItem(zget(key)) : findItem(listOf(s), zget(key))
        var rep = zget(key + "_repeat")
        var sp = zget(key + "_spacing")
        return {
            key: key, item: item,
            on: base === "model" ? item !== null && zget("model_on") === true : zget(key + "_on") === true,     // S3u: the model can be off
            look: Z.lookIndex(zget(key + "_look")),
            side: zget(key + "_side"),
            wander: base === "model" ? Number(zget(key + "_wander")) || 0 : 0,
            left: zget(key + "_left") === true, right: zget(key + "_right") === true,
            repeat: rep !== "" ? rep === true : !(item && item.repeat === false),
            spacing: sp !== "" ? Number(sp) : (item && item.spacing !== undefined ? Number(item.spacing)
                     : (s && s.kind === "fx" ? (item && item.length !== undefined ? Number(item.length) : 14) : 10)),
            cols: item ? colsOf(key, item) : ({}),
            place: Z.place(zcl, zov, key, item),
            placeL: Z.place(zcl, zov, key + "_left", item),
            placeR: Z.place(zcl, zov, key + "_right", item)
        }
    }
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
    Component.onCompleted: { if (fixedView) { yaw = stillYaw; pitch = stillPitch } if (still) stillPaint.start() }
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
            var dv = (v - zc.lastV) / 0.033
            var dec = Math.max(0, -dv); zc.lastV = v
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
            // running totals for what the scene asked for (a part that spins with a driver, an item that scrolls with one)
            var ni = {}, hasI = false
            for (var ik in zc.wantInteg) {
                var w = zc.wantInteg[ik], inc
                if (!w.r && w.v === "speed") inc = dir * v * 0.006
                else if (!w.r && w.v === "rpm") inc = Vehicle.rpm * 0.0009
                else inc = zc.driveValue(w.v, w.r) * (w.v === "rpm" ? 6.3 : 0.72) * (w.v === "speed" ? dir : 1)
                ni[ik] = (((zc.integ[ik] || 0) + inc) % w.wrap + w.wrap) % w.wrap
                hasI = true
            }
            if (hasI) zc.integ = ni
            // motion a model can follow (Tie_yaw_..., Tie_lean_..., Tie_pitch_... and Move_yaw / Move_tilt / Move_pitch)
            zc.yawK += (zc.turn * Math.min(v / 40, 1) - zc.yawK) * 0.1
            zc.leanK += (Math.max(-1, Math.min(1, zc.turn * 2 * Math.min(1, (v / 70) * (v / 70)))) - zc.leanK) * 0.1
            zc.pitchK += (Math.max(-1, Math.min(1, dv / 12)) - zc.pitchK) * 0.1      // 12 mph each second is about half a g
            var pace = Math.min(v / 70, 1.4)
            var want = zc.turn * Math.min(pace, 1) * 0.18
            if (Vehicle.dscActive)
                want += zc.turn * pace * (0.5 + Vehicle.rpm / 7000) * (0.7 + Vehicle.throttle / 200) * 1.1
            want = zc.fixedView ? 0 : Math.max(-0.95, Math.min(0.95, want * zc.kI))
            zc.slideV = zc.slideV * 0.82 + (want - zc.slide) * 0.055   // springy: overshoots, then catches
            zc.slide += zc.slideV
            // roof: about 6 s either way
            var goal = (Vehicle.top === 1 || Vehicle.top === 2) ? 1 : 0
            zc.fold += Math.max(-0.0055, Math.min(0.0055, goal - zc.fold))
            // camera
            if (zc.camLock) {}
            else if (zc.held > 0) zc.held--
            else if (zc.fixedView) { zc.yaw += Math.atan2(Math.sin(zc.stillYaw - zc.yaw), Math.cos(zc.stillYaw - zc.yaw)) * 0.2; zc.pitch += (zc.stillPitch - zc.pitch) * 0.2 }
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
        readonly property string colourKeyNow: zc.colourKey      // a colour changed: draw again
        onColourKeyNowChanged: requestPaint()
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
            if (zc.modelOn) zc.smoke.forEach(function(q) {
                var p = P(q.x, .15 + q.age * .02, q.z - q.age * .09)
                c.fillStyle = "#c8c8d0"; c.globalAlpha = .22 * (1 - q.age / 22)
                c.beginPath(); c.arc(p[0], p[1], s * (.08 + q.age * .018), 0, 7); c.fill()
            })

            // ------------------------------------------------------------ hologram stage: ground ring and corner markers (they stay put while the car slides)
            if (!zc.modelOn || zc.fixedView) return                     // S3u: no model: no ring or markers round where it would be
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
    clip: true                                  // S3u: the scene sits 6 % lower, so its bottom edge spilled out of the box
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
        property real sx
        property real sy
        onPressed: (m) => { px = sx = m.x; py = sy = m.y; zc.held = 150; zc.holdK = 0; if (!zc.camLock) holdClock.start() }
        onPositionChanged: (m) => {
            if (Math.abs(m.x - sx) + Math.abs(m.y - sy) > 16) { holdClock.stop(); zc.holdK = 0 }   // a drag, not a hold
            zc.yaw += (m.x - px) * 0.01
            zc.pitch = Math.max(0.05, Math.min(1.5, zc.pitch + (m.y - py) * 0.008))
            px = m.x; py = m.y; zc.held = 150
        }
        onReleased: { holdClock.stop(); zc.holdK = 0 }
        onCanceled: { holdClock.stop(); zc.holdK = 0 }
        onDoubleClicked: { zc.camLock = false; zc.held = 0 }
        Timer {
            id: holdClock
            interval: 50; repeat: true
            onTriggered: {
                zc.holdK = Math.min(1, zc.holdK + 1 / 60)        // 60 steps of 50 ms: 3 s
                if (zc.holdK >= 1) { stop(); zc.camLock = true; zc.holdK = 0 }
            }
        }
        // while holding: a ring filling round the finger (from 1 s, so a normal tap shows nothing)
        Canvas {
            readonly property string colourKeyNow: zc.colourKey      // a colour changed: draw again
            onColourKeyNowChanged: requestPaint()
            id: holdRing
            width: 64; height: 64
            x: parent.sx - 32; y: parent.sy - 32
            visible: zc.holdK > 1 / 3
            readonly property real k: zc.holdK
            onKChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                c.lineWidth = 5; c.strokeStyle = zc.carHighlight
                c.globalAlpha = 0.25; c.beginPath(); c.arc(32, 32, 26, 0, 2 * Math.PI); c.stroke()
                c.globalAlpha = 1; c.beginPath(); c.arc(32, 32, 26, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * (k - 1 / 3) / (2 / 3)); c.stroke()
            }
        }
    }
}
