import QtQuick

// Android app: the setup wizard for the app window (apps inside the theme's box, at its exact size). A clear screen
// over the cluster, one step at a time, never in the menus. It opens by itself the first time (until set up, or
// "Don't ask again"), and whenever the app window is tapped before it is set up. Each step checks itself every
// second and moves on by itself once done:
//   0. FDC2 as the home screen app (Android's own question; can be skipped). S3v: when the app window's steps are
//      part of the run, this is a switch on the first page instead, and the helper does it (one step fewer)
//   1. Developer options on   2. on Wi-Fi (any network, a phone hotspot is fine)
//   3. S3v: FDC2's number pad may float over Settings ("Display over other apps"); USE NOTIFICATION skips it, and then
//      FDC2's notification must be allowed (Android 13+)
//   4. pairing with Wireless debugging (the code goes into FDC2's number pad, or its notification)   then: done.
// After that FDC2 starts its helper by itself (HelperStarter.java): when it opens and whenever Wi-Fi connects.
// The helper also gives FDC2 its other permissions (Bluetooth, files, no battery saving), so those never ask.
Item {
    id: hs
    property real u: Math.min(width, height)
    property bool menuOpen: false              // the side menu is showing: stay out of its way
    property bool open: false
    property bool hold: false                  // never opens by itself: the first-boot setup (FirstRun.qml) opens it, or a tap on the app window
    property bool started: false               // past the welcome page
    property bool askNotify: false             // the notification step is part of this run (Android 13+, not allowed yet)
    property bool askHome: false               // the home screen step is part of this run (FDC2 isn't the home app yet)
    property bool askPad: false                // S3v: the number pad step is part of this run (not allowed yet)
    property bool padSkip: false               // S3v: USE NOTIFICATION was tapped on the number pad step
    property bool readySettled: false          // S3v: the helper has been running a moment (it sets the home screen)
    property bool helperSteps: true            // the app window's steps are part of this run (its helper isn't running)
    property bool autoShown: false             // opened by itself once this run already
    property var chk: ({ dev: false, wifi: false, notify: true, home: true, pad: false })
    property string note: ""                   // why the last tap did not go ahead

    readonly property bool avail: typeof Apps !== "undefined" && Apps.available
    readonly property string st: avail ? Apps.inlineState : ""
    readonly property bool useNotify: askNotify && !chk.pad && (padSkip || !askPad)
    readonly property var steps: (askHome && !helperSteps ? ["home"] : []).concat(
                                     !helperSteps ? [] : ["dev", "wifi"].concat(askPad ? ["pad"] : [],
                                                                                useNotify ? ["notify"] : [], ["pair"]))
    // with the app window's steps the helper makes FDC2 the home screen; Android's own question only if that failed
    readonly property bool homeLeft: askHome && !chk.home && !Apps.homeSkip && (!helperSteps || readySettled)
    readonly property string step: !started ? "welcome"
                                  : homeLeft ? "home"
                                  : st === "ready" ? "done"
                                  : st === "old-android" ? "old"
                                  : st === "pc-only" ? "pc"
                                  : !chk.dev ? "dev"
                                  : !chk.wifi ? "wifi"
                                  : (askPad && !chk.pad && !padSkip) ? "pad"
                                  : (useNotify && !chk.notify) ? "notify"
                                  : "pair"
    readonly property int stepNo: steps.indexOf(step) + 1

    visible: open && !menuOpen
    onStepChanged: note = ""

    function show(fromTap) {
        chk = Apps.setupCheck()
        askNotify = !chk.notify
        askHome = !chk.home && !Apps.homeSkip
        askPad = !chk.pad
        padSkip = false
        helperSteps = st !== "ready"
        readySettled = st === "ready"
        // paired before (only waiting for Wi-Fi), tapped on the box, or only the home screen left: straight to the steps
        started = (fromTap && st !== "need-pair") || st === "ready"
        note = ""
        open = true
    }
    function begin() {
        started = true
        Apps.startHelper()                     // emulators (adb on 127.0.0.1:5555) or paired before: no steps needed
    }
    function close() { open = false }

    // the first time: open by itself once FDC2 knows the helper was never set up. And when the helper starts while
    // the welcome page shows (an emulator, a computer, paired before), there is nothing left to set up: close.
    function autoOpen() {
        if (!avail || hold || autoShown || open || st === "" || st === "unavailable") return
        var c = Apps.setupCheck()
        if ((st === "need-pair" && !Apps.helperPromptOff) || (!c.home && !Apps.homeSkip)) { autoShown = true; show(false) }
    }
    onStChanged: {
        if (st === "ready") settle.restart(); else readySettled = false
        autoOpen()
        if (open && !started && st === "ready" && !homeLeft) close()
    }
    // FDC2 just opened: look once the app window has checked its helper (or straight away without an app window)
    Timer {
        interval: 3000; running: hs.avail; repeat: false
        onTriggered: { Apps.updateInline(); hs.autoOpen() }
    }
    Timer { id: settle; interval: 2500; onTriggered: { hs.chk = Apps.setupCheck(); hs.readySettled = true } }
    Connections {
        target: hs.avail ? Apps : null
        function onSetupRequested() { hs.show(true) }
    }
    Timer {
        interval: 1000; repeat: true; running: hs.open
        onTriggered: { Apps.updateInline(); hs.chk = Apps.setupCheck() }
    }

    MouseArea { anchors.fill: parent }          // the cluster behind waits
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.75 }

    Item {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.9, hs.u * 1.7)
        height: Math.min(parent.height * 0.96, col.height + hs.u * 0.1)
        ShapeCard {
            anchors.fill: parent
            shape: "notch"; adjSize: 0.4
            fill: Theme.bg
            stroke: Theme.accent
            strokeW: 1.6
        }
        Flickable {
        anchors.fill: parent; anchors.margins: 2
        contentHeight: col.height + hs.u * 0.1 - 4; clip: interactive; interactive: contentHeight > height + 1
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            x: hs.u * 0.05; y: hs.u * 0.05
            width: card.width - 2 * x
            spacing: hs.u * 0.028

            // STEP 2 OF 4 and a bar per step
            Row {
                visible: hs.stepNo > 0 && hs.steps.length > 1
                spacing: hs.u * 0.015
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Math.max(13, hs.u * 0.034); font.bold: true
                    color: Theme.dimText
                    text: "Step " + hs.stepNo + " of " + hs.steps.length + "  "
                }
                Repeater {
                    model: hs.steps.length
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: hs.u * 0.07; height: hs.u * 0.012; radius: height / 2
                        color: index < hs.stepNo ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.bold: true; font.pixelSize: hs.u * 0.062
                color: Theme.accent
                text: ({ welcome: "Set up the app window",
                         home: "Make FDC2 your home screen",
                         dev: "Turn on Developer options",
                         wifi: "Connect to Wi-Fi",
                         pad: "Allow FDC2's number pad",
                         notify: "Allow FDC2's notification",
                         pair: hs.st === "starting" ? "Connecting…"
                               : hs.st === "off" ? "Start the app window" : "Pair with Wireless debugging",
                         done: "All set",
                         old: "This device is too old",
                         pc: "Start it from a computer" })[hs.step]
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Math.max(15, hs.u * 0.042)
                lineHeight: 1.18
                color: Theme.text
                text: ({
                    welcome: "FDC2 can show Maps, Spotify and your other apps inside the theme's app window."
                             + "\n\nThis takes about two minutes, once. You need "
                             + "Wi-Fi: any network, it doesn't need internet (a phone hotspot is fine).",
                    home: "Then FDC2 opens when the head unit starts, and the Home button always brings you back "
                          + "to it.\n\nTap Set as home, then choose FDC2 (and Always, if Android asks).",
                    dev: "1. Tap Open settings.\n2. Find Build number (under About, sometimes inside Software "
                         + "information).\n3. Tap Build number 7 times, until it says you are a developer.\n"
                         + "4. Press Home to come back here.",
                    wifi: "Join any Wi-Fi network. It doesn't need internet.\nIn the car: turn on your phone's hotspot "
                          + "and connect to it.\n\nTap Open Wi-Fi, connect, then press Home to come back here.",
                    pad: "When you pair, FDC2 shows a big number pad over Settings for the 6-digit code, so you "
                         + "don't have to find it in the notifications.\n\nTap Open settings, switch FDC2 on (\"Display "
                         + "over other apps\", or \"Appear on top\"), then press Back to come back here.",
                    notify: "In the next step you type a pairing code into FDC2's notification.\n\nTap Allow, then "
                            + "Allow in the question that appears.",
                    pair: hs.st === "starting"
                          ? "FDC2 is pairing and starting the app window. This can take up to half a minute: leave "
                            + "Wireless debugging on and wait here."
                          : hs.st === "off"
                          ? "FDC2 is already paired. It starts the app window by itself whenever Wi-Fi connects. "
                            + "If it doesn't, tap Start now."
                          : hs.chk.pad
                          ? "1. Tap Open settings. In Developer options, switch Wireless debugging on (tap Allow).\n"
                            + "2. Tap Pair device with pairing code. A 6-digit code appears.\n"
                            + "3. Type the 6 digits on FDC2's number pad.\n"
                            + "FDC2 comes back here by itself."
                          : "1. Tap Open settings. In Developer options, switch Wireless debugging on (tap Allow).\n"
                            + "2. Tap Pair device with pairing code. A 6-digit code appears.\n"
                            + "3. Pull down the notifications from the top of the screen. In FDC2's, tap Enter code and "
                            + "type the 6 digits (it stays there until you do).\nFDC2 finishes by itself.",
                    done: !hs.helperSteps ? "FDC2 is now your home screen. Nothing more to do." : "Apps now open inside the app window. From now on FDC2 starts it by itself, whenever it opens "
                          + "or Wi-Fi connects." + (hs.chk.home ? " FDC2 is your home screen too." : "") + " Nothing more to do.",
                    old: "Apps inside the app window need Android 10 or newer.",
                    pc: "Android 10 has no Wireless debugging. With the device connected to a computer that has adb, "
                        + "run:\nadb shell sh " + (hs.avail ? Apps.helperScript : "") })[hs.step]
            }
            Text {                                   // what is happening, or why it did not go ahead
                width: parent.width
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: Math.max(15, hs.u * 0.036); font.bold: true
                color: hs.note !== "" ? Theme.error : Theme.dimText
                text: hs.note !== "" ? hs.note
                      : hs.st === "starting" ? (hs.avail && Apps.helperStatus !== "" ? Apps.helperStatus : "Starting the app window…")
                      : (hs.step === "pair" && hs.avail) ? Apps.helperStatus
                      : (hs.stepNo > 0 ? "FDC2 moves on by itself when this step is done." : "")
            }
            // S3v: the home screen as a switch (the helper sets it), instead of a step of its own
            ActionButton {
                width: parent.width; height: hs.u * 0.09
                visible: hs.step === "welcome" && hs.askHome && hs.helperSteps
                label: "Also make FDC2 the home screen: " + (Apps.homeSkip ? "off" : "on")
                highlight: !Apps.homeSkip
                onClicked: Apps.homeSkip = !Apps.homeSkip
            }
            Grid {                               // three across, two on a narrow screen
                columns: col.width > hs.u * 1.2 ? 3 : 2
                spacing: hs.u * 0.025
                readonly property real bh: Math.max(48, hs.u * 0.1)
                readonly property real bw: (col.width - (columns - 1) * spacing) / columns
                ActionButton {                       // the step's own action
                    width: parent.bw; height: parent.bh; highlight: true
                    visible: label !== ""
                    label: ({ welcome: "Start", home: "Set as home", dev: "Open settings", wifi: "Open Wi-Fi", pad: "Open settings", notify: "Allow",
                              pair: hs.st === "starting" ? "" : hs.st === "off" ? "Start now" : "Open settings",
                              done: "OK", old: "", pc: "" })[hs.step]
                    onClicked: {
                        switch (hs.step) {
                        case "welcome": hs.begin(); break
                        case "home": Apps.openSetting("home"); break
                        case "dev": Apps.openSetting("about"); break
                        case "wifi": Apps.openSetting("wifi"); break
                        case "pad": Apps.openSetting("pad"); break
                        case "notify": Apps.openSetting("notify"); break
                        case "pair":
                            if (hs.st === "off") Apps.startHelper()
                            else { var e = Apps.pairHelper(); hs.note = e }
                            break
                        case "done": hs.close(); break
                        }
                    }
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: hs.step !== "done"
                    label: hs.step === "welcome" ? "Later" : "Close"
                    onClicked: hs.close()
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: (hs.step === "welcome" && !hs.hold) || hs.step === "home" || hs.step === "pad"
                    label: hs.step === "home" ? "Skip" : hs.step === "pad" ? "Use notification" : "Don't ask again"
                    onClicked: {
                        if (hs.step === "pad") { hs.padSkip = true; return }
                        if (hs.step === "home") { Apps.homeSkip = true; if (!hs.helperSteps) hs.close() }
                        else { Apps.helperPromptOff = true; Apps.homeSkip = true; hs.close() }
                    }
                }
            }
        }
        }
    }
}
