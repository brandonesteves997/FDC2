// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import "Materials.js" as Mat

// What the app window (AppWindow.qml) shows on Android. Pick an app (Maps, Spotify ...) and it runs inside this
// box at exactly its size (AppWindow.java and FDC2's helper). Until the helper is set up, tapping the box opens the
// setup wizard (HelperSetup.qml); FDC2 never uses floating windows. Hold the box to pick a different app.
// The app last used comes back on its own once the helper runs.
// Used only when Apps.available (the Android build).
Item {
    id: ab
    property Item box: parent              // the widget whose box the app window covers
    property real u: Math.max(1, Math.min(width, height))
    property color accent: "#5E5CE6"
    property bool picking: !Apps.boxApp.pkg
    property bool restored: false          // the app last used has been brought back once
    property bool live: true               // false = a preview in a menu: shows the box, opens nothing
    property color ink: "#C8CCD2"
    property color dim: "#7C828C"
    property bool square: true
    property string show: "apps"           // the theme's own settings (AppWindow.qml)
    property bool tray: false              // the theme has an apps tray of its own: Home leaves the window empty
    property bool wantHead: true
    property bool wantNames: true
    property real iconK: 1
    property real pad: u * 0.05

    // The box in screen pixels. For a turned widget, the middle corner values give a rectangle that stays inside it.
    // The app's picture is a plain rectangle drawn by Android on top of FDC2, so it cannot fade or follow a card
    // shape the way the Studio draws the box. It fills only the clear middle: inside the item's soft edge (Card >
    // Edge fade, with its reach on each side), so it never spills over the items beside it.
    function hostOf() { var it = box; while (it) { if (it.fadeAmt !== undefined && it.edgeK !== undefined) return it; it = it.parent } return null }
    // S3k: the app's picture is cut to the card's own shape and soft edge (maskCard, saved as a picture and handed
    // to AppWindow.java), so it looks as the box does in the Studio. Then the picture covers the whole item and the
    // cut does the rest. A turned item keeps the plain clear area instead.
    readonly property var host: hostOf()
    readonly property bool maskOn: live && host !== null && (host.clipOn || host.fadeAmt > 0.01 || rimIn > 0)
    // the rim of the item's own card: Android draws the app on top of everything here, so it stays inside the rim or it would cover it
    readonly property real rimIn: { var f = host !== null ? host.fx || {} : {}
                                    return host !== null && host.matShown === true && ((f.rim || "") !== "" || f.frame === true)
                                           ? Math.ceil(Math.max(2, Math.min(host.width, host.height) * Mat.num(f, "rim_w", 0.07))) : 0 }
    readonly property string maskKey: !maskOn ? "" : JSON.stringify([host.shape, host.flipX, host.flipY, host.fadeAmt, host.edgeK, host.adjPts, host.adjSize, host.adjTs,
                                                                    host.adjTip, host.adjTe, host.adjSmooth, host.rad, rimIn, Math.round(host.width), Math.round(host.height)])
    property string maskSent: "-"
    function sendMask() {
        if (!live) return
        if (!maskOn) { if (maskSent !== "") { maskSent = ""; Apps.setMask("") } return }
        if (maskKey === maskSent || maskCard.width < 4) return
        var key = maskKey
        maskCard.grabToImage(function (res) {
            var path = Apps.maskPath()
            if (res.saveToFile(path)) { ab.maskSent = key; Apps.setMask(path) }
        })
    }
    onMaskKeyChanged: maskTimer.restart()
    Timer { id: maskTimer; interval: 300; onTriggered: ab.sendMask() }
    ShapeCard {                              // the mask: white where the app shows, fading out at a soft edge
        id: maskCard
        x: -30000; y: 0
        visible: ab.maskOn
        width: ab.host ? ab.host.width - 2 * ab.rimIn : 0; height: ab.host ? ab.host.height - 2 * ab.rimIn : 0
        alphaMask: true
        cornerScale: ab.host ? ab.host.rad : 1
        shape: !ab.host || ab.host.shape === "" ? "rect" : ab.host.shape
        fullRect: ab.host ? !ab.host.clipOn && ab.host.fadeAmt <= 0.01 : true
        flipX: ab.host ? ab.host.flipX : false; flipY: ab.host ? ab.host.flipY : false
        adjPts: ab.host ? ab.host.adjPts : []; adjSmooth: ab.host ? ab.host.adjSmooth : false; adjSize: ab.host ? ab.host.adjSize : 1
        adjTs: ab.host ? ab.host.adjTs : 0; adjTip: ab.host ? ab.host.adjTip : 0.5; adjTe: ab.host ? ab.host.adjTe : 1
        fade: ab.host ? ab.host.fadeAmt : 0
        edgeK: ab.host ? ab.host.edgeK : [1, 1, 1, 1]
    }
    function clearArea() {                  // [item, x, y, w, h] in that item's own space
        var h = hostOf()
        if (h && maskOn) return [h, rimIn, rimIn, h.width - 2 * rimIn, h.height - 2 * rimIn]        // cut to the shape: the whole item, inside its rim
        if (!h || h.fadeAmt <= 0.01) return [box, 0, 0, box.width, box.height]
        var k = h.edgeK && h.edgeK.length === 4 ? h.edgeK : [1, 1, 1, 1], span = Math.min(0.48, h.fadeAmt * 0.5)
        var l = h.width * span * 0.5 * k[0], r = h.width * span * 0.5 * k[1], t = h.height * span * 0.5 * k[2], b = h.height * span * 0.5 * k[3]
        // the box itself may be smaller than the item (Card > Content size): keep to whichever is smaller
        var p0 = box.mapToItem(h, 0, 0), p1 = box.mapToItem(h, box.width, box.height)
        var x0 = Math.max(l, Math.min(p0.x, p1.x)), y0 = Math.max(t, Math.min(p0.y, p1.y))
        var x1 = Math.min(h.width - r, Math.max(p0.x, p1.x)), y1 = Math.min(h.height - b, Math.max(p0.y, p1.y))
        if (x1 - x0 < 20 || y1 - y0 < 20) return [box, 0, 0, box.width, box.height]
        return [h, x0, y0, x1 - x0, y1 - y0]
    }
    // An item that is turned, tilted or laid onto four corners: where the window's own corners are on the screen, clockwise from the top
    // left. null = it stands straight.
    function corners() {
        var h = host, ca = clearArea(), it = ca[0]
        if (h === null || !h.tilted && (h.rotation % 360) === 0) return null
        var pts = [[ca[1], ca[2]], [ca[1] + ca[3], ca[2]], [ca[1] + ca[3], ca[2] + ca[4]], [ca[1], ca[2] + ca[4]]]
        return pts.map(function (q) {
            var p = it === h ? Qt.point(q[0], q[1]) : it.mapToItem(h, q[0], q[1])
            // a tilted item is drawn off screen with a margin that is squeezed in and stretched out again: that stretch does not move anything
            if (h.tilted) p = Qt.point(h.width / 2 + (p.x - h.width / 2) * h.width / (h.width + 2 * h.tiltPad), h.height / 2 + (p.y - h.height / 2) * h.height / (h.height + 2 * h.tiltPad))
            return h.mapToItem(null, p.x, p.y)
        })
    }
    function screenRect() {
        var dpr = Screen.devicePixelRatio
        var c = corners()
        if (c !== null) {                    // left and top of the box round the corners, and the window's own flat size
            var far = function (a, b) { return Math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)) }
            return { x: Math.floor(Math.min(c[0].x, c[1].x, c[2].x, c[3].x) * dpr), y: Math.floor(Math.min(c[0].y, c[1].y, c[2].y, c[3].y) * dpr),
                     w: Math.round((far(c[0], c[1]) + far(c[3], c[2])) / 2 * dpr), h: Math.round((far(c[0], c[3]) + far(c[1], c[2])) / 2 * dpr),
                     lean: c.map(function (p) { return (p.x * dpr).toFixed(1) + "," + (p.y * dpr).toFixed(1) }).join(",") }
        }
        var ca = clearArea(), it = ca[0]
        var pts = [it.mapToItem(null, ca[1], ca[2]), it.mapToItem(null, ca[1] + ca[3], ca[2]),
                   it.mapToItem(null, ca[1], ca[2] + ca[4]), it.mapToItem(null, ca[1] + ca[3], ca[2] + ca[4])]
        var xs = pts.map(function (p) { return p.x }).sort(function (a, b) { return a - b })
        var ys = pts.map(function (p) { return p.y }).sort(function (a, b) { return a - b })
        var l = xs[1], r = xs[2], t = ys[1], b = ys[2]
        if (r - l < 10) { l = xs[0]; r = xs[3] }
        if (b - t < 10) { t = ys[0]; b = ys[3] }
        return { x: Math.round(l * dpr), y: Math.round(t * dpr), w: Math.round((r - l) * dpr), h: Math.round((b - t) * dpr), lean: "" }
    }
    function openApp(app) {
        if (!live) return
        Apps.updateInline()                  // inside the window if FDC2's helper runs now, else the setup wizard
        if (inside) restored = true          // else it comes back by itself once the helper runs
        var r = screenRect()
        Apps.setBoxRect(r.x, r.y, r.w, r.h, r.lean)
        sendMask()
        if (Apps.open(app, r.x, r.y, r.w, r.h))
            picking = false
    }
    // Home: the app goes, and the window is as the theme has it with no app open (its app list, a picture, or nothing)
    function goHome() {
        Apps.refresh()
        favFor = ""
        // nothing shows there without an app: pressed once more, Home brings the app list up
        asked = picking && !asked && show !== "apps" && !tray
        picking = true
    }
    // the item is a rectangle, the window may not be: a tap where its shape is cut away belongs to what shows there
    function inside_(it, p) {
        if (!maskOn || host === null) return true
        var q = it.mapToItem(host, p.x, p.y)
        return Apps.maskShows(q.x / host.width, q.y / host.height)
    }
    function startPicking() {
        Apps.refresh()
        favFor = ""
        asked = true
        picking = true
    }
    // S3n: an app button tray's plus: the next app picked becomes that button's favourite (and opens)
    property string favFor: ""
    property int favSlot: -1
    function picked(app) {
        if (favFor !== "") { Apps.setFavourite(favFor, favSlot, app); favFor = "" }
        openApp(app)
    }

    Component.onCompleted: if (live) { Apps.refresh(); Apps.updateInline(); Apps.attachBox(true) }   // the apps; the helper's state
    Component.onDestruction: if (live) Apps.attachBox(false)
    // Apps inside the window (FDC2's helper): checked every few seconds, so a helper started meanwhile is noticed
    readonly property bool inside: Apps.inlineState === "ready"
    Timer { interval: 3000; running: ab.live; repeat: true; onTriggered: Apps.updateInline() }
    // S3k: after Full screen, coming back to FDC2 (Home, or Back out of the app) puts the app back in the window
    property bool wentFull: false
    property real fullSince: 0
    // on the way to the whole screen FDC2 can be told that it is in front once more: only what comes later is a coming back
    Timer { id: fullCheck; interval: 3500; onTriggered: if (ab.live && ab.wentFull && Qt.application.state === Qt.ApplicationActive) { ab.wentFull = false; Apps.restoreRotation(); backTimer.restart() } }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (ab.live && ab.wentFull && Qt.application.state === Qt.ApplicationActive) {
                if (Date.now() - ab.fullSince < 3500) { fullCheck.restart(); return }
                ab.wentFull = false
                Apps.restoreRotation()
                backTimer.restart()
            }
        }
    }
    Timer { id: backTimer; interval: 600; onTriggered: if (Apps.boxApp.pkg) ab.openApp(Apps.boxApp) }
    // an app is running in the window: what is drawn here (its icon, a hint) must not show through an app that is see-through
    readonly property bool covered: live && !picking && inside && Apps.boxActive && Apps.inlineError === "" && Apps.lastError === ""
    // the app inside closed itself (Back in its first page) and nothing is left on its screen: the app list comes back
    property int emptyFor: 0
    Connections { target: Apps; function onBoxTasksRead(n) {
        if (n !== 0 || !ab.covered || Apps.boxApp.pkg === undefined) { ab.emptyFor = 0; return }
        if (++ab.emptyFor >= 2) { ab.emptyFor = 0; ab.goHome() } } }
    // the app's picture covers this box; hidden while the menu is open or the app list is showing
    readonly property bool pictureShown: live && !picking && !Apps.menuOpen
    onPictureShownChanged: Apps.setInlineVisible(pictureShown)
    Connections {
        target: Apps
        // the device's Recents button: an app of this window was picked there, and is back in it
        function onDevicePressed(what) {
            // an app came up over FDC2 by itself (CarPlay, when the phone connects) and was put in the window: show it there
            if (ab.live && what === "took") { ab.restored = true; ab.asked = false; ab.picking = false; ab.reportRect(); return }
            if (!ab.live || what.indexOf("picked:") !== 0) return
            var a = Apps.apps.filter(function (o) { return o.pkg === what.slice(7) })
            if (a.length) ab.openApp(a[0])
        }
        function onPickRequested() { if (ab.live) ab.startPicking() }
        function onOpenAppRequested(app) { if (ab.live) ab.openApp(app) }           // S3n: recent apps, app buttons
        // S3v: a favourite app button's app is picked in the All apps menu (AppsMenu.qml), with or without a window
        function onAdjustRequested() { if (ab.live && Apps.boxApp.pkg) { ab.picking = false; ab.adjusting = true; adjIdle.restart() } }
        // the theme's Android buttons (Controls.qml): Back, Home (this window's app list), Recent (the app before)
        function onNavRequested(what) {
            if (!ab.live) return
            if (what === "home") ab.goHome()
            else if (what === "full") {                     // S3k: the app in the window opens on the whole screen
                if (ab.picking || !Apps.boxApp.pkg) return
                if (Apps.fullScreen() === "") { ab.fullSince = Date.now(); ab.wentFull = true }
            }
            else if (what === "recent") { if (Apps.prevApp.pkg) ab.openApp(Apps.prevApp) }
            else if (what === "back") {
                if (ab.picking) { if (Apps.boxApp.pkg) ab.picking = false }
                else Apps.sendBack()
            }
        }
    }
    // keep Apps told where the box is, so Settings > Bluetooth can open in it too
    function reportRect() { if (live) { var r = screenRect(); Apps.setBoxRect(r.x, r.y, r.w, r.h, r.lean); sendMask() } }
    onWidthChanged: rectTimer.restart()
    onHeightChanged: rectTimer.restart()
    Timer { id: rectTimer; interval: 1500; running: ab.live; repeat: true; onTriggered: ab.reportRect() }      // the picture follows the box if the theme moves it
    // the app last used comes back by itself once the screen has settled and the helper runs
    Timer {
        interval: 2500; running: ab.live && ab.inside && !ab.restored && !!Apps.boxApp.pkg; repeat: false
        onTriggered: ab.openApp(Apps.boxApp)
    }

    // ---- the app in the box: shown behind its window, and whenever the window is closed or hidden ----
    Item {
        id: appSide
        anchors.fill: parent
        visible: !ab.picking
        Image {
            id: bigIcon
            visible: !ab.covered
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -ab.u * 0.08
            width: ab.u * 0.32 * ab.iconK; height: width
            source: Apps.boxApp.icon ? "file://" + Apps.boxApp.icon : ""
            sourceSize.width: 128; sourceSize.height: 128
            fillMode: Image.PreserveAspectFit
        }
        Text {
            anchors.top: bigIcon.bottom; anchors.topMargin: ab.u * 0.04
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.9
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: ab.u * 0.07; font.bold: true
            color: ab.ink
            text: Apps.boxApp.label || ""
            visible: ab.wantNames && !ab.covered
        }
        Text {
            visible: !ab.covered
            anchors.bottom: parent.bottom; anchors.bottomMargin: ab.u * 0.05
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.9
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: ab.u * 0.045
            color: (Apps.lastError !== "" || Apps.inlineError !== "") ? "#FF6B6B" : ab.dim
            text: Apps.inlineError !== "" ? Apps.inlineError
                  : Apps.lastError !== "" ? "Could not open it: " + Apps.lastError
                  : ab.inside ? "Tap to show, hold to change app"
                  : Apps.inlineState === "starting" ? "Starting the app window…"
                  : Apps.inlineState === "off" ? "Waiting for Wi-Fi to start the app window, tap for help"
                  : Apps.inlineState === "old-android" ? "Apps inside this window need Android 10 or newer"
                  : Apps.inlineState === "pc-only" ? "Android 10: start FDC2's helper from a computer (Menu > Apps)"
                  : "Tap to set up the app window"
        }
        MouseArea {
            id: appTap
            anchors.fill: parent
            onPressed: (m) => { if (!ab.inside_(appTap, m)) m.accepted = false }          // (containmentMask is not asked for children from Qt 6.12)
            onClicked: ab.inside ? ab.openApp(Apps.boxApp) : Apps.requestSetup()
            onPressAndHold: ab.startPicking()
        }
    }

    // ---- S3n: Position: sliders beside the app window, the app moving live ----
    // The app's picture is drawn by Android on top of FDC2 over the whole box, so the panel goes in the biggest free
    // space beside the box (left, right, above or below) on FDC2's top level, where the picture does not cover it.
    property bool adjusting: false
    Timer { id: adjIdle; interval: 30000; onTriggered: ab.adjusting = false }     // forgotten: it goes by itself
    Item {
        id: adjPanel
        visible: ab.adjusting && ab.live
        parent: ab.Window.window ? ab.Window.window.contentItem : ab
        z: 100000
        readonly property var bv: Apps.boxView
        readonly property var r: {                                   // where the box is, in the window
            var w = parent ? parent.width : 0, h = parent ? parent.height : 0
            var p0 = ab.mapToItem(null, 0, 0), p1 = ab.mapToItem(null, ab.width, ab.height)
            var bx = Math.min(p0.x, p1.x), by = Math.min(p0.y, p1.y), bw = Math.abs(p1.x - p0.x), bh = Math.abs(p1.y - p0.y)
            var sp = [ { s: "l", room: bx }, { s: "r", room: w - bx - bw }, { s: "t", room: by }, { s: "b", room: h - by - bh } ]
            var side = sp[0]
            for (var i = 1; i < 4; ++i) {
                // a side strip is worth more than a top / bottom one of the same width (the sliders stack)
                var k = (sp[i].s === "l" || sp[i].s === "r") ? sp[i].room : sp[i].room * 1.6
                var kb = (side.s === "l" || side.s === "r") ? side.room : side.room * 1.6
                if (k > kb) side = sp[i]
            }
            var m = Math.min(w, h) * 0.015
            if (side.s === "l") return { x: m, y: Math.max(m, by), w: Math.max(120, bx - 2 * m), h: Math.min(h - 2 * m, Math.max(bh, h * 0.5)), vert: true }
            if (side.s === "r") return { x: bx + bw + m, y: Math.max(m, by), w: Math.max(120, w - bx - bw - 2 * m), h: Math.min(h - 2 * m, Math.max(bh, h * 0.5)), vert: true }
            if (side.s === "t") return { x: Math.max(m, bx), y: m, w: Math.min(w - 2 * m, Math.max(bw, w * 0.5)), h: Math.max(80, by - 2 * m), vert: false }
            return { x: Math.max(m, bx), y: by + bh + m, w: Math.min(w - 2 * m, Math.max(bw, w * 0.5)), h: Math.max(80, h - by - bh - 2 * m), vert: false }
        }
        x: r.x; y: r.y; width: r.w; height: r.h
        MouseArea { anchors.fill: parent; onPressed: (m) => { adjIdle.restart(); m.accepted = false } }      // any touch keeps it open
        Rectangle { anchors.fill: parent; radius: Math.min(width, height) * 0.04; color: "#E6101318"; border.color: Theme.outline; border.width: 1 }
        Column {
            anchors.fill: parent
            anchors.margins: Math.min(parent.width, parent.height) * 0.05
            spacing: height * 0.02
            readonly property real rowH: adjPanel.r.vert ? height * 0.2 : height * 0.3
            FitText { width: parent.width; height: parent.rowH * 0.45; font.bold: true; color: Theme.text
                      text: (Apps.boxApp.label || "App") + ": position" }
            Repeater {
                model: [ { k: "zoom", n: "Zoom" }, { k: "x", n: "Left / right" }, { k: "y", n: "Up / down" } ]
                delegate: Item {
                    required property var modelData
                    width: parent.width; height: parent.rowH
                    readonly property real v: adjPanel.bv[modelData.k]
                    FitText { width: parent.width; height: parent.height * 0.36; color: Theme.dimText
                              text: modelData.n + "  " + (modelData.k === "zoom" ? Math.round(v * 100) + "%" : Math.round(v * 100)) }
                    TouchSlider {
                        y: parent.height * 0.4; width: parent.width; height: parent.height * 0.56
                        c0: Theme.outline; c1: Theme.accent
                        value: modelData.k === "zoom" ? (v - 1) / 1.5 : (v + 1) / 2
                        onMoved: function (t) {
                            adjIdle.restart()
                            var b = Apps.boxView, z = b.zoom, x = b.x, y = b.y
                            if (modelData.k === "zoom") z = Math.round((1 + t * 1.5) * 100) / 100
                            else if (modelData.k === "x") x = Math.round((t * 2 - 1) * 100) / 100
                            else y = Math.round((t * 2 - 1) * 100) / 100
                            Apps.setBoxView(z, x, y)
                        }
                    }
                }
            }
            Row {
                width: parent.width; height: parent.rowH * 0.6
                spacing: width * 0.04
                Repeater {
                    model: ["RESET", "DONE"]
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        width: (parent.width - parent.spacing) / 2; height: parent.height
                        radius: height * 0.25
                        color: index === 1 ? Theme.accent : Theme.button
                        border.color: Theme.outline; border.width: 1
                        FitText { anchors.fill: parent; anchors.margins: parent.height * 0.22; horizontalAlignment: Text.AlignHCenter
                                  text: modelData; font.bold: true; color: index === 1 ? Theme.onAccent : Theme.text }
                        MouseArea { anchors.fill: parent; onClicked: { if (index === 0) { Apps.resetBoxView(); adjIdle.restart() } else ab.adjusting = false } }
                    }
                }
            }
        }
    }

    // ---- no app chosen yet and the theme shows no list: a tap brings the list up ----
    property bool asked: false                 // the list was asked for
    Item {
        id: emptySide
        anchors.fill: parent
        visible: ab.picking && ab.show !== "apps" && !ab.asked
        Column {
            visible: ab.show === "icon"
            anchors.centerIn: parent; spacing: ab.u * 0.03
            MenuIcon { anchors.horizontalCenter: parent.horizontalCenter; width: ab.u * 0.26 * ab.iconK; height: width; name: "apps"; color: ab.accent; lineW: 2 }
            Text { visible: ab.wantNames; anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: ab.u * 0.06; color: ab.dim; text: "Tap to open an app" }
        }
        MouseArea { id: emptyTap; anchors.fill: parent; enabled: ab.live; onPressed: (m) => { if (!ab.inside_(emptyTap, m)) m.accepted = false }
                    onClicked: if (!ab.tray) ab.startPicking()       // with a tray the list is a long press away
                    onPressAndHold: ab.startPicking() }
    }

    // ---- picking an app ----
    Item {
        id: listSide
        anchors.fill: parent
        anchors.margins: ab.pad
        visible: ab.picking && (ab.show === "apps" || ab.asked)
        Text {
            id: head
            width: parent.width
            visible: ab.wantHead || ab.favFor !== ""
            height: visible ? implicitHeight : 0
            font.pixelSize: ab.u * 0.065; font.bold: true
            color: ab.ink
            elide: Text.ElideRight
            horizontalAlignment: ab.square ? Text.AlignLeft : Text.AlignHCenter
            text: ab.favFor !== "" ? "Pick this button's app" : "Choose an app"
        }
        GridView {
            id: grid
            anchors.top: head.bottom; anchors.topMargin: ab.u * 0.03
            anchors.bottom: foot.top; anchors.bottomMargin: ab.u * 0.02
            width: parent.width
            clip: true
            // a list takes every press on it: not those where the window is cut away
            containmentMask: QtObject { function contains(point: point): bool { return point.x >= 0 && point.y >= 0 && point.x <= grid.width && point.y <= grid.height && ab.inside_(grid, point) } }
            readonly property int cols: Math.max(2, Math.floor(width / (ab.u * 0.26 * ab.iconK)))
            cellWidth: width / cols
            cellHeight: cellWidth * 1.15
            model: Apps.apps
            delegate: Item {
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                Image {
                    id: ic
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.06
                    width: parent.width * 0.58; height: width
                    source: modelData.icon ? "file://" + modelData.icon : ""
                    sourceSize.width: 128; sourceSize.height: 128
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Text {
                    anchors.top: ic.bottom; anchors.topMargin: parent.height * 0.04
                    width: parent.width * 0.94
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(10, ab.u * 0.042)
                    color: ab.ink
                    visible: ab.wantNames
                    text: modelData.label
                }
                MouseArea { anchors.fill: parent; onClicked: ab.picked(modelData) }
            }
        }
        Text {
            anchors.centerIn: grid
            visible: grid.count === 0
            font.pixelSize: ab.u * 0.05
            color: ab.dim
            text: "Looking for apps…"
        }
        // bottom row: Back (once an app has been chosen). The screen shape is in the main menu: Screen size.
        Item {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: Apps.boxApp.pkg ? ab.u * 0.1 : 0
            Rectangle {
                visible: !!Apps.boxApp.pkg
                anchors.right: parent.right
                width: parent.width * 0.3; height: parent.height
                radius: height * 0.3
                color: Theme.button; border.color: Theme.outline; border.width: 1
                Text { anchors.centerIn: parent; font.pixelSize: ab.u * 0.042; color: ab.ink; text: "Back" }
                MouseArea { anchors.fill: parent; onClicked: { ab.favFor = ""; ab.picking = false } }
            }
        }
    }
}
