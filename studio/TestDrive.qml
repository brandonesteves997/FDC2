import QtQuick
import QtQuick.Window
import E85
import "UiStyle.js" as S
import "HelpText.js" as H

// S3: the Test Drive tab (spec "Test Drive tab"). The theme exactly as the Head Unit shows it: the real head-unit
// screen code at the screen profile, with its own side menu and touch, and no editor boxes or guides. Beside it the
// built-in simulator (Drive) and the standards checks (Checks).
//   top      Back to edit, Fit / Real size / Full screen (the Studio's Preview), another screen (preview only), touch sizes, quick switches
//   middle   the head-unit view (touch overlay on top when switched on)
//   bottom   drives: pick one, play / pause, speed, scrub bar, what it is doing now; the checks summary
//   right    Controls (every simulator value) and Checks (the standards checks, Run checks)
Item {
    id: td
    property var prof: ({})                 // the theme's screen profile
    property int pxW: 3840
    property int pxH: 1100
    property string selId: ""               // the item selected in the editor (kept for Back to edit)
    signal backToEdit(string itemId)        // itemId "" = keep the selection
    signal runChecks()
    signal flash(string where)
    signal fullScreen()                     // S3: the Studio's Preview window (with the floating test menu)

    property string viewMode: "fit"         // fit | real
    property bool paused: false             // S3b: the Preview window is open: this view stops drawing
    property bool touchOn: false
    property string previewId: ""           // another screen profile to preview on ("" = the theme's own)
    property string rightTab: "controls"
    readonly property var vprof: previewId !== "" ? Profiles.get(previewId) : prof
    readonly property int vW: vprof.width_px || pxW
    readonly property int vH: vprof.height_px || pxH
    readonly property real ppm: vW / Math.max(1, vprof.width_mm || 344)       // view pixels per mm
    readonly property var v: Drive.values
    readonly property real rightW: 360

    function showMe(where) {
        var t = null
        switch (where) {
        case "td.toolbar": t = toolbar; break
        case "td.view": t = viewArea; break
        case "td.drives": t = drivesBar; break
        case "td.controls": rightTab = "controls"; t = rightPanel; break
        case "td.checks": rightTab = "checks"; t = rightPanel; break
        }
        return t
    }

    Rectangle { anchors.fill: parent; color: S.canvas }

    // ================================================================= toolbar
    Rectangle {
        id: toolbar
        x: 0; y: 0; width: parent.width - td.rightW; height: tools.height + 16
        color: S.panel
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: S.line }
        Flow {                                   // on a narrow view the tools take a second line
            id: tools
            x: 12; y: 8; width: parent.width - 24
            spacing: S.sp2
            UiButton { label: "‹  Back to edit"; tip: H.tip("td_back"); onClicked: td.backToEdit("") }
            UiSegment {
                options: [{ k: "fit", n: "Fit" }, { k: "real", n: "Real size" }]
                current: td.viewMode; tip: H.tip("td_view")
                onPicked: (k) => td.viewMode = k
            }
            UiButton { label: "▶ Preview"; tip: H.tip("fullpreview"); onClicked: td.fullScreen() }
            UiButton { label: "Touch sizes"; active: td.touchOn; tip: H.tip("td_touch"); onClicked: td.touchOn = !td.touchOn }
            UiSegment {
                options: [{ k: "day", n: "Day" }, { k: "night", n: "Night" }]
                current: (td.v.dimmer || 0) > 0 ? "night" : "day"; tip: H.tip("td_quick")
                onPicked: (k) => { Drive.active = true; Drive.set("lowbeam", k === "night"); Drive.set("dimmer", k === "night" ? 160 : 0) }
            }
            UiButton { label: "Sport"; active: td.v.sport === true; tip: H.tip("td_quick"); onClicked: { Drive.active = true; Drive.set("sport", !td.v.sport) } }
            UiButton { label: "CarPlay"; active: Projection.state !== "idle"; tip: H.tip("td_quick"); onClicked: Drive.mockCarPlay(Projection.state === "idle") }
            // another screen: preview only
            Item {
                id: pvBox
                width: 260; height: S.ctrlH
                Rectangle {
                    anchors.fill: parent; radius: S.radius
                    color: pvm.containsMouse ? S.hover : S.bg; border.color: td.previewId !== "" ? S.warn : S.line
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 30; elide: Text.ElideRight
                           text: "Screen: " + (td.vprof.name || "-") + (td.previewId !== "" ? "  (preview)" : "")
                           color: td.previewId !== "" ? S.warn : S.text; font.pixelSize: S.fs }
                    Text { anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
                           text: pvList.visible ? "▴" : "▾"; color: S.dim; font.pixelSize: S.fs }
                    MouseArea { id: pvm; anchors.fill: parent; hoverEnabled: true; onClicked: pvList.visible = !pvList.visible }
                    UiKey { name: "Screen, " + (td.vprof.name || ""); onPress: pvList.visible = !pvList.visible }
                    UiTip { text: H.tip("td_preview"); hovered: pvm.containsMouse && !pvList.visible }
                }
            }
        }
    }
    // the screen list opens over the view
    Rectangle {
        id: pvList
        visible: false
        z: 50
        x: tools.x + pvBox.x; y: tools.y + pvBox.y + pvBox.height + 4
        width: 260; height: Math.min(8, pvRep.count + 1) * S.ctrlH + 6; radius: S.radius
        color: S.panel2; border.color: S.line
        ListView {
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: pvRep }
            anchors.fill: parent; anchors.margins: S.sp1; clip: true
            model: [{ id: "", name: "This theme's screen: " + (td.prof.name || "") }].concat(Profiles.list.filter(function (p) { return p.id !== Studio.profileId }))
            id: pvRep
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width; height: S.ctrlH; radius: S.radius
                color: pm.containsMouse ? S.hover : "transparent"
                Text { x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 16; elide: Text.ElideRight
                       text: parent.modelData.name + (parent.modelData.width_px ? ", " + parent.modelData.width_px + " x " + parent.modelData.height_px : "")
                       color: (parent.modelData.id || "") === td.previewId ? S.accent : S.text; font.pixelSize: S.fs }
                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: { td.previewId = parent.modelData.id || ""; pvList.visible = false } }
                UiKey { name: parent.modelData.name || ""; onPress: { td.previewId = parent.modelData.id || ""; pvList.visible = false } }
            }
        }
    }

    // ================================================================= the head-unit view
    Item {
        id: viewArea
        x: 16; y: toolbar.height + 16
        width: toolbar.width - 32; height: parent.height - toolbar.height - 16 - drivesBar.height - 16
        readonly property real fitK: Math.min(width / td.vW, (height - 22) / td.vH)
        readonly property real realK: Screen.pixelDensity > 0 && td.vprof.width_mm > 0 ? Screen.pixelDensity * td.vprof.width_mm / td.vW : fitK
        readonly property real k: td.viewMode === "real" ? realK : fitK
        Text {
            visible: td.previewId !== ""
            width: parent.width; elide: Text.ElideRight
            text: "Preview only: the theme is made for " + (td.prof.name || "its own screen") + ". On this screen the items keep their places as fractions of the screen; nothing is saved."
            color: S.warn; font.pixelSize: S.fs
        }
        Flickable {
            id: viewFlick
            y: 22; width: parent.width; height: parent.height - 22
            contentWidth: Math.max(width, viewFrame.width); contentHeight: Math.max(height, viewFrame.height)
            clip: true; boundsBehavior: Flickable.StopAtBounds
            interactive: td.viewMode === "real"
            Rectangle {
                id: viewFrame
                width: td.vW * viewArea.k; height: td.vH * viewArea.k
                x: Math.max(0, (viewFlick.width - width) / 2); y: Math.max(0, (viewFlick.height - height) / 2)
                color: S.black; border.color: S.line
                // S3b: drawn at the size it is seen (not at 3840 x 1100 then shrunk): the same picture, a fraction of the work
                Loader {
                    id: huLoader
                    active: td.visible && !td.paused
                    sourceComponent: HeadUnitScreen {
                        width: Math.round(td.vW * viewArea.k); height: Math.round(td.vH * viewArea.k)
                        allowEditor: false          // the car's own view: its own side menu, no editor taps
                        previewOnly: true           // no mode chimes, no second cluster window
                        showMenu: true
                    }
                }
                // touch sizes: every touch target, red when under the minimum
                Item {
                    id: touchLayer
                    anchors.fill: parent
                    visible: td.touchOn
                    property var targets: []
                    Timer {
                        interval: 700; repeat: true; triggeredOnStart: true
                        running: td.touchOn && td.visible && huLoader.item !== null
                        onTriggered: touchLayer.targets = Checks.touchTargets(huLoader.item, td.ppm * viewArea.k)
                    }
                    Repeater {
                        model: touchLayer.targets
                        Rectangle {
                            required property var modelData
                            x: modelData.x; y: modelData.y
                            width: modelData.w; height: modelData.h
                            color: Qt.rgba(modelData.ok ? okC.r : badC.r, modelData.ok ? okC.g : badC.g, modelData.ok ? okC.b : badC.b, modelData.ok ? 0.13 : 0.25)
                            border.color: modelData.ok ? S.ok : S.danger; border.width: 1
                            readonly property color okC: S.ok
                            readonly property color badC: S.danger
                            Text {
                                visible: !parent.modelData.ok
                                anchors.centerIn: parent
                                text: parent.modelData.mm.toFixed(0) + " mm"
                                color: S.white; font.pixelSize: S.fsSmall; font.bold: true
                                style: Text.Outline; styleColor: S.black
                            }
                        }
                    }
                }
            }
        }
    }

    // ================================================================= drives
    Rectangle {
        id: drivesBar
        x: 0; y: parent.height - height; width: toolbar.width; height: drives.height + 80
        color: S.panel
        Rectangle { width: parent.width; height: 1; color: S.line }
        Flow {
            id: drives
            x: 16; y: 12; width: parent.width - 32; spacing: S.sp2
            Item { width: drvLab.implicitWidth + 32; height: S.ctrlH
                   Text { id: drvLab; anchors.verticalCenter: parent.verticalCenter; text: "Drive"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
                   UiInfo { anchors.left: drvLab.right; anchors.leftMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter; tip: H.tip("td_drives") } }
            Repeater {
                model: Drive.scenarios
                Rectangle {
                    required property var modelData
                    height: S.ctrlH; width: dn.implicitWidth + S.sp6; radius: S.radius
                    color: Drive.scenario === modelData.key ? S.accent : (dm.pressed ? S.btnPress : (dm.containsMouse ? S.btnHover : S.btn))   // S3e: the button look
                    Text { id: dn; anchors.centerIn: parent; text: parent.modelData.name; color: Drive.scenario === parent.modelData.key ? S.bg : S.text; font.pixelSize: S.fs; font.bold: Drive.scenario === parent.modelData.key }
                    MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { Drive.load(parent.modelData.key); Drive.play() } }
                    UiKey { name: parent.modelData.name || parent.modelData.key; onPress: { Drive.load(parent.modelData.key); Drive.play() } }
                    UiTip { text: parent.modelData.hint + " (" + Math.round(parent.modelData.length) + " s)"; hovered: dm.containsMouse }
                }
            }
        }
        Row {
            x: 16; y: drives.height + 20; spacing: S.sp3
            UiButton { width: 74; label: Drive.playing ? "Pause" : "Play"; primary: !Drive.playing; enabled: Drive.scenario !== ""
                       tip: H.tip("td_play"); onClicked: Drive.playing ? Drive.pause() : Drive.play() }
            UiSegment {
                options: [{ k: "0.5", n: "0.5x" }, { k: "1", n: "1x" }, { k: "2", n: "2x" }, { k: "4", n: "4x" }]
                current: "" + Drive.rate; tip: H.tip("td_rate")
                onPicked: (k) => Drive.rate = Number(k)
            }
            Text { anchors.verticalCenter: parent.verticalCenter; width: 70; horizontalAlignment: Text.AlignRight
                   text: Drive.position.toFixed(1) + " s"; color: S.dim; font.pixelSize: S.fs }
            Item {
                id: scrub
                width: Math.max(60, drivesBar.width - 16 - 74 - 220 - 70 - 90 - 50); height: 30
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: S.line }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (Drive.length > 0 ? Drive.position / Drive.length : 0); height: 4; radius: 2; color: S.accent }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width * (Drive.length > 0 ? Drive.position / Drive.length : 0) - 7
                            width: 14; height: 14; radius: 7; color: S.white; border.color: S.accent; border.width: 2; visible: Drive.scenario !== "" }
                MouseArea {
                    anchors.fill: parent; enabled: Drive.scenario !== ""
                    function at(mx) { return Math.max(0, Math.min(1, mx / scrub.width)) * Drive.length }
                    onPressed: (mouse) => { Drive.pause(); Drive.active = true; Drive.seek(at(mouse.x)) }
                    onPositionChanged: (mouse) => { if (pressed) Drive.seek(at(mouse.x)) }
                }
            }
            Text { anchors.verticalCenter: parent.verticalCenter; width: 50; text: Drive.length.toFixed(0) + " s"; color: S.dim; font.pixelSize: S.fs }
        }
        Text {
            x: 16; y: drives.height + 56; width: parent.width - 32; elide: Text.ElideRight
            color: S.dim; font.pixelSize: S.fs
            text: (Drive.scenario !== "" ? "Now: " + (Drive.step || "-") + "    " : "Pick a drive above, or set the values by hand (Controls)    ")
                  + (Drive.active ? "" : "Simulator off: the Studio is listening to e85_sim.py    ")
                  + (Checks.hasRun ? "Checks: " + Checks.blocks + " to fix, " + Checks.warns + " warning" + (Checks.warns === 1 ? "" : "s")
                                     + (Checks.fresh ? " (" + Checks.checkedAt + ")" : " (theme changed since, run again)")
                                   : "Checks not run yet")
        }
    }

    // ================================================================= right: controls and checks
    Rectangle {
        id: rightPanel
        x: parent.width - td.rightW; y: 0; width: td.rightW; height: parent.height
        color: S.panel
        Rectangle { width: 1; height: parent.height; color: S.line }
        UiTabs {
            id: rtabs
            x: 1; width: parent.width - 1
            tabs: [{ k: "controls", n: "Controls", tip: H.tip("td_controls") },
                   { k: "checks", n: "Checks" + (Checks.hasRun && Checks.blocks > 0 ? "  (" + Checks.blocks + ")" : ""), tip: H.tip("checks") }]
            current: td.rightTab
            onPicked: (k) => td.rightTab = k
        }

        // ---------------- CONTROLS
        Flickable {
            id: ctlFl
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: ctlFl }
            visible: td.rightTab === "controls"
            x: 1; y: rtabs.height; width: parent.width - 1; height: parent.height - rtabs.height
            contentHeight: ctl.height + 20; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: ctl
                width: parent.width
                UiSection {
                    title: "Simulator"; tip: H.tip("td_controls")
                    UiSwitch { label: "Built-in simulator"; hint: Drive.active ? "The Studio drives the car data" : "Off: listening to e85_sim.py instead"
                               tip: H.tip("td_sim"); checked: Drive.active; onToggled: (on) => Drive.active = on }
                    UiButton { label: "Reset (engine running, parked)"; tip: H.tip("td_reset"); onClicked: { Drive.reset(); Drive.active = true } }
                }
                UiSection {
                    title: "Car data"; tip: H.tip("td_source")
                    Text { text: "Show the theme as it looks with"; color: S.text; font.pixelSize: S.fs }
                    UiSegment {
                        options: [{ k: "all", n: "Everything" }, { k: "can", n: "CAN bus" }, { k: "obd", n: "OBD-II" }]
                        current: Vehicle.source; tip: H.tip("td_source")
                        onPicked: (k) => Vehicle.setSource(k)
                    }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: Vehicle.source === "obd" ? "Greyed items have nothing to show on OBD-II: most lamps, roof, parking sensors. Steering and g-force come from the phone."
                               : (Vehicle.source === "can" ? "Greyed items are OBD-II readings: the Z4's CAN bus does not give them." : "Every item shows, whichever car data it needs.") }
                }
                UiSection {
                    title: "Engine and road"
                    Val { label: "Engine speed"; key: "rpm"; lo: 0; hi: 7500; unit: "rpm"; dec: 0 }
                    Val { label: "Road speed"; key: "speed"; lo: 0; hi: 160; unit: "mph"; dec: 0 }
                    Val { label: "Throttle"; key: "throttle"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Steering"; key: "steer"; lo: -360; hi: 360; unit: "°"; dec: 0 }   // left is minus, right is plus
                    Text { text: "Gear" + (td.v.gear === "auto" ? "  (rpm set by hand)" : "  (rpm follows road speed)"); color: S.text; font.pixelSize: S.fs }
                    UiSegment {
                        options: [{ k: "N", n: "N" }, { k: "1", n: "1" }, { k: "2", n: "2" }, { k: "3", n: "3" }, { k: "4", n: "4" },
                                  { k: "5", n: "5" }, { k: "6", n: "6" }, { k: "R", n: "R" }]
                        current: td.v.gear || ""; tip: H.tip("td_gear")
                        onPicked: (k) => { Drive.active = true; Drive.setGear(k) }
                    }
                }
                UiSection {
                    title: "Temperatures, fuel, battery, boost"
                    Val { label: "Coolant"; key: "coolant"; lo: -20; hi: 140; unit: "°C"; dec: 0 }
                    Val { label: "Oil temperature"; key: "oil"; lo: -20; hi: 160; unit: "°C"; dec: 0 }
                    Val { label: "Fuel"; key: "fuel"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Battery"; key: "volt"; lo: 9; hi: 16; unit: "V"; dec: 1 }
                    Val { label: "Boost (add-on sensor)"; key: "boost"; lo: -1; hi: 2.5; unit: "bar"; dec: 2 }
                    Val { label: "Outside"; key: "ext"; lo: -20; hi: 45; unit: "°C"; dec: 0 }
                }
                UiSection {
                    title: "Time of day"; tip: H.tip("td_hour")
                    UiSwitch { label: "Follow this computer's clock"; hint: "The Model widget's sun and moon"; checked: Drive.hour < 0; tip: H.tip("td_hour")
                               onToggled: (on) => Drive.hour = on ? -1 : 13 }
                    UiSlider { visible: Drive.hour >= 0; value: Math.max(0, Drive.hour) / 24; tip: H.tip("td_hour")
                               label: "Time"; valueText: Math.floor(Drive.hour) + ":" + ("0" + Math.round((Drive.hour % 1) * 60)).slice(-2)
                               onMoved: (v) => Drive.hour = Math.min(23.75, Math.round(v * 96) / 4) }
                }
                UiSection {
                    title: "OBD-II readings"
                    Val { label: "Intake air"; key: "iat"; lo: -20; hi: 80; unit: "°C"; dec: 0 }
                    Val { label: "Airflow"; key: "maf"; lo: 0; hi: 250; unit: "g/s"; dec: 1 }
                    Val { label: "Engine load"; key: "load"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Ignition timing"; key: "timing"; lo: -10; hi: 50; unit: "°"; dec: 1 }
                    Val { label: "Short fuel trim"; key: "stft"; lo: -25; hi: 25; unit: "%"; dec: 1 }
                    Val { label: "Long fuel trim"; key: "ltft"; lo: -25; hi: 25; unit: "%"; dec: 1 }
                    Val { label: "O2 sensor"; key: "o2"; lo: 0; hi: 1.1; unit: "V"; dec: 2 }
                    Val { label: "Fuel pressure"; key: "fuelp"; lo: 0; hi: 700; unit: "kPa"; dec: 0 }
                    Val { label: "Outside pressure"; key: "baro"; lo: 70; hi: 110; unit: "kPa"; dec: 0 }
                    Val { label: "Run time"; key: "runtime"; lo: 0; hi: 240; unit: "min"; dec: 0 }
                    Val { label: "Fuel rate"; key: "fuelrate"; lo: 0; hi: 40; unit: "l/h"; dec: 1 }
                    Val { label: "Lambda"; key: "lambda"; lo: 0.6; hi: 1.4; unit: "λ"; dec: 2 }
                    Val { label: "Lambda target"; key: "lambdacmd"; lo: 0.6; hi: 1.4; unit: "λ"; dec: 2 }
                    Val { label: "Accelerator pedal"; key: "pedal"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Engine torque"; key: "torque"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Catalyst temp"; key: "cat"; lo: 0; hi: 1000; unit: "°C"; dec: 0 }
                    Val { label: "Exhaust temp"; key: "egt"; lo: 0; hi: 1000; unit: "°C"; dec: 0 }
                    Val { label: "Rail pressure"; key: "rail"; lo: 0; hi: 2000; unit: "bar"; dec: 0 }
                    Val { label: "DPF pressure"; key: "dpfp"; lo: 0; hi: 50; unit: "kPa"; dec: 1 }
                    Val { label: "DPF temp"; key: "dpft"; lo: 0; hi: 800; unit: "°C"; dec: 0 }
                    Val { label: "EGR"; key: "egr"; lo: 0; hi: 100; unit: "%"; dec: 0 }
                    Val { label: "Boost target"; key: "boostcmd"; lo: -1; hi: 2.5; unit: "bar"; dec: 2 }
                    Val { label: "Distance, light on"; key: "milkm"; lo: 0; hi: 1000; unit: "km"; dec: 0 }
                }
                UiSection {
                    title: "Ignition and car"
                    UiSegment {
                        options: [{ k: "0", n: "Off" }, { k: "1", n: "Accessory" }, { k: "2", n: "Running" }, { k: "3", n: "Starting" }]
                        current: "" + (td.v.ign !== undefined ? td.v.ign : 2); tip: H.tip("td_ign")
                        onPicked: (k) => { Drive.active = true; Drive.set("ign", Number(k)) }
                    }
                    Flag { label: "Sport"; key: "sport" }
                    Flag { label: "Reverse"; key: "reverse"; hint: "Parking sensors and the reverse view" }
                    Flag { label: "Headlights (dipped)"; key: "lowbeam" }
                    Flag { label: "Main beam"; key: "high" }
                    Flag { label: "Fog light"; key: "fog" }
                    Flag { label: "Handbrake"; key: "handbrake" }
                    Flag { label: "Brake pedal"; key: "brake" }
                    Flag { label: "Driver door open"; key: "doorD" }
                    Flag { label: "Passenger door open"; key: "doorP" }
                    Flag { label: "Locked"; key: "locked" }
                    Text { text: "Soft top"; color: S.text; font.pixelSize: S.fs }
                    UiSegment {
                        options: [{ k: "0", n: "Closed" }, { k: "2", n: "Opening" }, { k: "1", n: "Open" }, { k: "3", n: "Closing" }]
                        current: "" + (td.v.top || 0); tip: H.tip("td_top")
                        onPicked: (k) => { Drive.active = true; Drive.set("top", Number(k)) }
                    }
                    Val { label: "Screen dimmer (night above 0)"; key: "dimmer"; lo: 0; hi: 255; unit: ""; dec: 0 }
                }
                UiSection {
                    title: "Warning lamps and signals"
                    Flag { label: "Left indicator"; key: "left" }
                    Flag { label: "Right indicator"; key: "right" }
                    Flag { label: "Hazard lights"; key: "hazard" }
                    Flag { label: "Engine (check engine)"; key: "mil" }
                    Flag { label: "Cruise control"; key: "cruise" }
                    Flag { label: "DSC working"; key: "dscActive" }
                    Flag { label: "DSC off"; key: "dscOff" }
                }
                UiSection {
                    title: "Parking sensors"
                    note: "in reverse"
                    Val { label: "Rear left"; key: "pdc1"; lo: 0; hi: 255; unit: "cm"; dec: 0 }
                    Val { label: "Rear centre left"; key: "pdc2"; lo: 0; hi: 255; unit: "cm"; dec: 0 }
                    Val { label: "Rear centre right"; key: "pdc3"; lo: 0; hi: 255; unit: "cm"; dec: 0 }
                    Val { label: "Rear right"; key: "pdc4"; lo: 0; hi: 255; unit: "cm"; dec: 0 }
                }
                UiSection {
                    title: "Steering wheel"
                    Flow {
                        width: parent.width; spacing: S.sp2
                        Repeater {
                            model: Drive.wheelButtons()
                            UiButton { required property var modelData; label: modelData; tip: H.tipWith("td_wheel", modelData); onClicked: Drive.wheelButton(modelData) }
                        }
                    }
                }
                UiSection {
                    title: "Phone"
                    UiSwitch { label: "Mock CarPlay picture"; hint: "The CarPlay item shows a connected phone"; tip: H.tip("td_carplay")
                               checked: Projection.state !== "idle"; onToggled: (on) => Drive.mockCarPlay(on) }
                }
            }
        }

        // ---------------- CHECKS
        Item {
            visible: td.rightTab === "checks"
            x: 1; y: rtabs.height; width: parent.width - 1; height: parent.height - rtabs.height
            Column {
                id: chHead
                x: 12; y: 12; width: parent.width - 24; spacing: S.sp2
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: S.fs
                    color: !Checks.hasRun ? S.dim : (Checks.blocks > 0 ? S.danger : (Checks.warns > 0 ? S.warn : S.ok))
                    text: !Checks.hasRun ? "Not checked yet."
                          : (Checks.blocks > 0 ? Checks.blocks + " thing" + (Checks.blocks === 1 ? "" : "s") + (Studio.themeMode === "cluster" ? " to fix before the theme can go to the car" : " below the standards (advice: Head unit themes can still be exported)")
                                               : (Checks.warns > 0 ? "Ready for the car, with " + Checks.warns + " warning" + (Checks.warns === 1 ? "" : "s")
                                                                   : "Everything passes: ready for the car"))
                          + (Checks.hasRun ? (Checks.fresh ? "  (checked " + Checks.checkedAt + ")" : "  The theme has changed since: run the checks again.") : "")
                }
                UiButton { label: "Run checks"; primary: !Checks.fresh; tip: H.tip("checks"); onClicked: td.runChecks() }
            }
            ListView {
                id: chkList
                interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
                UiScrollBar { target: chkList }
                x: 0; y: chHead.y + chHead.height + 12; width: parent.width; height: parent.height - y
                clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: Checks.results
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: ct.implicitHeight + 34
                    color: cm.containsMouse && modelData.item !== "" ? S.hover : S.row
                    Rectangle { width: 4; height: parent.height
                                color: parent.modelData.level === "block" ? S.danger : (parent.modelData.level === "warn" ? S.warn : S.ok) }
                    Text { x: 14; y: 6; text: (parent.modelData.level === "block" ? "Fix:  " : (parent.modelData.level === "warn" ? "Warning:  " : "OK:  ")) + parent.modelData.check
                           color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                    Text { id: ct; x: 14; y: 24; width: parent.width - 28; wrapMode: Text.WordWrap; text: parent.modelData.text; color: S.text; font.pixelSize: S.fs }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; enabled: parent.modelData.item !== ""
                                onClicked: td.backToEdit(parent.modelData.item) }
                    UiTip { text: H.tip("td_result"); hovered: cm.containsMouse }
                }
            }
        }
    }

    Shortcut { sequence: "Space"; enabled: td.visible && Drive.scenario !== ""; onActivated: Drive.playing ? Drive.pause() : Drive.play() }

    // ================================================================= parts
    // a value with a slider (lo .. hi)
    component Val: UiSlider {
        property string key: ""
        tip: H.tipWith("td_value", label)
        property real lo: 0
        property real hi: 100
        property string unit: ""
        property int dec: 0
        readonly property real cur: td.v[key] !== undefined ? Number(td.v[key]) : lo
        value: (cur - lo) / (hi - lo)
        valueText: cur.toFixed(dec) + (unit !== "" ? " " + unit : "")
        onMoved: (f) => { Drive.active = true; Drive.set(key, lo + f * (hi - lo)) }
    }
    // an on / off value
    component Flag: UiSwitch {
        property string key: ""
        tip: H.tipWith("td_flag", label)
        checked: td.v[key] === true
        onToggled: (on) => { Drive.active = true; Drive.set(key, on) }
    }
}
