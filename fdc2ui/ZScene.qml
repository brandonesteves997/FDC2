// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick3D
import FDC2Car3D
import "ZcBehaviour.js" as Behaviour
import "SunMoon.js" as SM

// The model widget's 3D scene: the Model driving along on a Ground, with an Edging down the sides, two Props
// repeated beside the road and two FX (scan line, speed lines ...). Every item comes from the models folder
// (widgets/models/model, ground, edging, prop, fx; see the README in each) and is drawn Solid, as an Outline or as a Mesh.
// ZCar.qml works out the motion (speed, steering, slide, roof, brakes, camera), the drivers and the settings, and
// draws the smoke and ground ring behind it. Every slot sits in a Placed wrapper: the sliders in the Studio move,
// turn and resize it on the widget from the centre point (the ground under the car), and it stays put on screen
// while the camera orbits. Every kind of item can carry Tie_ parts, a Scroll_ driver and a Drive_ driver.
// Loaded only in builds that have Qt Quick 3D.
View3D {
    id: view
    property var car                          // the ZCar widget
    readonly property real half: car.groundItem && Number(car.groundItem.width) > 0 ? Number(car.groundItem.width) / 2 : 2.4

    // where the road goes: straight behind the car, bending ahead of it with the steering (as the old drawn road)
    // On a straight road nothing bends: ground and edging pieces are then moved as a whole instead of having every
    // point re-placed each frame (much less work, and most driving is straight)
    // The road can also curve all the time (car.roadBend), and seen from the front it runs away behind the model.
    readonly property bool back: car.frontView
    readonly property real roadTurn: car.turn + car.roadBend
    readonly property real roadFrom: back ? -30 : -4          // where the first piece is laid, and how much road there is
    readonly property real reach: back ? 33 : 22
    readonly property bool straight: Math.abs(roadTurn) < 0.003
    function bendX(z) { return (back ? z < 0 : z > 0) ? -roadTurn * z * z * 0.035 : 0 }
    function bendA(z) { return (back ? z < 0 : z > 0) ? Math.atan(-roadTurn * 0.07 * z) * 180 / Math.PI : 0 }
    // A model's place on the road: it follows the road's curve, and one that weaves drifts across and along by itself
    function onRoad(p, wander, n) {
        if (!p || (!(wander > 0) && car.roadBend === 0)) return p
        var t = car.t, k = wander * Math.min(1, Vehicle.speedMph / 25), q = {}
        for (var i in p) q[i] = p[i]
        q.z = p.z + k * 1.5 * Math.sin(t * 0.31 + n * 1.7)
        q.x = p.x + k * 0.45 * Math.sin(t * 0.55 + n * 2.1) - bendX(-q.z)
        q.ry = p.ry + bendA(-q.z) + k * 4 * Math.cos(t * 0.55 + n * 2.1)
        return q
    }
    function tail(name) { return name.slice(name.indexOf("_") + 1, -4) }     // body_paint.bin -> paint
    function sidesOf(left, right) { var a = []; if (left) a.push(1); if (right) a.push(-1); return a }     // 1 left, -1 right
    function sides(s) { return s === "left" ? [1] : (s === "right" ? [-1] : [1, -1]) }

    // ---- drivers (README: DRIVERS) ----
    // a tie or drive is { drivers: [{ value, action }, ...], name }; older files have one value and one action
    function driversOf(t) { return t && t.drivers ? t.drivers : (t && t.value ? [{ value: t.value, action: t.action }] : []) }
    // the range an item gives a driver (its behaviour.json "ranges", by the tie's name, "Drive" or "*"), or null
    function rangeFor(info, name, value, action) {
        var rg = info && info.ranges ? info.ranges : null
        if (!rg) return null
        var names = [name, "*"]
        for (var i = 0; i < names.length; ++i) {
            var e = rg[names[i]]
            if (!e) continue
            var r = e[value + "_" + action] || e[value]
            if (r) return r
        }
        return null
    }
    // what a list of drivers does to a part: all of them together (bigger multiplies, turns and moves add, glow and
    // colour are the strongest, it is seen only when every show/hide agrees)
    function evalDrivers(drv, info, name) {
        var sx = 1, sy = 1, sz = 1, rx = 0, ry = 0, rz = 0, gl = -1, vis = true, px = 0, py = 0, pz = 0, tn = -1
        for (var i = 0; i < drv.length; ++i) {
            var d = drv[i], r = rangeFor(info, name, d.value, d.action)
            var v = car.driveValue(d.value, r), a = Math.min(1, Math.abs(v))
            var amt = r && r.amount !== undefined ? Number(r.amount) : 1      // how far a lift, slide or push goes at full (metres)
            switch (d.action) {
            case "lift": py += amt * v; break
            case "slide": px += amt * v; break
            case "push": pz += amt * v; break
            case "colour": tn = Math.max(tn, a); break
            case "show": if (!(a > 0.5)) vis = false; break
            case "hide": if (a > 0.5) vis = false; break
            case "stretch": sz *= 0.3 + 1.2 * a; break
            case "grow": { var g = 0.3 + 1.2 * a; sx *= g; sy *= g; sz *= g; break }
            case "glow": gl = Math.max(gl, a); break
            case "spin": rz += car.spinAngle(d.value, r) * 180 / Math.PI; break
            case "roll": rx += car.spinAngle(d.value, r) * 180 / Math.PI; break
            case "turn": ry += -30 * v; break
            case "tilt": rx += 30 * v; break
            case "lean": rz += 30 * v; break
            }
        }
        return { scale: Qt.vector3d(sx, sy, sz), rot: Qt.vector3d(rx, ry, rz), move: Qt.vector3d(px, py, pz), glow: gl, tint: tn, visible: vis }
    }
    // how far an item has scrolled: its own driver (Scroll_<value> in Blender), else the road (speed)
    function scrollOf(info) {
        var sc = info ? info.scroll : null
        return sc && sc.value ? car.scrollDist(sc.value, (sc.from !== undefined || sc.to !== undefined) ? sc : null) : car.dist
    }

    function shift(from, to, k) { var c = to ? Qt.lighter(to, 1) : view.car.carHighlight; return Qt.tint(from, Qt.rgba(c.r, c.g, c.b, k)) }      // a colour part of the way to another (the theme's highlight when none is given)
    // the same for a part whose actions were set in the Model editor ("does")
    function evalTie(tie, info) {
        if (!tie.does) return evalDrivers(driversOf(tie), info, tie.name || "")
        var w = Behaviour.evalDoes(tie.does, function (n, r) { return car.driveValue(n, r) }, function (n, r) { return car.fullSeconds(n, r) })
        return { scale: Qt.vector3d(w.size[0], w.size[1], w.size[2]), rot: Qt.vector3d(w.rot[0], w.rot[1], w.rot[2]), move: Qt.vector3d(w.move[0], w.move[1], w.move[2]), glow: w.glow, tint: w.tint, tintTo: w.tintCol, visible: w.visible }
    }

    // the model's parts: material -> [solid colour, line colour, metalness, roughness]
    readonly property var modelLooks: ({
        paint: ["solidPaint", "carLines", 0.35, 0.3], roof: ["solidRoof", "carRoof", 0, 0.85],
        wheels: ["solidWheels", "carWheels", 0.35, 0.3], rims: ["solidWheels", "carWheels", 0.35, 0.3],
        tyres: ["solidTyres", "carWheels", 0, 0.85], brakes: ["solidBrakes", "carWheels", 0, 0.5],
        glass: ["solidGlass", "carGlass", 0, 0.05], interior: ["solidInterior", "carLines", 0, 0.85],
        seats: ["solidSeats", "carLines", 0, 0.85], trim: ["solidTrim", "carLines", 0, 0.5],
        chrome: ["solidChrome", "carLines", 0.7, 0.2], exhaust: ["solidExhaust", "carLines", 0, 0.5],
        mirror: ["solidMirrors", "carLines", 0.35, 0.3], headlights: ["carHeadlights", "carLines", 0, 0.3],
        taillights: ["carTaillights", "carLines", 0, 0.5], indicatorsl: ["carSignal", "carLines", 0, 0.5],
        indicatorsr: ["carSignal", "carLines", 0, 0.5], reverselamps: ["carReverse", "carLines", 0, 0.5] })
    // scenery's own colours when solid (model.json "colours" can change them); lines follow the theme's Road lines
    readonly property var sceneryColours: ({ surface: "#1b1d22", verge: "#1f3320", trunk: "#5a3d26", leaves: "#2f6b2f",
                                             pole: "#8a8f99", posts: "#d8d8d8", stripe2: "#e6e6e6" })

    camera: cam
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        antialiasingMode: SceneEnvironment.MSAA
        antialiasingQuality: SceneEnvironment.Medium
    }

    // one part of an item, drawn Solid (look 0) or as lines (1 Outline, 2 Mesh)
    component Part: Model {
        id: pt
        property string file
        property int look: 0
        property color solidColor: "#808080"
        property color lineColor: "#808080"
        property real metal: 0
        property real rough: 0.5
        property real alpha: 1
        property real glow: 0                 // 0..1: a lamp that is on, a hot brake
        property color glowColor: solidColor
        property bool placed: false               // scenery laid along the road (see CarMesh): where, and bent with the road
        property real originX: 0
        property real originZ: 0
        property bool mirrorX: false
        property var spine: []                    // a bending part: where its middle line goes now (ZcBehaviour.js)
        property string picture: ""               // its texture ("maps" in model.json): <name>.jpg, and with bumps <name>__n.jpg and <name>__r.jpg
        property bool bumps: false
        function pic(k) { return pt.picture === "" ? "" : "file:///" + pt.picture.replace(/^\//, "").replace(/\.(\w+)$/, k + ".$1") }
        Loader3D {                                // only a part that has a texture makes room for one
            id: maps; active: pt.picture !== ""
            sourceComponent: Component { Node {
                readonly property Texture col: Texture { source: pt.pic(""); tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
                readonly property Texture nor: Texture { source: pt.bumps ? pt.pic("__n") : ""; tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
                readonly property Texture rgh: Texture { source: pt.bumps ? pt.pic("__r") : ""; tilingModeHorizontal: Texture.Repeat; tilingModeVertical: Texture.Repeat; generateMipmaps: true; mipFilter: Texture.Linear }
            } }
        }
        geometry: CarMesh { part: pt.file; style: pt.look; crease: 30; spine: pt.spine
                            placed: pt.placed; originX: pt.originX; originZ: pt.originZ; mirrorX: pt.mirrorX
                            bend: pt.placed && !view.straight ? -view.roadTurn * 0.035 : 0; bendBack: view.back }
        PrincipledMaterial {
            id: solidMat
            baseColor: pt.solidColor
            metalness: pt.metal
            roughness: pt.rough
            cullMode: Material.NoCulling
            baseColorMap: maps.item ? maps.item.col : null
            normalMap: maps.item && pt.bumps ? maps.item.nor : null
            roughnessMap: maps.item && pt.bumps ? maps.item.rgh : null
            roughnessChannel: Material.G
            metalnessMap: maps.item && pt.bumps ? maps.item.rgh : null
            metalnessChannel: Material.B
            opacity: pt.alpha
            alphaMode: pt.alpha < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Default
            emissiveFactor: Qt.vector3d(pt.glowColor.r * pt.glow, pt.glowColor.g * pt.glow, pt.glowColor.b * pt.glow)
        }
        DefaultMaterial {
            id: lineMat
            lighting: DefaultMaterial.NoLighting
            cullMode: Material.NoCulling
            diffuseColor: pt.glow > 0.05 ? pt.glowColor : pt.lineColor
        }
        materials: [pt.look === 0 ? solidMat : lineMat]
    }

    // a material's texture: model.json "maps": { "<material>": { "file": "tex_paint.jpg", "bumps": true } }
    function mapOf(info, key) { var m = info && info.maps ? info.maps[key] : null; return m && m.file ? m : null }

    // one part of a scenery item, coloured by its material: MAT_Lines the road lines, MAT_Stripe the edging stripe,
    // MAT_Highlight the theme's highlight colour, MAT_Lamp the headlights; any other name has its own colour (model.json
    // "colours"). model.json "alpha" gives a material an opacity, e.g. { "highlight": 0.35 }.
    component SPart: Part {
        required property string modelData
        property var info
        property real driveGlow: -1                   // a tie or drive that glows: how brightly (0 .. 1), else -1
        property real driveTint: -1                   // a tie or drive that changes colour: how far to the highlight colour (0 .. 1), else -1
        readonly property string key: view.tail(modelData)
        readonly property var mp: view.mapOf(info, key)
        picture: mp ? info.dir + "/" + mp.file : ""; bumps: mp !== null && mp.bumps === true
        property string tintTo: ""
        file: info.dir + "/" + modelData
        solidColor: driveTint >= 0 ? view.shift(baseSolid, tintTo, driveTint) : baseSolid
        lineColor: driveTint >= 0 ? view.shift(baseLine, tintTo, driveTint) : baseLine
        readonly property color baseSolid: key === "lines" ? view.car.roadMarks : key === "stripe" ? view.car.carPaint
                  : key === "lamp" ? view.car.carHeadlights : key === "highlight" ? view.car.carHighlight
                  : ((info.colours || {})[key] || view.sceneryColours[key] || view.car.roadMarks)
        readonly property color baseLine: key === "stripe" ? view.car.carPaint : key === "highlight" ? view.car.carHighlight : view.car.roadMarks
        rough: (info.rough || {})[key] !== undefined ? Number(info.rough[key]) : 0.8
        metal: (info.metal || {})[key] !== undefined ? Number(info.metal[key]) : 0
        alpha: (info.alpha || {})[key] !== undefined ? Number(info.alpha[key]) : 1
        glow: driveGlow >= 0 ? driveGlow : (info.glow || {})[key] !== undefined ? Number(info.glow[key]) : (key === "lamp" && view.car.headOn ? 1 : 0)      // model.json "glow": always lit (neon)
        glowColor: key === "lamp" ? view.car.carHeadlights : baseSolid
    }

    // A part tied to the car (model.json "ties", from objects named Tie_<value>_<action>[+<value>_<action>...]): it
    // moves about its pivot as its drivers change, on any kind of item. stretch: longer backwards; grow: bigger; spin:
    // turns like a propeller; roll: turns like a wheel; turn: swings left and right; tilt: leans forwards and back;
    // lean: leans side to side; glow: lights up; show / hide: appears or goes. More than one action together: sizes
    // multiply, turns add, glow is the brightest, and it is seen only while every show and hide agrees.
    component TieXform: Node {
        id: tx
        property var tie
        property var info
        readonly property var st: view.evalTie(tx.tie, tx.info)
        readonly property real glow: tx.st.glow
        readonly property real tint: tx.st.tint
        readonly property string tintTo: tx.st.tintTo || ""
        position: Qt.vector3d(tie.at[0] + tx.st.move.x, tie.at[1] + tx.st.move.y, tie.at[2] + tx.st.move.z)
        visible: tx.st.visible
        scale: tx.st.scale
        eulerRotation: tx.st.rot
    }

    // one copy of a scenery item (ground tile, edging piece, prop, effect)
    component Scenery: Node {
        id: sc
        property var info
        property int look: 0
        property bool placed: false               // ground and edging: laid and bent point by point
        property real originX: 0
        property real originZ: 0
        property bool mirrorX: false
        // the whole item driven (an Empty named Drive_<value>_<action> in Blender): it grows, glows, turns, shows ...
        readonly property var dr: sc.info && sc.info.drive ? view.evalDrivers(view.driversOf(sc.info.drive), sc.info, "Drive") : null
        readonly property real dglow: sc.dr ? sc.dr.glow : -1
        readonly property real dtint: sc.dr ? sc.dr.tint : -1
        // this Node keeps no position of its own: a Strip sets its y and z, and a binding here would override them
        Node {
        visible: sc.dr ? sc.dr.visible : true
        scale: sc.dr ? sc.dr.scale : Qt.vector3d(1, 1, 1)
        eulerRotation: sc.dr ? sc.dr.rot : Qt.vector3d(0, 0, 0)
        position: sc.dr ? sc.dr.move : Qt.vector3d(0, 0, 0)
        Repeater3D {
            model: sc.info ? sc.info.parts.filter(p => !p.startsWith("tie")) : []
            delegate: Component {
                SPart {
                    info: sc.info
                    look: sc.look
                    driveGlow: sc.dglow; driveTint: sc.dtint
                    placed: sc.placed; originX: sc.originX; originZ: sc.originZ; mirrorX: sc.mirrorX
                }
            }
        }
        Node {                                    // the tied parts stand where the piece stands (ground and edging bend with the road)
            position: !sc.placed ? Qt.vector3d(0, 0, 0)
                    : (view.straight ? Qt.vector3d(sc.originX, 0, 0) : Qt.vector3d(sc.originX + view.bendX(sc.originZ), 0, sc.originZ))
            eulerRotation.y: sc.placed && !view.straight ? view.bendA(sc.originZ) : 0
            scale: Qt.vector3d(sc.mirrorX ? -1 : 1, 1, 1)
            Repeater3D {
                model: sc.info && sc.info.ties ? sc.info.ties : []
                delegate: Component {
                    TieXform {
                        id: stx
                        required property var modelData
                        tie: modelData
                        info: sc.info
                        Repeater3D {
                            model: sc.info.parts.filter(p => p.startsWith(stx.tie.group + "_"))
                            delegate: Component { SPart { info: sc.info; look: sc.look; driveGlow: stx.glow >= 0 ? stx.glow : sc.dglow; driveTint: stx.tint >= 0 ? stx.tint : sc.dtint; tintTo: stx.tintTo } }
                        }
                    }
                }
            }
        }
        }
    }

    // a ground (side 0) or edging (side 1 left, -1 right, mirrored) repeated along the road, scrolling with the item's
    // own driver (the road's speed unless the item names another).
    component Strip: Node {
        id: st
        property var info
        property int look: 0
        property real side: 0
        readonly property real len: Math.max(0.2, Number(st.info ? st.info.length : 2) || 2)
        Repeater3D {
            model: st.info ? Math.ceil(view.reach / st.len) + 1 : 0
            delegate: Component {
                Scenery {
                    // each piece is laid at its distance down the road and every point bent with the road there, so
                    // neighbouring pieces share their ends exactly however sharp the bend (see CarMesh)
                    info: st.info; look: st.look
                    placed: true
                    readonly property real at: view.roadFrom + index * st.len - ((view.scrollOf(st.info) % st.len) + st.len) % st.len
                    z: view.straight ? at : 0                   // straight: move the piece; bending: place its points
                    originZ: view.straight ? 0 : at
                    originX: st.side * view.half
                    mirrorX: st.side < 0
                }
            }
        }
    }

    // a prop repeated every "spacing" metres, "offset" metres out from the ground's edge, on one side
    component PropRow: Node {
        id: pr
        property var info
        property int look: 0
        property real side: 1
        property real spacing: 10
        property bool repeat: true                // false: one prop standing still beside the car
        property var place                        // this side's turn and size, applied to each prop about its own foot
        readonly property real gap: Math.max(1, pr.spacing)
        readonly property real out: Number(pr.info && pr.info.offset !== undefined ? pr.info.offset : 1)
        Repeater3D {
            model: pr.info ? (pr.repeat ? Math.ceil(view.reach / pr.gap) + 1 : 1) : 0
            delegate: Component {
                Node {
                    readonly property real pz: pr.repeat ? view.roadFrom + index * pr.gap - ((view.scrollOf(pr.info) % pr.gap) + pr.gap) % pr.gap : 0
                    position: Qt.vector3d(pr.side * (view.half + pr.out) + view.bendX(pz), 0, pz)
                    eulerRotation.y: view.bendA(pz)
                    Node {
                        eulerRotation: pr.place ? Qt.vector3d(-pr.place.rx, pr.place.ry, -pr.place.rz) : Qt.vector3d(0, 0, 0)
                        scale: pr.place ? Qt.vector3d(pr.place.scale, pr.place.scale, pr.place.scale) : Qt.vector3d(1, 1, 1)
                        Node {
                            scale: Qt.vector3d(pr.side < 0 ? -1 : 1, 1, 1)
                            Scenery { info: pr.info; look: pr.look }
                        }
                    }
                }
            }
        }
    }

    // an effect (widgets/models/fx). Its model.json "motion" says how it moves by itself:
    //   scroll  repeats every "length" metres along the road and scrolls with its driver (the speed lines)
    //   sweep   one copy slides from "from" to "to" at "rate" metres a second, then starts again (the scan line)
    //   none    stands still (it can still be tied to the car's values)
    component FxItem: Node {
        id: fx
        property var info
        property int look: 0
        property real spacing: 14
        readonly property var mo: fx.info && fx.info.motion ? fx.info.motion : ({})
        readonly property string mtype: fx.mo.type || "none"
        readonly property real rate: fx.mo.rate !== undefined ? Number(fx.mo.rate) : 1
        readonly property real len: Math.max(1, fx.spacing)
        Repeater3D {
            model: fx.info && fx.mtype === "scroll" ? Math.ceil(22 / fx.len) + 1 : 0
            delegate: Component {
                Node {
                    position: Qt.vector3d(0, 0, Number(fx.mo.start !== undefined ? fx.mo.start : -2) + index * fx.len
                                                - (((view.scrollOf(fx.info) * fx.rate) % fx.len) + fx.len) % fx.len)
                    Scenery { info: fx.info; look: fx.look }
                }
            }
        }
        Node {
            visible: !(fx.mtype === "sweep" && Config.reduceMotion)
            readonly property var a: fx.mo.from || [0, 0, 0]
            readonly property var b: fx.mo.to || [0, 0, 0]
            readonly property real dl: Math.max(0.001, Math.sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]) + (b[2] - a[2]) * (b[2] - a[2])))
            readonly property real f: fx.mtype === "sweep" ? (((fx.info && fx.info.scroll ? view.scrollOf(fx.info) : view.car.t) * fx.rate) % dl) / dl : 0
            position: fx.mtype === "sweep" ? Qt.vector3d(a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f) : Qt.vector3d(0, 0, 0)
            Repeater3D {
                model: fx.info && (fx.mtype === "sweep" || fx.mtype === "none") ? 1 : 0
                delegate: Component { Scenery { info: fx.info; look: fx.look } }
            }
        }
    }

    // the Model: body, folding roof and (if it has them) wheels that turn, steer and glow when braking. Each part is
    // told which model item it belongs to (item) and how it is drawn (look), so several models can stand in the scene.
    component ModelPart: Part {
        required property string modelData
        property var item
        readonly property string group: modelData.split("_")[0]
        readonly property string key: view.tail(modelData)
        readonly property var lk: view.modelLooks[key] || view.modelLooks.trim
        readonly property bool lit: (key === "headlights" && view.car.headOn) || (key === "taillights" && view.car.tailOn)
            || (key === "indicatorsl" && view.car.leftOn) || (key === "indicatorsr" && view.car.rightOn)
            || (key === "reverselamps" && view.car.reverseOn)
        property real tieGlow: -1                 // a Tie_<value>_glow part: how brightly it glows (0 .. 1)
        property real tieTint: -1                 // a Tie_<value>_colour part: how far it shifts to the highlight colour (0 .. 1)
        file: item.dir + "/" + modelData
        readonly property var mp: view.mapOf(item, key)
        picture: mp ? item.dir + "/" + mp.file : ""; bumps: mp !== null && mp.bumps === true
        property string tintTo: ""
        property var cols: ({})                   // this model's own colours (Studio: Colours under the model), by material
        readonly property color baseSolid: cols[key] || (item.colours || {})[key] || view.car[lk[0]]
        readonly property color baseLine: cols[key] || view.car[lk[1]]
        solidColor: tieTint >= 0 ? view.shift(baseSolid, tintTo, tieTint) : baseSolid
        lineColor: tieTint >= 0 ? view.shift(baseLine, tintTo, tieTint) : baseLine
        metal: (item.metal || {})[key] !== undefined ? Number(item.metal[key]) : lk[2]
        rough: (item.rough || {})[key] !== undefined ? Number(item.rough[key]) : lk[3]       // wet skin, polished brass: model.json "rough" and "metal"
        alpha: (item.alpha || {})[key] !== undefined ? Number(item.alpha[key]) : key === "glass" ? 0.35 : key === "headlights" ? 0.55 : 1
        glow: tieGlow >= 0 ? tieGlow : (item.glow || {})[key] !== undefined && !lit ? Number(item.glow[key]) : lit ? (key === "headlights" ? 0.45 : 1) : key !== "brakes" ? 0 : group[5] === "f" ? view.car.frontGlow : view.car.rearGlow
        glowColor: key === "brakes" ? view.car.carTaillights : cols[key] || (item.colours || {})[key] || view.car[lk[0]]      // in the part's own colour
    }
    component Group: Repeater3D {
        id: grp
        property string name
        property var item                                // the model item this group belongs to
        property int look: 0                             // how it is drawn: 0 solid, 1 outline, 2 mesh
        property var cols: ({})                          // the model's own colours by material
        property real glow: -1                           // tied parts that glow: how brightly
        property real tint: -1                           // tied parts that change colour: how far
        property var spine: []                           // a bending part
        property string tintTo: ""
        model: grp.item ? grp.item.parts.filter(p => p.startsWith(name + "_")) : []
        delegate: Component { ModelPart { item: grp.item; look: grp.look; cols: grp.cols; tieGlow: grp.glow; tieTint: grp.tint; tintTo: grp.tintTo; spine: grp.spine } }   // Qt 6.4 needs the explicit Component for an inline component type
    }
    component Wheel: Node {
        id: wheel
        property string corner
        property var item
        property int look: 0
        property var cols: ({})
        readonly property var at: (wheel.item && wheel.item.wheels || {})[corner] || [0, 0, 0]
        position: Qt.vector3d(at[0], at[1], at[2])
        eulerRotation.y: corner[0] === "f" ? view.car.steerDeg : 0
        Node {
            eulerRotation.x: view.car.spinDeg
            Group { name: "wheel" + wheel.corner; item: wheel.item; look: wheel.look; cols: wheel.cols }
        }
    }
    // one whole model: slides on the front axle in a DSC slide, swings into bends, folds its roof, follows the car's
    // values (ties), runs its jointed parts (behaviour) and turns its wheels. item is a model from the models folder.
    component CarModel: Node {
        id: cm
        property var item
        property int look: 0
        property var cols: ({})                  // this copy's own colours by material
        property var whole: null
        visible: cm.item !== null && cm.item !== undefined
        z: 1.35
        eulerRotation.y: -view.car.slide * 180 / Math.PI
        Node {
            z: -1.35
          Node {
            // the whole model swinging into bends (move.yaw), leaning into them (move.tilt) and lifting or
            // dipping its nose as it speeds up or slows (move.pitch): model.json "move", from Move_ objects.
            // It turns about a point 0.5 m up in the middle of the model.
            readonly property var mv: cm.item && cm.item.move ? cm.item.move : ({})
            y: 0.5
            eulerRotation: Qt.vector3d(-8 * (mv.pitch || 0) * view.car.pitchK, -20 * (mv.yaw || 0) * view.car.yawK,
                                       25 * (mv.tilt || 0) * view.car.leanK)
           Node {
            y: -0.5
           Node {                           // the whole model's own actions (the Model editor: "whole" in its behaviour), about a point of its own
            readonly property var w: cm.whole
            readonly property var at: cm.item && cm.item.behaviour && cm.item.behaviour.whole ? cm.item.behaviour.whole.pivot || [0, 0, 0] : [0, 0, 0]
            position: w ? Qt.vector3d(at[0] + w.move[0], at[1] + w.move[1], at[2] + w.move[2]) : Qt.vector3d(at[0], at[1], at[2])
            eulerRotation: w ? Qt.vector3d(w.rot[0], w.rot[1], w.rot[2]) : Qt.vector3d(0, 0, 0)
            scale: w ? Qt.vector3d(w.size[0], w.size[1], w.size[2]) : Qt.vector3d(1, 1, 1)
            visible: w ? w.visible : true
           Node {
            position: Qt.vector3d(-parent.at[0], -parent.at[1], -parent.at[2])
            Group { name: "body"; item: cm.item; look: cm.look; cols: cm.cols }
            Node {                          // soft top folds down and back
                visible: view.car.fold < 0.98
                readonly property real e: view.car.fold * view.car.fold * (3 - 2 * view.car.fold)
                position: Qt.vector3d(0, 0.84 * e, -0.84 * e)
                scale: Qt.vector3d(1, Math.max(0.02, 1 - e), 1 - 0.7 * e)
                Group { name: "roof"; item: cm.item; look: cm.look; cols: cm.cols }
            }
            Repeater3D {                    // parts tied to the car's values (Tie_<value>_<action>)
                model: cm.item && cm.item.ties ? cm.item.ties : []
                delegate: Component {
                    TieXform {
                        id: mtx
                        required property var modelData
                        tie: modelData
                        info: cm.item
                        Group { name: mtx.tie.group; item: cm.item; look: cm.look; cols: cm.cols; glow: mtx.glow; tint: mtx.tint; tintTo: mtx.tintTo }
                    }
                }
            }
            Node {                          // jointed parts run by model.json "behaviour"
                id: rig
                readonly property var spec: cm.item && cm.item.behaviour ? cm.item.behaviour : null
                property var memory: ({})
                property var frame: []
                function tick() {
                    if (spec) frame = Behaviour.step(spec, memory, view.car.vSpeed(), function(n, r) { return view.car.driveValue(n, r || null) }, 0.033,
                                                          function(n, r) { return view.car.fullSeconds(n, r || null) })
                    cm.whole = memory.whole || null
                }
                onSpecChanged: { memory = ({}); frame = []; cm.whole = null; tick() }
                Component.onCompleted: tick()
                Timer { interval: 33; repeat: true; running: rig.spec !== null && view.car.visible && !view.car.still; onTriggered: rig.tick() }
                Repeater3D {
                    model: rig.spec ? rig.spec.parts : []
                    delegate: Component {
                        Node {
                            readonly property var f: rig.frame[index]
                            visible: f ? f.visible : false
                            position: f ? Qt.vector3d(f.p[0], f.p[1], f.p[2]) : Qt.vector3d(0, 0, 0)
                            rotation: f ? Qt.quaternion(f.q[0], f.q[1], f.q[2], f.q[3]) : Qt.quaternion(1, 0, 0, 0)
                            scale: f ? Qt.vector3d(f.size[0], f.size[1], f.size[2]) : Qt.vector3d(1, 1, 1)
                            Group { tint: f ? f.tint : -1; tintTo: f ? f.tintCol : ""; name: modelData.group; item: cm.item; look: cm.look; cols: cm.cols; glow: f ? f.glow : -1; spine: f && f.spine ? f.spine : [] }
                        }
                    }
                }
            }
            Node {
                visible: cm.item !== null && cm.item !== undefined && cm.item.wheels !== undefined
                Wheel { corner: "fl"; item: cm.item; look: cm.look; cols: cm.cols }
                Wheel { corner: "fr"; item: cm.item; look: cm.look; cols: cm.cols }
                Wheel { corner: "rl"; item: cm.item; look: cm.look; cols: cm.cols }
                Wheel { corner: "rr"; item: cm.item; look: cm.look; cols: cm.cols }
            }
           }
           }
           }
          }
        }
    }

    // the same view as before: 7 m from a point 0.6 m above the road
    PerspectiveCamera {
        id: cam
        z: 7
        clipNear: 0.5
        clipFar: 40
        fieldOfView: 2 * Math.atan(view.height / (14 * Math.max(1, Math.min(view.width / 4.6, view.height / 3.0)))) * 180 / Math.PI
    }
    // S3n: sun and moon. The light follows the device's clock: the sun comes from the left in the morning, from high
    // in the middle at noon and from the right in the evening (as if the view faces south), low and warm near sunrise
    // and sunset; after dark a dim cool moonlight and a bluish fill take over. A soft light from the camera's side
    // keeps the side facing you from going black. (The Studio's Test Drive can set the time of day.)
    property real skyNow: Date.now()
    Timer { interval: 60000; running: view.visible; repeat: true; onTriggered: view.skyNow = Date.now() }
    readonly property real hourSet: (typeof Drive !== "undefined" && Drive && Drive.active && Drive.hour >= 0) ? Drive.hour : -1
    readonly property var sun: SM.at(new Date(skyNow), hourSet)
    readonly property real day: SM.dayAmount(sun.el)
    readonly property real low: Math.max(0, Math.min(1, 1 - (sun.el - 2) / 18))          // 1 near the horizon: warm light
    DirectionalLight {                       // the sun
        eulerRotation.x: -Math.max(8, Math.min(70, view.sun.el))
        eulerRotation.y: Math.max(-75, Math.min(75, view.sun.az))
        brightness: 1.45 * view.day
        visible: view.day > 0.01
        color: Qt.rgba(1, 1 - 0.25 * view.low, 1 - 0.5 * view.low, 1)
        ambientColor: Qt.rgba(0.2 + 0.16 * view.day, 0.22 + 0.14 * view.day, 0.32 + 0.06 * view.day, 1)
    }
    DirectionalLight {                       // the moon: high, opposite the sun's side, dim and cool
        eulerRotation.x: -40
        eulerRotation.y: Math.max(-50, Math.min(50, -view.sun.az * 0.5))
        brightness: 0.55 * (1 - view.day)
        visible: view.day < 0.99
        color: Qt.rgba(0.62, 0.72, 1.0, 1)
        ambientColor: Qt.rgba(0.2, 0.24, 0.36, 1)
    }
    DirectionalLight {                       // soft fill from the camera's side
        eulerRotation.x: -15
        eulerRotation.y: 0
        brightness: 0.25 + 0.15 * view.day
        color: view.day > 0.5 ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0.7, 0.78, 1, 1)
    }

    // Every slot sits in one of these. The sliders in the Studio move it (metres), turn it (degrees) and resize it from
    // the ground point under the middle of the car. It is fixed to the road, so it keeps its place as the camera orbits.
    // A repeating item moves as a whole row. moveOnly (props): only move it here; each prop is turned and resized about
    // its own foot by its PropRow.
    component Placed: Node {
        id: pl
        property var place
        default property alias content: leaf.data
        property bool moveOnly: false
        Node {
            eulerRotation.x: view.car.pitch * 180 / Math.PI
            Node {
                eulerRotation.y: view.car.yaw * 180 / Math.PI
                Node {
                    y: -0.6                           // the ground under the middle of the car
                    // S3u: the whole scene's own position, turn and size (Style tab > Position and size (everything)),
                    // around the same centre point, so everything moves together and each item keeps its own place in it
                    Node {
                    readonly property var gp: view.car.scenePlace
                    position: gp ? Qt.vector3d(-gp.x, gp.y, -gp.z) : Qt.vector3d(0, 0, 0)
                    eulerRotation: gp ? Qt.vector3d(-gp.rx, gp.ry, -gp.rz) : Qt.vector3d(0, 0, 0)
                    scale: gp ? Qt.vector3d(gp.scale, gp.scale, gp.scale) : Qt.vector3d(1, 1, 1)
                    // fixed to the road, so it keeps its place from every camera angle. x is right and z is back as
                    // seen from behind the car (the model's front is +z), hence the minus signs
                    Node {
                        position: pl.place ? Qt.vector3d(-pl.place.x, pl.place.y, -pl.place.z) : Qt.vector3d(0, 0, 0)
                        eulerRotation: !pl.moveOnly && pl.place ? Qt.vector3d(-pl.place.rx, pl.place.ry, -pl.place.rz) : Qt.vector3d(0, 0, 0)
                        scale: !pl.moveOnly && pl.place ? Qt.vector3d(pl.place.scale, pl.place.scale, pl.place.scale) : Qt.vector3d(1, 1, 1)
                        Node { id: leaf }
                    }
                    }
                }
            }
        }
    }

    // Each section can be stacked up to 5 times (ZcSlots.js "Stacking"): view.car.stackOf gives the copies that exist
    // ("ground", "ground-2" ...) and view.car.slotState what each one is set to. Every copy has its own item, look and place.
    Repeater3D {                                        // the ground
        model: view.car.stackOf("ground")
        delegate: Component {
            Placed {
                id: gr
                readonly property var s: view.car.slotState(modelData)
                place: gr.s.place
                Strip { visible: gr.s.on; info: gr.s.item; look: gr.s.look; side: 0 }
            }
        }
    }
    Repeater3D {                                        // the edging
        model: view.car.stackOf("edging")
        delegate: Component {
            Placed {
                id: eg
                readonly property var s: view.car.slotState(modelData)
                place: eg.s.place
                Repeater3D {
                    model: eg.s.on && eg.s.item ? view.sides(eg.s.side) : []
                    delegate: Component { Strip { info: eg.s.item; look: eg.s.look; side: modelData } }
                }
            }
        }
    }
    // Props: each side that is switched on has its own position, turn and size
    component PropStack: Node {
        id: ps
        property string base
        Repeater3D {
            model: view.car.stackOf(ps.base)
            delegate: Component {
                Node {
                    id: pw
                    readonly property var s: view.car.slotState(modelData)
                    Repeater3D {
                        model: pw.s.on && pw.s.item ? view.sidesOf(pw.s.left, pw.s.right) : []
                        delegate: Component {
                            Placed {
                                id: sd
                                moveOnly: true
                                place: modelData > 0 ? pw.s.placeL : pw.s.placeR
                                PropRow { info: pw.s.item; look: pw.s.look; side: modelData; place: sd.place
                                          spacing: pw.s.spacing; repeat: pw.s.repeat }
                            }
                        }
                    }
                }
            }
        }
    }
    PropStack { base: "prop1" }
    PropStack { base: "prop2" }
    Repeater3D {                                        // the models
        model: view.car.stackOf("model")
        delegate: Component {
            Placed {
                id: mp
                readonly property var s: view.car.slotState(modelData)
                visible: mp.s.on                        // S3u: the model can be switched off (props and effects stay)
                place: view.onRoad(mp.s.place, mp.s.wander, index)
                CarModel { item: mp.s.item; look: mp.s.look; cols: mp.s.cols }
            }
        }
    }
    // the effects
    component FxStack: Node {
        id: fs
        property string base
        Repeater3D {
            model: view.car.stackOf(fs.base)
            delegate: Component {
                Placed {
                    id: fp
                    readonly property var s: view.car.slotState(modelData)
                    place: fp.s.place
                    Node {
                        visible: fp.s.on && fp.s.item !== null
                        FxItem { info: fp.s.item; look: fp.s.look; spacing: fp.s.spacing }
                    }
                }
            }
        }
    }
    FxStack { base: "fx1" }
    FxStack { base: "fx2" }
}
