// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "ZcSlots.js" as Z
import "Speeds.js" as Speeds
import "MenuLook.js" as ML
import "Fonts.js" as Fonts

// The head unit's side menu (FDC2 OS and the Android app), in the OEM iDrive look. Themes are designed in the FDC2
// Studio: nothing here edits one.
//
// It is built the way headless UI kits are (Base UI, with Sonner, Vaul and cmdk for the special pieces):
//   build(page)      WHAT is on a page: a list of rows, each a kind of control and an id. Rows that do not apply on this
//                    device or right now are left out, never shown as dead options
//   val / sub        the live value and the small text of a row, by id (bindings: they follow by themselves)
//   set / act        what a changed control or a tapped row does
//   MenuRow.qml      HOW each kind looks and behaves (switch, choices, slider, list ...)
//   Toaster.qml      short messages                 drag the menu away with a finger, as it slid in (the drawer)
//   page "find"      search every setting, theme and app with a few letters
//
// One tap does it: nothing in this menu needs a second tap, except removing something, which asks in the row itself.
Item {
    id: sm
    property bool shown: false
    property bool preview: false                // in the FDC2 Studio's previews: themes can be seen but not switched
    signal clusterTest(bool on)
    signal themePicked(string key)              // the screen puts it on (HeadUnitScreen > showTheme)
    property bool clusterTestOn: false

    property int sceneTurn: 0                    // how far the menu is turned on the glass (a finger's movement is measured there)
    property real cutOut: 0                      // the camera cut-out over the top of an upright phone
    function mine(v) { return sceneTurn === 90 ? Qt.point(v.y, -v.x) : sceneTurn === 270 ? Qt.point(-v.y, v.x) : v }
    // ---- its look: the theme's (its Menu button item, MenuLook.js), else the standard one in the theme's colours
    property var cfg: ({})
    readonly property var cl: cfg.cluster || ({})
    function mc(k, d) { return (cfg.palette || "") !== "" && cfg.cols && cfg.cols[k] !== undefined ? cfg.cols[k] : d }
    readonly property color cBg: mc("mnBg", Theme.panel)
    readonly property color cBtn: mc("mnBtn", Theme.button)
    readonly property color cText: mc("mnText", Theme.text)
    readonly property color cDim: mc("mnDim", Theme.dimText)
    readonly property color cAccent: mc("mnAccent", Theme.accent)
    readonly property color cLine: mc("mnLine", Theme.outline)
    readonly property color cOn: Qt.colorEqual(cAccent, Theme.accent) ? Theme.onAccent : cAccent.r * 0.3 + cAccent.g * 0.59 + cAccent.b * 0.11 > 0.55 ? "#101216" : "#FFFFFF"
    readonly property string rowLook: cl.mn_rows || ""
    readonly property string boxShape: ML.boxShape(cl)
    readonly property string barShape: ML.barShape(cl)
    readonly property string pack: cl.mn_pack || "line"
    readonly property string fam: Theme.fonts[cl.font || ""] || Fonts.family(cl.font || "") || Qt.application.font.family
    readonly property real ru: u * ML.num(cl, "mn_text", 1, 0.8, 1.3)                // rows and their words
    readonly property string from: Config.menuFrom !== "theme" && !preview ? Config.menuFrom : cl.mn_from || "left"
    readonly property bool onRight: from === "right"
    readonly property bool sheet: from === "bottom"                       // along the bottom instead of the side panel
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real pw: sheet ? width : width < height * 1.3 ? width * 0.94 : cl.mn_w ? Math.max(u * 0.6, width * ML.num(cl, "mn_w", 0.46, 0.3, 0.9)) : Math.min(width * 0.46, height * 0.95)
    readonly property real ph: sheet ? height * 0.68 : height
    readonly property bool onAndroid: typeof Apps !== "undefined" && Apps.available
    readonly property bool hasDemo: typeof Demo !== "undefined" && Demo !== null
    readonly property string blockedKey: typeof StartGuard !== "undefined" && StartGuard ? StartGuard.blockedKey : ""

    // ---------------------------------------------------------------- pages
    property var stack: ["root"]
    readonly property string page: stack[stack.length - 1]
    property string askId: ""                   // the row asking "are you sure"
    property var btList: []                     // paired Bluetooth devices, read when the page opens
    property string query: ""                   // the find page's letters

    readonly property var titles: ({ root: "Menu", menuopts: "Menu options", themes: "Themes", import: "Import", widgets: "Widgets", apps: "Apps", sound: "Sound",
                                     phone: "Phone", settings: "Settings", data: "Car data", reads: "What it can read", codes: "Fault codes",
                                     installer: "Screen fitting", about: "About and licences", find: "Find" })
    function title() {
        if (page.indexOf("br|") === 0) {
            var sp = Packages.storagePlaces()                          // a whole storage goes by its name ("Internal storage", not "0")
            for (var i = 0; i < sp.length; ++i) if (sp[i].path === page.substring(3)) return sp[i].name
            var p = page.split("/"); return p[p.length - 1] || "Browse"
        }
        if (page.indexOf("lic|") === 0) return "Licence"
        return titles[page] || ""
    }
    function pressed(what) { if (typeof Pauses !== "undefined" && !preview) Pauses.at(what) }
    // Android draws the app window's app over FDC2: it is taken away first, and the menu slides in when it has gone
    property bool waiting: false
    function open() {
        if (onAndroid && !preview && Apps.boxShown) { waiting = true; Apps.menuOpen = true; late.restart(); return }
        show()
    }
    Timer { id: late; interval: 300; onTriggered: sm.gone() }
    Connections { target: sm.onAndroid ? Apps : null
                  function onReportSaved(where, error) { sm.say(error === "" ? "In Download: " + where.split("/").pop() : "Not saved: " + error, { id: "report", kind: error === "" ? "ok" : "error" }) } }
    Connections { target: sm.onAndroid && sm.waiting ? Apps : null; function onDevicePressed(what) { if (what === "hidden") sm.gone() } }
    function gone() { if (!waiting) return; waiting = false; late.stop(); show() }
    function show() { pressed("opening the menu"); stack = ["root"]; askId = ""; dragOff = 0; shown = true; enter() }
    function close() { if (shown) pressed("closing the menu"); shown = false; askId = "" }
    function go(p) { pressed("menu page " + (titles[p] || "")); stack = stack.concat([p]); askId = ""; enter(); slide(1) }
    function push(p) { go(p) }
    function back() { askId = ""; if (stack.length > 1) { stack = stack.slice(0, -1); enter(); slide(-1) } else close() }
    function enter() {                          // what a page needs reading once when it opens (never inside a binding)
        if (page === "root" && onAndroid) Apps.refreshVolume()
        if (page === "apps" && onAndroid) Apps.updateInline()
        if (page === "data" && onAndroid) btList = Apps.obdDevices()
        if ((page === "import" || page === "themes" && !onAndroid) && typeof Packages !== "undefined") Packages.scan()
        if (page === "codes") Obd.readCodes()
        if (page === "themes" || page === "find") weighThemes()
        if (page === "find") { query = ""; if (onAndroid && Apps.apps.length === 0) Apps.refresh() }
    }
    // themes that ask more of the connected car than it can answer (its own OBD speed): a small label, they still work
    property var heavy: ({})
    // your car: as timed on this connection, else the last time
    readonly property string carKind: typeof Obd === "undefined" || Vehicle.source !== "obd" ? "" : (Obd.kind || Config.obdSpeed)
    onCarKindChanged: if (shown) weighThemes()
    function weighThemes() {
        var h = {}, ps = carKind !== "" ? Layouts.presets : []
        for (var i = 0; i < ps.length; ++i)
            if (Speeds.load(Layouts.layoutShapes(ps[i].key), Vehicle, "obd", carKind, codeReads).car > 100) h[ps[i].key] = true
        heavy = h
    }
    function codeReads(o) { return CodeWidgets.info((o.cluster || {}).wid || "").reads || [] }
    function say(text, opt) { toaster.show(text, opt) }
    function sayImporting(file) { say("Importing " + file.split("/").pop().replace(/\.(fdc2|e85)theme$/, "") + "…", { id: "import", kind: "loading" }) }

    // ---------------------------------------------------------------- rows
    function nav(id, label, icon) { return { k: "nav", id: id, label: label, icon: icon } }
    function act_(id, label, icon) { return { k: "act", id: id, label: label, icon: icon } }
    function sw(id, label, icon) { return { k: "sw", id: id, label: label, icon: icon } }
    function seg(id, label, opts) { return { k: "seg", id: id, label: label, opts: opts.map(function (o) { return { v: o[0], n: o[1] } }) } }
    function sld(id, label, lo, hi, step) { return { k: "sld", id: id, label: label, lo: lo, hi: hi, step: step } }
    function head(label) { return { k: "head", id: "h:" + label, label: label } }
    function note(id, text) { return { k: "note", id: id, label: text || "" } }

    function build(p) {
        var r = [], i
        if (p === "root") {
            r.push(nav("themes", "Themes", "theme"))
            if (carWidgets().length > 0) r.push(nav("widgets", "Widgets", "zcar"))
            if (onAndroid) {
                r.push(nav("apps", "Apps", "widgets"))
                r.push(sld("vol", "Volume", 0, 100, 5))
            } else {
                r.push(nav("sound", "Sound", "music"))
                r.push(nav("phone", "Phone", "carplay"))
            }
            r.push({ k: "nav", id: "settings", label: "Settings", icon: "settings", hold: onAndroid ? "" : "installer" })
            if (onAndroid) r.push(act_("exithu", "Exit to head unit", "exithu"))
        } else if (p === "themes") {
            var ps = Layouts.presets
            for (i = 0; i < ps.length; ++i) r.push({ k: "theme", id: "t|" + ps[i].key, label: ps[i].name, icon: "layout" })
            if (!preview) {
                if (Layouts.hiddenCount() > 0) r.push(act_("restore", "Bring back the Standard theme", "plus"))
                // Android has its own file screen; FDC2 OS lists what it finds on a stick
                // (with its helper running, FDC2 on Android lists what it finds too: many head units' own file apps never hand a file over)
                if (onAndroid && Apps.inlineState !== "ready") r.push(act_("pick", "Import from storage", "plus")); else r.push(nav("import", "Import from storage", "plus"))
            }
        } else if (p === "import") {
            var ut = Packages.usbThemes
            if (ut.length === 0) r.push(note("n2", Packages.scanning ? "Looking for theme files…" : onAndroid ? "No theme files found on this device or a USB stick. Copy them on, then look again."
                : "No theme files found in Download, Documents or FDC2/themes, here or on a USB stick. Open a folder below, or plug a stick in and look again."))
            for (i = 0; i < ut.length; ++i) r.push(act_("f|" + ut[i].file, ut[i].name, ut[i].problem ? "close" : "plus"))
            r.push(act_("rescan", "Look again", "search"))
            if (onAndroid) { r.push(act_("pick", "Choose in the file app", "folder")); return r }
            var sp = Packages.storagePlaces()
            r.push(head("Browse"))
            for (i = 0; i < sp.length; ++i) r.push(nav("br|" + sp[i].path, sp[i].name, "folder"))
        } else if (p.indexOf("br|") === 0) {
            var bl = Packages.browse(p.substring(3)), nf = 0
            for (i = 0; i < bl.length; ++i) {
                if (bl[i].dir) r.push(nav("br|" + bl[i].path, bl[i].name, "folder"))
                else { r.push(act_("f|" + bl[i].path, bl[i].name, "plus")); ++nf }
            }
            if (nf === 0) r.unshift(note("n3", bl.length === 0 ? "This folder is empty." : "No theme files in this folder."))
        } else if (p === "widgets") {
            var zw = carWidgets(), ks = [["model_on", "Model"], ["ground_on", "Ground"], ["edging_on", "Edging"], ["prop1_on", "Prop"], ["fx1_on", "FX"], ["glow", "Glow"]]
            for (i = 0; i < zw.length; ++i) {
                if (zw.length > 1) r.push(head("Model " + (i + 1)))
                for (var j = 0; j < ks.length; ++j) r.push(sw("w|" + zw[i].id + "|" + ks[j][0], ks[j][1], ""))
            }
            var ov = Config.widgetOverrides
            if (ov && ov[Layouts.activeKey] && Object.keys(ov[Layouts.activeKey]).length > 0) r.push(act_("wreset", "Back to the theme's own", "back"))
        } else if (p === "apps") {
            var st = Apps.inlineState
            if (st !== "ready") {
                r.push(note("appst"))
                if (st === "need-pair" || st === "off") r.push(act_("setup", st === "off" ? "Start the app window" : "Set up the app window", "check"))
            }
            r.push(act_("allapps", "All apps", "widgets"))
            var rec = Apps.recentApps
            if (rec.length > 0) r.push(head("Last used"))
            for (i = 0; i < Math.min(4, rec.length); ++i) r.push({ k: "app", id: "a|" + rec[i].pkg, label: rec[i].label || rec[i].pkg, pic: rec[i].icon || "" })
            if (st === "ready" && Apps.hasBox && Apps.boxApp.label) {
                r.push(head(Apps.boxApp.label + " in the app window"))
                r.push(seg("shape", "Shape", [["fill", "Landscape"], ["portrait", "Portrait"]]))
                r.push(sld("scale", "Size of buttons and text", 50, 100, 10))
                r.push(act_("place", "Position and zoom", "display"))
            }
            if (rec.length > 0) { r.push(head("")); r.push({ k: "act", id: "closeall", label: "Close all apps", icon: "close", sure: "Close" }) }
        } else if (p === "sound") {
            r.push(sld("vol", "Volume", 0, 100, 5))
            r.push(sw("mute", "Mute", "mute"))
            r.push(seg("src", "Source", [["carplay", onAndroid ? "Apps" : "CarPlay"], ["bluetooth", "Bluetooth"], ["usb", "USB"], ["aux", "Aux"]]))
            r.push(head("Tone"))
            r.push(sld("bass", "Bass", -10, 10, 1), sld("treble", "Treble", -10, 10, 1), sld("bal", "Balance", -10, 10, 1), sld("fade", "Fade", -10, 10, 1))
            if (Audio.bass !== 0 || Audio.treble !== 0 || Audio.balance !== 0 || Audio.fade !== 0) r.push(act_("tonereset", "Reset tone", "back"))
            r.push(head("In the car"))
            r.push(sw("wheel", "Steering wheel volume keys", "settings"))
        } else if (p === "phone") {
            r.push(note("phonest"))
            if (Projection.connected || Projection.state === "connecting") r.push(act_("pjoff", "Disconnect", "close"))
            else r.push(act_("pjcp", "Test CarPlay", "carplay"), act_("pjaa", "Test Android Auto", "carplay"))
        } else if (p === "settings") {
            r.push(seg("unit", "Speed", [["mph", "MPH"], ["kmh", "KM/H"]]))
            if (onAndroid) r.push(nav("data", "Car data", "obc"))
            r.push(nav("menuopts", "Menu options", "layout"))
            if (!onAndroid) {                    // no camera feed and no reverse signal reach the Android app
                r.push(sw("cam", "Reverse camera", "camera"))
                if (Config.reverseCameraEnabled) r.push(sw("guides", "Camera guide lines", "camera"))
            }
            r.push(sw("calm", "Reduce motion", "active"))
            r.push(sw("code", "Theme widgets", "widgets"))
            if (hasDemo) r.push(act_("demo", Demo.demo ? "Stop demo drive" : "Demo drive", "speed"))
            if (onAndroid) {
                r.push(act_("bt", "Bluetooth", "bluetooth"))
                r.push(act_("snd", "Android sound settings", "speaker"))
                r.push(act_("firstrun", "Setup and permissions", "check"))
            }
            r.push(nav("about", "About and licences", "info"))
            if (typeof Startup !== "undefined" && Startup.text) { r.push(head("Last start")); r.push(note("start")) }
            if (onAndroid && typeof Pauses !== "undefined" && Pauses.text !== "") { r.push(head("Pauses")); r.push(note("pauses")) }
            if (typeof Startup !== "undefined" && Startup.graphics) { r.push(head("Graphics")); r.push(note("graphics")) }
            if (onAndroid && Music.seen !== "") { r.push(head("Music")); r.push(note("music")) }
            if (onAndroid && Apps.inlineState === "ready") r.push(act_("report", "Save a report", "folder"))
            if (onAndroid && Apps.boxNotes !== "") { r.push(head("App window")); r.push(note("boxnotes")) }
        } else if (p === "about") {
            var li = Config.licences()
            r.push(note("ab0", (li.version ? "FDC2 " + li.version + ". " : "") + "Open source: you may use, share and change it under the GNU GPL 3. It comes with no warranty. FDC2 is not made or approved by any car maker. Below it is the work of others that it is built with:"))
            for (i = 0; i < li.items.length; ++i) {
                r.push(nav("lic|" + li.items[i].file + "|" + i, li.items[i].name, "info"))
            }
            r.push(note("ab1", "Source code: " + li.source))
        } else if (p.indexOf("lic|") === 0) {
            var lw = Config.licences().items[Number(p.split("|")[2])]
            if (lw && lw.web) r.push(note("licweb", "Where it comes from: " + lw.web))
            r.push(note("lictext", Config.licenceText(p.split("|")[1])))
        } else if (p === "menuopts") {
            r.push(seg("mplace", "Menu button", [["theme", "Theme's"], ["tl", "Top left"], ["tr", "Top right"], ["bl", "Low left"], ["br", "Low right"]]))
            r.push(seg("mfrom", "Menu opens from", [["theme", "Theme's"], ["left", "Left"], ["right", "Right"], ["bottom", "Bottom"]]))
            if (onAndroid) r.push(sw("turn", "Menus turn with the phone", "recirc"))
            r.push(sw("mconn", "Show connection type", "obc"), sw("mload", "Show gauge limits", "speed"))
        } else if (p === "data") {
            r.push(seg("source", "Where it comes from", [["can", "CAN bus"], ["obd", "OBD-II"]]))
            r.push(note("datast"))
            if (Apps.carData === "obd") {
                r.push(seg("link", "Adapter connects by", [["bt", "Bluetooth"], ["wifi", "Wi-Fi"]]))
                if (Apps.obdLink === "wifi") {
                    r.push(head("Adapter's address"))
                    var wa = [["192.168.0.10:35000", "192.168.0.10  (most adapters)"], ["192.168.4.1:35000", "192.168.4.1  (ESP32 and others)"], ["192.168.1.10:35000", "192.168.1.10"]]
                    for (i = 0; i < wa.length; ++i) r.push({ k: "rad", id: "ip|" + wa[i][0], label: wa[i][1] })
                } else {
                    r.push(act_("obdwiz", Apps.obdDevice === "" ? "Find my adapter" : "Find another adapter", "search"))
                    if (btList.length > 0) r.push(head("Paired with this device"))
                    for (i = 0; i < btList.length; ++i) r.push({ k: "rad", id: "ad|" + btList[i].address, label: btList[i].name || btList[i].address })
                }
                if (Obd.connected) r.push(nav("codes", "Fault codes", "lamps"))
            }
            r.push(nav("reads", "What it can read", "obc"))
        } else if (p === "codes") {
            var dt = Vehicle.dtcs
            if (dt.length === 0) r.push(note("n4", "No fault codes stored."))
            for (i = 0; i < dt.length; ++i) r.push(note("c" + i, dt[i].code + "   " + dt[i].text))
            r.push(act_("codes", "Read again", "recirc"))
        } else if (p === "reads") {
            r.push(head("CAN bus"))
            r.push(note("n5", "Rev counter, speed, throttle, coolant and oil temperature, steering, brake, Sport button, warning lights, cruise, DSC. Fast: best for gauges and lamps."))
            r.push(head("OBD-II"))
            r.push(note("n6", "Rev counter, speed, throttle, coolant and intake temperature, engine load, airflow, timing, fuel trims, fault codes, battery voltage. "
                            + "Engine values only, and slower. What answers depends on the car. Never on OBD: oil temperature, steering, brake, lights, doors."))
        } else if (p === "installer") {          // hidden: hold Settings for 5 seconds (set once when fitting the screen)
            r.push(seg("rot", "Screen rotation", [[0, "0°"], [90, "90°"], [180, "180°"], [270, "270°"]]))
            r.push(sw("dual", "Second display", "display"))
            r.push(sw("cluster", "Show the cluster in a window", "window"))
            if (Config.displayDirty) r.push(act_("apply", "Restart to apply", "check"))
        } else if (p === "find") {
            r = findRows(query)
        }
        return r
    }

    // the small text under a row, or a note's text
    function sub(id) {
        var i, c = id.charAt(1) === "|" ? id.charAt(0) : "", rest = id.substring(2)
        if (c === "t") return blockedKey === rest ? "Stopped FDC2 twice in a row" : [rest === Layouts.activeKey ? "Showing now" : "", heavy[rest] ? "May respond slower" : ""].filter(function (x) { return x !== "" }).join(", ")
        if (c === "f") {
            var ut = Packages.usbThemes
            for (i = 0; i < ut.length; ++i)
                if (ut[i].file === rest) return ut[i].problem ? "Can't be used: " + ut[i].problem : (ut[i].when ? folderOf(rest) + ", " + ut[i].when : ((ut[i].installed ? "In Themes already: updates it" : "New") + "   " + folderOf(rest)))
            return "Theme file"
        }
        if (id.indexOf("br|") === 0) return page === "import" ? id.substring(3) : ""
        if (id.indexOf("lic|") === 0) { var lm = Config.licences().items[Number(id.split("|")[2])]; return lm ? lm.licence : "" }
        switch (id) {
        case "about": return "What FDC2 is built with"
        case "themes": return themeName()
        case "pick": return page === "import" ? "For a file that is not in the list" : "Pick a theme file, here or on a USB stick"
        case "import": return typeof Packages !== "undefined" && Packages.usbCount > 0 ? Packages.usbCount + (Packages.usbCount === 1 ? " theme found" : " themes found") : "From this device or a USB stick"
        case "widgets": return "This theme's moving parts"
        case "apps": return Apps.inlineState === "ready" ? (Apps.boxApp.label ? "Now: " + Apps.boxApp.label : "Maps, music and the rest") : Apps.inlineState === "old-android" ? "They open full screen on this device" : appState()
        case "sound": return Audio.muted ? "Muted" : "Volume " + Audio.volume + "%"
        case "phone": return Projection.connected ? Projection.kindName : "Not connected"
        case "demo": return Demo.demo ? "Back to the car's own data" : "3 minutes on this theme"
        case "exithu": return "Home brings FDC2 back"
        case "data": return Apps.carData === "obd" ? "OBD-II: " + (Obd.status || "off") : "CAN bus"
        case "menuopts": return onAndroid ? "Where it is, turning, connection and limits" : "Where it is, connection and gauge limits"
        case "bt": return "Pair a phone or an adapter"
        case "turn": return "Hold it upright: the theme stays put"
        case "firstrun": return "Goes through the setup again"
        case "calm": return "No sweeps or moving effects"
        case "code": return "Runs code that comes in a theme"
        case "mconn": return "OBD or CAN bus, at the bottom of the menu"
        case "mload": return "How many gauges this car copes with"
        case "allapps": return "Everything on this device"
        case "place": return "Closes the menu, slide it live"
        case "appst": return appState() + (Apps.helperStatus !== "" ? "\n" + Apps.helperStatus : "") + (Apps.inlineError !== "" ? "\nLast problem: " + Apps.inlineError : "")
        case "phonest": return (Projection.connected ? "Connected: " + Projection.kindName + ", " + Projection.phoneName : Projection.state === "connecting" ? "Connecting…" : "No phone connected.")
                               + "\nThese are tests. The real dongle comes with the hardware."
        case "datast": return Apps.carData !== "obd" ? (onAndroid ? "The Android app can't read the CAN bus yet: that needs FDC2's own box. For live data now, choose OBD-II." : "")
                              : "Now: " + (Obd.status || "off") + (Obd.connected && Obd.protocol !== "" ? "\n" + Obd.protocol : "")
        case "start": return Startup.text
        case "pauses": return Pauses.text
        case "boxnotes": return Apps.boxNotes
        case "graphics": return Startup.graphics
        case "music": return Music.seen
        case "report": return "For finding a fault: a file in Download"
        }
        return ""
    }
    function appState() {
        switch (Apps.inlineState) {
        case "ready": return "Apps open inside the theme's app window."
        case "starting": return "Starting the app window…"
        case "need-pair": return "Apps inside the theme aren't set up yet."
        case "off": return "Waiting for Wi-Fi to start the app window."
        case "pc-only": return "Android 10: start it from a computer with\nadb shell sh " + Apps.helperScript
        case "old-android": return "Apps inside the theme need Android 10 or newer."
        }
        return "Checking…"
    }

    // the live value of a control
    function val(id) {
        var c = id.charAt(1) === "|" ? id.charAt(0) : ""
        if (c === "t") return id.substring(2) === Layouts.activeKey
        if (c === "w") { var p = id.split("|"); return wgOn(p[1], p[2]) }
        if (id.indexOf("ip|") === 0) return (Apps.obdWifi !== "" ? Apps.obdWifi : "192.168.0.10:35000") === id.substring(3)
        if (id.indexOf("ad|") === 0) return Apps.obdDevice === id.substring(3)
        switch (id) {
        case "vol": return onAndroid ? (Apps.volumeMuted ? 0 : Apps.volume) : (Audio.muted ? 0 : Audio.volume)
        case "mute": return Audio.muted
        case "src": return Audio.source
        case "bass": return Audio.bass
        case "treble": return Audio.treble
        case "bal": return Audio.balance
        case "fade": return Audio.fade
        case "wheel": return Audio.wheelButtons
        case "unit": return Config.speedUnit
        case "cam": return Config.reverseCameraEnabled
        case "guides": return Config.cameraGuides
        case "calm": return Config.reduceMotion
        case "code": return CodeWidgets.all
        case "mconn": return Config.menuConnection
        case "mplace": return Config.menuCorner
        case "mfrom": return Config.menuFrom
        case "mload": return Config.menuLoad
        case "turn": return Apps.menusTurn
        case "shape": return Apps.boxShape
        case "scale": return Apps.appScale
        case "source": return Apps.carData
        case "link": return Apps.obdLink === "wifi" ? "wifi" : "bt"
        case "rot": return Config.screenRotation
        case "dual": return Config.dualDisplay
        case "cluster": return clusterTestOn
        }
        return undefined
    }
    Timer { id: fromLater; property string to: "theme"; interval: Config.reduceMotion ? 30 : 320; onTriggered: { Config.setMenuFrom(to); sm.show(); sm.go("settings"); sm.go("menuopts") } }
    function sldText(id, v) {
        if (id === "vol") return v === 0 ? "Off" : v + "%"
        if (id === "scale") return v + "%"
        if (id === "bal") return v === 0 ? "Centre" : (v < 0 ? "Left " : "Right ") + Math.abs(v)
        if (id === "fade") return v === 0 ? "Centre" : (v < 0 ? "Rear " : "Front ") + Math.abs(v)
        return (v > 0 ? "+" : "") + v
    }
    function set(id, v) {
        var c = id.charAt(1) === "|" ? id.charAt(0) : ""
        if (c === "w") { var p = id.split("|"); Config.setWidgetOverride(Layouts.activeKey, p[1], p[2], v); return }
        if (id.indexOf("ip|") === 0) { Apps.setObdWifi(id.substring(3)); return }
        if (id.indexOf("ad|") === 0) {
            for (var i = 0; i < btList.length; ++i) if (btList[i].address === id.substring(3)) Apps.setObdDevice(btList[i].address, btList[i].name || "")
            return
        }
        switch (id) {
        case "vol": if (onAndroid) Apps.setVolumePercent(v); else Audio.setVolume(v); break
        case "mute": Audio.setMuted(v); break
        case "src": Audio.setSource(v); break
        case "bass": Audio.setBass(v); break
        case "treble": Audio.setTreble(v); break
        case "bal": Audio.setBalance(v); break
        case "fade": Audio.setFade(v); break
        case "wheel": Audio.setWheelButtons(v); break
        case "unit": Config.setSpeedUnit(v); break
        case "cam": Config.setReverseCamera(v); break
        case "guides": Config.setCameraGuides(v); break
        case "calm": Config.setReduceMotion(v); break
        case "code": CodeWidgets.all = v; break
        case "mplace": Config.setMenuCorner(v); return
        case "mfrom": close(); fromLater.to = v; fromLater.restart(); return          // it goes, and is there the next time
        case "mconn": Config.setMenuConnection(v); break
        case "mload": Config.setMenuLoad(v); break
        case "turn": Apps.menusTurn = v; break
        case "shape": Apps.setBoxShape(v); break
        case "scale": Apps.appScale = v; break
        case "source":
            if (v === "obd" && Apps.obdLink === "usb") Apps.setObdLink("bt")        // USB adapters are not supported yet
            Apps.setCarData(v)
            if (v === "obd" && Apps.obdLink === "bt" && Apps.obdDevice === "") { close(); Apps.requestObdSetup() }   // no adapter yet: find it
            break
        case "link": Apps.setObdLink(v); break
        case "rot": Config.setScreenRotation(v); break
        case "dual": Config.setDualDisplay(v); break
        case "cluster": clusterTest(v); break
        }
    }
    function act(id) {
        var c = id.charAt(1) === "|" ? id.charAt(0) : "", rest = id.substring(2), e
        if (c === "t") { showTheme(rest); return }
        if (c === "f") {
            if (!Packages.importTheme(rest)) { say("Still importing the last one"); return }
            sayImporting(rest)
            return
        }
        if (c === "a") {
            var list = Apps.recentApps.concat(Apps.apps)
            for (var i = 0; i < list.length; ++i) if (list[i].pkg === rest) { close(); Apps.openInBox(list[i]); return }
            return
        }
        switch (id) {
        case "demo": if (Demo.demo) Demo.stopDemo(); else { close(); Demo.startDemo() } return
        case "exithu": e = Apps.exitToHeadUnit(); break
        case "bt": e = Apps.openBluetooth(); break
        case "snd": e = Apps.openSoundSettings(); break
        case "pick": e = Packages.pick(); if (e !== "") say(e, { kind: "error" }); return
        case "rescan": Packages.scan(); saying = true; return
        case "restore": Layouts.restoreHidden(); return
        case "wreset": Config.clearWidgetOverrides(Layouts.activeKey); return
        case "setup": close(); if (Apps.inlineState === "off") Apps.startHelper(); Apps.requestSetup(); return
        case "firstrun": close(); Apps.requestFirstRun(); return
        case "allapps": close(); Apps.requestAppsMenu(); return
        case "place": close(); Apps.requestAdjust(); return
        case "obdwiz": close(); Apps.requestObdSetup(); return
        case "codes": Obd.readCodes(); say("Reading the fault codes…"); return
        case "tonereset": Audio.resetTone(); return
        case "report":
            say("Saving the report…", { id: "report", kind: "loading" })
            Apps.saveReport("Last start: " + (typeof Startup !== "undefined" ? Startup.text + "\nGraphics: " + Startup.graphics : "") + "\nPauses:\n" + (typeof Pauses !== "undefined" ? Pauses.text : "")
                            + "\nTheme: " + themeName() + "\nMusic: " + Music.status + ", " + Music.pkg + "\n" + Music.seen + "\nOBD: " + Obd.status)
            return
        case "pjcp": Projection.simulate("carplay"); return
        case "pjaa": Projection.simulate("androidauto"); return
        case "pjoff": Projection.disconnectNow(); return
        case "apply": Qt.callLater(function () { Config.applyDisplayAndRestart() }); return
        default: go(id); return                  // a page
        }
        if (e) say("Could not open it: " + e, { kind: "error" }); else close()
    }
    function confirmed(id) {                    // the DELETE / CLOSE of a row that asked first
        if (id.indexOf("t|") === 0) {
            var n = nameOf(id.substring(2))
            if (typeof Packages !== "undefined") Packages.removeTheme(id.substring(2)); else Layouts.deleteLayout(id.substring(2))
            say(n + " deleted")
        } else if (id === "closeall") { Apps.closeAll(); close() }
    }

    // ---------------------------------------------------------------- themes
    function nameOf(key) { var p = Layouts.presets; for (var i = 0; i < p.length; ++i) if (p[i].key === key) return p[i].name; return key }
    function themeName() { return nameOf(Layouts.activeKey) }
    function canRemove(id) { return !preview && Layouts.presets.length > 1 }
    function folderOf(file) { var p = ("" + file).split("/"); p.pop(); var d = p.pop() || ""; return "in " + (d === "themes" && p.length > 1 ? p.pop() + "/" + d : d) }
    // one tap: the menu goes and the theme comes (a moment later, so the menu is seen to go at once)
    property string nextTheme: ""
    function showTheme(key) {
        if (preview) { say("Themes are switched in the car"); return }
        close()
        if (key !== Layouts.activeKey) { nextTheme = key; themeTimer.restart() }
    }
    Timer { id: themeTimer; interval: Config.reduceMotion ? 30 : 280; onTriggered: sm.themePicked(sm.nextTheme) }
    property string gotKey: ""                  // the last theme that came in
    property bool saying: false                 // "Look again" was tapped: say how many were found
    Connections {
        target: typeof Packages !== "undefined" ? Packages : null
        function onChanged() {
            if (sm.saying && !Packages.scanning) { sm.saying = false; sm.say(Packages.usbCount === 1 ? "1 theme found" : Packages.usbCount + " themes found") }
        }
        function onNothingPicked() { sm.say("No file came back. Try a different file app, or open the theme file there and choose FDC2") }
        function onImportStarted(file) { sm.sayImporting(file) }
        function onImportFinished(r) {
            if (r.ok) sm.gotKey = r.key
            var bad = r.name || (r.file ? r.file.split("/").pop() : "")
            if (!r.ok) sm.say((bad !== "" ? bad + " not imported: " : "") + r.error, r.left > 0 ? { kind: "error" } : { id: "import", kind: "error" })
            else if (r.left === 0) sm.say(r.name + " imported", { id: "import", kind: "ok" })
            if (r.left > 0 || sm.gotKey === "") return          // several were chosen: the last good one is shown
            var k = sm.gotKey
            sm.gotKey = ""
            sm.close()                                          // the one that shows already too: it may have changed
            sm.nextTheme = k; themeTimer.restart()
        }
    }
    Timer {                                     // the last theme stopped FDC2 twice in a row: say why another one shows
        interval: 1500; running: sm.blockedKey !== ""
        onTriggered: sm.say(StartGuard.blockedTheme + " stopped FDC2 twice. Showing the Standard theme", { kind: "error" })
    }

    // ---------------------------------------------------------------- the current theme's Model widgets (kept for this car, not in the theme)
    function carWidgets() { return Layouts.currentShapes().filter(function (w) { return w.type === "zcar" }) }
    function wgOn(itemId, k) {
        var it = carWidgets().filter(function (w) { return w.id === itemId })[0]
        if (!it) return false
        var all = Config.widgetOverrides, th = all ? all[Layouts.activeKey] : undefined
        return Z.on(it.cluster || ({}), (th && th[itemId]) ? th[itemId] : ({}), k)
    }

    // ---------------------------------------------------------------- find: every setting, theme and app
    readonly property var alsoKnownAs: ({ unit: "mph kmh speed unit", mplace: "move menu button corner position", mfrom: "menu side panel sheet horizontal vertical left right bottom", calm: "animation effects", mconn: "obd can bus menu", mload: "limit lag slow", source: "can obd", link: "obd adapter", data: "obd can elm327 carista", vol: "mute loud quiet",
                                          bt: "pair phone", turn: "rotate rotation portrait upright landscape", firstrun: "wizard allow microphone notifications", exithu: "launcher home", import: "usb storage", pick: "usb storage file add", scale: "zoom app size", place: "move", apps: "maps waze spotify", demo: "test" })
    function findRows(q) {
        q = q.toLowerCase()
        var out = [], seen = {}
        function add(list, where) {
            for (var i = 0; i < list.length; ++i) {
                var d = list[i]
                if (d.k === "head" || d.k === "note" || seen[d.id]) continue
                var l = d.label.toLowerCase(), score = l.indexOf(q) === 0 ? 0 : (" " + l).indexOf(" " + q) >= 0 ? 1 : l.indexOf(q) >= 0 ? 2
                                                     : (" " + (alsoKnownAs[d.id] || "")).indexOf(" " + q) >= 0 ? 3 : -1
                if (score < 0) continue
                seen[d.id] = true
                out.push({ s: score, d: d })
            }
        }
        if (q === "") return [note("n7", "Type a few letters of a setting, a theme" + (onAndroid ? " or an app." : "."))]
        add(build("root")); add(build("settings")); add(build("menuopts"))
        if (onAndroid) { add(build("apps")); add(build("data")) } else add(build("sound"))
        add(build("themes")); add(build("widgets"))
        if (onAndroid) add(Apps.apps.map(function (a) { return { k: "app", id: "a|" + a.pkg, label: a.label || a.pkg, pic: a.icon || "" } }))
        out.sort(function (a, b) { return a.s - b.s })
        out = out.slice(0, 30).map(function (o) { return o.d })
        return out.length > 0 ? out : [note("n8", "Nothing found for \"" + q + "\".")]
    }

    // ---------------------------------------------------------------- keep the list still while values change
    readonly property var rowsNow: shown ? build(page) : null
    property var rows: []
    property string rowsKey: ""
    onRowsNowChanged: {
        if (rowsNow === null) return
        var k = JSON.stringify(rowsNow)
        if (k === rowsKey) return
        var same = rowsPage === page, y = lv.contentY
        rowsKey = k; rowsPage = page; rows = rowsNow
        if (same) lv.contentY = Math.max(0, Math.min(y, lv.contentHeight - lv.height))
    }
    property string rowsPage: ""
    Timer {                                     // Apps page: follows the app window's helper while it starts
        interval: 1500; repeat: true; running: sm.shown && sm.page === "apps"
        onTriggered: Apps.updateInline()
    }

    // ---------------------------------------------------------------- the dark behind
    Behavior on dragOff { enabled: !drawer.active; NumberAnimation { duration: panel.ms; easing.type: Easing.OutCubic } }
    property real dragOff: 0                    // how far a finger has pulled the menu away
    readonly property real away: Math.min(1, dragOff / Math.max(1, sheet ? ph : pw))
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: sm.shown ? ML.num(sm.cl, "mn_dim", 0.35, 0, 0.8) * (1 - sm.away) : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: !drawer.active && !Config.reduceMotion; NumberAnimation { duration: 220 } }
        MouseArea { anchors.fill: parent; enabled: sm.shown; onClicked: sm.close() }
    }

    // ---------------------------------------------------------------- the drawer
    Rectangle {
        id: panel
        readonly property int ms: Config.reduceMotion ? 0 : 260
        width: sm.pw; height: sm.ph
        // only opening and closing move it: a screen that changes size must not send a closed menu sliding across it
        property real shut: sm.shown ? 0 : 1
        readonly property real off: sm.dragOff + shut * ((sm.sheet ? height : width) + 4)
        x: sm.sheet ? 0 : sm.onRight ? sm.width - width + off : -off
        y: sm.sheet ? sm.height - height + off : 0
        visible: sm.sheet ? y < sm.height : (x < sm.width && x > -width)
        color: Qt.rgba(sm.cBg.r, sm.cBg.g, sm.cBg.b, ML.num(sm.cl, "mn_op", 1, 0.4, 1))       // solid: gauges and app names showed through the words
        Behavior on shut { NumberAnimation { duration: panel.ms; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }       // taps on the menu stay in it

        // pull it back the way it came: past a third, or a quick flick, closes it
        DragHandler {
            id: drawer
            target: null
            readonly property bool acrossGlass: sm.sheet === (sm.sceneTurn !== 0)
            xAxis.enabled: acrossGlass; yAxis.enabled: !acrossGlass
            readonly property var by: sm.mine(activeTranslation)
            readonly property var vel: sm.mine(centroid.velocity)
            readonly property real pull: sm.sheet ? by.y : (sm.onRight ? by.x : -by.x)
            readonly property real speed: sm.sheet ? vel.y : (sm.onRight ? vel.x : -vel.x)
            property real lastSpeed: 0
            onPullChanged: if (active) { sm.dragOff = Math.max(0, pull); lastSpeed = speed }
            onActiveChanged: if (!active) {
                var gone = sm.dragOff > (sm.sheet ? sm.ph : sm.pw) * 0.33 || (sm.dragOff > sm.u * 0.06 && lastSpeed > sm.u * 1.2)
                if (gone) sm.close()
                sm.dragOff = 0; lastSpeed = 0
            }
        }

        Rectangle { visible: !sm.sheet; x: sm.onRight ? 0 : parent.width - width; width: 2; height: parent.height; color: sm.cAccent }
        Rectangle { visible: sm.sheet; width: parent.width; height: 2; color: sm.cAccent }
        Rectangle {                              // the handle
            color: sm.cDim; opacity: 0.6; radius: 3; z: 2
            width: sm.sheet ? sm.u * 0.1 : 4; height: sm.sheet ? 4 : sm.u * 0.1
            x: sm.sheet ? (parent.width - width) / 2 : (sm.onRight ? 7 : parent.width - width - 7)
            y: sm.sheet ? 7 : (parent.height - height) / 2
        }

        Item {
            id: head_
            y: sm.sheet ? 0 : sm.cutOut
            width: parent.width; height: Math.max(48, sm.u * 0.11)
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: sm.cAccent; opacity: 0.7 }
            Item {
                id: backBtn
                width: sm.stack.length > 1 ? Math.max(48, sm.u * 0.1) : sm.u * 0.028; height: parent.height
                Accessible.ignored: sm.stack.length < 2; Accessible.role: Accessible.Button; Accessible.name: "Back"; Accessible.onPressAction: sm.back()
                MenuIcon { pack: sm.pack; visible: sm.stack.length > 1; anchors.centerIn: parent; width: sm.u * 0.044; height: width; name: "back"; color: sm.cAccent; lineW: 2.4 }
                MouseArea { anchors.fill: parent; enabled: sm.stack.length > 1; onClicked: sm.back() }
            }
            Text {
                font.family: sm.fam
                x: backBtn.width; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - tools.width - sm.u * 0.02; elide: Text.ElideRight
                font.pixelSize: Math.max(15, sm.u * 0.044); font.bold: true; color: sm.cAccent
                text: sm.page === "find" && sm.query !== "" ? sm.query : sm.title()
            }
            Row {
                id: tools
                anchors.right: parent.right; height: parent.height
                Repeater {
                    model: sm.page === "find" ? ["close"] : ["search", "close"]
                    Item {
                        required property string modelData
                        width: Math.max(48, sm.u * 0.1); height: tools.height
                        Accessible.role: Accessible.Button; Accessible.name: modelData === "search" ? "Find a setting" : "Close the menu"
                        Accessible.onPressAction: modelData === "search" ? sm.go("find") : sm.close()
                        MenuIcon { pack: sm.pack; anchors.centerIn: parent; width: sm.u * 0.042; height: width; name: modelData; color: sm.cText; lineW: 2.2 }
                        MouseArea { anchors.fill: parent; onClicked: modelData === "search" ? sm.go("find") : sm.close() }
                    }
                }
            }
        }

        ListView {
            id: lv
            y: head_.y + head_.height
            width: parent.width; height: parent.height - y - (keys.visible ? keys.height : 0) - (foot.visible ? foot.height : 0)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sm.rows
            delegate: MenuRow { required property var modelData; menu: sm; d: modelData }
            Rectangle {                          // where you are in a long list
                visible: lv.contentHeight > lv.height + 1
                anchors.right: parent.right; anchors.rightMargin: 3
                width: 3; radius: 2; color: sm.cAccent; opacity: 0.7
                height: Math.max(sm.u * 0.05, lv.height * lv.height / Math.max(1, lv.contentHeight))
                y: (lv.height - height) * Math.max(0, Math.min(1, lv.contentY / Math.max(1, lv.contentHeight - lv.height)))
            }
        }
        // the foot: how the car is connected, and how many gauges it copes with, so a theme that suits it can be picked
        // (Settings turns either off). The Studio has the bar; here it is only words.
        Rectangle {
            id: foot
            readonly property bool obd: Vehicle.source === "obd"
            readonly property bool live: !sm.preview && (obd ? typeof Obd !== "undefined" && Obd.connected : !Vehicle.canStale && !sm.onAndroid)
            readonly property bool overCar: obd && live && Obd.load > 100
            readonly property bool over: overCar || Load.screen > 100
            visible: !sm.preview && sm.page !== "find" && (Config.menuConnection || Config.menuLoad && live)
            anchors.bottom: parent.bottom; width: parent.width
            height: footCol.height + sm.u * 0.036
            color: Qt.darker(sm.cBg, 1.15)
            Accessible.role: Accessible.StaticText
            Accessible.name: (footType.visible ? footType.text + ". " : "") + (footInfo.visible ? footInfo.text : "")
            Rectangle { width: parent.width; height: 1; color: sm.cLine }
            Column {
                id: footCol
                x: sm.u * 0.028; y: sm.u * 0.018; width: parent.width - 2 * x; spacing: sm.u * 0.006
                Text { font.family: sm.fam; id: footType; visible: Config.menuConnection; width: parent.width; elide: Text.ElideRight; color: sm.cText
                       font.pixelSize: Math.max(13, sm.u * 0.03); text: !foot.live ? (foot.obd ? "OBD, not connected" : "CAN bus, not connected") : !foot.obd ? "CAN bus connected" : Obd.kind === "" ? "OBD connected. Timing your car…" : "OBD connected. Your car: " + Speeds.NAMES[Obd.kind] }
                Text {
                    font.family: sm.fam
                    id: footInfo
                    readonly property string best: Speeds.limitText(foot.obd ? Obd.kind : "can")
                    readonly property bool known: !foot.obd || Obd.kind !== ""
                    visible: Config.menuLoad && known && foot.live
                    width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Math.max(12, sm.u * 0.026)
                    color: foot.over ? Theme.warning : sm.cDim
                    text: !foot.over ? "Best with up to " + best + "."
                          : foot.overCar ? "This theme is over the limit: gauges may respond slower. This car is best with up to " + best + "."
                          : "This theme is a lot for this device to draw. It is best with up to " + Speeds.limitText("can") + ", and fewer moving effects."
                }
            }
        }
        Binding { target: Load; property: "hold"; value: sm.shown && !sm.preview; when: !sm.preview }
        NumberAnimation { id: slideAnim; target: lv; property: "x"; to: 0; duration: 200; easing.type: Easing.OutCubic }
    }

    // ---------------------------------------------------------------- the find page's keyboard
    // Keys the size of a phone keyboard's: at least 44 high. In a side panel too narrow for ten of them the keyboard
    // takes the whole width of the screen; on a low screen the numbers share the top row (123 / abc).
    Rectangle {
        id: keys
        visible: sm.page === "find" && panel.visible
        readonly property bool wide: !sm.sheet && sm.pw < 520 && sm.width > sm.pw * 1.1
        readonly property bool low: sm.height < 430
        property bool nums: false
        readonly property real g: Math.max(4, Math.min(10, width * 0.01))
        readonly property real kw: (width - 11 * g) / 10
        readonly property real kh: Math.max(44, Math.min(72, sm.height * 0.085, kw * 1.5))
        readonly property var lines: (low ? [nums ? "1234567890" : "qwertyuiop"] : ["1234567890", "qwertyuiop"]).concat(["asdfghjkl", low ? "#zxcvbnm<" : "zxcvbnm<", " "])
        x: wide ? 0 : panel.x
        y: sm.height - height + (sm.sheet ? sm.dragOff : 0)
        width: wide ? sm.width : panel.width
        height: lines.length * (kh + g) + g
        color: Qt.darker(sm.cBg, 1.15)
        MouseArea { anchors.fill: parent }       // a tap between two keys does nothing
        Column {
            y: keys.g; spacing: keys.g
            Repeater {
                model: keys.lines
                Row {
                    required property string modelData
                    spacing: keys.g
                    x: (keys.width - width) / 2
                    Repeater {
                        model: modelData.split("")
                        Rectangle {
                            id: key
                            required property string modelData
                            readonly property string word: modelData === " " ? "Space" : modelData === "<" ? "Delete" : modelData === "#" ? (keys.nums ? "abc" : "123") : ""
                            width: modelData === " " ? keys.kw * 6 + keys.g * 5 : word !== "" ? keys.kw * 1.5 + keys.g * 0.5 : keys.kw
                            height: keys.kh; radius: 6
                            color: keyTap.pressed ? sm.cAccent : sm.cBtn
                            Accessible.role: Accessible.Button; Accessible.name: word !== "" ? word : modelData; Accessible.onPressAction: press()
                            function press() {
                                if (modelData === "#") keys.nums = !keys.nums
                                else if (modelData === "<") sm.query = sm.query.slice(0, -1)
                                else if (sm.query.length < 24) sm.query += modelData
                            }
                            Text { font.family: sm.fam; anchors.centerIn: parent; width: parent.width - 4; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 9
                                   font.pixelSize: key.word !== "" ? Math.min(18, keys.kh * 0.32) : keys.kh * 0.42; color: keyTap.pressed ? sm.cOn : sm.cText
                                   text: key.word !== "" ? key.word : key.modelData.toUpperCase() }
                            MouseArea { id: keyTap; anchors.fill: parent; anchors.margins: -keys.g / 2; onClicked: key.press() }
                        }
                    }
                }
            }
        }
    }
    function slide(dir) { lv.contentY = 0; if (Config.reduceMotion) return; lv.x = dir * sm.u * 0.07; slideAnim.restart() }

    Toaster {
        id: toaster
        z: 5
        u: sm.u
        // in free space beside the menu, clear of the corner button
        readonly property real lo: sm.shown && !sm.sheet && !sm.onRight ? sm.pw : sm.u * 0.12
        readonly property real hi: sm.shown && !sm.sheet && sm.onRight ? sm.width - sm.pw : sm.width - sm.u * 0.12
        x: lo + sm.u * 0.02; width: hi - lo - sm.u * 0.04
        y: sm.u * 0.04 + sm.cutOut
        sceneTurn: sm.sceneTurn
    }
}
