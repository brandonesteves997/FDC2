import QtQuick
import QtQuick3D
import E85Car3D

// The model widget's 3D scene: the Model driving along on a Ground, with an Edging down the sides and two Props
// repeated beside the road. Every item comes from the models folder (models/model, ground, edging, prop; see the
// README in each) and is drawn Solid, as an Outline or as a Mesh. ZCar.qml works out the motion (speed, steering,
// slide, roof, brakes, camera) and the settings, and draws the effects (speed lines, smoke, ground ring) behind it.
// Loaded only in builds that have Qt Quick 3D.
View3D {
    id: view
    property var car                          // the ZCar widget
    readonly property real half: car.groundItem && Number(car.groundItem.width) > 0 ? Number(car.groundItem.width) / 2 : 2.4

    // where the road goes: straight behind the car, bending ahead of it with the steering (as the old drawn road)
    // On a straight road nothing bends: ground and edging pieces are then moved as a whole instead of having every
    // point re-placed each frame (much less work, and most driving is straight)
    readonly property bool straight: Math.abs(car.turn) < 0.003
    function bendX(z) { return z > 0 ? -car.turn * z * z * 0.035 : 0 }
    function bendA(z) { return z > 0 ? Math.atan(-car.turn * 0.07 * z) * 180 / Math.PI : 0 }
    function tail(name) { return name.slice(name.indexOf("_") + 1, -4) }     // body_paint.bin -> paint
    function sides(s) { return s === "left" ? [1] : (s === "right" ? [-1] : [1, -1]) }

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
        geometry: CarMesh { part: pt.file; style: pt.look; crease: 30
                            placed: pt.placed; originX: pt.originX; originZ: pt.originZ; mirrorX: pt.mirrorX
                            bend: pt.placed && !view.straight ? -view.car.turn * 0.035 : 0 }
        PrincipledMaterial {
            id: solidMat
            baseColor: pt.solidColor
            metalness: pt.metal
            roughness: pt.rough
            cullMode: Material.NoCulling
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

    // one copy of a scenery item (ground tile, edging piece, prop)
    component Scenery: Node {
        id: sc
        property var info
        property int look: 0
        property bool placed: false               // ground and edging: laid and bent point by point
        property real originX: 0
        property real originZ: 0
        property bool mirrorX: false
        Repeater3D {
            model: sc.info ? sc.info.parts : []
            delegate: Component {
                Part {
                    readonly property string key: view.tail(modelData)
                    file: sc.info.dir + "/" + modelData
                    look: sc.look
                    placed: sc.placed; originX: sc.originX; originZ: sc.originZ; mirrorX: sc.mirrorX
                    solidColor: key === "lines" ? view.car.roadMarks : key === "stripe" ? view.car.carPaint
                              : key === "lamp" ? view.car.carHeadlights
                              : ((sc.info.colours || {})[key] || view.sceneryColours[key] || view.car.roadMarks)
                    lineColor: key === "stripe" ? view.car.carPaint : view.car.roadMarks
                    rough: 0.8
                    glow: key === "lamp" && view.car.headOn ? 1 : 0
                    glowColor: view.car.carHeadlights
                }
            }
        }
    }

    // a ground (side 0) or edging (side 1 left, -1 right, mirrored) repeated along the road, scrolling as the model drives
    component Strip: Node {
        id: st
        property var info
        property int look: 0
        property real side: 0
        readonly property real len: Math.max(0.2, Number(st.info ? st.info.length : 2) || 2)
        Repeater3D {
            model: st.info ? Math.ceil(22 / st.len) + 1 : 0
            delegate: Component {
                Scenery {
                    // each piece is laid at its distance down the road and every point bent with the road there, so
                    // neighbouring pieces share their ends exactly however sharp the bend (see CarMesh)
                    info: st.info; look: st.look
                    placed: true
                    readonly property real at: -4 + index * st.len - ((view.car.dist % st.len) + st.len) % st.len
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
        readonly property real gap: Math.max(1, pr.spacing)
        readonly property real out: Number(pr.info && pr.info.offset !== undefined ? pr.info.offset : 1)
        Repeater3D {
            model: pr.info ? Math.ceil(22 / pr.gap) + 1 : 0
            delegate: Component {
                Node {
                    readonly property real z: -4 + index * pr.gap - ((view.car.dist % pr.gap) + pr.gap) % pr.gap
                    position: Qt.vector3d(pr.side * (view.half + pr.out) + view.bendX(z), 0, z)
                    eulerRotation.y: view.bendA(z)
                    scale: Qt.vector3d(pr.side < 0 ? -1 : 1, 1, 1)
                    Scenery { info: pr.info; look: pr.look }
                }
            }
        }
    }

    // the Model: body, folding roof and (if it has them) wheels that turn, steer and glow when braking
    component ModelPart: Part {
        required property string modelData
        readonly property string group: modelData.split("_")[0]
        readonly property string key: view.tail(modelData)
        readonly property var lk: view.modelLooks[key] || view.modelLooks.trim
        readonly property bool lit: (key === "headlights" && view.car.headOn) || (key === "taillights" && view.car.tailOn)
            || (key === "indicatorsl" && view.car.leftOn) || (key === "indicatorsr" && view.car.rightOn)
            || (key === "reverselamps" && view.car.reverseOn)
        property real tieGlow: -1                 // a Tie_<value>_glow part: how brightly it glows (0 .. 1)
        file: view.car.modelItem.dir + "/" + modelData
        look: view.car.modelLook
        solidColor: (view.car.modelItem.colours || {})[key] || view.car[lk[0]]
        lineColor: view.car[lk[1]]
        metal: lk[2]
        rough: lk[3]
        alpha: key === "glass" ? 0.35 : key === "headlights" ? 0.55 : 1
        glow: tieGlow >= 0 ? tieGlow : lit ? (key === "headlights" ? 0.45 : 1) : key !== "brakes" ? 0 : group[5] === "f" ? view.car.frontGlow : view.car.rearGlow
        glowColor: key === "brakes" ? view.car.carTaillights : view.car[lk[0]]
    }
    component Group: Repeater3D {
        id: grp
        property string name
        property real glow: -1                           // tied parts that glow: how brightly
        model: view.car.modelItem ? view.car.modelItem.parts.filter(p => p.startsWith(name + "_")) : []
        delegate: Component { ModelPart { tieGlow: grp.glow } }   // Qt 6.4 needs the explicit Component for an inline component type
    }
    // A part tied to one of the car's values (model.json "ties", from objects named Tie_<value>_<action>): it moves
    // about its pivot as the value changes. stretch: longer backwards; grow: bigger; spin: turns like a propeller;
    // roll: turns like a wheel; turn: swings left and right; tilt: leans forwards and back; lean: leans side to side;
    // glow: lights up; show / hide: appears or goes.
    component TiePart: Node {
        id: tp
        property var tie
        readonly property real v: view.car.tieValue(tie.value)
        readonly property real a: Math.min(1, Math.abs(v))
        readonly property real angle: (tie.value === "rpm" ? view.car.rpmSpin : view.car.spin) * 180 / Math.PI
        position: Qt.vector3d(tie.at[0], tie.at[1], tie.at[2])
        visible: tie.action === "show" ? a > 0.5 : tie.action === "hide" ? a <= 0.5 : true
        scale: tie.action === "stretch" ? Qt.vector3d(1, 1, 0.3 + 1.2 * a)
             : tie.action === "grow" ? Qt.vector3d(0.3 + 1.2 * a, 0.3 + 1.2 * a, 0.3 + 1.2 * a) : Qt.vector3d(1, 1, 1)
        eulerRotation: tie.action === "spin" ? Qt.vector3d(0, 0, angle)
                     : tie.action === "roll" ? Qt.vector3d(angle, 0, 0)
                     : tie.action === "turn" ? Qt.vector3d(0, -30 * v, 0)
                     : tie.action === "tilt" ? Qt.vector3d(30 * v, 0, 0)
                     : tie.action === "lean" ? Qt.vector3d(0, 0, 30 * v) : Qt.vector3d(0, 0, 0)
        Group { name: tp.tie.group; glow: tp.tie.action === "glow" ? tp.a : -1 }
    }
    component Wheel: Node {
        id: wheel
        property string corner
        readonly property var at: (view.car.modelItem && view.car.modelItem.wheels || {})[corner] || [0, 0, 0]
        position: Qt.vector3d(at[0], at[1], at[2])
        eulerRotation.y: corner[0] === "f" ? view.car.steerDeg : 0
        Node {
            eulerRotation.x: view.car.spinDeg
            Group { name: "wheel" + wheel.corner }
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
    DirectionalLight { eulerRotation.x: -50; eulerRotation.y: 30; brightness: 1.3; ambientColor: Qt.rgba(0.35, 0.35, 0.38, 1) }
    DirectionalLight { eulerRotation.x: -20; eulerRotation.y: -140; brightness: 0.6 }

    Node {
        eulerRotation.x: view.car.pitch * 180 / Math.PI
        Node {
            eulerRotation.y: view.car.yaw * 180 / Math.PI
            Node {
                y: -0.6
                // the scenery
                Strip { visible: view.car.groundOn; info: view.car.groundItem; look: view.car.groundLook; side: 0 }
                Repeater3D {
                    model: view.car.edgingOn && view.car.edgingItem ? view.sides(view.car.edgingSide) : []
                    delegate: Component { Strip { info: view.car.edgingItem; look: view.car.edgingLook; side: modelData } }
                }
                Repeater3D {
                    model: view.car.prop1On && view.car.prop1Item ? view.sides(view.car.prop1Side) : []
                    delegate: Component { PropRow { info: view.car.prop1Item; look: view.car.prop1Look; side: modelData; spacing: view.car.prop1Spacing } }
                }
                Repeater3D {
                    model: view.car.prop2On && view.car.prop2Item ? view.sides(view.car.prop2Side) : []
                    delegate: Component { PropRow { info: view.car.prop2Item; look: view.car.prop2Look; side: modelData; spacing: view.car.prop2Spacing } }
                }
                // the model
                Node {                                  // DSC slide, pivoting on the front axle
                    visible: view.car.modelItem !== null
                    z: 1.35
                    eulerRotation.y: -view.car.slide * 180 / Math.PI
                    Node {
                        z: -1.35
                      Node {
                        // the whole model swinging into bends (move.yaw), leaning into them (move.tilt) and lifting or
                        // dipping its nose as it speeds up or slows (move.pitch): model.json "move", from Move_ objects.
                        // It turns about a point 0.5 m up in the middle of the model.
                        readonly property var mv: view.car.modelItem && view.car.modelItem.move ? view.car.modelItem.move : ({})
                        y: 0.5
                        eulerRotation: Qt.vector3d(-8 * (mv.pitch || 0) * view.car.pitchK, -20 * (mv.yaw || 0) * view.car.yawK,
                                                   25 * (mv.tilt || 0) * view.car.leanK)
                       Node {
                        y: -0.5
                        Group { name: "body" }
                        Node {                          // soft top folds down and back
                            visible: view.car.fold < 0.98
                            readonly property real e: view.car.fold * view.car.fold * (3 - 2 * view.car.fold)
                            position: Qt.vector3d(0, 0.84 * e, -0.84 * e)
                            scale: Qt.vector3d(1, Math.max(0.02, 1 - e), 1 - 0.7 * e)
                            Group { name: "roof" }
                        }
                        Repeater3D {                    // parts tied to the car's values (Tie_<value>_<action>)
                            model: view.car.modelItem && view.car.modelItem.ties ? view.car.modelItem.ties : []
                            delegate: Component { TiePart { tie: modelData } }
                        }
                        Node {
                            visible: view.car.modelItem !== null && view.car.modelItem.wheels !== undefined
                            Wheel { corner: "fl" }
                            Wheel { corner: "fr" }
                            Wheel { corner: "rl" }
                            Wheel { corner: "rr" }
                        }
                       }
                      }
                        Model {                         // hologram scan: a bright slice sweeping nose to tail
                            visible: view.car.fxScan
                            source: "#Rectangle"
                            readonly property real span: 4.4
                            z: 2.2 - ((view.car.t * 1.6) % span)
                            y: 0.65
                            scale: Qt.vector3d(0.019, 0.013, 1)
                            materials: DefaultMaterial {
                                lighting: DefaultMaterial.NoLighting
                                cullMode: Material.NoCulling
                                diffuseColor: view.car.carHighlight
                                opacity: 0.35
                            }
                        }
                    }
                }
            }
        }
    }
}
