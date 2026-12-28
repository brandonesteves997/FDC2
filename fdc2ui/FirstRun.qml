// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Android app: the first-boot setup. It opens by itself until it has been finished once, and again from Menu > Settings >
// Setup and permissions. Three parts, in the order they need each other:
//   1. permissions   every permission FDC2 uses, with what it is for. ALLOW ALL goes through the missing ones one after
//                    another by itself (Android's questions, then its two Settings switches)
//   2. car data      OBD-II with a Bluetooth adapter (ELM327, Carista: ObdSetup.qml), with a Wi-Fi one, or the CAN bus
//   3. app window    HelperSetup.qml (which also offers FDC2 as the home screen)
// Every part can be skipped. Where it got to is kept (Apps.setupStep), so a restart half way carries on from there.
Item {
    id: fr
    property Item helper                        // HelperSetup
    property Item obdWizard                     // ObdSetup
    signal finished()
    property real u: Math.min(width, height)
    property bool open: false
    property string step: "welcome"             // welcome allow source wifi can obd app done  (obd, app: that wizard is showing)
    readonly property int part: ({ allow: 1, source: 2, wifi: 2, can: 2, obd: 2, app: 3 })[step] || 0
    visible: open && step !== "obd" && step !== "app"

    property bool only: false                   // just the permissions page (a theme asked for one)
    function show(at, alone) { only = alone === true; open = true; to(at || "welcome") }
    // Android's permissions, and FDC2's own: the small programs a theme can bring
    function list() { return Apps.permissions().concat([{ id: "widgets", ok: CodeWidgets.all }]) }
    function leaveAllow() { CodeWidgets.setAnswered(); if (only) finish(); else to("source") }
    function to(s) {
        step = s
        if (s === "allow") { perms = list(); asked = ({}); running = false; justDone = false }
        if (s === "wifi") { ipNo = 0; waited = 0; trying = false }
        if (!only && (s === "allow" || s === "source" || s === "app")) Apps.setupStep = s
        if (s === "obd") { Apps.setObdLink("bt"); obdWizard.show() }
        if (s === "app") {
            Apps.updateInline()
            var homeOk = Apps.homeSkip || Apps.setupCheck().home
            if (Apps.inlineState === "old-android" || (Apps.inlineState === "ready" && homeOk)) { to("done"); return }
            helper.autoShown = true
            helper.show(false)
        }
    }
    // Android's Back: one page back; the first page and the last one close it
    function back() { running = false; if (step === "allow" && only) leaveAllow(); else if (step === "allow") to("welcome"); else if (step === "source") to("allow"); else if (step === "wifi" || step === "can") to("source"); else if (step === "done") finish() }
    function finish() { Apps.setupStep = "done"; open = false; finished() }
    Component.onCompleted: if (Apps.setupStep !== "done") show(Apps.setupStep === "" ? "welcome" : Apps.setupStep)

    // the other wizards hand back here when they close
    Connections { target: fr.obdWizard; function onOpenChanged() { if (fr.open && fr.step === "obd" && !fr.obdWizard.open) fr.to(Obd.connected || Apps.obdDevice !== "" ? "app" : "source") } }
    Connections { target: fr.helper; function onOpenChanged() { if (fr.open && fr.step === "app" && !fr.helper.open) fr.to("done") } }

    // ---------------------------------------------------------------- 1. permissions
    property var perms: []
    property var asked: ({})                    // how often each was asked for since this page opened
    property bool running: false                // ALLOW ALL is going through them
    property bool justDone: false
    property int still: 0                       // seconds FDC2 has been in front since the last question
    readonly property int missing: perms.filter(function (p) { return !p.ok }).length
    readonly property var about: ({ near: ["Nearby devices", "Finds your OBD adapter"],
                                    notify: ["Notifications", "Asks for the pairing code"],
                                    mic: ["Microphone", "Moves the music visualiser"],
                                    over: ["Display over other apps", "Number pad for pairing"],
                                    music: ["Notification access", "Shows the song that is playing"],
                                    widgets: ["Theme widgets", "Runs code that comes in a theme"] })
    readonly property var onPages: ["over", "music"]        // switches on a page of Android's settings, not pop-ups
    function ask(id) {
        if (id === "widgets") { CodeWidgets.all = true; perms = list(); asked = Object.assign({ widgets: 1 }, asked); return }
        var a = Object.assign({}, asked), n = (a[id] || 0) + 1
        a[id] = n; asked = a; still = 0
        // Android stops showing its question after two refusals: then FDC2's own Settings page is the way
        // (from Android 13 these two pages refuse an app that did not come from the Play Store: the way to allow it is on that page too)
        Apps.askPermission(n > 2 && onPages.indexOf(id) < 0 || n > 1 && onPages.indexOf(id) >= 0 ? "details" : id)
    }
    function askNext() {
        if (!CodeWidgets.all) ask("widgets")
        var popups = perms.filter(function (p) { return !p.ok && onPages.indexOf(p.id) < 0 })
        if (popups.length > 0 && !asked.popups) { ask("popups"); return }
        var screens = perms.filter(function (p) { return !p.ok && onPages.indexOf(p.id) >= 0 && !asked[p.id] })
        if (screens.length > 0) { ask(screens[0].id); return }
        running = false
    }
    Timer {
        interval: 1000; repeat: true; running: fr.open && fr.step === "allow"
        onTriggered: {
            fr.still = Qt.application.state === Qt.ApplicationActive ? fr.still + 1 : 0
            var n = fr.list()
            if (JSON.stringify(n) !== JSON.stringify(fr.perms)) fr.perms = n
            if (fr.running && fr.still >= 2) fr.askNext()
            if (fr.missing === 0 && Object.keys(fr.asked).length > 0 && !fr.justDone) { fr.justDone = true; fr.running = false; onward.start() }
        }
    }
    Timer { id: onward; interval: 900; onTriggered: if (fr.step === "allow") fr.leaveAllow() }

    // ---------------------------------------------------------------- 2. a Wi-Fi adapter: tries the usual addresses in turn
    readonly property var ips: ["192.168.0.10:35000", "192.168.4.1:35000", "192.168.1.10:35000"]
    property int ipNo: 0
    property int waited: 0
    property bool trying: false
    readonly property bool reached: trying && Obd.stage >= 2
    function tryWifi(n) { ipNo = n; waited = 0; trying = true; Apps.setObdLink("wifi"); Apps.setObdWifi(ips[n]); Apps.setCarData("obd"); if (!Obd.connected) Obd.reconnect() }
    Timer {
        interval: 1000; repeat: true; running: fr.open && fr.step === "wifi" && fr.trying && !Obd.connected
        onTriggered: if (++fr.waited >= 7 && !fr.reached) { if (fr.ipNo < 2) fr.tryWifi(fr.ipNo + 1); else fr.trying = false }
    }

    // ---------------------------------------------------------------- the screen (as the other setup screens look)
    MouseArea { anchors.fill: parent }           // the cluster behind waits
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.75 }

    component Words: Text { width: parent ? parent.width : 0; wrapMode: Text.WordWrap; font.pixelSize: Math.max(15, fr.u * 0.04); lineHeight: 1.15; color: Theme.text }
    component Choice: Item {                     // a big tappable row: a title, what it means, and its state or an arrow
        id: ch
        property string label
        property string detail
        property string icon: ""
        property string state_: ""               // "" = an arrow, "ok" = a tick, "none" = only says so, else a button's word
        property real h: Math.max(56, fr.u * 0.13)
        signal tapped()
        readonly property bool can: state_ !== "ok" && state_ !== "none"
        Accessible.role: Accessible.Button; Accessible.name: label; Accessible.description: (state_ === "ok" ? "Done. " : "") + detail
        Accessible.onPressAction: if (can) tapped()
        width: parent ? parent.width : 0; height: h
        ShapeCard { anchors.fill: parent; shape: "notch"; adjSize: 0.4; strokeW: 1
                    fill: chTap.pressed && ch.can ? Qt.rgba(1, 1, 1, 0.14) : Theme.card; stroke: ch.state_ === "ok" ? Theme.accent : Theme.outline }
        MenuIcon { id: chIcon; visible: ch.icon !== ""; x: fr.u * 0.035; anchors.verticalCenter: parent.verticalCenter
                   width: visible ? fr.u * 0.055 : 0; height: fr.u * 0.055; name: ch.icon; color: Theme.accent; lineW: 2 }
        Column {
            x: chIcon.visible ? chIcon.x + chIcon.width + fr.u * 0.03 : fr.u * 0.035; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - fr.u * (ch.state_ === "Allow" ? 0.135 : 0.1)
            Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: Math.max(15, fr.u * 0.036); font.bold: true; color: Theme.text; text: ch.label }
            Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: Math.max(12, fr.u * 0.029); color: Theme.dimText; text: ch.detail }
        }
        Text { visible: ch.state_ !== "" && ch.can; anchors.right: parent.right; anchors.rightMargin: fr.u * 0.035; anchors.verticalCenter: parent.verticalCenter
               font.pixelSize: Math.max(13, fr.u * 0.034); font.bold: true; color: Theme.text; text: ch.state_ }
        MenuIcon { visible: ch.state_ === "" || ch.state_ === "ok"; anchors.right: parent.right; anchors.rightMargin: fr.u * 0.04; anchors.verticalCenter: parent.verticalCenter
                   width: fr.u * 0.045; height: width; name: ch.state_ === "ok" ? "check" : "next"; color: ch.state_ === "ok" ? Theme.accent : Theme.dimText; lineW: 2.4 }
        MouseArea { id: chTap; anchors.fill: parent; enabled: ch.can; onClicked: ch.tapped() }
    }

    Item {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.9, fr.u * 1.7)
        height: Math.min(parent.height * 0.96, col.height + fr.u * 0.11)
        ShapeCard { anchors.fill: parent; shape: "notch"; adjSize: 0.4; fill: Theme.bg; stroke: Theme.accent; strokeW: 1.6 }
        Flickable {
          anchors.fill: parent; anchors.margins: 2
          contentHeight: col.height + fr.u * 0.11 - 4; clip: interactive; interactive: contentHeight > height + 1
          boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            x: fr.u * 0.05; y: fr.u * 0.06
            width: card.width - 2 * x
            spacing: fr.u * 0.02

            StepBar { visible: fr.part > 0 && !fr.only; width: parent.width; u: fr.u; names: ["Permissions", "Car data", "App window"]; now: fr.part }   // where this is, and what is still to come
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                font.bold: true; font.pixelSize: fr.u * 0.058; color: Theme.accent
                text: ({ welcome: "Welcome to FDC2", allow: "What FDC2 needs", source: "Where does the car data come from?",
                         wifi: Obd.connected ? "Connected" : "Connect your Wi-Fi adapter", can: "CAN bus", done: "FDC2 is ready" })[fr.step] || ""
            }

            Words { visible: fr.step === "welcome"
                    text: "Three things to set up, about five minutes, once:\n\n1.  Permissions\n2.  Car data, from an OBD-II adapter or the CAN bus\n3.  The app window, so Maps and music open inside your theme\n\n"
                          + "Skip any of them now and do it later in Menu > Settings > Setup and permissions." }

            Grid {                               // 1. one row for each permission, side by side where there is room
              id: permGrid
              visible: fr.step === "allow"
              columns: col.width > fr.u * 1.3 ? 2 : 1
              spacing: fr.u * 0.016
              readonly property real cell: (col.width - (columns - 1) * spacing) / columns
              Repeater {
                model: fr.step === "allow" ? fr.perms : []
                Choice {
                    required property var modelData
                    h: Math.max(56, fr.u * 0.115)
                    label: (fr.about[modelData.id] || [modelData.id])[0]
                    detail: modelData.ok || !fr.asked[modelData.id] || fr.onPages.indexOf(modelData.id) < 0 ? (fr.about[modelData.id] || ["", ""])[1]
                            : modelData.id === "over" ? "Denied? Skip it: pairing works without" : "Denied? The app window turns it on later"
                    width: permGrid.cell
                    state_: modelData.ok ? "ok" : "Allow"
                    onTapped: { fr.running = false; fr.ask(modelData.id) }
                }
              }
            }
            Words { visible: fr.step === "allow" && text !== ""; font.pixelSize: Math.max(13, fr.u * 0.032); color: Theme.dimText
                    text: fr.missing === 0 ? "All allowed."
                          : fr.running ? "Say Allow to each question. For a Settings screen: switch FDC2 on, then press Back."
                          : fr.asked.popups ? "Still missing " + fr.missing + ". Tap one to ask again, or carry on without it." : "" }

            // 2. where the data comes from
            Choice { visible: fr.step === "source"; icon: "bluetooth"; label: "Bluetooth OBD adapter"; detail: "ELM327, Carista, vLinker, Veepeak"; onTapped: fr.to("obd") }
            Choice { visible: fr.step === "source"; icon: "wifi"; label: "Wi-Fi OBD adapter"; detail: "ELM327 Wi-Fi"; onTapped: fr.to("wifi") }
            Choice { visible: fr.step === "source"; icon: "zcar"; label: "CAN bus"; detail: "Needs FDC2's box, not out yet"; onTapped: fr.to("can") }

            Words { visible: fr.step === "wifi" && !fr.trying
                    text: "1.  Plug the adapter into the car's OBD port (usually under the dashboard, driver's side).\n2.  Turn the ignition on.\n"
                          + "3.  Tap Open Wi-Fi and join the adapter's network (often called WiFi_OBDII). It has no internet, that's normal.\n4.  Come back here and tap Connect." }
            Repeater {
                model: fr.step === "wifi" && fr.trying ? [["Reach the adapter", 2], ["Set up the adapter", 3], ["Talk to the car", 4]] : []
                Row {
                    required property var modelData
                    readonly property bool ok: Obd.stage >= modelData[1] || Obd.connected
                    spacing: fr.u * 0.02
                    MenuIcon { width: fr.u * 0.045; height: width; name: parent.ok ? "check" : "next"; color: parent.ok ? Theme.accent : Theme.dimText; lineW: 2.4 }
                    Text { font.pixelSize: Math.max(15, fr.u * 0.04); color: parent.ok ? Theme.text : Theme.dimText; text: modelData[0] }
                }
            }
            Words { visible: fr.step === "wifi" && text !== ""; font.pixelSize: Math.max(13, fr.u * 0.032); color: Theme.dimText
                    text: Obd.connected ? (Obd.protocol !== "" ? Obd.protocol + "\n" : "") + "FDC2 connects by itself from now on."
                          : fr.trying ? (fr.reached ? Obd.status : "Trying " + fr.ips[fr.ipNo].split(":")[0] + ", address " + (fr.ipNo + 1) + " of 3")
                          : fr.waited > 0 ? "No adapter found. Check that this device is on the adapter's Wi-Fi, then try again." : "" }

            Words { visible: fr.step === "can"
                    text: "The CAN bus gives the most: fast gauges, steering, lamps and doors. An Android device can't read it by itself. It needs "
                          + "FDC2's own box wired to the car, which isn't available yet.\n\nPick CAN now and the gauges wait for the box. For live data today, use an OBD-II adapter." }

            Repeater {                           // done: what is set and what is not
                model: fr.step === "done" ? [["Permissions", fr.list().every(function (p) { return p.ok }), "All allowed", "Some not allowed"],
                                             ["Car data", Obd.connected, "Connected", Apps.carData !== "obd" ? "CAN bus: waiting for FDC2's box"
                                                : Apps.obdLink === "wifi" || Apps.obdDevice !== "" ? "OBD-II: connects when the car is on" : "OBD-II: no adapter yet"],
                                             ["App window", Apps.inlineState === "ready", "Apps open inside the theme",
                                              Apps.inlineState === "old-android" ? "Not on this device: needs Android 10 or newer" : "Not set up"]] : []
                Choice {                         // what is missing opens its part again
                    required property var modelData
                    required property int index
                    label: modelData[0]
                    detail: modelData[1] ? modelData[2] : modelData[3]
                    state_: modelData[1] ? "ok" : index === 2 && Apps.inlineState === "old-android" ? "none" : ""      // "none": nothing to set up here
                    onTapped: fr.to(["allow", "source", "app"][index])
                }
            }
            Words { visible: fr.step === "done"; font.pixelSize: Math.max(13, fr.u * 0.034); color: Theme.dimText
                    text: "Next: load your themes in Menu > Themes > Import from storage." }

            Grid {                               // three across, two on a narrow screen
                columns: col.width > fr.u * 1.2 ? 3 : 2
                spacing: fr.u * 0.025
                readonly property real bh: Math.max(48, fr.u * 0.095)
                readonly property real bw: (col.width - (columns - 1) * spacing) / columns
                ActionButton {
                    width: parent.bw; height: parent.bh; highlight: fr.step !== "can"
                    visible: label !== ""
                    label: fr.step === "welcome" ? "Start" : fr.step === "done" ? "Finish"
                         : fr.step === "allow" ? (fr.missing === 0 ? (fr.only ? "Done" : "Next") : fr.running ? "Asking…" : "Allow all")
                         : fr.step === "wifi" ? (Obd.connected ? "Next" : fr.trying ? "" : "Connect")
                         : fr.step === "can" ? "Use CAN bus" : ""
                    onClicked: {
                        switch (fr.step) {
                        case "welcome": fr.to("allow"); break
                        case "allow": if (fr.missing === 0) fr.leaveAllow(); else { fr.asked = ({}); fr.running = true; fr.askNext() } break
                        case "wifi": if (Obd.connected) fr.to("app"); else fr.tryWifi(0); break
                        case "can": Apps.setCarData("can"); fr.to("app"); break
                        case "done": fr.finish(); break
                        }
                    }
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: fr.step === "wifi" && !Obd.connected
                    label: "Open Wi-Fi"
                    onClicked: Apps.openSetting("wifi")
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: (fr.step === "wifi" && !Obd.connected) || fr.step === "can" || fr.step === "source"
                    label: "Back"
                    onClicked: fr.to(fr.step === "source" ? "allow" : "source")
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: fr.step === "welcome" || fr.step === "source" || (fr.step === "allow" && fr.missing > 0)
                    label: fr.step === "welcome" ? "Skip setup" : fr.step === "source" ? "Skip" : "Continue"
                    onClicked: { fr.running = false; if (fr.step === "welcome") fr.finish(); else if (fr.step === "allow") fr.leaveAllow(); else fr.to("app") }
                }
            }
        }
        }
    }
}
