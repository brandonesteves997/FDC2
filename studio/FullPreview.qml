import QtQuick
import QtQuick.Window
import E85
import "UiStyle.js" as S
import "HelpText.js" as H

// S3: Preview. The theme full screen, like a film: everything black apart from the head-unit screen, which runs
// exactly as in the car (its own side menu and touch). Esc closes it. A see-through test menu floats on top: drag it
// by its title bar, fold it to just the bar, and use it to play drives or set values (the built-in simulator).
Window {
    id: fp
    property var prof: ({})
    property int pxW: 3840
    property int pxH: 1100
    property bool menuFolded: false
    title: "FDC2 OS preview - " + (prof.name || "")
    color: S.black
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
        radius: S.radius
        color: Qt.rgba(0.07, 0.09, 0.12, 0.78)
        border.color: Qt.rgba(1, 1, 1, 0.18)
        clip: true
        Rectangle {
            id: bar
            width: parent.width; height: 40; radius: S.radius
            color: Qt.rgba(0.30, 0.60, 1.0, 0.30)
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "☰  Test menu (drag to move)"; color: S.white; font.pixelSize: S.fs; font.bold: true }
            MouseArea {
                anchors.fill: parent
                drag.target: menu; drag.axis: Drag.XAndYAxis
                drag.minimumX: 0; drag.maximumX: fp.width - menu.width
                drag.minimumY: 0; drag.maximumY: fp.height - bar.height
                cursorShape: Qt.SizeAllCursor
                hoverEnabled: true
                id: barMa
            }
            UiTip { text: H.tip("fp_menu"); hovered: barMa.containsMouse && !barMa.pressed }
            Row {
                anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp1
                SmallBtn { label: fp.menuFolded ? "▾" : "▴"; tip: H.tip("fp_fold"); onClicked: fp.menuFolded = !fp.menuFolded }
                SmallBtn { label: "Close (Esc)"; tip: H.tip("fp_close"); onClicked: fp.close2() }
            }
        }
        Flickable {
            id: menuFl
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: menuFl }
            visible: !fp.menuFolded
            y: bar.height + 8; x: 10; width: parent.width - 20; height: parent.height - bar.height - 16
            contentHeight: body.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: parent.width; spacing: S.sp2
                Text { text: "Drives"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
                Flow {
                    width: parent.width; spacing: S.sp1
                    Repeater {
                        model: Drive.scenarios
                        SmallBtn { required property var modelData; label: modelData.name; lit: Drive.scenario === modelData.key; tip: modelData.hint || H.tip("td_drives")
                                   onClicked: { Drive.load(modelData.key); Drive.play() } }
                    }
                }
                Row {
                    spacing: S.sp2
                    SmallBtn { label: Drive.playing ? "Pause" : "Play"; lit: Drive.playing; tip: H.tip("td_play"); onClicked: Drive.playing ? Drive.pause() : Drive.play() }
                    Repeater {
                        model: [0.5, 1, 2, 4]
                        SmallBtn { required property var modelData; label: modelData + "x"; lit: Drive.rate === modelData; tip: H.tip("td_rate"); onClicked: Drive.rate = modelData }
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
                        // S3g: seek about 15 times a second while dragging, and once more on letting go
                        Timer { id: seekT; interval: 66; property real want: 0; onTriggered: Drive.seek(want) }
                        onPositionChanged: (m) => { if (!pressed) return; seekT.want = Math.max(0, Math.min(1, m.x / scrub.width)) * Drive.length; if (!seekT.running) { Drive.seek(seekT.want); seekT.start() } }
                        onReleased: (m) => { seekT.stop(); Drive.seek(Math.max(0, Math.min(1, m.x / scrub.width)) * Drive.length) }
                    }
                }
                Text { width: parent.width; elide: Text.ElideRight; text: Drive.scenario !== "" ? "Now: " + (Drive.step || "-") : "Pick a drive, or use the sliders"; color: S.white; font.pixelSize: S.fsSmall }
                Text { text: "Switches"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
                Flow {
                    width: parent.width; spacing: S.sp1
                    SmallBtn { label: "Night"; lit: (fp.v.dimmer || 0) > 0; tip: H.tip("td_quick"); onClicked: { var n = !((fp.v.dimmer || 0) > 0); Drive.set("lowbeam", n); Drive.set("dimmer", n ? 160 : 0) } }
                    Repeater {
                        model: [{ k: "sport", n: "Sport" }, { k: "reverse", n: "Reverse" }, { k: "left", n: "Left" }, { k: "right", n: "Right" },
                                { k: "hazard", n: "Hazard" }, { k: "high", n: "Main beam" }, { k: "handbrake", n: "Handbrake" }, { k: "mil", n: "Engine" }]
                        SmallBtn { required property var modelData; label: modelData.n; lit: fp.v[modelData.k] === true; tip: H.tipWith("td_flag", modelData.n); onClicked: Drive.set(modelData.k, !(fp.v[modelData.k] === true)) }
                    }
                    SmallBtn { label: "CarPlay"; lit: Projection.state !== "idle"; tip: H.tip("td_carplay"); onClicked: Drive.mockCarPlay(Projection.state === "idle") }
                }
                Text { text: "Values"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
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
                        Text { y: 0; text: vrow.modelData.n; color: S.white; font.pixelSize: S.fsSmall }
                        Text { anchors.right: parent.right; y: 0; text: vrow.cur.toFixed(vrow.modelData.d) + " " + vrow.modelData.u; color: S.dim; font.pixelSize: S.fsSmall }
                        Item {
                            id: tr
                            y: 18; width: parent.width; height: 14
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.15) }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (vrow.cur - vrow.modelData.lo) / (vrow.modelData.hi - vrow.modelData.lo); height: 6; radius: 3; color: S.accent }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width * (vrow.cur - vrow.modelData.lo) / (vrow.modelData.hi - vrow.modelData.lo) - 7
                                        width: 14; height: 14; radius: 7; color: S.white }
                            UiTip { text: H.tipWith("td_value", vrow.modelData.n); hovered: vma.containsMouse && !vma.pressed }
                            MouseArea {
                                id: vma
                                hoverEnabled: true
                                anchors.fill: parent; anchors.margins: -6; preventStealing: true
                                function at(mx) { return vrow.modelData.lo + Math.max(0, Math.min(1, mx / tr.width)) * (vrow.modelData.hi - vrow.modelData.lo) }
                                onPressed: (m) => Drive.set(vrow.modelData.k, at(m.x))
                                // S3g: about 15 times a second while dragging (every mouse move made the preview lag)
                                Timer { id: setT; interval: 66; property real want: 0; onTriggered: Drive.set(vrow.modelData.k, want) }
                                onPositionChanged: (m) => { if (!pressed) return; setT.want = at(m.x); if (!setT.running) { Drive.set(vrow.modelData.k, setT.want); setT.start() } }
                                onReleased: (m) => { setT.stop(); Drive.set(vrow.modelData.k, at(m.x)) }
                            }
                        }
                    }
                }
                SmallBtn { label: "Reset (engine running, parked)"; tip: H.tip("td_reset"); onClicked: { Drive.reset(); Drive.active = true } }
            }
        }
    }

    component SmallBtn: Rectangle {
        id: sb
        property string label: ""
        property bool lit: false
        property string tip: ""
        signal clicked()
        // see-through on purpose (it floats over the running screen), but sized and lettered like the kit's buttons
        height: S.ctrlH; width: sbt.implicitWidth + S.sp4; radius: S.radius
        color: lit ? S.accent : (sbm.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.10))
        border.color: Qt.rgba(1, 1, 1, 0.2)
        Text { id: sbt; anchors.centerIn: parent; text: sb.label; color: sb.lit ? S.bg : S.white; font.pixelSize: S.fs }
        MouseArea { id: sbm; anchors.fill: parent; hoverEnabled: true; onClicked: sb.clicked() }
        UiKey { name: sb.label || ""; onPress: sb.clicked() }
        UiTip { text: sb.tip; hovered: sbm.containsMouse }
    }
}
