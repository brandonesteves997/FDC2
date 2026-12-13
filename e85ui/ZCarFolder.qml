import QtQuick
import QtQuick3D
import E85Car3D

// A solid car from the models folder (see models/README.md). ZCar.qml draws the road and scenery and hands this view its own camera and
// motion values, so both cars behave the same. Loaded only in builds that have Qt Quick 3D.
View3D {
    id: view
    property var car        // the ZCar widget
    property var info       // its entry in CarModels

    // colour key (end of the file name) -> [ZCar colour property, metalness, roughness]
    readonly property var looks: ({
        paint: ["solidPaint", 0.35, 0.3], roof: ["solidRoof", 0, 0.85], wheels: ["solidWheels", 0.35, 0.3],
        rims: ["solidWheels", 0.35, 0.3], tyres: ["solidTyres", 0, 0.85], brakes: ["solidBrakes", 0, 0.5],
        glass: ["solidGlass", 0, 0.05], interior: ["solidInterior", 0, 0.85], seats: ["solidSeats", 0, 0.85],
        trim: ["solidTrim", 0, 0.5], chrome: ["solidChrome", 0.7, 0.2], exhaust: ["solidExhaust", 0, 0.5],
        mirror: ["solidMirrors", 0.35, 0.3], headlights: ["carHeadlights", 0, 0.3], taillights: ["carTaillights", 0, 0.5],
        indicatorsl: ["carSignal", 0, 0.5], indicatorsr: ["carSignal", 0, 0.5], reverselamps: ["carReverse", 0, 0.5] })
    camera: cam
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        antialiasingMode: SceneEnvironment.MSAA
        antialiasingQuality: SceneEnvironment.Medium
    }

    component PartMaterial: PrincipledMaterial {
        property bool lit: false
        property color glowColor: baseColor
        property real glow: lit ? 1 : 0
        cullMode: Material.NoCulling
        roughness: 0.5
        emissiveFactor: Qt.vector3d(glowColor.r * glow, glowColor.g * glow, glowColor.b * glow)
    }
    component CarPart: Model {
        id: part
        required property string modelData              // e.g. wheelfl_tyres.bin
        readonly property string group: modelData.split("_")[0]
        readonly property string key: modelData.slice(group.length + 1, -4)
        readonly property var look: view.looks[key] || view.looks.trim
        readonly property bool lit: (key === "headlights" && view.car.headOn) || (key === "taillights" && view.car.tailOn)
            || (key === "indicatorsl" && view.car.leftOn) || (key === "indicatorsr" && view.car.rightOn)
            || (key === "reverselamps" && view.car.reverseOn)
        geometry: CarMesh { part: view.info.dir + "/" + part.modelData }
        materials: PrincipledMaterial {
            baseColor: (view.info.colours || {})[part.key] || view.car[part.look[0]]
            metalness: part.look[1]
            roughness: part.look[2]
            cullMode: Material.NoCulling
            opacity: part.key === "glass" ? 0.35 : part.key === "headlights" ? 0.55 : 1
            alphaMode: part.key === "glass" || part.key === "headlights" ? PrincipledMaterial.Blend : PrincipledMaterial.Default
            readonly property real glow: part.lit ? 1 : part.key !== "brakes" ? 0 : part.group[5] === "f" ? view.car.frontGlow : view.car.rearGlow
            readonly property color hot: part.key === "brakes" ? view.car.carTaillights : baseColor
            emissiveFactor: Qt.vector3d(hot.r * glow, hot.g * glow, hot.b * glow)
        }
    }
    component Group: Repeater3D {
        property string name
        model: view.info.parts.filter(p => p.startsWith(name + "_"))
        delegate: Component { CarPart {} }              // Qt 6.4 needs the explicit Component for an inline component type
    }
    component Wheel: Node {
        id: wheel
        property string corner
        readonly property var at: (view.info.wheels || {})[corner] || [0, 0, 0]
        position: Qt.vector3d(at[0], at[1], at[2])
        eulerRotation.y: corner[0] === "f" ? view.car.steerDeg : 0
        Node {
            eulerRotation.x: view.car.spinDeg
            Group { name: "wheel" + wheel.corner }
        }
    }
    // same view as the wireframe: 7 m from a point 0.6 m above the road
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
        eulerRotation.x: car.pitch * 180 / Math.PI
        Node {
            eulerRotation.y: car.yaw * 180 / Math.PI
            Node {
                y: -0.6
                Node {                                  // DSC slide, pivoting on the front axle
                    z: 1.35
                    eulerRotation.y: -view.car.slide * 180 / Math.PI
                    Node {
                        z: -1.35
                        Group { name: "body" }
                        Node {                          // soft top folds down and back
                            visible: view.car.fold < 0.98
                            readonly property real e: view.car.fold * view.car.fold * (3 - 2 * view.car.fold)
                            position: Qt.vector3d(0, 0.84 * e, -0.84 * e)
                            scale: Qt.vector3d(1, Math.max(0.02, 1 - e), 1 - 0.7 * e)
                            Group { name: "roof" }
                        }
                        Wheel { corner: "fl" }
                        Wheel { corner: "fr" }
                        Wheel { corner: "rl" }
                        Wheel { corner: "rr" }
                    }
                }
            }
        }
    }
}
