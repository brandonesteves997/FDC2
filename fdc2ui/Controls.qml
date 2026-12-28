// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Tilt.js" as Tilt
import QtQuick.Window

// Control sets: roof, windows, volume, brightness, climate, Android.
// cfg.cluster = { group: roof | window | volume | bright | climate | camera | android,
//                 variant: full (every button) | single (one button) | menu (one button that opens the full set),
//                 look: oem | glass | pill | retro | neon | minimal | tile (tileShape: any card shape) }
// S3o: layout: grid (standard) | row | column | arc | dock (a row whose buttons grow when touched).
// A Sub menu opens its set out from the menu button, on the side with the most room, with anim: pop (standard) |
// fade | slide | fan. Any button can go in any tray (cluster.buttons), app buttons included.
// S3n: group "apps": app buttons (Android app). appCount buttons (1 .. 8, 4 by default); appShow "last" (the last apps
// opened in the app window, the one showing first) or "fav" (favourites: each button's app is picked on the device by
// tapping its plus; hold a favourite to change or remove it). The app's own icon sits in the set's button style.
// S3v: app buttons work with or without an app window in the theme (without one, apps open full screen and still
// count as last apps); favourites are picked in the All apps menu (AppsMenu.qml), as is the All apps button ("alist").
// Buttons that carry a value (volume, brightness, temperature, fan) open a slider when pressed.
// The slider opens beside the buttons (oem, pill) or the button grows into the slider (glass, retro).
WidgetBase {
    id: c
    readonly property var cl: cfg.cluster || ({})
    readonly property string group: cl.group || "roof"
    readonly property string variant: cl.variant || "full"
    readonly property string look: cl.look || "oem"
    readonly property bool grow: look === "glass" || look === "retro"        // slider style belongs to the set

    property bool menuOpen: false          // "menu" variant: the full set is showing
    property string slider: ""             // key of the control whose slider is open
    property bool wDown: false             // single window button: next press lowers
    readonly property bool showFull: variant === "full"
    readonly property string layoutK: cl.layout || "grid"
    readonly property string anim: cl.anim || "pop"
    property int dockIdx: -1               // dock: the button being touched
    // S3p: effects set for the whole tray, drawn on each button: bglow off|soft|strong, bglass off|top|diagonal,
    // bfin flat|satin|gloss|brushed, brim none|thin|chrome|double, btilt: old (S3v: the whole tray tilts, WidgetHost),
    // bstart none|cascade|pop|fade (the buttons appear one after another when the tray first shows)
    readonly property string bglow: cl.bglow || "off"
    readonly property string bglass: cl.bglass || "off"
    readonly property color glowInk: pc("glow", accent)                // their own colours (Colours tab)
    readonly property color glassInk: pc("btGlass", "#FFFFFF")
    readonly property bool glassSet: ownColours && pal.btGlass !== undefined
    readonly property string bfin: cl.bfin || "flat"
    readonly property string brim: cl.brim || "none"
    readonly property string btilt: cl.btilt || "off"
    readonly property real btiltDeg: Number(cl.btiltdeg) > 0 ? Number(cl.btiltdeg) : (btilt === "strong" ? 28 : 14)   // S3t: how far they lean
    readonly property string bstart: cl.bstart || "none"
    property real startT: bstart === "none" ? 1 : 0
    NumberAnimation on startT { id: startAnim; running: false; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
    Component.onCompleted: if (bstart !== "none") startAnim.restart()
    onBstartChanged: if (bstart !== "none") startAnim.restart(); else startT = 1
    // the plate's corner rounding, for the effects drawn over it
    function plateR(w, h, lk) {
        var m = Math.min(w, h), look = lk || c.look
        return look === "glass" ? m / 2 : look === "pill" ? h / 2 : look === "neon" || look === "key" || look === "flat" ? m * 0.16 : look === "retro" ? m * 0.1 : m * 0.08
    }

    // ---------------------------------------------------------------- what each set contains
    readonly property var fullKeys: ({
        roof: ["ropen", "rclose"],
        window: ["wdu", "wdd", "wpu", "wpd"],
        volume: ["vmute", "vvol", "vsrc"],
        bright: ["bday", "bri", "bnight"],
        climate: ["ctemp", "cfan", "cac", "crecirc", "cdef"],
        camera: ["cam"],                    // S3: show the rear camera without reverse
        android: ["aback", "ahome", "arecent", "aexit"],      // Android app: drive the theme's app window
        apps: appKeys })
    readonly property var appKeys: { var a = []; for (var i = 1; i <= Math.max(1, Math.min(8, Number(cl.appCount || 4))); ++i) a.push("app" + i); return a }
    readonly property bool favMode: (cl.appShow || "last") === "fav"
    property string holdKey: ""            // a favourite held: Change / Remove showing on it
    function isApp(k) { return (k.indexOf("app") === 0 && k.length <= 5 && k !== "apps") || isPkg(k) }
    function isPkg(k) { return k.indexOf("pkg:") === 0 }          // S3v: an apps tray tile: "pkg:<package>"
    function appSlot(k) { return parseInt(k.substring(3)) - 1 }
    // the app a button shows ({} = none yet)
    function appOf(k) {
        if (isPkg(k)) return trayAppOf(k.substring(4))
        if (typeof Apps === "undefined" || !Apps.available) return ({})
        var i = appSlot(k)
        if (!favMode) return Apps.recentApps[i] || ({})
        var l = Apps.favourites[c.cfg.id || ""] || []
        var f = l[i] || ({})
        if (!f.pkg) return ({})
        var a = Apps.appByPkg(f.pkg)
        return a.pkg ? a : f
    }
    // ---------------------------------------------------------------- S3v: the apps tray (cluster tray: true)
    // Every app on the device, as buttons in this tray's look (or plain icons). at_mode grid: they fill the item's own
    // space, scrolling; button: one button that opens them out like a sub menu (at_side, at_pw / at_ph = its size as a
    // part of the screen, at_dist / at_shift in buttons). at_icons buttons | plain, at_names, at_letters, at_search,
    // at_recent (the last at_recentn apps first), at_tile (a tile's size, x the item's smaller side), at_cols (0 = as
    // many as fit), at_gap (x a tile). Settings: Studio Style tab > Apps tray, Move and size tab > Apps tray layout.
    readonly property bool isTray: cl.tray === true
    function at(k, d) { var v = cl["at_" + k]; return v === undefined || v === "" || v === null ? d : v }
    function atN(k, d) { var v = Number(at(k, d)); return isNaN(v) ? d : v }
    readonly property bool trayGrid: isTray && at("mode", "grid") === "grid"
    readonly property bool trayPlain: at("icons", "buttons") === "plain"
    property bool trayOpen: false
    readonly property bool trayShown: isTray && (trayGrid || trayOpen || studioShow || cfg.previewMenu === true)
    // in the FDC2 Studio (no device apps): a pretend set, so the tray can be styled
    readonly property var demoApps: [
        { pkg: "demo.maps", label: "Maps", glyph: "nav" }, { pkg: "demo.music", label: "Music", glyph: "music" },
        { pkg: "demo.phone", label: "Phone", glyph: "phone" }, { pkg: "demo.messages", label: "Messages", glyph: "msg" },
        { pkg: "demo.camera", label: "Camera", glyph: "camera" }, { pkg: "demo.settings", label: "Settings", glyph: "fan" },
        { pkg: "demo.radio", label: "Radio", glyph: "speaker" }, { pkg: "demo.weather", label: "Weather", glyph: "sun" },
        { pkg: "demo.waze", label: "Traffic", glyph: "nav" }, { pkg: "demo.podcasts", label: "Podcasts", glyph: "music" },
        { pkg: "demo.files", label: "Files", glyph: "obc" }, { pkg: "demo.browser", label: "Browser", glyph: "widgets" },
        { pkg: "demo.youtube", label: "Video", glyph: "carplay" }, { pkg: "demo.gallery", label: "Gallery", glyph: "camera" },
        { pkg: "demo.clock", label: "Clock", glyph: "clock" }, { pkg: "demo.store", label: "App store", glyph: "plus" } ]
    readonly property bool realApps: typeof Apps !== "undefined" && Apps.available && Apps.apps.length > 0
    readonly property var trayAll: {
        var a = realApps ? Apps.apps.slice() : demoApps.slice()
        a.sort(function (x, y) { return String(x.label).toLowerCase() < String(y.label).toLowerCase() ? -1 : 1 })
        return a
    }
    function trayAppOf(pkg) {
        if (realApps) { var a = Apps.appByPkg(pkg); if (a && a.pkg) return a }
        for (var i = 0; i < demoApps.length; ++i) if (demoApps[i].pkg === pkg) return demoApps[i]
        return ({ pkg: pkg, label: pkg })
    }
    property string trayLetter: ""
    property string trayQuery: ""
    readonly property var trayLetters: {
        var l = []
        for (var i = 0; i < trayAll.length; ++i) { var ch = String(trayAll[i].label).charAt(0).toUpperCase(); if (ch !== "" && l.indexOf(ch) < 0) l.push(ch) }
        return l
    }
    // what the tray shows: the recent ones first (when nothing is filtered), then every app (A to Z)
    readonly property var trayKeys: {
        var q = trayQuery.toLowerCase(), out = []
        var list = trayAll.filter(function (a) {
            var n = String(a.label)
            return (c.trayLetter === "" || n.charAt(0).toUpperCase() === c.trayLetter) && (q === "" || n.toLowerCase().indexOf(q) >= 0)
        })
        if (at("recent", true) && trayLetter === "" && q === "") {
            var rec = realApps ? (Apps.recentApps || []) : demoApps.slice(0, 3), nr = Math.max(0, Math.min(12, atN("recentn", 4)))
            for (var i = 0; i < rec.length && out.length < nr; ++i) if (rec[i] && rec[i].pkg) out.push("pkg:" + rec[i].pkg)
        }
        for (var j = 0; j < list.length; ++j) { var key = "pkg:" + list[j].pkg; if (out.indexOf(key) < 0) out.push(key) }
        return out
    }
    function trayLaunch(k) {
        var ap = appOf(k)
        trayOpen = false; trayLetter = ""; trayQuery = ""
        if (realApps && ap.pkg) Apps.openInBox(ap)
    }
    onTrayOpenChanged: if (trayOpen) idle.restart()

    readonly property var mainKey: ({ roof: "rtoggle", window: "wtoggle", volume: "vvol", bright: "bri", climate: "ctemp", camera: "cam", android: "aback", apps: "app1" })
    readonly property var groupIcon: ({ roof: "roof", window: "window", volume: "speaker", bright: "sun", climate: "fan", camera: "camera", android: "home", apps: "carplay" })
    readonly property var groupName: ({ roof: "ROOF", window: "WINDOWS", volume: "VOLUME", bright: "BRIGHTNESS", climate: "CLIMATE", camera: "CAMERA", android: "ANDROID", apps: "APPS" })
    readonly property bool topOpen: Vehicle.top === 1 || Vehicle.top === 2
    // S3k: buttons that are not in any standard set but can be added in the Studio's Button setup
    readonly property var knownKeys: { var a = ["rtoggle", "wtoggle", "afull", "alist", "amenu"]; for (var g in fullKeys) a = a.concat(fullKeys[g])
                                       for (var i = 1; i <= 8; ++i) if (a.indexOf("app" + i) < 0) a.push("app" + i); return a }
    // the tray's set: its own buttons (cluster.buttons: any buttons from any set, in its order) or the group's
    readonly property var setKeys: {
        var own = (cl.buttons && cl.buttons.length) ? cl.buttons.filter(function (x) { return c.knownKeys.indexOf(x) >= 0 }) : []
        return own.length ? own : (fullKeys[group] || []).slice()
    }
    readonly property var keys: {
        if (isTray) return trayGrid ? [] : ["atray"]                 // S3v: the apps tray draws its own grid
        if (showFull) return setKeys
        // S3g: a single button can be any button (cl.button); the set's main action by default
        if (variant === "single" && cl.button && knownKeys.indexOf(cl.button) >= 0) return [cl.button]
        return [ variant === "menu" ? "menu" : mainKey[group] ]
    }

    function isSlider(k) { return k === "vvol" || k === "bri" || k === "ctemp" || k === "cfan" }
    function icon(k) {
        switch (k) {
        case "ropen": case "rclose": case "rtoggle": return "roof"
        case "wdu": case "wdd": case "wpu": case "wpd": case "wtoggle": return "window"
        case "vmute": return Audio.muted ? "mute" : "speaker"
        case "vvol": return Audio.muted ? "mute" : "speaker"
        case "vsrc": return "music"
        case "bday": case "bri": return "sun"
        case "bnight": return "moon"
        case "ctemp": return "coolant"
        case "cfan": return "fan"
        case "cac": return "snow"
        case "crecirc": return "recirc"
        case "cdef": return "defrost"
        case "cam": return "camera"
        case "aback": return "back"
        case "ahome": return "home"
        case "arecent": return "recent"
        case "aexit": return "exithu"
        case "afull": return "fullscr"
        case "alist": return "widgets"
        case "amenu": return cl.mb_icon && cl.mb_icon !== "none" ? cl.mb_icon : "menu"
        case "atray": return cl.at_icon || "widgets"
        case "menu": return groupIcon[group]
        case "close": return "close"
        }
        if (isApp(k)) return favMode && !appOf(k).pkg ? "plus" : "carplay"
        return "active"
    }
    function label(k) {
        switch (k) {
        case "ropen": return "OPEN"
        case "rclose": return "CLOSE"
        case "rtoggle": return topOpen ? "CLOSE ROOF" : "OPEN ROOF"
        case "wdu": return "DRIVER ▲"
        case "wdd": return "DRIVER ▼"
        case "wpu": return "PASS ▲"
        case "wpd": return "PASS ▼"
        case "wtoggle": return wDown ? "WINDOWS UP" : "WINDOWS DOWN"
        case "vmute": return Audio.muted ? "MUTED" : "MUTE"
        case "vvol": return "VOLUME"
        case "vsrc": return Audio.sourceName
        case "bday": return "DAY"
        case "bnight": return "NIGHT"
        case "bri": return "BRIGHTNESS"
        case "ctemp": return "TEMP"
        case "cfan": return "FAN"
        case "cac": return "A/C"
        case "crecirc": return "RECIRC"
        case "cdef": return "DEFROST"
        case "cam": return Config.cameraManual ? "CAMERA OFF" : "CAMERA"
        case "aback": return "BACK"
        case "ahome": return "HOME"
        case "arecent": return "RECENT"
        case "aexit": return "HEAD UNIT"
        case "afull": return "FULL SCREEN"
        case "alist": return "ALL APPS"
        case "amenu": return "MENU"
        case "atray": return cl.at_label !== undefined ? String(cl.at_label) : "APPS"
        case "menu": return (cl.buttons && cl.buttons.length) ? "MENU" : groupName[group]
        case "close": return "CLOSE"
        }
        if (isPkg(k)) return at("names", true) ? String(appOf(k).label || "") : ""
        if (isApp(k)) { var a = appOf(k); return a.label ? String(a.label).toUpperCase() : (favMode ? "ADD APP" : "") }
        return ""
    }
    function isOn(k) {
        switch (k) {
        case "vmute": return Audio.muted
        case "bday": return Config.brightness >= 0.95
        case "bnight": return Config.brightness <= 0.4
        case "cac": return Config.climateAc
        case "crecirc": return Config.climateRecirc
        case "cdef": return Config.climateDefrost
        case "cam": return Config.cameraManual
        }
        return false
    }
    // slider helpers: value 0..1, text, setter
    function sVal(k) {
        switch (k) {
        case "vvol": return Audio.volume / 100
        case "bri": return (Config.brightness - 0.15) / 0.85
        case "ctemp": return (Config.climateTemp - 16) / 12
        case "cfan": return Config.climateFan / 7
        }
        return 0
    }
    function sTxt(k) {
        switch (k) {
        case "vvol": return Audio.muted ? "MUTED" : Audio.volume + "%"
        case "bri": return Math.round(Config.brightness * 100) + "%"
        case "ctemp": return Config.climateTemp.toFixed(1) + "°C"
        case "cfan": return "Fan " + Config.climateFan
        }
        return ""
    }
    function sSet(k, x) {
        var v
        if (k === "vvol") Audio.setVolume(Math.round(x * 100))
        else if (k === "bri") Config.setBrightness(0.15 + x * 0.85)
        else if (k === "ctemp") { v = Math.round((16 + x * 12) * 2) / 2; Config.setClimate("temp", v); Commands.climate("temp", v) }
        else if (k === "cfan") { v = Math.round(x * 7); Config.setClimate("fan", v); Commands.climate("fan", v) }
    }
    function fire(k) {
        touch()
        switch (k) {
        case "ropen": Commands.roof(true); break
        case "rclose": Commands.roof(false); break
        case "rtoggle": Commands.roof(!topOpen); break
        case "wdu": Commands.window(1, 1); break
        case "wdd": Commands.window(1, 2); break
        case "wpu": Commands.window(2, 1); break
        case "wpd": Commands.window(2, 2); break
        case "wtoggle": Commands.window(1, wDown ? 1 : 2); Commands.window(2, wDown ? 1 : 2); wDown = !wDown; break
        case "vmute": Audio.toggleMute(); break
        case "vsrc": Audio.nextSource(); break
        case "bday": Config.setBrightness(1.0); break
        case "bnight": Config.setBrightness(0.35); break
        case "cac": Config.setClimate("ac", !Config.climateAc); Commands.climate("ac", Config.climateAc); break
        case "crecirc": Config.setClimate("recirc", !Config.climateRecirc); Commands.climate("recirc", Config.climateRecirc); break
        case "cdef": Config.setClimate("defrost", !Config.climateDefrost); Commands.climate("defrost", Config.climateDefrost); break
        case "cam": Config.toggleCamera(); break
        case "aback": android("back"); break
        case "ahome": android("home"); break
        case "arecent": android("recent"); break
        case "aexit": android("exit"); break
        case "afull": android("full"); break
        case "alist": if (typeof Apps !== "undefined" && Apps.available) Apps.requestAppsMenu(); break     // S3v
        case "amenu": { var top = c.parent; while (top && typeof top.openMenu !== "function") top = top.parent; if (top) top.openMenu(); break }      // FDC2's own menu (HeadUnitScreen.qml)
        case "atray": trayOpen = !trayOpen; trayLetter = ""; trayQuery = ""; break
        default:
            if (isPkg(k)) { trayLaunch(k); break }
            if (isApp(k)) {
                if (holdKey !== "") { holdKey = ""; return }
                var ap = appOf(k)
                if (ap.pkg) Apps.openInBox(ap)
                else if (favMode && typeof Apps !== "undefined" && Apps.available) Apps.requestFavourite(c.cfg.id || "", appSlot(k))
            }
            break
        case "menu": menuOpen = true; break
        case "close": menuOpen = false; slider = ""; break
        }
    }
    // Android buttons: Back (the app in the app window), Home (the window's app list), Recent (the app before),
    // Head unit (the head unit's own home screen). Only the Android app acts on them (Apps.available).
    function android(what) {
        if (typeof Apps === "undefined" || !Apps.available) return
        var e = Apps.navigate(what)
        if (e !== "") console.log("Android button " + what + ": " + e)
    }
    function press(k) {
        if (k === "menu") { touch(); menuOpen = !menuOpen; slider = ""; return }
        if (isSlider(k)) { touch(); slider = (slider === k) ? "" : k; return }
        slider = ""
        fire(k)
        if (variant === "menu" && holdKey === "") menuOpen = false      // S3o: done: the sub menu closes
    }
    // a menu or slider closes itself a few seconds after the last touch
    function touch() { idle.restart() }
    Timer {
        id: idle
        interval: c.trayOpen ? 20000 : 6000          // the apps tray stays open longer: there is more to read
        onTriggered: { c.slider = ""; if (c.variant === "menu") c.menuOpen = false; c.trayOpen = false }
    }
    onVariantChanged: { menuOpen = false; slider = "" }
    onGroupChanged: { menuOpen = false; slider = "" }

    // ---------------------------------------------------------------- button
    // S3u: the names' shared size (the smallest any button needs), so BACK and FULL SCREEN match
    property var labSizes: []
    function noteLab(btn, px) {
        var a = labSizes.filter(function (e) { return e.b !== btn })
        if (px > 0) a.push({ b: btn, px: px })
        labSizes = a
    }
    readonly property real labPx: labSizes.length ? Math.min.apply(null, labSizes.map(function (e) { return e.px })) : 0
    component Btn: Item {
        id: b
        property string k: ""
        property int idx: -1                   // its place in the tray (the dock grows the touched one)
        property real valueNow: -1
        property string lk: c.look             // S3v: its look (an apps tray of plain icons draws its tiles "minimal")
        property bool ownLab: false            // S3v: its name at its own size (apps tray tiles), not the tray's shared size
        readonly property bool on: c.isOn(k) || c.slider === k
        readonly property bool down: ma.pressed
        readonly property bool hot: down || on || (c.cfg.hot === true && c.keys.length > 0 && c.keys[0] === k)     // hot: colour-picker preview shows the lit state
        readonly property color fg: (b.lk === "minimal" || b.lk === "neon") ? (hot ? c.accent : c.textColor) : (hot ? Theme.onAccent : c.textColor)
        readonly property string valueText: c.isSlider(k) ? c.sTxt(k) : ""
        readonly property string shown: c.isPkg(k) ? c.label(k)                     // S3v: an apps tray tile: its name (if names are on)
                                        : (c.previewMenu && c.menuLayout !== "list") ? ""      // sub menu thumbnails: icons only
                                        : b.lk === "glass" ? valueText : (valueText !== "" ? c.label(k) + "  " + valueText : c.label(k))
        // S3u: icon beside the name only when the button is wide enough for both (a tall pill keeps them stacked)
        readonly property bool wide: width > height * 1.9
        // S3u: every button's name is drawn at one size: the size the longest name fits at
        readonly property real labW: wide ? width - height * 0.5 - height * 0.32 - height * 0.18 - height * 0.3 : width * (b.lk === "tile" ? 0.7 : 0.88)
        readonly property real labH: wide ? height * 0.6 : height * 0.22
        TextMetrics { id: tm; font.bold: true; font.pixelSize: 100; text: b.shown }
        readonly property real fitPx: b.shown === "" ? 0 : Math.max(0.5, Math.min(labH, Math.max(0, labW) * 100 / Math.max(1, tm.advanceWidth)))
        onFitPxChanged: if (!ownLab) c.noteLab(b, fitPx)
        Component.onDestruction: if (!ownLab) c.noteLab(b, 0)
        readonly property real labNow: ownLab ? fitPx : c.labPx
        // S3p: start-up (one after another) and 3D tilt
        readonly property real st: c.bstart === "none" ? 1 : Math.max(0, Math.min(1, c.startT * (1 + 0.3 * Math.max(0, c.keys.length - 1)) - 0.3 * Math.max(0, idx)))
        opacity: (c.isApp(k) && !c.favMode && !app.pkg && typeof Apps !== "undefined" && Apps.available ? 0.4 : 1) * (c.bstart === "pop" || c.bstart === "cascade" || c.bstart === "fade" ? st : 1)
        transform: [
            Translate { y: c.bstart === "cascade" ? (1 - b.st) * b.height * 0.5 : 0 },
            Scale { origin.x: b.width / 2; origin.y: b.height / 2; xScale: c.bstart === "pop" ? 0.3 + 0.7 * b.st : 1; yScale: xScale }
        ]
        readonly property real pr: c.plateR(width, height, b.lk)
        readonly property bool plated: b.lk !== "minimal"
        // S3u: card-shaped plates (OEM, tiles) draw their glow, glass and finish on the shape itself, not on a box round it
        readonly property bool shaped: b.lk === "oem" || b.lk === "tile"
        Item {                                 // S3p: glow round the button
            visible: c.bglow !== "off" && b.plated && !b.shaped
            anchors.fill: parent
            z: -1
            readonly property real k: c.bglow === "strong" ? 1 : 0.55
            Repeater {
                model: 4
                delegate: Rectangle {
                    required property int index
                    anchors.fill: parent
                    anchors.margins: -(index + 1) * Math.max(1.5, Math.min(b.width, b.height) * 0.025)
                    radius: b.pr + (index + 1) * 2
                    color: "transparent"
                    border.color: c.glowInk
                    border.width: Math.max(1.5, Math.min(b.width, b.height) * 0.03)
                    opacity: (b.hot ? 0.5 : 0.28) * parent.k * (1 - index / 4)
                }
            }
        }

        // The plate and the icon are drawn on canvases. When the screen lays itself out (the Test tab, the car, the
        // Android app), a canvas resized while the layout settles could stop drawing for good, leaving only the text:
        // so they are made afresh once the button's size has settled.
        readonly property string sizeKey: Math.round(width) + "x" + Math.round(height)
        onSizeKeyChanged: remake.restart()
        Timer { id: remake; interval: 120; onTriggered: { plateL.active = false; plateL.active = true; madeL.active = false; madeL.active = true } }
        Loader {
            id: plateL
            anchors.fill: parent
            sourceComponent: Item {
                ShapeCard {
                    visible: b.lk === "oem" || b.lk === "tile"
                    anchors.fill: parent
                    shape: b.lk === "tile" ? (c.cl.tileShape || "pod") : "notch"     // S3o: tiles take any card shape
                    fill: b.hot ? c.accent : Theme.button
                    glowColour: c.glowInk
                    inks: c.glassSet ? ({ glass: "" + c.glassInk }) : ({})
                    patColour: Qt.rgba(1, 1, 1, 0.07)
                    layers: ({ glow: c.bglow === "off" ? "" : c.bglow, glowdir: "out",
                               glass: c.bglass === "off" ? "" : (c.bglass === "diagonal" ? "strong" : "soft"),
                               fin: c.bfin === "satin" ? "soft" : (c.bfin === "gloss" ? "rich" : ""),
                               pat: c.bfin === "brushed" ? "brushed" : "" })
                    // S3p: a rim follows the card shape itself
                    stroke: c.brim === "chrome" ? "#D8DCE2" : c.brim !== "none" ? Qt.rgba(c.textColor.r, c.textColor.g, c.textColor.b, 0.7)
                            : (b.hot ? Qt.lighter(c.accent, 1.3) : Theme.outline)
                    strokeW: c.brim === "chrome" ? Math.max(2, Math.min(width, height) * 0.05) : c.brim === "double" ? 3
                             : c.brim === "thin" ? Math.max(1.5, Math.min(width, height) * 0.025) : (b.hot ? 1.6 : 1)
                }
            }
        }
        Rectangle {                          // S3o: tile: a bar in the accent colour while the button is on
            visible: b.lk === "tile" && b.on && !b.down
            width: parent.width * 0.4; height: Math.max(2, parent.height * 0.06)
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.84
            radius: height / 2
            color: c.accent
        }
        Item {                                // S3o: neon: a glowing outline in the accent colour, dark inside
            visible: b.lk === "neon"
            anchors.fill: parent
            readonly property real rr: Math.min(width, height) * 0.16
            Rectangle { anchors.fill: parent; anchors.margins: -4; radius: parent.rr + 4; color: "transparent"; border.color: c.accent; border.width: 2; opacity: b.hot ? 0.35 : 0.15 }
            Rectangle { anchors.fill: parent; anchors.margins: -2; radius: parent.rr + 2; color: "transparent"; border.color: c.accent; border.width: 2; opacity: b.hot ? 0.55 : 0.3 }
            Rectangle { anchors.fill: parent; radius: parent.rr; color: b.hot ? Qt.rgba(c.accent.r, c.accent.g, c.accent.b, 0.28) : Qt.rgba(0, 0, 0, 0.35)
                        border.color: c.accent; border.width: Math.max(1.5, Math.min(width, height) * 0.03) }
        }
        Rectangle {                           // S3o: minimal: nothing but a soft glow behind the icon when lit
            visible: b.lk === "minimal" && b.hot
            width: Math.min(parent.width, parent.height) * 0.8; height: width; radius: width / 2
            anchors.centerIn: parent
            color: Qt.rgba(c.accent.r, c.accent.g, c.accent.b, 0.22)
        }
        Item {                                // a real key: a raised cap on its base, that goes in when pressed
            visible: b.lk === "key"
            anchors.fill: parent
            readonly property real deep: Math.min(width, height) * 0.09
            Rectangle { anchors.fill: parent; radius: b.pr * 1.2; color: Qt.darker(Theme.button, 1.9) }
            Rectangle { x: 0; width: parent.width; y: b.down ? parent.deep * 0.8 : 0; height: parent.height - parent.deep; radius: b.pr * 1.2
                        gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(b.hot ? c.accent : Theme.button, 1.35) } GradientStop { position: 1; color: b.hot ? c.accent : Theme.button } }
                        border.color: Qt.lighter(b.hot ? c.accent : Theme.button, 1.6); border.width: 1 }
        }
        Rectangle { visible: b.lk === "flat"; anchors.fill: parent; radius: b.pr; color: b.hot ? c.accent : Theme.button }
        Rectangle {
            visible: b.lk === "glass" || b.lk === "pill" || b.lk === "retro"
            anchors.fill: parent
            radius: b.lk === "glass" ? Math.min(width, height) / 2 : (b.lk === "pill" ? height / 2 : Math.min(width, height) * 0.1)
            color: b.hot ? c.accent : Theme.button
            border.color: b.lk === "retro" ? c.textColor : (b.hot ? Qt.lighter(c.accent, 1.3) : Theme.outline)
            border.width: b.lk === "retro" ? Math.max(2, Math.min(width, height) * 0.05) : (b.lk === "glass" && b.on ? 3 : 1)
        }
        Item {                                 // S3p: surface finish, glass reflection and rim, over the plate
            visible: b.plated && !b.shaped
            anchors.fill: parent
            Rectangle {                        // finish: satin (soft light to shade) or gloss (a bright band)
                visible: c.bfin === "satin" || c.bfin === "gloss"
                anchors.fill: parent; radius: b.pr
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, c.bfin === "gloss" ? 0.22 : 0.10) }
                    GradientStop { position: c.bfin === "gloss" ? 0.48 : 0.5; color: Qt.rgba(1, 1, 1, c.bfin === "gloss" ? 0.08 : 0.02) }
                    GradientStop { position: c.bfin === "gloss" ? 0.52 : 0.55; color: Qt.rgba(0, 0, 0, c.bfin === "gloss" ? 0.10 : 0.04) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, c.bfin === "gloss" ? 0.22 : 0.14) }
                }
            }
            Item {                             // finish: brushed metal lines
                visible: c.bfin === "brushed"
                anchors.fill: parent; anchors.margins: b.pr * 0.3
                clip: true
                Repeater {
                    model: c.bfin === "brushed" ? Math.max(6, Math.round(b.height / 3)) : 0
                    delegate: Rectangle { required property int index; y: index * 3; width: parent.width; height: 1
                                          color: Qt.rgba(1, 1, 1, index % 2 ? 0.035 : 0.06) }
                }
            }
            Item {                             // glass reflection
                visible: c.bglass !== "off"
                anchors.fill: parent; anchors.margins: Math.max(1, b.pr * 0.15)
                clip: true
                Rectangle {
                    width: parent.width * (c.bglass === "diagonal" ? 1.6 : 1); height: parent.height * (c.bglass === "diagonal" ? 0.5 : 0.46)
                    x: c.bglass === "diagonal" ? -parent.width * 0.3 : 0; y: c.bglass === "diagonal" ? -parent.height * 0.05 : 0
                    rotation: c.bglass === "diagonal" ? -28 : 0
                    radius: c.bglass === "diagonal" ? 0 : Math.max(0, b.pr - 1)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(c.glassInk.r, c.glassInk.g, c.glassInk.b, c.glassInk.a * (b.hot ? 0.18 : 0.26)) }
                        GradientStop { position: 1.0; color: Qt.rgba(c.glassInk.r, c.glassInk.g, c.glassInk.b, 0.0) }
                    }
                }
            }
            Rectangle {                        // rim (card-shaped plates draw theirs on the shape)
                visible: c.brim !== "none" && b.lk !== "oem" && b.lk !== "tile"
                anchors.fill: parent; anchors.margins: c.brim === "double" ? -3 : 0
                radius: b.pr + (c.brim === "double" ? 3 : 0)
                color: "transparent"
                border.width: c.brim === "chrome" ? Math.max(2, Math.min(b.width, b.height) * 0.05) : Math.max(1, Math.min(b.width, b.height) * 0.025)
                border.color: c.brim === "chrome" ? "#D8DCE2" : Qt.rgba(c.textColor.r, c.textColor.g, c.textColor.b, 0.7)
                Rectangle {                    // chrome: a darker inner edge; double: a second ring inside
                    visible: c.brim === "chrome" || c.brim === "double"
                    anchors.fill: parent; anchors.margins: parent.border.width + (c.brim === "double" ? 3 : 0)
                    radius: Math.max(0, parent.radius - parent.border.width - (c.brim === "double" ? 3 : 0))
                    color: "transparent"
                    border.width: Math.max(1, parent.border.width * 0.5)
                    border.color: c.brim === "chrome" ? "#5A606A" : parent.border.color
                }
            }
        }
        Loader {                               // the button made of a material, over the plate and under its icon (made afresh with the plate)
            id: madeL
            anchors.fill: parent
            sourceComponent: Item {
                ShapeCard { id: keyShape; visible: false; anchors.fill: parent; alphaMask: true; shape: b.lk === "tile" ? (c.cl.tileShape || "pod") : "notch" }
                MadeOf { cfg: c.cfg; piece: "keys"; anchors.fill: parent; enabled: false; opacity: b.plated ? 1 : 0
                         mask: b.shaped ? keyShape : null; radius: b.pr; base: Theme.button; pressed: b.down; lit: b.hot; litCol: c.accent }
            }
        }
        // S3n: an app button: the app's own icon
        readonly property var app: c.isApp(k) ? c.appOf(k) : ({})
        readonly property bool appIcon: !!(app.icon)
        Item {
            id: ico
            readonly property bool txt: b.shown !== "" && b.labNow >= 6.5
            width: b.wide ? parent.height * 0.5 : Math.min(parent.width, parent.height) * (txt ? 0.42 : 0.5); height: width
            x: b.wide ? parent.height * 0.32 : (parent.width - width) / 2
            y: b.wide ? (parent.height - height) / 2 : (txt ? parent.height * 0.12 : (parent.height - height) / 2)
            Loader {
                id: icoL
                anchors.fill: parent
                sourceComponent: MenuIcon { name: (b.app.glyph || c.icon(b.k)) || ""; color: b.fg; lineW: 2.4; pack: c.cl.iconset || "line"; urls: c.cl.icurls || null }
                visible: !b.appIcon
            }
            Image {
                visible: b.appIcon
                anchors.fill: parent
                source: b.appIcon ? "file://" + b.app.icon : ""
                sourceSize.width: 128; sourceSize.height: 128
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            Connections { target: remake; function onTriggered() { icoL.active = false; icoL.active = true } }
        }
        FitText {
            visible: b.shown !== "" && b.labNow >= 6.5          // S3u: too narrow for the names: icons only (all alike)
            x: b.wide ? ico.x + ico.width + parent.height * 0.18 : (parent.width - b.labW) / 2
            y: b.wide ? parent.height * 0.2 : ico.y + ico.height + parent.height * 0.03
            width: b.labW
            height: b.labH
            horizontalAlignment: b.wide ? Text.AlignLeft : Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: b.labNow > 0 ? Math.min(b.labNow, Math.max(6, height)) : Math.max(8, height)
            font.bold: true
            color: b.fg
            text: b.shown
        }
        MouseArea {
            id: ma; anchors.fill: parent
            onPressed: { c.touch(); c.dockIdx = b.idx }
            onReleased: c.dockIdx = -1
            onCanceled: c.dockIdx = -1
            onClicked: c.press(b.k)
            // S3n: hold a favourite app button: Change / Remove. S3v: holding an empty favourite picks its app; holding
            // a last-apps button opens the All apps menu
            onPressAndHold: {
                if (!c.isApp(b.k) || c.isPkg(b.k) || typeof Apps === "undefined" || !Apps.available) return
                if (c.favMode && b.app.pkg) c.holdKey = b.k
                else if (c.favMode) Apps.requestFavourite(c.cfg.id || "", c.appSlot(b.k))
                else Apps.requestAppsMenu()
            }
        }
        Row {                                   // Change / Remove on a held favourite
            visible: c.holdKey === b.k
            anchors.fill: parent
            z: 5
            Repeater {
                model: ["CHANGE", "REMOVE"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    width: b.width / 2; height: b.height
                    color: index === 0 ? c.accent : Theme.button
                    border.color: Theme.outline; border.width: 1
                    FitText { anchors.fill: parent; anchors.margins: parent.height * 0.25; horizontalAlignment: Text.AlignHCenter
                              text: modelData; font.bold: true; color: index === 0 ? Theme.onAccent : c.textColor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            var slot = c.appSlot(b.k), id = c.cfg.id || ""
                            c.holdKey = ""
                            if (index === 0) Apps.requestFavourite(id, slot)
                            else Apps.removeFavourite(id, slot)
                        }
                    }
                }
            }
        }
    }
    Timer { interval: 5000; running: c.holdKey !== ""; onTriggered: c.holdKey = "" }

    // ---------------------------------------------------------------- slider bar (look-specific)
    component Fader: Item {
        id: f
        property real value: 0
        signal moved(real v)
        readonly property real th: c.look === "oem" ? height * 0.14 : (c.look === "retro" ? height * 0.34 : height * 0.5)
        Rectangle {
            id: trk
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: f.th
            radius: c.look === "retro" ? 2 : height / 2
            color: c.dimColor
            border.color: Theme.outline; border.width: 1
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, f.value * parent.width); height: f.th
            radius: c.look === "retro" ? 2 : height / 2
            color: c.accent
        }
        Repeater {                                              // fader ticks (retro)
            model: c.look === "retro" ? 11 : 0
            delegate: Rectangle {
                required property int index
                x: index / 10 * (f.width - width); y: f.height * 0.05
                width: 2; height: f.height * (index % 5 === 0 ? 0.2 : 0.12)
                color: c.dimText
            }
        }
        Rectangle {
            width: c.look === "retro" ? f.height * 0.45 : f.height * (c.look === "oem" ? 0.5 : 0.8)
            height: c.look === "retro" ? f.height * 0.9 : (c.look === "oem" ? width : f.height * 0.8)
            radius: c.look === "retro" ? 3 : width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(1, f.value)) * (f.width - width)
            color: "#FFFFFF"
            border.color: c.accent; border.width: Math.max(2, f.height * 0.06)
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            function pick(mx) { c.touch(); f.moved(Math.max(0, Math.min(1, mx / width))) }
            onPressed: (m) => pick(m.x)
            onPositionChanged: (m) => pick(m.x)
        }
    }

    // ---------------------------------------------------------------- layout
    readonly property bool sliderOpen: slider !== ""
    // the buttons and where they are, for the Studio's Move the parts
    function partRects() {
        var out = []
        if (isTray || variant !== "full") return out
        for (var i = 0; i < gridRep.count; ++i) { var b = gridRep.itemAt(i); if (b) out.push({ key: keys[i], label: ("" + (label(keys[i]) || "Button")), r: [b.x / gridBox.width, b.y / gridBox.height, b.width / gridBox.width, b.height / gridBox.height] }) }
        return out
    }
    readonly property real gridW: sliderOpen && !grow ? Math.min(width * 0.34, height * 1.4) : width

    Item {                                                       // the buttons
        id: gridBox
        // (a sub menu thumbnail draws its own small menu button)
        width: c.gridW; height: parent.height
        opacity: (c.sliderOpen && c.grow) || c.previewMenu ? 0 : 1
        visible: opacity > 0.01
        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        readonly property int n: c.keys.length
        readonly property bool many: n > 1
        readonly property int cols: !many ? 1 : (c.layoutK === "row" || c.layoutK === "dock" || c.layoutK === "arc") ? n
                                    : c.layoutK === "column" ? 1 : Math.max(1, Math.min(n, Math.round(Math.sqrt(n * width / Math.max(1, height)))))
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real gap: Math.min(width, height) * 0.04
        readonly property real cw: (width - (cols - 1) * gap) / cols
        readonly property real ch: (height - (rows - 1) * gap) / rows
        Repeater {
            id: gridRep
            // as text: the buttons are only made again when the list itself changes, not with every other setting
            readonly property string list: c.keys.join("|")
            model: list === "" ? [] : list.split("|")
            delegate: Btn {
                required property string modelData
                required property int index
                k: modelData
                idx: index
                // S3o: arc: on a curve, highest in the middle; dock: a row whose touched button grows (and its neighbours a bit)
                readonly property bool arcOn: c.layoutK === "arc" && gridBox.many
                readonly property real bs: Math.min(gridBox.width / (gridBox.n * 1.05), gridBox.height * 0.62)
                readonly property real t: gridBox.n > 1 ? index / (gridBox.n - 1) : 0.5
                // moved by hand in the Studio (ct_at { button: [x, y, w, h] }), else its place in the grid
                readonly property var own: { var a = (c.cl.ct_at || ({}))[modelData]; return a && a.length === 4 && gridBox.many ? a : null }
                x: own ? own[0] * gridBox.width : arcOn ? t * (gridBox.width - bs) : (index % gridBox.cols) * (gridBox.cw + gridBox.gap)
                y: own ? own[1] * gridBox.height : arcOn ? (gridBox.height - bs) * (1 - Math.sin(Math.PI * t)) : Math.floor(index / gridBox.cols) * (gridBox.ch + gridBox.gap)
                width: own ? own[2] * gridBox.width : arcOn ? bs : gridBox.cw; height: own ? own[3] * gridBox.height : arcOn ? bs : gridBox.ch
                transformOrigin: Item.Bottom
                scale: c.layoutK !== "dock" || !gridBox.many ? 1
                       : (c.dockIdx === index ? 1.0 : (Math.abs(c.dockIdx - index) === 1 ? 0.88 : 0.78))
                z: c.dockIdx === index ? 2 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on x { enabled: typeof Studio === "undefined"; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: typeof Studio === "undefined"; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
        }
    }

    Item {                                                       // the slider panel
        id: panel
        // only opening and closing it moves it. (It used to follow every change of the item's size too, so its white
        // knob was seen sliding past whenever a theme loaded or the screen turned.)
        property real shut: c.sliderOpen ? 0 : 1
        Behavior on shut { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        readonly property real openX: c.grow ? 0 : Math.min(c.width * 0.34, c.height * 1.4) + gridBox.gap
        x: openX + (c.width - openX) * shut
        width: Math.max(1, c.width - openX)
        height: parent.height
        visible: shut < 0.99
        readonly property real bs: c.grow ? Math.min(height, width * 0.4) : 0
        readonly property real x0: c.grow ? bs + height * 0.08 : height * 0.05
        Btn {                                                    // grow style: the pressed button becomes the head of the slider; tap it to close
            visible: c.grow
            k: c.slider
            width: panel.bs; height: panel.bs
            anchors.verticalCenter: parent.verticalCenter
        }
        FitText {
            x: panel.x0
            width: parent.width - x; height: parent.height * 0.26
            y: parent.height * 0.08
            font.bold: true
            color: c.textColor
            text: c.label(c.slider) + "   " + c.sTxt(c.slider)
        }
        Fader {
            x: panel.x0
            width: parent.width - x - panel.height * 0.05
            y: parent.height * 0.42; height: parent.height * 0.5
            value: c.sVal(c.slider)
            onMoved: (v) => c.sSet(c.slider, v)
        }
    }

    // ---------------------------------------------------------------- S3o/S3q: the sub menu, out from the menu button
    // It opens on FDC2's top level (so no card or neighbour cuts it off), on the side of the menu button with the
    // most room. menuLayout: line (standard) | grid | ring (round the button) | arc (a half circle out to the side) |
    // list (wide buttons with their names). anim: pop | fade | slide | fan | spring | drop | spin | zoom | ripple |
    // flip. pt runs 0 -> 1 as it opens; each button follows it, one after another for the staggered ones.
    // cfg.previewMenu (the Studio's thumbnails): the sub menu drawn open inside the item itself, still.
    readonly property string menuLayout: cl.menuLayout || "line"
    readonly property bool previewMenu: cfg.previewMenu === true && variant === "menu"
    readonly property bool stagger: ["fan", "drop", "ripple", "flip"].indexOf(anim) >= 0
    // S3v: the FDC2 Studio shows this tray's sub menu open while its sub menu settings are being changed
    readonly property bool studioShow: typeof Studio !== "undefined" && ("" + Studio.showMenuFor) !== "" && Studio.showMenuFor === (cfg.id || "")
    // S3v: the sub menu's own place and size (Studio: Move tab > Sub menu): which side it opens to (msub_side "" =
    // the side with the most room | r | l | u | d), its buttons' size (msub_size, x the menu button), the gap between
    // them (msub_gap, x a button), how far out it sits (msub_dist, buttons) and how far along it slides (msub_shift)
    function msub(k, d) { var v = cl[k]; return v !== undefined && v !== "" && !isNaN(Number(v)) ? Number(v) : d }
    // a sub menu and the apps tray lie in the plane of their button: its rotation and 3D tilt are theirs too
    readonly property var lean: { var t = Tilt.angles(cfg), r = Number((cfg.fx || {}).rot || 0); var q = Tilt.quad(cfg); return { quad: q, on: (q !== null || r !== 0 || t[0] !== 0 || t[1] !== 0), rot: r, lr: t[0], ud: t[1] } }
    // the button's box on the screen: as drawn when it is straight; as it was before it leaned when it is not (the
    // menu is laid out from that, then leaned with it)
    function buttonBox(on) {
        var root = c.screenRoot, a = gridBox.mapToItem(root, 0, 0), b = gridBox.mapToItem(root, gridBox.width, gridBox.height)
        if (!on || !lean.on) return { x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), w: Math.abs(b.x - a.x), h: Math.abs(b.y - a.y) }
        var m = gridBox.mapToItem(root, gridBox.width / 2, gridBox.height / 2), k = Math.max(0.3, Math.min(3, Number((cfg.fx || {}).cscale) || 1))
        return { x: m.x - gridBox.width * k / 2, y: m.y - gridBox.height * k / 2, w: gridBox.width * k, h: gridBox.height * k }
    }
    // leaned about the button's middle, then moved back onto the screen if a corner went over the edge
    function leanWith(cx, cy, x0, y0, x1, y1, W, H, ox, oy) {        // ox, oy: where 0, 0 is on the screen
        if (!lean.on) return Qt.matrix4x4()
        var far = Math.max(Math.abs(x0 - cx), Math.abs(x1 - cx), Math.abs(y0 - cy), Math.abs(y1 - cy))
        var g = c.buttonBox(true), m = lean.quad ? Tilt.quadPlane(Qt, cx, cy, Math.max(1, g.w), Math.max(1, g.h), lean.rot, lean.quad) : Tilt.plane(Qt, cx, cy, far, lean.rot, lean.lr, lean.ud), lo = [1e9, 1e9], hi = [-1e9, -1e9]
        ;[[x0, y0], [x1, y0], [x1, y1], [x0, y1]].forEach(function (p) {
            var q = m.times(Qt.vector4d(p[0], p[1], 0, 1)), px = q.x / q.w, py = q.y / q.w
            lo = [Math.min(lo[0], px), Math.min(lo[1], py)]; hi = [Math.max(hi[0], px), Math.max(hi[1], py)]
        })
        ox = ox || 0; oy = oy || 0
        var dx = lo[0] + ox < 0 ? -lo[0] - ox : Math.min(0, W - ox - hi[0]), dy = lo[1] + oy < 0 ? -lo[1] - oy : Math.min(0, H - oy - hi[1])
        return Qt.matrix4x4(1, 0, 0, dx, 0, 1, 0, dy, 0, 0, 1, 0, 0, 0, 0, 1).times(m)
    }
    property real pt: previewMenu ? 1 : ((menuOpen || studioShow) && variant === "menu" ? 1 : 0)
    Behavior on pt { enabled: !c.previewMenu; NumberAnimation { duration: c.stagger ? 460 : (c.anim === "spring" || c.anim === "spin" ? 380 : 240); easing.type: Easing.Linear } }
    function outCubic(t) { return 1 - Math.pow(1 - t, 3) }
    function outBack(t) { var k = 1.70158; return 1 + (k + 1) * Math.pow(t - 1, 3) + k * Math.pow(t - 1, 2) }
    function outBounce(t) {
        if (t < 1 / 2.75) return 7.5625 * t * t
        if (t < 2 / 2.75) { t -= 1.5 / 2.75; return 7.5625 * t * t + 0.75 }
        if (t < 2.5 / 2.75) { t -= 2.25 / 2.75; return 7.5625 * t * t + 0.9375 }
        t -= 2.625 / 2.75; return 7.5625 * t * t + 0.984375
    }
    Item {
        id: pop
        parent: c.previewMenu ? c : c.screenRoot
        anchors.fill: c.previewMenu ? c : undefined
        z: 90000
        visible: c.pt > 0.01 && c.variant === "menu"
        transform: Matrix4x4 {
            matrix: {
                if (c.previewMenu || !c.lean.on || !pop.visible) return Qt.matrix4x4()
                var g = pop.g, x0 = g.bx, y0 = g.by, x1 = g.bx + g.bw, y1 = g.by + g.bh
                g.pos.forEach(function (p) { x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y); x1 = Math.max(x1, p.x + p.w); y1 = Math.max(y1, p.y + p.h) })
                return c.leanWith(g.ox, g.oy, x0, y0, x1, y1, pop.parent.width, pop.parent.height)
            }
        }
        // the menu button, the side with room, and every button's place
        readonly property var g: {
            var t = pop.visible || c.menuOpen
            var n = Math.max(1, c.setKeys.length), L = c.menuLayout
            var W, H, bx, by, bw, bh
            if (c.previewMenu) {                       // a thumbnail: a small menu button at the left, the menu open to its right
                W = c.width; H = c.height
                bh = H * (L === "ring" ? 0.26 : 0.3); bw = bh
                bx = L === "ring" ? W / 2 - bw / 2 : W * 0.04; by = H / 2 - bh / 2
            } else {
                W = parent ? parent.width : 0; H = parent ? parent.height : 0
                var bb = c.buttonBox(true)
                bx = bb.x; by = bb.y; bw = bb.w; bh = bb.h
            }
            var sz = c.previewMenu ? H * (L === "line" ? 0.24 : 0.2) : Math.max(24, Math.min(bw, bh) * c.msub("msub_size", 1))
            var gap = sz * (c.previewMenu ? 0.12 : c.msub("msub_gap", 0.12))
            var room = { l: bx, r: W - bx - bw, u: by, d: H - by - bh }
            var side = "r"
            if (!c.previewMenu) for (var k in room) if (room[k] > room[side]) side = k
            var forced = c.previewMenu ? "" : ("" + (cl.msub_side || ""))
            if (["r", "l", "u", "d"].indexOf(forced) >= 0) side = forced
            var horiz = side === "l" || side === "r"
            var ox = bx + bw / 2, oy = by + bh / 2
            var pos = [], i
            if (L === "ring" || L === "arc") {
                // round the menu button: a full ring, or a half circle facing the open side
                var a0 = L === "ring" ? -Math.PI / 2 : ({ r: -Math.PI / 2, l: Math.PI / 2, u: Math.PI, d: 0 })[side]
                var span = L === "ring" ? 2 * Math.PI * (n - 1) / n : Math.PI
                var R = Math.max(sz * 1.25, (sz + gap) * n / (L === "ring" ? 2 * Math.PI : Math.PI) * 1.15) + Math.max(bw, bh) * 0.2
                if (c.previewMenu) R = H * 0.36
                else R = Math.max(sz * 0.6, R + c.msub("msub_dist", 0) * sz)            // S3v: further out or closer in
                for (i = 0; i < n; ++i) {
                    var a = n === 1 ? (L === "ring" ? a0 : a0 + Math.PI / 2) : a0 + span * i / (L === "ring" ? n - 1 || 1 : n - 1)
                    if (L === "ring") a = -Math.PI / 2 + 2 * Math.PI * i / n
                    // the half circle runs from one side of the open direction to the other
                    var dx = L === "arc" ? Math.sin(a) : Math.cos(a), dy = L === "arc" ? -Math.cos(a) : Math.sin(a)
                    if (L === "arc") { var rot = ({ r: 0, l: Math.PI, d: Math.PI / 2, u: -Math.PI / 2 })[side], th = -Math.PI / 2 + Math.PI * (n === 1 ? 0.5 : i / (n - 1)) + rot
                                       dx = Math.cos(th); dy = Math.sin(th) }
                    pos.push({ x: ox + dx * R - sz / 2, y: oy + dy * R - sz / 2, w: sz, h: sz })
                }
            } else if (L === "grid") {
                var cols = Math.ceil(Math.sqrt(n)), rows = Math.ceil(n / cols)
                var gw = cols * sz + (cols - 1) * gap, gh = rows * sz + (rows - 1) * gap
                var gx = side === "r" ? bx + bw + gap : side === "l" ? bx - gap - gw : ox - gw / 2
                var gy = side === "d" ? by + bh + gap : side === "u" ? by - gap - gh : oy - gh / 2
                for (i = 0; i < n; ++i) pos.push({ x: gx + (i % cols) * (sz + gap), y: gy + Math.floor(i / cols) * (sz + gap), w: sz, h: sz })
            } else if (L === "list") {
                // wide buttons with their names, stacked
                var lw = sz * 2.8, lh = sz * 0.75, lg = gap * 0.6, tot = n * lh + (n - 1) * lg
                if (c.previewMenu) { lh = Math.min(lh, (H * 0.9 - (n - 1) * lg) / n); lw = Math.min(lw, W - bx - bw - gap * 2); tot = n * lh + (n - 1) * lg }
                var lx = side === "r" ? bx + bw + gap : side === "l" ? bx - gap - lw : ox - lw / 2
                var ly = side === "d" ? by + bh + gap : side === "u" ? by - gap - tot : oy - tot / 2
                for (i = 0; i < n; ++i) pos.push({ x: lx, y: ly + i * (lh + lg), w: lw, h: lh })
            } else {                                   // line
                var len = n * sz + (n - 1) * gap
                var lim = room[side] - gap * 2
                if (len > lim && lim > 0) { sz = Math.max(c.previewMenu ? 6 : 20, (lim - (n - 1) * gap) / n); gap = sz * 0.12; len = n * sz + (n - 1) * gap }
                var x0 = side === "r" ? bx + bw + gap : side === "l" ? bx - gap - len : ox - sz / 2
                var y0 = side === "d" ? by + bh + gap : side === "u" ? by - gap - len : oy - sz / 2
                for (i = 0; i < n; ++i) pos.push(horiz ? { x: x0 + i * (sz + gap), y: y0, w: sz, h: sz } : { x: x0, y: y0 + i * (sz + gap), w: sz, h: sz })
            }
            // S3v: further out from the menu button (not the round ones: that is their size above) and slid along
            if (!c.previewMenu) {
                var dist = (L === "ring" || L === "arc") ? 0 : c.msub("msub_dist", 0) * sz, along = c.msub("msub_shift", 0) * sz
                var dv = ({ r: [1, 0], l: [-1, 0], d: [0, 1], u: [0, -1] })[side], av = horiz ? [0, 1] : [1, 0]
                for (i = 0; i < pos.length; ++i) { pos[i].x += dv[0] * dist + av[0] * along; pos[i].y += dv[1] * dist + av[1] * along }
            }
            // keep everything on screen
            for (i = 0; i < pos.length; ++i) { pos[i].x = Math.max(0, Math.min(W - pos[i].w, pos[i].x)); pos[i].y = Math.max(0, Math.min(H - pos[i].h, pos[i].y)) }
            return { pos: pos, sz: sz, gap: gap, horiz: horiz, side: side, ox: ox, oy: oy, bx: bx, by: by, bw: bw, bh: bh }
        }
        Btn {                                          // the thumbnail's menu button
            visible: c.previewMenu
            k: "menu"
            x: pop.g.bx; y: pop.g.by; width: pop.g.bw; height: pop.g.bh
        }
        Repeater {
            model: c.variant === "menu" ? c.setKeys : []
            delegate: Btn {
                id: pb
                required property string modelData
                required property int index
                k: modelData
                idx: index
                readonly property var f: pop.g.pos[index] || ({ x: 0, y: 0, w: 1, h: 1 })
                readonly property int n: Math.max(1, c.setKeys.length)
                // order for the staggered ones: Ripple goes out from the button by distance, the others by place
                readonly property real order: c.anim === "ripple"
                    ? Math.hypot(f.x + f.w / 2 - pop.g.ox, f.y + f.h / 2 - pop.g.oy) / Math.max(1, pop.g.sz * n) * (n - 1) : index
                readonly property real raw: c.stagger ? Math.max(0, Math.min(1, c.pt * (1 + 0.3 * (n - 1)) - 0.3 * order)) : c.pt
                // eased progress for movement; how it moves depends on the animation
                readonly property real e: c.anim === "spring" ? c.outBack(raw) : c.anim === "drop" ? c.outBounce(raw) : c.outCubic(raw)
                readonly property bool fromButton: ["pop", "fan", "spring", "spin"].indexOf(c.anim) >= 0
                readonly property real sx: fromButton ? pop.g.ox - f.w / 2
                                           : c.anim === "slide" ? f.x + (pop.g.side === "r" ? -f.w : pop.g.side === "l" ? f.w : 0) : f.x
                readonly property real sy: fromButton ? pop.g.oy - f.h / 2
                                           : c.anim === "slide" ? f.y + (pop.g.side === "d" ? -f.h : pop.g.side === "u" ? f.h : 0)
                                           : c.anim === "drop" ? f.y - f.h * 1.6 : f.y
                x: sx + (f.x - sx) * e
                y: sy + (f.y - sy) * e
                width: f.w; height: f.h
                opacity: c.anim === "drop" ? Math.min(1, raw * 3) : raw
                scale: c.anim === "pop" ? 0.25 + 0.75 * e : c.anim === "fan" ? 0.5 + 0.5 * e : c.anim === "zoom" ? 1.8 - 0.8 * c.outCubic(raw)
                       : c.anim === "ripple" ? 0.7 + 0.3 * e : c.anim === "spin" ? 0.3 + 0.7 * e : 1
                rotation: c.anim === "spin" ? (1 - c.outCubic(raw)) * -200 : 0
                transform: Rotation { origin.x: pb.width / 2; origin.y: pb.height / 2; axis { x: 0; y: 1; z: 0 }
                                      angle: c.anim === "flip" ? (1 - c.outCubic(pb.raw)) * 90 : 0 }
            }
        }
        // a slider button in the sub menu: its fader opens beside the buttons
        Rectangle {
            visible: c.slider !== "" && c.pt > 0.5 && !c.previewMenu
            readonly property var last: pop.g.pos.length ? pop.g.pos[pop.g.pos.length - 1] : ({ x: 0, y: 0, w: 1, h: 1 })
            readonly property var first: pop.g.pos.length ? pop.g.pos[0] : ({ x: 0, y: 0, w: 1, h: 1 })
            readonly property real len: pop.g.sz * 4
            x: Math.max(0, Math.min((parent ? parent.width : 0) - width, first.x))
            y: pop.g.side === "u" ? first.y - pop.g.sz - pop.g.gap : Math.max(first.y, last.y) + last.h + pop.g.gap
            width: len; height: pop.g.sz
            radius: height * 0.2
            color: Qt.rgba(0, 0, 0, 0.55); border.color: Theme.outline; border.width: 1
            FitText { x: height * 0.15; y: height * 0.06; width: parent.width - x * 2; height: parent.height * 0.3
                      font.bold: true; color: c.textColor; text: c.label(c.slider) + "   " + c.sTxt(c.slider) }
            Fader { x: height * 0.15; y: parent.height * 0.42; width: parent.width - x * 2; height: parent.height * 0.5
                    value: c.sVal(c.slider); onMoved: (v) => c.sSet(c.slider, v) }
        }
    }

    // ---------------------------------------------------------------- S3v: the apps tray's panel and its pop-out
    // S3v: the theme's whole screen (HeadUnitScreen), so a pop-out opens on the screen it belongs to: in the FDC2
    // Studio that is the canvas, drawn at the canvas's scale, not the Studio's own window
    readonly property Item screenRoot: {
        var p = c.parent
        while (p) { if (p.objectName === "fdc2Screen") return p; p = p.parent }
        return c.Window.window ? c.Window.window.contentItem : c
    }
    readonly property color trayBg: pc("trayBg", Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.94))
    component TrayPanel: Item {
        id: tp
        property bool popped: false                  // the pop-out (with its own background and CLOSE)
        readonly property real u: Math.max(1, Math.min(width, height))
        readonly property real pad: popped ? u * 0.04 : 0
        readonly property real headH: Math.max(18, u * c.atN("head", 0.1))
        readonly property bool showSearch: c.at("search", false) === true
        readonly property bool showLetters: c.at("letters", true) === true
        readonly property real gap0: c.atN("gap", 0.12)
        readonly property real gridW: width - 2 * pad
        readonly property int cols: {
            var n = Math.round(c.atN("cols", 0))
            if (n > 0) return n
            var t = Math.max(28, tp.u * c.atN("tile", 0.26))
            return Math.max(1, Math.floor((gridW + t * gap0) / (t * (1 + gap0))))
        }
        readonly property real tile: (gridW - (cols - 1) * 0) / cols        // a cell; the button sits inside with the gap round it
        Rectangle {                                   // the pop-out's own background
            visible: tp.popped || c.at("bg", false) === true
            anchors.fill: parent
            radius: tp.u * 0.04
            color: c.trayBg
            border.color: Qt.rgba(c.accent.r, c.accent.g, c.accent.b, 0.7); border.width: Math.max(1, tp.u * 0.006)
        }
        Column {
            id: head
            x: tp.pad; y: tp.pad; width: tp.gridW
            spacing: tp.headH * 0.2
            Item {                                    // search box (and CLOSE on the pop-out)
                visible: tp.showSearch || tp.popped
                width: parent.width; height: tp.headH
                Rectangle {
                    visible: tp.showSearch
                    width: parent.width - (tp.popped ? closeB.width + tp.headH * 0.3 : 0); height: parent.height
                    radius: height / 2
                    color: Qt.rgba(c.dimColor.r, c.dimColor.g, c.dimColor.b, 0.55); border.color: q.activeFocus ? c.accent : Theme.outline
                    MenuIcon { x: parent.height * 0.25; y: parent.height * 0.2; width: parent.height * 0.6; height: width; name: "search"; color: c.dimText; lineW: 2; pack: c.cl.iconset || "line"; urls: c.cl.icurls || null }
                    TextInput {
                        id: q
                        x: parent.height; width: parent.width - x - parent.height * 0.4; height: parent.height
                        verticalAlignment: TextInput.AlignVCenter
                        color: c.textColor; font.pixelSize: parent.height * 0.48
                        clip: true
                        text: c.trayQuery
                        onTextEdited: { c.trayQuery = text; c.trayLetter = ""; c.touch() }
                        Text { visible: q.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Search apps"
                               color: c.dimText; font.pixelSize: q.font.pixelSize }
                    }
                }
                Rectangle {
                    id: closeB
                    visible: tp.popped
                    anchors.right: parent.right
                    width: parent.height * 2.6; height: parent.height; radius: height * 0.2
                    color: c.accent
                    FitText { anchors.fill: parent; anchors.margins: parent.height * 0.22; horizontalAlignment: Text.AlignHCenter
                              text: "CLOSE"; font.bold: true; color: Theme.onAccent }
                    MouseArea { anchors.fill: parent; onClicked: { c.trayOpen = false; c.trayLetter = ""; c.trayQuery = "" } }
                }
            }
            Flickable {                               // the letter row (swipe it sideways when there are many)
                visible: tp.showLetters && c.trayLetters.length > 1
                width: parent.width; height: tp.headH
                contentWidth: lr.width; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Row {
                    id: lr
                    spacing: tp.headH * 0.15
                    Repeater {
                        model: [""].concat(c.trayLetters)
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool on: c.trayLetter === modelData
                            width: modelData === "" ? tp.headH * 1.7 : tp.headH; height: tp.headH; radius: height * 0.22
                            color: on ? c.accent : Qt.rgba(c.dimColor.r, c.dimColor.g, c.dimColor.b, 0.55)
                            FitText { anchors.fill: parent; anchors.margins: parent.height * 0.24; horizontalAlignment: Text.AlignHCenter
                                      text: modelData === "" ? "ALL" : modelData; font.bold: true; color: parent.on ? Theme.onAccent : c.textColor }
                            MouseArea { anchors.fill: parent; onClicked: { c.trayLetter = modelData; c.trayQuery = ""; c.touch() } }
                        }
                    }
                }
            }
        }
        GridView {
            id: gv
            x: tp.pad; y: head.y + (head.childrenRect.height > 0 ? head.height + tp.headH * 0.25 : 0)
            width: tp.gridW; height: tp.height - y - tp.pad
            clip: true
            cellWidth: tp.tile; cellHeight: tp.tile
            boundsBehavior: Flickable.StopAtBounds
            model: c.trayKeys
            cacheBuffer: Math.max(0, tp.tile * 2)
            onMovementStarted: c.touch()
            delegate: Item {
                required property string modelData
                width: gv.cellWidth; height: gv.cellHeight
                Btn {
                    readonly property real m: gv.cellWidth * c.atN("gap", 0.12) / 2
                    x: m; y: m; width: parent.width - 2 * m; height: parent.height - 2 * m
                    k: parent.modelData
                    lk: c.trayPlain ? "minimal" : c.look
                    ownLab: true
                }
            }
        }
        Text {
            visible: c.trayKeys.length === 0
            anchors.centerIn: gv
            text: c.trayQuery !== "" ? "No app called \"" + c.trayQuery + "\"" : "No apps"
            color: c.dimText; font.pixelSize: tp.headH * 0.5
        }
    }
    // (each is only made when this item is an apps tray: its tiles are many, and most Buttons items have none)
    Loader {                                          // always showing: the tray fills the item
        active: c.trayGrid
        anchors.fill: parent
        sourceComponent: TrayPanel { }
    }
    Loader {                                          // the Parts gallery's thumbnail of the button version: shown open
        active: c.isTray && !c.trayGrid && c.cfg.previewMenu === true
        anchors.fill: parent
        sourceComponent: TrayPanel { popped: true }
    }
    // the pop-out: from the apps button, on FDC2's top level, on the side with the most room (or the one set), its
    // size a part of the screen
    property real trayT: c.isTray && !c.trayGrid && (c.trayOpen || c.studioShow) && c.cfg.previewMenu !== true ? 1 : 0
    Behavior on trayT { NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }
    Item {
        id: trayPop
        parent: c.screenRoot
        anchors.fill: parent
        z: 90001
        visible: c.trayT > 0.01
        MouseArea {                                   // a tap outside closes it
            anchors.fill: parent
            enabled: c.trayOpen
            onClicked: { c.trayOpen = false; c.trayLetter = ""; c.trayQuery = "" }
        }
        readonly property var g: {
            var vis = trayPop.visible, W = width, H = height
            var bb = c.buttonBox(true), bx = bb.x, by = bb.y, bw = bb.w, bh = bb.h
            var pw = Math.max(120, W * c.atN("pw", 0.5)), ph = Math.max(100, H * c.atN("ph", 0.62))
            var room = { l: bx, r: W - bx - bw, u: by, d: H - by - bh }, side = "r"
            for (var k in room) if (room[k] > room[side]) side = k
            var forced = "" + c.at("side", "")
            if (["r", "l", "u", "d"].indexOf(forced) >= 0) side = forced
            var gap = Math.min(bw, bh) * 0.15, ox = bx + bw / 2, oy = by + bh / 2
            var x = side === "r" ? bx + bw + gap : side === "l" ? bx - gap - pw : ox - pw / 2
            var y = side === "d" ? by + bh + gap : side === "u" ? by - gap - ph : oy - ph / 2
            var unit = Math.min(bw, bh), dist = c.atN("dist", 0) * unit, along = c.atN("shift", 0) * unit
            var dv = ({ r: [1, 0], l: [-1, 0], d: [0, 1], u: [0, -1] })[side], horiz = side === "l" || side === "r"
            x += dv[0] * dist + (horiz ? 0 : along); y += dv[1] * dist + (horiz ? along : 0)
            x = Math.max(0, Math.min(W - pw, x)); y = Math.max(0, Math.min(H - ph, y))
            return { x: x, y: y, w: pw, h: ph, ox: ox, oy: oy }
        }
        Loader {
            active: c.isTray && !c.trayGrid
            sourceComponent: TrayPanel { popped: true }
            x: trayPop.g.x; y: trayPop.g.y; width: trayPop.g.w; height: trayPop.g.h
            opacity: c.trayT
            transform: [ Scale { origin.x: trayPop.g.ox - trayPop.g.x; origin.y: trayPop.g.oy - trayPop.g.y
                                 xScale: 0.4 + 0.6 * c.trayT; yScale: xScale },
                         Matrix4x4 { matrix: { var g = trayPop.g; return c.lean.on ? c.leanWith(g.ox - g.x, g.oy - g.y, 0, 0, g.w, g.h, trayPop.width, trayPop.height, g.x, g.y) : Qt.matrix4x4() } } ]
            MouseArea { anchors.fill: parent; z: -1; onPressed: (m) => { m.accepted = false; c.touch() } }
        }
    }
}
