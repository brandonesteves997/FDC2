import QtQuick

// Z4 widget: glowing hologram wireframe car on a night road: chase camera, folding roof, DSC slide. Drag to orbit, double-tap to reset.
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
    // S2: the road and glow settings belong to the theme (this item's cluster: zc_speed_lines, zc_lamp_posts,
    // zc_trees, zc_kerbs, zc_scan, zc_glow). The car's Widgets menu can change them for this theme without
    // touching the theme file (Config.widgetOverrides).
    readonly property var zcl: (cfg && cfg.cluster) ? cfg.cluster : ({})
    readonly property var zov: {
        var all = Config.widgetOverrides, th = all ? all[Layouts.activeKey] : undefined
        return (th && cfg && th[cfg.id]) ? th[cfg.id] : ({})
    }
    function zfx(k, def) {
        if (zov[k] !== undefined) return zov[k] === true
        if (zcl["zc_" + k] !== undefined) return zcl["zc_" + k] === true
        return def
    }
    readonly property bool fxSpeed: zfx("speed_lines", false)
    readonly property bool fxPosts: zfx("lamp_posts", false)
    readonly property bool fxTrees: zfx("trees", false)
    readonly property bool fxKerbs: zfx("kerbs", true)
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
    // the car shown: "wire" (standard) or "solid" (the Blender model, needs Qt Quick 3D; the wireframe stays if it can't load)
    readonly property string model: zov.model !== undefined ? zov.model : (zcl.zc_model || "wire")
    readonly property var folderModel: (typeof CarModels !== "undefined" ? CarModels : []).find(m => m.id === (model === "solid" ? "folder:z4_e85_solid" : model)) || null
    readonly property bool solid: solidView.status === Loader.Ready
    onFolderModelChanged: solidView.load()
    onModelChanged: solidView.load()
    onSolidChanged: cv.requestPaint()
    readonly property real spinDeg: spin * 180 / Math.PI
    readonly property real steerDeg: -turn * 0.5 * 180 / Math.PI
    readonly property bool headOn: Vehicle.lowBeam || Vehicle.highBeam
    readonly property bool tailOn: vBrake() || Vehicle.lowBeam
    readonly property bool reverseOn: Vehicle.reverse
    readonly property bool leftOn: Vehicle.leftInd
    readonly property bool rightOn: Vehicle.rightInd
    readonly property real frontGlow: Math.min(1, (bkI * 1.8 + bkHeat * 0.5) * (0.6 + 0.2 * bkSharp))
    readonly property real rearGlow: Math.max(hb, Math.min(1, (bkI * 1.8 + bkHeat * 0.5) * (0.4 - 0.2 * bkSharp)))
    // nose to tail: z, half width, underside, shoulder height (the simple wire car)
    readonly property var body: [[2.08,.30,.30,.42],[2.0,.60,.24,.52],[1.82,.78,.30,.60],[1.62,.86,.68,.77],[1.35,.90,.78,.83],
        [1.08,.89,.68,.81],[.88,.86,.22,.79],[.35,.84,.20,.82],[-.2,.84,.20,.83],[-.7,.87,.22,.86],[-.9,.90,.66,.89],
        [-1.25,.94,.80,.96],[-1.6,.90,.66,.94],[-1.82,.84,.30,.91],[-2.0,.72,.38,.86]]

    // S3: a still preview (cfg.still: the Studio's gallery and tiles) is drawn once, not 30 times a second
    readonly property bool still: cfg && cfg.still === true
    Component.onCompleted: if (still) stillPaint.start()
    Timer { id: stillPaint; interval: 60; onTriggered: cv.requestPaint() }
    Timer {
        interval: 33; repeat: true; running: zc.visible && !zc.still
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
            zc.dist = ((zc.dist + dir * v * 0.006) % 1000 + 1000) % 1000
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

            // ------------------------------------------------------------ road and scenery
            function bend(z) { return z > 0 ? -zc.turn * z * z * 0.035 : 0 }
            ;[-2.4, 0, 2.4].forEach(function(x, k) {
                for (var z = -3; z < 14; z += 0.5) {
                    var o = z - zc.road
                    if (k === 1 && Math.floor((z + 3) * 2) % 2) continue
                    var xx = k === 1 ? -1.4 : x
                    L([[xx + bend(o), 0, o], [xx + bend(o + .5), 0, o + .5]], .55 * (1 - Math.max(0, z) / 16), k === 1 ? 1 : 2, marks)
                }
            })
            for (i = -3; i < 14; i++) { var rz = i - zc.road; L([[-2.4 + bend(rz), 0, rz], [2.4 + bend(rz), 0, rz]], .10, 1, marks) }
            for (i = -3; i < 14; i += 2) {
                var dz = i - (zc.dist % 2)
                L([[1.2 + bend(dz), 0, dz], [1.2 + bend(dz + 1), 0, dz + 1]], .35 * (1 - Math.max(0, i) / 16), 1.4, marks)
            }
            for (i = 0; i < 70; i++) {
                var gx = ((i * 7919) % 460) / 100 - 2.3, gz = (((i * 104729) % 1400) / 100 - (zc.dist % 14) + 14) % 14 - 1
                dot(gx + bend(gz), 0, gz, 0.012, .22 * (1 - Math.max(0, gz) / 14), marks)
            }
            if (zc.fxKerbs)
                [-1, 1].forEach(function(side) {
                    for (var z = -3; z < 14; z += 0.5) {
                        var o = z - (zc.dist % 1)
                        var alt = Math.floor((o + 3.0) / 0.5 + zc.dist * 2) % 2 === 0
                        var x0 = side * 2.4, x1 = side * 2.72
                        var a = .85 * (1 - Math.max(0, z) / 16)
                        F([[x0 + bend(o), .02, o], [x1 + bend(o), .02, o], [x1 + bend(o + .5), .02, o + .5], [x0 + bend(o + .5), .02, o + .5]],
                          a * .5, alt ? "" + zc.carPaint : marks)
                        L([[side * 3.0 + bend(o), 0, o], [side * 3.06 + bend(o), .1, o]], a * .7, 1, marks)
                        L([[side * 3.35 + bend(o), 0, o + .2], [side * 3.4 + bend(o), .13, o + .2]], a * .5, 1, marks)
                    }
                })
            var hl = []
            for (i = -10; i <= 10; i++) hl.push([i * 1.1 + bend(13) * 0.5, .25 + .35 * Math.sin(i * 1.3 + 1) * Math.cos(i * .7), 13.5])
            L(hl, .28, 1.2, marks)
            if (zc.fxPosts)
                [-1, 1].forEach(function(side) {
                    for (var z = -4; z < 16; z += 4) {
                        var o = z - (zc.dist % 4), bx = bend(o)
                        var a = .9 * (1 - Math.max(0, o) / 17)
                        if (o < -3.5) continue
                        var xs = side * 3.3 + bx
                        L([[xs, 0, o], [xs, 2.0, o]], a, 2.4, marks)
                        L([[xs, 2.0, o], [xs - side * .45, 2.1, o]], a, 2.4, marks)
                        var lc = "" + zc.carHeadlights
                        dot(xs - side * .5, 2.08, o, .10, a * .35, lc)
                        dot(xs - side * .5, 2.08, o, .045, a, lc)
                        L([[xs - side * .5, 2.05, o], [xs - side * 1.2, 0, o]], a * .15, 5, lc)
                    }
                })
            if (zc.fxTrees)
                [-1, 1].forEach(function(side) {
                    for (var z = -3; z < 16; z += 3.1) {
                        var o = z - (zc.dist % 3.1), bx = bend(o)
                        var a = .9 * (1 - Math.max(0, o) / 17)
                        if (o < -2.8) continue
                        var xt = side * 4.4 + bx
                        L([[xt, 0, o], [xt, .8, o]], a, 3.2, marks)
                        var p = P(xt, 1.15, o), r = .5 * lastK
                        c.globalAlpha = a * .6
                        c.beginPath(); c.arc(p[0], p[1], r, 0, 7); c.strokeStyle = marks; c.lineWidth = 1.2; c.stroke()
                    }
                })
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
            onCar = true
            if (zc.solid) return                 // the 3D view draws the car over this road

            // ------------------------------------------------------------ the car
            // shell: interpolated sections, open cockpit between z .35 and -.95
            var rings = []
            for (i = 0; i < zc.body.length - 1; i++)
                for (n = 0; n < 2; n++) {
                    var b = zc.body[i].map(function(v0, k) { return v0 + (zc.body[i+1][k] - v0) * n / 2 })
                    rings.push(b)
                }
            rings.push(zc.body[zc.body.length - 1])
            var pts = rings.map(function(b) {
                var z = b[0], w = b[1], lo = b[2], hi = b[3], m = lo + (hi - lo) * .55
                var open = z < .35 && z > -.95
                var half = [[w*.93,lo,z],[w,lo+(hi-lo)*.25,z],[w*.95,m,z],[w*.98,hi-.05,z],[w*.88,hi,z],[w*.66,hi+.045,z]]
                if (!open) half.push([w*.34,hi+.065,z], [0,hi+.08,z])
                return half
            })
            // project every point once
            var pp = pts.map(function(r) { return r.map(function(p) { return P(p[0], p[1], p[2]) }) })
            var ppL = pts.map(function(r) { return r.map(function(p) { return P(-p[0], p[1], p[2]) }) })

            // translucent skin: panels facing away from the camera glow more (edge light), three batched fills
            var buckets = [[], [], []]
            for (i = 0; i < pts.length - 1; i++) {
                var nj = Math.min(pts[i].length, pts[i + 1].length) - 1
                for (j = 0; j < nj; j++) {
                    var qa = pts[i][j], qb = pts[i][j + 1], qc = pts[i + 1][j]
                    var ux = qb[0]-qa[0], uy = qb[1]-qa[1], uz = qb[2]-qa[2], wx = qc[0]-qa[0], wy = qc[1]-qa[1], wz = qc[2]-qa[2]
                    var nx = uy*wz-uz*wy, ny = uz*wx-ux*wz, nz = ux*wy-uy*wx
                    var nl = Math.sqrt(nx*nx + ny*ny + nz*nz) || 1
                    nx /= nl; ny /= nl; nz /= nl
                    var facing = Math.abs((-nx*sy + nz*cy) * cp + ny * sp)       // 1 = square on to the camera, 0 = edge on
                    var bk = facing < .33 ? 2 : (facing < .66 ? 1 : 0)
                    buckets[bk].push([pp[i][j], pp[i][j + 1], pp[i + 1][j + 1], pp[i + 1][j]])
                    buckets[bk].push([ppL[i][j], ppL[i][j + 1], ppL[i + 1][j + 1], ppL[i + 1][j]])
                }
            }
            var skinA = [.05, .10, .19]
            for (j = 0; j < 3; j++) {
                c.beginPath()
                buckets[j].forEach(function(q) {
                    c.moveTo(q[0][0], q[0][1]); c.lineTo(q[1][0], q[1][1]); c.lineTo(q[2][0], q[2][1]); c.lineTo(q[3][0], q[3][1]); c.closePath()
                })
                c.fillStyle = col; c.globalAlpha = skinA[j]; c.fill()
            }

            // fine mesh (cross sections and long lines), one stroke
            var mesh = []
            for (i = 0; i < pts.length; i++) { mesh.push(pts[i]); mesh.push(pts[i].map(function(p) { return [-p[0], p[1], p[2]] })) }
            batch(mesh, .22, 1, col)
            var runs = []
            for (j = 1; j < 8; j++) {
                if (j === 4 || j === 7) continue
                var run = pts.filter(function(r) { return r.length > j }).map(function(r) { return r[j] })
                if (j < 6) { runs.push(run); runs.push(mirror(run)) }
                else {
                    var fr = run.filter(function(p) { return p[2] >= .35 }), rr = run.filter(function(p) { return p[2] <= -.95 })
                    runs.push(fr); runs.push(rr); runs.push(mirror(fr)); runs.push(mirror(rr))
                }
            }
            batch(runs, .35, 1, col)
            // key lines glow: sill, shoulder line, bonnet and boot crown
            var keys = []
            ;[0, 4].forEach(function(jj) {
                var run = pts.filter(function(r) { return r.length > jj }).map(function(r) { return r[jj] })
                keys.push(run); keys.push(mirror(run))
            })
            var crown = pts.filter(function(r) { return r.length > 7 }).map(function(r) { return r[7] })
            keys.push(crown.filter(function(p) { return p[2] >= .35 })); keys.push(crown.filter(function(p) { return p[2] <= -.95 }))
            glowLines(keys, 1.7, col)
            // hologram scan: one bright cross-section sweeping nose to tail
            var sc = Math.floor((zc.t * 8) % pts.length)
            if (zc.fxScan)
                glowLines([pts[sc], mirror(pts[sc])], 1.3, "" + zc.carHighlight)

            // details
            var det = []
            det.push([[.05,.36,2.09],[.07,.47,2.07],[.28,.47,2.04],[.26,.35,2.07],[.05,.36,2.09]])        // kidneys
            det.push([[.40,.50,2.03],[.72,.60,1.80],[.76,.68,1.62],[.52,.60,1.85],[.40,.50,2.03]])        // headlights
            det.push([[.86,.74,.9],[.93,.48,.35],[.90,.40,-.35],[.95,.92,-1.0]])                           // side crease
            det.push([[.84,.84,.28],[1.05,.97,.2],[1.08,1.06,.2],[.92,1.06,.2],[.84,.84,.28]])            // mirrors
            det.push([[.16,.62,-.55],[.18,1.04,-.72],[.52,1.04,-.72],[.56,.62,-.55]])                       // seats
            det.push([[.14,.92,-.88],[.20,1.12,-.9],[.48,1.12,-.9],[.54,.92,-.88]])                         // roll hoops
            det.push([[.34,.38,-2.03],[.38,.43,-2.03],[.46,.43,-2.03],[.50,.38,-2.03],[.34,.38,-2.03]])   // exhausts
            var dl = []
            det.forEach(function(d) { dl.push(d); dl.push(mirror(d)) })
            dl.push([[-.62,.97,-1.28],[.62,.97,-1.28],[.55,.93,-1.92],[-.55,.93,-1.92],[-.62,.97,-1.28]])  // boot lid
            dl.push([[-.6,.34,-2.0],[-.4,.46,-2.02],[.4,.46,-2.02],[.6,.34,-2.0]])                          // diffuser
            batch(dl, .85, 1.5, col)
            var screen = [[-.76,.86,.42],[-.60,1.28,-.12],[0,1.31,-.1],[.60,1.28,-.12],[.76,.86,.42]]
            F(screen, .10, "" + zc.carGlass); L(screen, 1, 2.2, "" + zc.carGlass)

            // soft top: three bows travel from the screen header into the well behind the seats
            var f = zc.fold, e = f * f * (3 - 2 * f), lift = Math.sin(f * Math.PI)
            function bow(z0, y0, z1, y1, w, up) {
                var z = z0 + (z1 - z0) * e, y = y0 + (y1 - y0) * e + lift * up
                return [[-w-.08,y-.12*(1-e),z],[-w*.85,y,z],[0,y+.04,z],[w*.85,y,z],[w+.08,y-.12*(1-e),z]]
            }
            var roof = [bow(-.12,1.28,-1.05,1.04,.60,.55), bow(-.50,1.31,-1.0,.99,.62,.50),
                        bow(-.82,1.22,-1.12,1.0,.65,.30), bow(-1.22,.97,-1.24,.97,.68,0)]
            var rc = "" + zc.carRoof
            for (i = 0; i < 3; i++) F(roof[i].concat(roof[i+1].slice().reverse()), .28, rc)
            for (i = 0; i < 4; i++) L(roof[i], 1, 1.8, rc)
            for (j = 0; j < 5; j++) L(roof.map(function(r) { return r[j] }), .8, 1.2, rc)

            // doors: outline, flashing in the highlight colour when open
            function door(side, open) {
                var a = open ? .85 : 0, x = side * .91, ex = x + side * Math.sin(a), ez = .5 - Math.cos(a)
                var d = [[x,.28,.5],[x,.80,.5],[ex,.84,ez],[ex,.28,ez],[x,.28,.5]]
                if (open) glowLines([d], 2, "" + zc.carHighlight); else L(d, .6, 1.2, col)
            }
            door(-1, Vehicle.doorDriver); door(1, Vehicle.doorPass)

            // wheels
            var st = -zc.turn * .5
            ;[[-.9,1.35],[.9,1.35],[-.94,-1.25],[.94,-1.25]].forEach(function(wh) {
                var a = wh[1] > 0 ? st : 0, side = wh[0] > 0 ? 1 : -1
                function R(r, t, o) { return [wh[0] + Math.sin(a)*r*Math.cos(t) + side*(o||0), .36 + r*Math.sin(t), wh[1] + Math.cos(a)*r*Math.cos(t)] }
                var rear = wh[1] < 0
                var tyre = []; for (n = 0; n <= 24; n++) tyre.push(R(.37, n * Math.PI / 12, 0))
                var disc = []; for (n = 0; n <= 24; n++) disc.push(R(.27, n * Math.PI / 12, 0))
                var hub = []; for (n = 0; n <= 24; n++) hub.push(R(.07, n * Math.PI / 12, 0))
                var inner = []; for (n = 0; n <= 24; n++) inner.push(R(.37, n * Math.PI / 12, -.2))
                var wc = "" + zc.carWheels
                glowLines([tyre], 1.6, wc)                                           // glowing outer ring
                L(inner, .4, 1.6, wc); L(disc, .95, 1.6, wc); L(hub, .95, 1.6, wc)
                for (n = 0; n < 8; n++) L([R(.37, n*Math.PI/4, 0), R(.37, n*Math.PI/4, -.2)], .4, 1, wc)
                for (n = 0; n < 5; n++) { var t = zc.spin + n*2*Math.PI/5; L([R(.07,t-.2), R(.27,t-.08), R(.27,t+.12), R(.07,t+.2)], .9, 1.2, wc) }
                // brake glow: front takes more of the stop, more so the sharper it is (weight transfer)
                var fs = .6 + .2 * zc.bkSharp
                var share = rear ? (1 - fs) : fs
                var g = Math.min(1, zc.bkI * share * 1.8 + zc.bkHeat * share * .5)
                if (g > .02) {
                    var bc = "" + zc.carTaillights
                    glowLines([disc, tyre], 1.6 + g, bc, g)
                    L(inner, .5, 1.4, bc, g)
                    for (n = 0; n < 8; n++) L([R(.37, n*Math.PI/4, 0), R(.37, n*Math.PI/4, -.2)], .6, 1, bc, g)
                }
                // handbrake: rear wheels only, whole wheel lights up
                if (rear && zc.hb > .02) {
                    var hc = "" + zc.carFault
                    glowLines([tyre, disc, hub, inner], 1.8, hc, zc.hb)
                    for (n = 0; n < 5; n++) { var t2 = zc.spin + n*2*Math.PI/5; L([R(.07,t2-.2), R(.27,t2-.08), R(.27,t2+.12), R(.07,t2+.2)], .95, 1.4, hc, zc.hb) }
                }
            })

            // lamps (the car's own right is -x)
            function lamp(x, y, z, on, k) {
                var p = P(x, y, z); c.fillStyle = on ? k : col
                c.globalAlpha = on ? .25 : 0; c.beginPath(); c.arc(p[0], p[1], s * .16, 0, 7); c.fill()
                c.globalAlpha = on ? 1 : .35; c.beginPath(); c.arc(p[0], p[1], s * .045, 0, 7); c.fill()
            }
            ;[-1, 1].forEach(function(x) {
                var ind = x > 0 ? Vehicle.leftInd : Vehicle.rightInd
                lamp(x*.60, .57, 1.92, Vehicle.lowBeam || Vehicle.highBeam, "" + zc.carHeadlights)
                lamp(x*.78, .55, 1.78, ind, "" + zc.carSignal)
                lamp(x*.64, .74, -2.0, zc.vBrake() || Vehicle.lowBeam, "" + zc.carTaillights)
                lamp(x*.78, .74, -1.93, ind, "" + zc.carSignal)
                lamp(x*.48, .70, -2.02, Vehicle.reverse, "" + zc.carReverse)
                if (Vehicle.highBeam) L([[x*.6,.57,1.95],[x*.9,.1,4]], .6, 3, "" + zc.carHighbeam)
            })
        }
    }

    // same camera as the canvas: its centre is at 56 % of the height
    Loader {
        id: solidView
        width: parent.width; height: parent.height; y: parent.height * 0.06
        active: zc.folderModel !== null
        function load() {
            if (zc.folderModel) setSource("ZCarFolder.qml", { car: zc, info: zc.folderModel })
            else source = ""
        }
        Component.onCompleted: load()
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
