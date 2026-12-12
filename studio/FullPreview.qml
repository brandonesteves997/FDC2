import QtQuick
import QtQuick.Window
import E85
import "UiStyle.js" as S

// S3: Preview. The theme full screen, like a film: everything black apart from the head-unit screen, which runs
// exactly as in the car (its own side menu and touch). Esc closes it. A see-through test menu floats on top: drag it
// by its title bar, fold it to just the bar, and use it to play drives or set values (the built-in simulator).
Window {
    id: fp
    property var prof: ({})
    property int pxW: 3840
    property int pxH: 1100
    property bool menuFolded: false
    title: "E85 head unit preview - " + (prof.name || "")
    color: "#000000"
    visible: false
    function show() {
        Drive.active = true
        visible = true
        showFullScreen()
        menu.x = 24; menu.y = 24
        keyCatcher.forceActiveFocus()
    }
    function close2() { visible = false }
    readonly property var v: Drive.values

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: fp.close2()
        Keys.onSpacePressed: { if (Drive.scenario !== "") Drive.playing ? Drive.pause() : Drive.play() }
    }
    Shortcut { sequence: "Esc"; onActivated: fp.close2() }

    Loader {
        active: fp.visible
        anchors.centerIn: parent
        readonly property real fk: Math.min(fp.width / fp.pxW, fp.height / fp.pxH)
        width: fp.pxW * fk; height: fp.pxH * fk
        // drawn at the size it is seen (not at 3840 x 1100 then shrunk), so it stays smooth without a graphics card
        sourceComponent: HeadUnitScreen {
            width: Math.round(fp.pxW * (parent ? parent.fk : 1)); height: Math.round(fp.pxH * (parent ? parent.fk : 1))
            allowEditor: false; previewOnly: true; showMenu: true
        }
    }

    // ---------------- the floating test menu (see-through, movable, foldable)
    Rectangle {
        id: menu
        width: 360
        height: fp.menuFolded ? bar.height : Math.min(fp.height - 48, bar.height + body.height + 16)
        radius: 10
        color: Qt.rgba(0.07, 0.09, 0.12, 0.78)
        border.color: Qt.rgba(1, 1, 1, 0.18)
        clip: true
        Rectangle {
            id: bar
            width: parent.width; height: 38; radius: 10
            color: Qt.rgba(0.30, 0.60, 1.0, 0.30)
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "☰  TEST  (drag me)"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
            MouseArea {
                anchors.fill: parent
                drag.target: menu; drag.axis: Drag.XAndYAxis
                drag.minimumX: 0; drag.maximumX: fp.width - menu.width
                drag.minimumY: 0; drag.maximumY: fp.height - bar.height
                cursorShape: Qt.SizeAllCursor
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                SmallBtn { label: fp.menuFolded ? "▾" : "▴"; onClicked: fp.menuFolded = !fp.menuFolded }
                SmallBtn { label: "Esc ✕"; onClicked: fp.close2() }
            }
        }
        Flickable {
            visible: !fp.menuFolded
            y: bar.height + 8; x: 10; width: parent.width - 20; height: parent.height - bar.height - 16
            contentHeight: body.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: parent.width; spacing: 8
                Text { text: "DRIVES"; color: S.dim; font.pixelSize: 11; font.bold: true }
                Flow {
                    width: parent.width; spacing: 4
                    Repeater {
                        model: Drive.scenarios
                        SmallBtn { required property var modelData; label: modelData.name; lit: Drive.scenario === modelData.key
                                   onClicked: { Drive.load(modelData.key); Drive.play() } }
                    }
                }
                Row {
                    spacing: 6
                    SmallBtn { label: Drive.playing ? "Pause" : "Play"; lit: Drive.playing; onClicked: Drive.playing ? Drive.pause() : Drive.play() }
                    Repeater {
                        model: [0.5, 1, 2, 4]
                        SmallBtn { required property var modelData; label: modelData + "x"; lit: Drive.rate === modelData; onClicked: Drive.rate = modelData }
                    }
                }
                Item {
                    id: scrub
                    width: parent.width; height: 22
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.15) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (Drive.length > 0 ? Drive.position / Drive.length : 0); height: 6; radius: 3; color: S.accent }
                    MouseArea {
                        anchors.fill: parent; enabled: Drive.scenario !== ""; preventStealing: true
                        onPressed: (m) => { Drive.pause(); Drive.seek(Math.max(0, Math.min(1, m.x / scrub.width)) * Drive.length) }
                        onPositionChanged: (m) => { if (pressed) Drive.seek(Math.max(0, Math.min(1, m.x / scrub.width)) * Drive.length) }
                    }
                }
                Text { width: parent.width; elide: Text.ElideRight; text: Drive.scenario !== "" ? "Now: " + (Drive.step || "-") : "Pick a drive, or use the sliders"; color: "#FFFFFF"; font.pixelSize: 12 }
                Text { text: "SWITCHES"; color: S.dim; font.pixelSize: 11; font.bold: true }
                Flow {
                    width: parent.width; spacing: 4
                    SmallBtn { label: "Night"; lit: (fp.v.dimmer || 0) > 0; onClicked: { var n = !((fp.v.dimmer || 0) > 0); Drive.set("lowbeam", n); Drive.set("dimmer", n ? 160 : 0) } }
                    Repeater {
                        model: [{ k: "sport", n: "Sport" }, { k: "reverse", n: "Reverse" }, { k: "left", n: "Left" }, { k: "right", n: "Right" },
                                { k: "hazard", n: "Hazard" }, { k: "high", n: "Main beam" }, { k: "handbrake", n: "Handbrake" }, { k: "mil", n: "Engine" }]
                        SmallBtn { required property var modelData; label: modelData.n; lit: fp.v[modelData.k] === true; onClicked: Drive.set(modelData.k, !(fp.v[modelData.k] === true)) }
                    }
                    SmallBtn { label: "CarPlay"; lit: Projection.state !== "idle"; onClicked: Drive.mockCarPlay(Projection.state === "idle") }
                }
                Text { text: "VALUES"; color: S.dim; font.pixelSize: 11; font.bold: true }
                Repeater {
                    model: [{ k: "rpm", n: "Rpm", lo: 0, hi: 7500, d: 0, u: "" }, { k: "speed", n: "Speed", lo: 0, hi: 160, d: 0, u: "mph" },
                            { k: "coolant", n: "Coolant", lo: -20, hi: 140, d: 0, u: "°C" }, { k: "oil", n: "Oil", lo: -20, hi: 160, d: 0, u: "°C" },
                            { k: "fuel", n: "Fuel", lo: 0, hi: 100, d: 0, u: "%" }, { k: "volt", n: "Battery", lo: 9, hi: 16, d: 1, u: "V" },
                            { k: "boost", n: "Boost", lo: -1, hi: 2.5, d: 2, u: "bar" }, { k: "steer", n: "Steering", lo: -360, hi: 360, d: 0, u: "°" }]
                    Item {
                        id: vrow
                        required property var modelData
                        width: body.width; height: 34
                        readonly property real cur: fp.v[modelData.k] !== undefined ? Number(fp.v[modelData.k]) : modelData.lo
                        Text { y: 0; text: vrow.modelData.n; color: "#FFFFFF"; font.pixelSize: 12 }
                        Text { anchors.right: parent.right; y: 0; text: vrow.cur.toFixed(vrow.modelData.d) + " " + vrow.modelData.u; color: S.dim; font.pixelSize: 12 }
                        Item {
                            id: tr
                            y: 18; width: parent.width; height: 14
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.15) }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (vrow.cur - vrow.modelData.lo) / (vrow.modelData.hi - vrow.modelData.lo); height: 6; radius: 3; color: S.accent }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width * (vrow.cur - vrow.modelData.lo) / (vrow.modelData.hi - vrow.modelData.lo) - 7
                                        width: 14; height: 14; radius: 7; color: "#FFFFFF" }
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -6; preventStealing: true
                                function at(mx) { return vrow.modelData.lo + Math.max(0, Math.min(1, mx / tr.width)) * (vrow.modelData.hi - vrow.modelData.lo) }
                                onPressed: (m) => Drive.set(vrow.modelData.k, at(m.x))
                                onPositionChanged: (m) => { if (pressed) Drive.set(vrow.modelData.k, at(m.x)) }
                            }
                        }
                    }
                }
                SmallBtn { label: "Reset (engine running, parked)"; onClicked: { Drive.reset(); Drive.active = true } }
            }
        }
    }

    component SmallBtn: Rectangle {
        id: sb
        property string label: ""
        property bool lit: false
        signal clicked()
        height: 28; width: sbt.implicitWidth + 16; radius: 5
        color: lit ? S.accent : (sbm.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.10))
        border.color: Qt.rgba(1, 1, 1, 0.2)
        Text { id: sbt; anchors.centerIn: parent; text: sb.label; color: "#FFFFFF"; font.pixelSize: 12 }
        MouseArea { id: sbm; anchors.fill: parent; hoverEnabled: true; onClicked: sb.clicked() }
    }
}
