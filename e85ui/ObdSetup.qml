import QtQuick

// Android app, S3v: the OBD setup wizard. A clear screen over the cluster, one step at a time, like the app window's
// (HelperSetup.qml), never in the menus. Opened from Menu > Settings > Car data (Connect an adapter step by step), and
// by itself when OBD-II is chosen with no adapter yet.
//   1. plug in: the adapter in the car's OBD port, the ignition on, the adapter's own app closed (Carista)
//   2. Bluetooth: on, and Nearby devices allowed (skipped when both are done)
//   3. find: a 15 s search for classic and Bluetooth LE adapters (Carista EVO, Veepeak BLE, vLinker, OBDLink CX ...);
//      ones that look like OBD adapters come first. Tap one.
//   4. connect: reaching the adapter, setting it up, asking the car (ObdReader's stage), then: done.
// FDC2 connects to the chosen adapter by itself from then on (E85Core::applyCarData).
Item {
    id: os
    property real u: Math.min(width, height)
    property bool menuOpen: false
    property bool open: false
    property string step: "plug"
    property string btSt: "on"
    property var devs: []
    property int secsLeft: 0
    property string chosenName: ""
    property int waited: 0                      // seconds on the connect step
    property string note: ""
    readonly property real rowH: Math.max(56, u * 0.1)
    property bool forceShow: false              // desktop test only

    readonly property bool avail: forceShow || (typeof Apps !== "undefined" && Apps.available)
    readonly property var steps: ["plug", "bt", "find", "connect"]
    readonly property int stepNo: steps.indexOf(step) + 1
    readonly property bool linked: typeof Obd !== "undefined" && Obd.connected
    readonly property int stage: typeof Obd !== "undefined" ? Obd.stage : 0

    visible: open && !menuOpen
    onStepChanged: note = ""

    function show() { btSt = Apps.obdBtState(); step = "plug"; note = ""; open = true }
    function close() { if (step === "find") Apps.obdStopScan(); open = false }
    function find() {
        devs = []
        var e = Apps.obdScan()
        note = e
        secsLeft = Apps.obdScanLeft()
        step = "find"
    }
    function next() {
        btSt = Apps.obdBtState()
        if (btSt === "on") find(); else step = "bt"
    }
    function choose(d) {
        Apps.obdStopScan()
        chosenName = d.name
        var same = Apps.carData === "obd" && Apps.obdLink === "bt" && Apps.obdDevice === d.address
        Apps.setCarData("obd")
        Apps.setObdLink("bt")
        Apps.setObdDevice(d.address, d.name)
        if (same && typeof Obd !== "undefined") Obd.reconnect()
        waited = 0
        step = "connect"
    }
    function kindText(d) {
        return d.kind === "ble" ? "Bluetooth LE" + (d.name.toLowerCase().indexOf("carista") >= 0 ? " (Carista EVO and others)" : "")
             : d.paired ? "Bluetooth, paired" : "Bluetooth, not paired yet: Android asks for its PIN (usually 1234 or 0000)"
    }

    Connections {
        target: os.avail && typeof Apps !== "undefined" ? Apps : null
        function onObdSetupRequested() { os.show() }
    }
    Timer {                                      // every step checks itself and moves on by itself
        interval: 1000; repeat: true; running: os.open
        onTriggered: {
            if (os.step === "bt") { os.btSt = Apps.obdBtState(); if (os.btSt === "on") os.find() }
            else if (os.step === "find") { os.devs = Apps.obdFound(); os.secsLeft = Apps.obdScanLeft() }
            else if (os.step === "connect") { os.waited++; if (os.linked) os.step = "done" }
        }
    }

    MouseArea { anchors.fill: parent }          // the cluster behind waits
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.75 }

    Item {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.9, os.u * 1.7)
        height: Math.min(parent.height * 0.96, col.height + os.u * 0.1)
        ShapeCard {
            anchors.fill: parent
            shape: "notch"; adjSize: 0.4
            fill: Theme.bg
            stroke: Theme.accent
            strokeW: 1.6
        }
        Flickable {
        anchors.fill: parent; anchors.margins: 2
        contentHeight: col.height + os.u * 0.1 - 4; clip: interactive; interactive: contentHeight > height + 1
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            x: os.u * 0.05; y: os.u * 0.05
            width: card.width - 2 * x
            spacing: os.u * 0.026

            Row {                                // STEP 2 OF 4 and a bar per step
                visible: os.stepNo > 0
                spacing: os.u * 0.015
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Math.max(13, os.u * 0.034); font.bold: true
                    color: Theme.dimText
                    text: "Step " + os.stepNo + " of " + os.steps.length + "  "
                }
                Repeater {
                    model: os.steps.length
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: os.u * 0.07; height: os.u * 0.012; radius: height / 2
                        color: index < os.stepNo ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.bold: true; font.pixelSize: os.u * 0.062
                color: Theme.accent
                text: ({ plug: "Connect your OBD adapter",
                         bt: os.btSt === "none" ? "No Bluetooth on this device"
                             : os.btSt === "noaccess" ? "Allow Nearby devices" : "Turn on Bluetooth",
                         find: "Choose your adapter",
                         connect: os.linked ? "Connected" : "Connecting to " + os.chosenName,
                         done: "Connected" })[os.step]
            }
            Text {
                width: parent.width
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: Math.max(15, os.u * 0.042)
                lineHeight: 1.18
                color: Theme.text
                text: ({
                    plug: "1. Plug the adapter into the car's OBD port (usually under the dashboard, driver's side).\n"
                          + "2. Turn the ignition on. The engine can stay off.\n"
                          + "3. Close any other app that uses the adapter: only one app can talk to it at a time. For "
                          + "a Carista EVO, force stop the Carista app (Android Settings > Apps > Carista).",
                    bt: os.btSt === "none" ? "FDC2 can't find Bluetooth on this device. A Wi-Fi adapter works instead: "
                                             + "Menu > Settings > Car data > Wi-Fi."
                        : os.btSt === "noaccess" ? "FDC2 needs Android's Nearby devices permission to find and talk to "
                                                   + "the adapter. Tap Allow, then Allow in the question that appears."
                        : "Tap Turn on, then Allow.",
                    find: "",
                    connect: "",
                    done: os.chosenName + " is reading your car. FDC2 connects to it by itself from now on." })[os.step]
            }

            // ---- step 3: what the search found ----
            Item {
                visible: os.step === "find"
                width: parent.width
                height: Math.min(os.devs.length, 4) * (os.rowH + os.u * 0.015) + (os.devs.length === 0 ? os.u * 0.12 : 0)
                Text {
                    anchors.fill: parent
                    visible: os.devs.length === 0
                    wrapMode: Text.WordWrap
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: Math.max(15, os.u * 0.04)
                    color: Theme.text
                    text: os.secsLeft > 0 ? "Searching…"
                          : "Nothing found. Check that the adapter is plugged in, the ignition is on and no other app "
                            + "is connected to it, then tap Search again."
                }
                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    spacing: os.u * 0.015
                    model: os.devs
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Item {
                        required property var modelData
                        width: list.width
                        height: os.rowH
                        Accessible.role: Accessible.Button; Accessible.name: modelData.name; Accessible.description: os.kindText(modelData); Accessible.onPressAction: os.choose(modelData)
                        ShapeCard {
                            anchors.fill: parent
                            shape: "notch"
                            fill: tap.pressed ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                            stroke: modelData.obd ? Theme.accent : Qt.rgba(1, 1, 1, 0.25)
                            strokeW: modelData.obd ? 1.4 : 1
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            x: os.u * 0.03
                            width: parent.width - 2 * x
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                font.pixelSize: Math.max(15, os.u * 0.042); font.bold: true
                                color: Theme.text
                                text: modelData.name + (modelData.obd ? "   \u2022 looks like an OBD adapter" : "")
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                font.pixelSize: Math.max(13, os.u * 0.03)
                                color: Theme.dimText
                                text: os.kindText(modelData)
                            }
                        }
                        MouseArea { id: tap; anchors.fill: parent; onClicked: os.choose(modelData) }
                    }
                }
            }

            // ---- step 4: how far it got ----
            Column {
                visible: os.step === "connect" || os.step === "done"
                width: parent.width
                spacing: os.u * 0.012
                Repeater {
                    model: [["Reach the adapter", 2], ["Set up the adapter", 3], ["Talk to the car", 4]]
                    Row {
                        required property var modelData
                        spacing: os.u * 0.025
                        readonly property bool done: os.stage >= modelData[1] || os.linked
                        readonly property bool now: !done && os.stage === modelData[1] - 1
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: os.u * 0.04; height: width; radius: width / 2
                            color: parent.done ? Theme.accent : "transparent"
                            border.color: parent.done || parent.now ? Theme.accent : Qt.rgba(1, 1, 1, 0.3)
                            border.width: Math.max(1, os.u * 0.004)
                            Text { anchors.centerIn: parent; visible: parent.parent.done; text: "\u2713"; color: Theme.bg
                                   font.bold: true; font.pixelSize: parent.height * 0.75 }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Math.max(15, os.u * 0.042); font.bold: parent.now
                            color: parent.done || parent.now ? Theme.text : Theme.dimText
                            text: modelData[0]
                        }
                    }
                }
                Text {                           // the readings, once connected
                    visible: os.linked
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Math.max(15, os.u * 0.04)
                    color: Theme.text
                    text: typeof Obd === "undefined" ? "" : (Obd.protocol !== "" ? "Protocol: " + Obd.protocol + "\n" : "")
                          + Math.round(Obd.rate) + " readings a second. Engine speed now: "
                          + Math.round(typeof Vehicle !== "undefined" ? Vehicle.rpm : 0) + " rpm"
                }
            }

            Text {                               // what is happening, or why it did not go ahead
                width: parent.width
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: Math.max(15, os.u * 0.036); font.bold: true
                color: os.note !== "" ? Theme.error : Theme.dimText
                text: os.note !== "" ? os.note
                      : os.step === "find" ? (os.secsLeft > 0 ? "Searching: " + os.secsLeft + " s left" : "")
                      : os.step === "connect" && !os.linked
                        ? (typeof Vehicle !== "undefined" ? Vehicle.obdStatus : "")
                          + (os.waited >= 40 ? "\nStill not connected: tap Try again, or Choose another adapter." : "")
                      : os.step === "bt" ? "FDC2 moves on by itself when this step is done."
                      : ""
            }

            Grid {                               // three across, two on a narrow screen
                columns: col.width > os.u * 1.2 ? 3 : 2
                spacing: os.u * 0.025
                readonly property real bh: Math.max(48, os.u * 0.1)
                readonly property real bw: (col.width - (columns - 1) * spacing) / columns
                ActionButton {                   // the step's own action
                    width: parent.bw; height: parent.bh; highlight: true
                    visible: label !== ""
                    label: ({ plug: "Next",
                              bt: os.btSt === "noaccess" ? "Allow" : os.btSt === "off" ? "Turn on" : "",
                              find: os.secsLeft > 0 ? "" : "Search again",
                              connect: os.waited >= 40 ? "Try again" : "",
                              done: "OK" })[os.step]
                    onClicked: {
                        switch (os.step) {
                        case "plug": os.next(); break
                        case "bt": if (os.btSt === "noaccess") Apps.obdRequestAccess(); else Apps.obdBluetoothOn(); break
                        case "find": os.find(); break
                        case "connect": os.waited = 0; if (typeof Obd !== "undefined") Obd.reconnect(); break
                        case "done": os.close(); break
                        }
                    }
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: os.step === "connect"
                    label: "Choose another"
                    onClicked: os.next()
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: os.step !== "done"
                    label: "Close"
                    onClicked: os.close()
                }
            }
        }
        }
    }
}
