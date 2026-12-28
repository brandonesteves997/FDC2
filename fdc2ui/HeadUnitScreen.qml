// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import "MenuLook.js" as ML

// The head-unit screen itself (moved out of Main.qml in phase S1 so the FDC2 Studio can show the very
// same screen on its canvas). Step 6 widget engine: the screen is built from the active layout preset
// (Layouts): header, top strip, left wing, centre viewport, right wing, bottom strip. Nothing is sized
// in pixels - everything is a fraction of this item.
Item {
    id: win
    objectName: "fdc2Screen"          // S3v: pop-outs (sub menus, the apps tray) open on this, the theme's whole screen
    clip: true
    // FDC2 Studio canvas: allowEditor false = the car's own view (no editor taps), previewOnly true =
    // no mode chimes and no second cluster window
    property bool allowEditor: true
    property bool previewOnly: false
    // S2: the FDC2 Studio canvas has its own Edit panel, so the screen's own side menu and its hints are hidden there
    property bool showMenu: true
    // drive-mode tone (a theme setting): plays when Comfort / Eco / Sport changes
    readonly property string modeNow: Vehicle.sport ? "sport" : Config.driveMode
    property string modePrev: ""
    onModeNowChanged: { if (!previewOnly && modePrev !== "" && Config.modeSound && modeNow !== "off") Audio.chime(modeNow); modePrev = modeNow }
    Timer { interval: 500; running: true; onTriggered: win.modePrev = win.modeNow }
    readonly property bool editorOn: allowEditor && typeof EditorEnabled !== "undefined" && EditorEnabled === true   // false in the head unit (themes are designed in the FDC2 Studio)

    // The start: the theme comes first. What is not on the screen then (the setup pages, the All apps page, the reverse camera) is made a
    // moment later, a bit at a time, or at once when it is asked for before that. The Studio's canvas never needs any of it.
    property bool later: false
    readonly property bool inCar: showMenu && !previewOnly && typeof Studio === "undefined"
    Timer { interval: 700; running: win.inCar && win.built >= win.allOf; onTriggered: win.later = true }
    // The theme's items come up one after another, each as soon as it is made: a big theme on a slow head unit is not a long wait for all
    // of them together. Only while starting.
    // Changing the theme goes the same way: the old one is taken off first, and the menu can close meanwhile.
    function showTheme(key) {
        if (inCar && key !== Layouts.activeKey) built = 0
        Layouts.endPreview()
        Layouts.select(key)
    }
    readonly property int allOf: 1000000
    property int built: inCar ? 0 : allOf
    Timer {
        interval: 1; repeat: true; running: win.built < win.allOf
        onTriggered: {
            if (++win.built < Layouts.freeWidgets.length) return
            win.built = win.allOf
            if (typeof Startup !== "undefined" && !Startup.done) Startup.done = true
        }
    }

    readonly property real u: Math.min(width, height)
    property bool clusterTestOn: false        // SETTINGS > CLUSTER TEST: show the cluster as an ordinary window
    property color backlight: Theme.backlight
    property color accent: Theme.accent
    Behavior on backlight { ColorAnimation { duration: 400 } }
    Behavior on accent { ColorAnimation { duration: 400 } }

    // ---- geometry (all fractions) ----
    readonly property real pad: u * 0.02
    // While editing, empty regions are still shown so widgets can be added to them
    // Layout "stage": "grid" = header + 4 regions + centre viewport; "free" = the whole
    // screen under the header is free space and every widget has its own x/y/w/h.
    readonly property bool free: Layouts.stage === "free"
    // a theme made for a screen of another shape (screenfit.h). Not on the Studio's canvas: that always has the theme's own shape
    property bool fitToScreen: true
    readonly property bool fits: free && fitToScreen && !Layouts.editing && Layouts.designAspect > 0
    readonly property var fitRects: fits && Layouts.freeWidgets.length > 0 ? Layouts.fitted(width / Math.max(1, height), Theme.bgPictureUrl !== "") : []
    readonly property bool hasTop: !free && (Layouts.topWidgets.length > 0 || Layouts.editing)
    readonly property bool hasLeft: !free && (Layouts.leftWidgets.length > 0 || Layouts.editing)
    readonly property bool hasRight: !free && (Layouts.rightWidgets.length > 0 || Layouts.editing)
    readonly property bool hasBottom: !free && (Layouts.bottomWidgets.length > 0 || Layouts.editing)
    // edit / colour-editor / picker panels: the centre viewport in grid mode, a floating panel in free mode
    readonly property real panelX: free ? centerX + centerW * 0.15 : centerX
    readonly property real panelW: free ? centerW * 0.7 : centerW
    readonly property real headerH: height * 0.075
    property bool menuOpen: false
    readonly property bool menuShown: Layouts.editing     // top header only while editing; the normal menu is the side menu
    readonly property real topInset: Layouts.editing ? headerH + pad : 0
    readonly property real topH: hasTop ? height * 0.13 : 0
    readonly property real bottomH: hasBottom ? height * 0.14 : 0
    readonly property real innerW: width - 2 * pad
    // the free-layout item area: the whole screen (below the edit bar while editing in the car)
    readonly property real freeX: 0
    readonly property real freeY: topInset
    readonly property real freeW: width
    readonly property real freeH: height - topInset
    readonly property real leftW: hasLeft ? innerW * Layouts.wingFraction : 0
    readonly property real rightW: hasRight ? innerW * Layouts.wingFraction : 0
    readonly property real bodyY: pad + topInset + (hasTop ? topH + pad : 0)
    readonly property real bodyH: Math.max(1, height - bodyY - (hasBottom ? bottomH + pad : 0) - pad)
    readonly property real centerX: pad + leftW + (hasLeft ? pad : 0)
    readonly property real centerW: Math.max(1, innerW - leftW - rightW - (hasLeft ? pad : 0) - (hasRight ? pad : 0))

    // ---- background: the theme's two background colours ----
    Rectangle {
        anchors.fill: parent
        z: -1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.bg }
            GradientStop { position: 1.0; color: Theme.bg2 }
        }
    }

    // S3g: the theme's background picture (Colours > Background), over the background colours and under everything
    Image {
        id: bgPic
        // on a screen of another shape the picture is cropped as part of the whole design, so the items stay on it
        readonly property rect fr: win.fits ? Layouts.fitFrame(win.width / Math.max(1, win.height)) : Qt.rect(0, 0, 1, 1)
        x: fr.x * win.width; y: fr.y * win.height; width: fr.width * win.width; height: fr.height * win.height
        z: -1
        visible: Theme.bgPictureUrl !== ""
        source: Theme.bgPictureUrl
        sourceSize.width: width; sourceSize.height: height
        fillMode: Image.PreserveAspectCrop
        clip: true; smooth: true; cache: false
        readonly property var pl: Theme.bgPicPlace || ({})
        function pv(k, d) { var n = Number(pl[k]); return pl[k] !== undefined && isFinite(n) ? n : d }
        opacity: pv("a", 1)
        transform: [ Scale { origin.x: bgPic.width / 2; origin.y: bgPic.height / 2; xScale: bgPic.pv("s", 1); yScale: bgPic.pv("s", 1) },
                     Rotation { origin.x: bgPic.width / 2; origin.y: bgPic.height / 2; angle: bgPic.pv("r", 0) },
                     Translate { x: bgPic.pv("x", 0) * bgPic.width; y: bgPic.pv("y", 0) * bgPic.height } ]
    }

    // ---- edge volume strip (Sound > Edge strip) ----
    VolumeStrip { z: 43 }

    // ---- Sport "sweep": a soft band of the accent colour crosses the screen while the colours change ----
    Item {
        anchors.fill: parent
        z: 45
        visible: Theme.sweep >= 0
        enabled: false
        Rectangle {
            readonly property real bw: win.width * 0.28
            width: bw; height: parent.height
            x: Theme.sweep * (win.width + bw) - bw
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.7; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28) }
                GradientStop { position: 0.92; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    WidgetRegion {
        id: topR
        visible: win.hasTop
        vertical: false
        editor: editCtl
        editing: Layouts.editing
        regionName: "top"
        selected: editCtl.picking && editCtl.pRegion === "top" && editCtl.pId === ""
        onTapped: editCtl.pickRegion("top")
        model: Layouts.topWidgets
        x: win.pad; y: win.pad + win.topInset
        width: win.innerW; height: win.topH
    }

    WidgetRegion {
        id: leftR
        visible: win.hasLeft
        vertical: true
        editor: editCtl
        editing: Layouts.editing
        regionName: "left"
        selected: editCtl.picking && editCtl.pRegion === "left" && editCtl.pId === ""
        onTapped: editCtl.pickRegion("left")
        model: Layouts.leftWidgets
        x: win.pad; y: win.bodyY
        width: win.leftW; height: win.bodyH
    }

    WidgetRegion {
        id: rightR
        visible: win.hasRight
        vertical: true
        editor: editCtl
        editing: Layouts.editing
        regionName: "right"
        selected: editCtl.picking && editCtl.pRegion === "right" && editCtl.pId === ""
        onTapped: editCtl.pickRegion("right")
        model: Layouts.rightWidgets
        x: win.centerX + win.centerW + (win.hasRight ? win.pad : 0); y: win.bodyY
        width: win.rightW; height: win.bodyH
    }

    WidgetRegion {
        id: bottomR
        visible: win.hasBottom
        vertical: false
        editor: editCtl
        editing: Layouts.editing
        regionName: "bottom"
        selected: editCtl.picking && editCtl.pRegion === "bottom" && editCtl.pId === ""
        onTapped: editCtl.pickRegion("bottom")
        model: Layouts.bottomWidgets
        x: win.pad; y: win.height - win.pad - win.bottomH
        width: win.innerW; height: win.bottomH
    }

    // ---- centre viewport: the app window ----
    // Free stage: the viewport only appears as the full-screen reverse camera (when enabled)
    Item {
        id: viewport
        visible: !win.free || (((Vehicle.reverse && Config.reverseCameraEnabled) || Config.cameraManual) && !Layouts.editing)
        z: win.free ? 40 : 0
        x: win.centerX; y: win.bodyY
        width: win.centerW; height: win.bodyH

        Rectangle {
            anchors.fill: parent
            radius: Math.min(win.u * 0.02 * Theme.radius, win.u * 0.1)
            color: Theme.viewport
            border.color: Theme.light ? Theme.cardBorder : Qt.darker(win.accent, 3)
            border.width: Theme.outlines ? 1 : 0
        }
        FitText {
            anchors.centerIn: parent
            width: parent.width * 0.7
            height: parent.height * 0.12
            horizontalAlignment: Text.AlignHCenter
            visible: !win.free && !Layouts.editing && !(Vehicle.reverse && Config.reverseCameraEnabled) && !Config.cameraManual
            text: "App window"
            color: Theme.dimText
        }
        // With reverse_camera_enabled the camera replaces the viewport while in reverse
        // Made a moment after the start, or at once when the car goes into reverse before that (they were built at every start, unseen)
        Loader {
            anchors.fill: parent
            readonly property bool on: !Layouts.editing && ((Vehicle.reverse && Config.reverseCameraEnabled) || Config.cameraManual)
            active: on || win.later
            asynchronous: !on
            visible: on
            sourceComponent: Component { CameraView { words: false } }     // the picture says it; the heading sat under the menu button
        }
        // PDC bars: always shown in reverse (over the camera or the viewport)
        Loader {
            active: visible || win.later
            asynchronous: !visible
            visible: Vehicle.reverse && !Layouts.editing
            // over the camera: at the top, clear of the guide lines
            readonly property bool over: Config.reverseCameraEnabled
            x: parent.width * (over ? 0.3 : 0.04); width: parent.width * (over ? 0.4 : 0.92)
            y: over ? parent.height * 0.05 : parent.width * 0.04; height: over ? parent.height * 0.26 : parent.height - 2 * y
            sourceComponent: Component { PdcPanel { } }
        }
    }

    // ---- free stage: widgets placed anywhere (x, y, w, h are fractions of this area) ----
    Item {
        id: stage
        visible: win.free
        // S3e: free-layout items can reach the very edge of the screen (the area used to stop at a 2% margin)
        x: win.freeX; y: win.freeY
        width: win.freeW; height: win.freeH
        // tap the empty stage in Edit Layout mode to add a widget in free space
        MouseArea {
            anchors.fill: parent
            enabled: Layouts.editing
            onClicked: editCtl.pickRegion("free")
        }
        // The model is only the COUNT, so a change to one widget updates it in place instead of
        // destroying and re-creating every widget (that made the screen flash while editing).
        Repeater {
            model: Layouts.freeWidgets.length
            id: freeRep
            delegate: WidgetHost {
                id: freeHost
                required property int index
                readonly property bool isMenu: d.type === "menu"
                readonly property bool opensMenu: ML.opens(d)          // or one of its buttons does
                readonly property bool onlyMenu: ML.alone(d)
                onIsMenuChanged: win.findMenu()
                onOpensMenuChanged: win.findMenu()
                onOnlyMenuChanged: win.findMenu()
                Component.onDestruction: { if (win.menuHost === freeHost) win.menuHost = null; if (win.menuKeeper === freeHost) win.menuKeeper = null }
                // S3v: the item's settings change only when ITS settings change. Layouts.changed fires for any edit
                // anywhere, and a new copy for every item made every item on the screen rebuild and redraw (the lag
                // when editing a theme with many items).
                property var d: Layouts.freeWidgets[index] || ({ type: "speed", x: 0, y: 0, w: 0, h: 0, z: 0 })   // until refresh() takes over
                property string dKey: ""
                function refresh() {
                    var n = Layouts.freeWidgets[index] || ({ type: "speed", x: 0, y: 0, w: 0, h: 0, z: 0 })
                    var k = JSON.stringify(n)
                    if (k !== dKey) { dKey = k; d = n }
                }
                Connections { target: Layouts; function onChanged() { refresh() } }
                onIndexChanged: refresh()
                Component.onCompleted: refresh()
                // FDC2 Studio: the item being dragged is drawn where the mouse has it (Studio.liveRect), at full speed;
                // the layout itself only changes when the mouse is let go
                readonly property bool liveOn: typeof Studio !== "undefined" && Studio.liveId !== "" && Studio.liveId === d.id
                // the menu button in a corner chosen in the app's own settings (Menu options)
                readonly property var corner: { var c = Config.menuCorner; if (d.type !== "menu" || c === "theme" || win.previewOnly || !win.showMenu) return null
                                                return { x: c.charAt(1) === "r" ? 1 - d.w : 0, y: c.charAt(0) === "b" ? 1 - d.h : 0, w: d.w, h: d.h } }
                readonly property var at: corner ? corner : liveOn ? Studio.liveRect : (win.fits && win.fitRects[index] ? win.fitRects[index] : d)
                cfg: d
                go: index < win.built
                editor: editCtl
                x: at.x * stage.width
                y: at.y * stage.height
                width: at.w * stage.width
                height: at.h * stage.height
                z: d.z
            }
        }
    }

    // ---- Edit Layout mode: which card / area is being picked (no dragging) ----
    Item {
        id: editCtl
        property string pRegion: ""        // region of the tapped card / area ("" = nothing picked)
        property string pId: ""            // id of the tapped card, "" when an empty area was tapped
        property string pType: ""          // current widget type of the tapped card
        property bool pAdd: false          // true = the picker adds a widget instead of changing one
        readonly property bool picking: pRegion !== ""
        readonly property real unit: win.u

        function pickCard(cfg) { pRegion = cfg.region; pId = cfg.id; pType = cfg.type; pAdd = false }
        function pickRegion(name) { pRegion = name; pId = ""; pType = ""; pAdd = true }
        function close() { pRegion = ""; pId = ""; pType = ""; pAdd = false }
    }
    Connections {
        target: Layouts
        function onEditingChanged() { editCtl.close() }
    }

    // ---- screen brightness (software dimming; the Controls "brightness" slider moves it) ----
    Rectangle {
        anchors.fill: parent
        z: 100
        color: "#000000"
        opacity: 1.0 - Config.brightness
        visible: opacity > 0.01
        enabled: false
    }

    // ---- the menu button: the theme's own (an item of type "menu"), else a small tab in a corner. Part of the screen, so it never turns.
    // Whichever it is, the tap is taken here, over everything ----
    // Or any button of the theme's Buttons items (its key amenu, Controls.qml): pressed like the others. One that stands alone is kept clear of
    // the app window too (menuHost); one in a set or a sub menu only makes the corner tab needless.
    property Item menuHost: null
    property Item menuKeeper: null                 // where the menu's look is kept (MenuLook.js > owner)
    function findMenu() { Qt.callLater(function () {
        var f = null, a = null, k = null
        for (var i = 0; i < freeRep.count; ++i) { var o = freeRep.itemAt(i); if (!o) continue; if (o.isMenu) f = o; if (a === null && o.onlyMenu) a = o; if (k === null && o.opensMenu) k = o }
        win.menuHost = f || a; win.menuKeeper = f || k }) }
    function openMenu() { if (win.showMenu) sideMenu.open() }
    readonly property var menuCfg: menuKeeper ? menuKeeper.cfg : ({})
    readonly property bool cornerAsked: Config.menuCorner !== "theme"
    readonly property bool menuDemo: previewOnly && !showMenu && typeof Studio !== "undefined" && menuKeeper !== null && Studio.showMenuFor !== "" && Studio.showMenuFor === "look:" + menuCfg.id        // the Studio's canvas, while the menu's look is edited
    onMenuDemoChanged: if (menuDemo) sideMenu.open(); else if (!showMenu && sideMenu.item) sideMenu.item.close()
    Item {
        id: cornerTab
        visible: win.showMenu && !sideMenu.shown && (own || win.menuKeeper === null || win.cornerAsked)
        z: 47
        // a button of a Buttons item takes its own presses; it can't be moved to a corner, so asking for one brings the tab
        readonly property bool button: win.menuHost !== null && !win.menuHost.isMenu
        readonly property bool own: win.menuHost !== null && !(button && win.cornerAsked)
        readonly property real least: own ? 48 : Math.max(48, win.u * 0.1)
        width: own ? Math.max(least, win.menuHost.width) : least; height: own ? Math.max(least, win.menuHost.height) : least
        x: own ? Math.max(0, Math.min(win.width - width, win.freeX + win.menuHost.x + (win.menuHost.width - width) / 2)) : Config.menuCorner.charAt(1) === "r" ? win.width - width : 0
        y: own ? Math.max(0, Math.min(win.height - height, win.freeY + win.menuHost.y + (win.menuHost.height - height) / 2)) : Config.menuCorner.charAt(0) === "b" ? win.height - height : 0
        opacity: own ? 1 : 0.6
        // the theme's own button can have any shape: the app's picture is cut by a picture of it
        property string picFor: ""
        function sendPic() {
            if (!own || !win.onAndroid || win.previewOnly || !visible) return
            var key = JSON.stringify(win.menuCfg) + Theme.text + Theme.card + Theme.accent + [win.menuHost.width, win.menuHost.height].join()
            if (key === picFor) return
            win.menuHost.grabToImage(function (r) { var p = Apps.maskPath().replace("appwindow_mask", "menubutton_mask"); if (r.saveToFile(p)) { cornerTab.picFor = key; Apps.setCutPicture(p) } })
        }
        // Android draws the app window's app on top of everything here: it is told to leave this button's place free
        function tellCut() {
            if (!win.onAndroid || win.previewOnly) return
            var k = Screen.devicePixelRatio, a = mapToItem(null, 0, 0), b = mapToItem(null, width, height)
            var x = Math.min(a.x, b.x), y = Math.min(a.y, b.y), w = Math.abs(b.x - a.x)
            if (own) sendPic(); else if (picFor !== "") { picFor = ""; Apps.setCutPicture("") }
            var key = [visible, x, y, w, Math.abs(b.y - a.y), k].join()
            if (key === cutSent) return
            cutSent = key
            Apps.setCut(Math.round(x * k), Math.round(y * k), visible ? Math.round(w * k) : 0, Math.round(Math.abs(b.y - a.y) * k), own ? 0 : Math.round(w * k * 0.18))
        }
        property string cutSent: ""
        onVisibleChanged: tellCut()
        onXChanged: Qt.callLater(tellCut)
        onYChanged: Qt.callLater(tellCut)
        onWidthChanged: Qt.callLater(tellCut)
        Timer { interval: 3000; repeat: true; triggeredOnStart: true; running: win.onAndroid && !win.previewOnly; onTriggered: cornerTab.tellCut() }
        Accessible.role: Accessible.Button; Accessible.name: "Menu"; Accessible.onPressAction: sideMenu.open()
        ShapeCard { visible: !cornerTab.own; anchors.fill: parent; shape: "notch"; fill: Theme.panel; stroke: Theme.accent; strokeW: 1 }
        MenuIcon { visible: !cornerTab.own; anchors.centerIn: parent; width: parent.width * 0.5; height: width; name: "menu"; color: Theme.text }
        MouseArea { enabled: !(cornerTab.own && cornerTab.button); anchors.fill: parent; anchors.margins: cornerTab.own ? 0 : -win.u * 0.02; onClicked: sideMenu.open() }
    }

    // ---- menus and setup pages: on an upright phone they turn to face you, the theme behind stays put ----
    property bool windowTurned: false            // Main.qml: Android has turned the window itself (a setup page is open)
    readonly property bool onAndroid: typeof Apps !== "undefined" && Apps.available
    readonly property int turn: onAndroid && !win.previewOnly ? Apps.turn : 0
    readonly property bool setupOpen: helperSetup.open || obdSetup.open || firstRun.open
    onSetupOpenChanged: if (onAndroid) { Apps.updateTurn(); Apps.letWindowTurn(setupOpen) }
    Component.onCompleted: if (onAndroid) { Apps.updateTurn(); Apps.letWindowTurn(setupOpen) }
    Timer { interval: 500; repeat: true; running: win.onAndroid && win.coverOpen; triggeredOnStart: true; onTriggered: Apps.updateTurn() }
    Item {
        id: overlay
        anchors.centerIn: parent
        z: 47
        width: win.turn === 0 ? win.width : win.height
        height: win.turn === 0 ? win.height : win.width
        rotation: win.turn
        onRotationChanged: if (win.coverOpen && !Config.reduceMotion) turnFade.restart()
        NumberAnimation { id: turnFade; target: overlay; property: "opacity"; from: 0; to: 1; duration: 180 }

        // ---- the side menu (the corner tab opens it) ----
        // It is a big page, so the theme comes up first and the menu is made just after, in the background (or at once when it is
        // opened before that). In the Studio it is only made when it is opened.
        Loader {
            id: sideMenu
            anchors.fill: parent
            z: 47
            property bool wanted: false
            readonly property bool shown: item !== null && item.shown
            active: wanted
            asynchronous: !opening
            property bool opening: false
            visible: win.showMenu || win.menuDemo
            function open() { opening = true; wanted = true; if (item) item.open() }
            function back() { if (item) item.back() }
            Timer { interval: 400; running: win.inCar && win.later; onTriggered: sideMenu.wanted = true }
            sourceComponent: Component { SideMenu {
                sceneTurn: win.windowTurned ? 0 : win.turn
                cutOut: win.turn === 0 ? 0 : Apps.cutOut
                preview: win.previewOnly
                cfg: win.menuCfg
                onThemePicked: (key) => win.showTheme(key)
                clusterTestOn: win.clusterTestOn
                onClusterTest: (on) => win.clusterTestOn = on
            } }
            onLoaded: if (opening && !item.shown) item.open()
        }
        // ---- Android app: the first-boot setup (permissions, car data, app window), again from Menu > Settings ----
        Loader {
            id: firstRun
            anchors.fill: parent
            z: 49
            readonly property bool open: item !== null && item.open
            property bool again: false
            property var ask: null                 // the page asked for, while this is still being made
            readonly property bool due: win.showMenu && typeof Apps !== "undefined" && Apps.available && (Apps.setupStep !== "done" || again)
            active: due && helperSetup.item !== null && obdSetup.item !== null       // it hands over to those two
            sourceComponent: FirstRun { helper: helperSetup.item; obdWizard: obdSetup.item; onFinished: firstRun.again = false }
            onLoaded: if (ask) { item.show(ask[0], ask[1]); ask = null }
            function show(at, alone) { ask = [at, alone]; again = true; if (item && ask) { item.show(at, alone); ask = null } }
            Connections {
                target: typeof Apps !== "undefined" ? Apps : null
                function onFirstRunRequested() { firstRun.show("allow", false) }
            }
            // a theme with a small program in it, and nobody has been asked yet: the permissions page opens by itself, once
            readonly property bool asks: typeof Apps !== "undefined" && Apps.available && Apps.setupStep === "done" && !again && win.showMenu && typeof Studio === "undefined"
                                         && !CodeWidgets.answered && Layouts.freeWidgets.some(function (o) { return o.type === "custom" && CodeWidgets.info((o.cluster || {}).wid || "").allowed === false })
            onAsksChanged: if (asks) askSoon.restart()
            Timer { id: askSoon; interval: 1500; running: firstRun.asks; onTriggered: if (firstRun.asks) firstRun.show("allow", true) }
        }
        // ---- Android app: the setup wizard for apps inside the app window (pairing with Wireless debugging) ----
        LaterPage { host: win; anchors.fill: parent;  id: helperSetup; wanted: firstRun.due; z: 48; sourceComponent: Component { HelperSetup { hold: true; menuOpen: sideMenu.shown } } }

        // ---- Android app, S3v: the All apps menu (the All apps button, and picking a favourite app button's app) ----
        LaterPage { host: win; anchors.fill: parent;  id: appsMenu; z: 47; sourceComponent: Component { AppsMenu { menuOpen: sideMenu.shown } } }

        // ---- Android app, S3v: the OBD setup wizard (find the adapter, connect, check the car answers) ----
        LaterPage { host: win; anchors.fill: parent;  id: obdSetup; wanted: firstRun.due; z: 48; sourceComponent: Component { ObdSetup { menuOpen: sideMenu.shown } } }

        // asked for before they were made: make them now, and pass it on (once made they hear it themselves)
        Connections {
            target: win.onAndroid && !win.previewOnly && win.showMenu ? Apps : null
            function onSetupRequested() { if (!helperSetup.item) helperSetup.get().show(true) }
            function onObdSetupRequested() { if (!obdSetup.item) obdSetup.get().show() }
            function onAppsMenuRequested() { if (!appsMenu.item) appsMenu.get().show("", 0) }
            function onFavouritePickRequested(itemId, slot) { if (!appsMenu.item) appsMenu.get().show(itemId, slot) }
        }
    }
    // Android: an app shown inside the app window is hidden while the menu or a setup screen is open (it would cover it)
    readonly property bool coverOpen: sideMenu.shown || helperSetup.open || obdSetup.open || appsMenu.open || firstRun.open
    readonly property bool still: coverOpen && showMenu && !previewOnly && typeof Studio === "undefined"
    onStillChanged: Beat.hold = still
    onCoverOpenChanged: if (typeof Apps !== "undefined" && Apps.available) Apps.menuOpen = coverOpen

    // The device's own Home button while FDC2 is already in front: it closes what is open on top, else it does what the theme's
    // Home button does (the app window goes back to its app list)
    Connections {
        target: win.onAndroid && !win.previewOnly && win.showMenu ? Apps : null
        function onDevicePressed(what) {
            if (what !== "home" || firstRun.open) return
            if (!win.coverOpen) { if (Apps.hasBox) Apps.navigate("home"); return }
            if (appsMenu.open) appsMenu.close()
            if (obdSetup.open) obdSetup.close()
            if (helperSetup.open) helperSetup.close()
            if (sideMenu.item && sideMenu.shown) sideMenu.item.close()
        }
    }
    // Android's Back button or gesture: closes or steps back in whatever is on top; with nothing open it goes to the app window
    function goBack() {
        if (appsMenu.open) appsMenu.close()
        else if (obdSetup.open) obdSetup.close()
        else if (helperSetup.open) helperSetup.close()
        else if (firstRun.open) firstRun.item.back()
        else if (sideMenu.shown) sideMenu.back()
        else Apps.navigate("back")
    }

    // ---- empty style hint ----
    FitText {
        visible: win.showMenu && win.free && Layouts.freeWidgets.length === 0 && !Layouts.editing && !sideMenu.shown
        z: 5
        anchors.centerIn: parent
        width: parent.width * 0.5; height: win.u * 0.06
        horizontalAlignment: Text.AlignHCenter
        color: Theme.dimText
        text: "This theme is empty. Choose another in the menu, or add items in FDC2 Studio"
    }

    // ---- layout change: quick fade through the background colour ----
    readonly property string layoutKey: Layouts.activeKey
    onLayoutKeyChanged: if (built >= allOf) layoutFade.restart()          // not while starting: the theme comes up by itself then
    Rectangle {
        id: layoutFade
        anchors.fill: parent
        z: 44
        color: Theme.bg
        opacity: 0
        visible: opacity > 0.01
        function restart() { fadeAnim.restart() }
        SequentialAnimation {
            id: fadeAnim
            NumberAnimation { target: layoutFade; property: "opacity"; to: 0.85; duration: 120 }
            NumberAnimation { target: layoutFade; property: "opacity"; to: 0; duration: 380; easing.type: Easing.OutCubic }
        }
    }

    // ---- second display: instrument cluster (dual display ON + a second screen, or the test window) ----
    Loader {
        active: !win.previewOnly && ((Config.dualDisplay && Qt.application.screens.length > 1) || win.clusterTestOn)
        sourceComponent: Component { ClusterWindow { visible: true; onUserClosed: win.clusterTestOn = false } }
    }
    // gauges near their limit light up the edges of the whole screen here (Gauge.qml > LimitGlow)
    readonly property Item limitLayer: limitTop
    Item { id: limitTop; anchors.fill: parent; z: 42; enabled: false }
}
