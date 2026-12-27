// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import FDC2
import "ItemModel.js" as M
import "TiltFit.js" as TiltFit
import "qrc:/FDC2/Tilt.js" as Tilt
import "qrc:/FDC2/Speeds.js" as Speeds
import "CarList.js" as CL
import "UiStyle.js" as S
import "HelpText.js" as H

// FDC2 Studio. S1: canvas, screens and files. S2: layout and items. S3: Test Drive tab and standards checks.
// A desktop design tool (not the car's iDrive menus):
//   left   PARTS: gallery of everything that can be placed, with live previews, categories, search and the
//          ready-made gauge designs (PartsPanel.qml). FILE: Library, screen, car, details, save, export.
//   middle the canvas: the real head-unit screen (HeadUnitScreen.qml) at the chosen screen profile's resolution,
//          scaled to fit or drawn at real size. Over it: select, move and resize items with snap and guides, the
//          zones, and dropping parts from the gallery. Under it: the layers list.
//   right  settings for the selected item, or for the whole theme when nothing is selected (Inspector.qml).
Window {
    id: win
    visible: true
    width: Math.min(1680, Screen.width * 0.92)
    height: Math.min(980, Screen.height * 0.9)
    minimumWidth: 1040; minimumHeight: 600
    title: "FDC2 Studio" + (Studio.hasDoc ? " - " + Studio.docName + (Studio.dirty ? " *" : "") : "")
    color: S.bg

    // ---- look ----
    // desktop look (UiStyle.js), not the car's iDrive menus
    readonly property color cBg: S.bg
    readonly property color cPanel: S.panel
    readonly property color cRow: S.row
    readonly property color cRowHi: S.hover
    readonly property color cLine: S.line
    readonly property color cText: S.text
    readonly property color cDim: S.dim
    readonly property color cAccent: S.accent
    readonly property color cWarn: S.warn
    // S3e: the car the open theme is made for gives the gauges their normal ranges (File > Car)
    // S3e: the car can be picked before a theme is started: with no theme open, it is the car new themes start with
    property string nextCar: "e85-25i"
    // what a new theme is built for, then the open theme's own; and how near its limit it is (LimitBar)
    property var nextFor: ({ src: "all", year: 0, speed: "" })
    readonly property var carNow: { var l = Vehicles.list; return Vehicles.get(carId) }
    readonly property var madeFor: Studio.madeFor
    readonly property string obdKind: CL.obdFor(madeFor.speed ? Object.assign({}, carNow, { obd: madeFor.speed }) : carNow, madeFor.year).speed
    readonly property var themeLoad: Speeds.load(shapes, Vehicle, madeFor.src, obdKind, function (o) { return CodeWidgets.info((o.cluster || {}).wid || "").reads || [] })
    readonly property string carId: Studio.hasDoc ? Studio.vehicleId : nextCar
    function useCar(id) { if (Studio.hasDoc) Studio.setVehicle(id); nextCar = id }
    Binding { target: Vehicles; property: "current"; value: win.carId }
    Connections { target: Vehicles; function onChanged() { M.setCar(Vehicles.ranges) } }
    Component.onCompleted: M.setCar(Vehicles.ranges)
    readonly property string carName: { var l = Vehicles.list
                                        for (var i = 0; i < l.length; ++i) if (l[i].id === win.carId) return l[i].name
                                        return Studio.vehicleName }

    property bool realSize: false
    // S2: side panels can be dragged wider or narrower at their inner edge, and folded to a thin strip
    property real leftW: 330
    property real rightW: 360
    property bool leftOpen: true
    property bool rightOpen: true
    readonly property real stripW: 22
    readonly property real leftEdge: leftOpen ? leftW : stripW
    readonly property real rightEdge: !Studio.hasDoc ? 0 : (rightOpen ? rightW : stripW)     // hidden until a theme is open
    property string tab: "file"             // parts | file | help (starts on FILE; Parts appears once a theme is open)
    property bool snapOn: true              // S2: snap to screen edges, centre lines and other items (hold Alt to place freely)
    property bool zonesOn: false            // S2: show the layout zones on the canvas
    property string selId: ""               // S2: item selected on the canvas (the one the settings panel shows)
    // S3k: Shift+click adds or takes away items, so several move and resize together. selIds holds every selected
    // item (selId among them); a plain click or any other way of selecting starts the set again.
    property var selIds: []
    property bool selKeep: false
    onSelIdChanged: { if (!selKeep) selIds = selId === "" ? [] : [selId] }
    readonly property bool multiSel: selIds.length > 1
    function toggleSel(id) {
        var a = selIds.slice(), i = a.indexOf(id)
        if (i >= 0) a.splice(i, 1); else a.push(id)
        if (a.length === 0 && selId !== "" && i < 0) a = [selId]
        selKeep = true
        selIds = a
        selId = a.length ? (i >= 0 ? (a.indexOf(selId) >= 0 ? selId : a[a.length - 1]) : id) : ""
        selKeep = false
    }
    property bool modelsOpen: false         // the Model editor has the whole window (ModelEditor.qml)
    function openModels(kind, id) { modelsOpen = true; if (kind && modelsPage.item) { modelsPage.item.kind = kind; modelsPage.item.openIt(id) } }
    property bool testDrive: false          // S3: the Test Drive tab is showing instead of the editor
    // (reading Layouts.freeWidgets makes this follow every Layouts change; currentShapes() alone would not)
    readonly property var shapes: Studio.hasDoc && Layouts.activeKey === Studio.canvasKey && Layouts.freeWidgets !== null ? Layouts.currentShapes() : []
    function shapeById(id) { for (var i = 0; i < shapes.length; ++i) if (shapes[i].id === id) return shapes[i]; return null }
    // HELP > Show me: light up the real tool for a few seconds
    function showMe(where) {
        var t = null, w2 = null
        switch (where) {
        case "top.screen": t = screenBtn; break
        case "top.car": t = carBtn; break
        case "top.mode": t = modeSeg; break
        case "top.view": t = daySeg; break
        case "top.fit": t = fitSeg; break
        case "top.snap": t = snapBtn; break
        case "top.zones": t = zonesBtn; break
        case "top.history": t = undoBtn; break
        case "top.save": t = saveBtn; break
        case "top.help": t = helpBtn; break
        case "top.testdrive": t = editSeg; break
        case "top.preview": t = previewBtn; break
        case "right.tester": t = inspector; break
        case "top.test": t = editSeg; break
        case "td.toolbar": case "td.view": case "td.drives": case "td.controls": case "td.checks":
            if (!Studio.hasDoc) { flash.note = "Open a theme first, then press Test Drive"; t = canvasArea; break }
            win.openTestDrive(false)
            t = testDriveTab.showMe(where); break
        case "left.parts": case "left.file": case "left.help": case "left.edge":
            leftOpen = true
            if (where === "left.parts" && Studio.hasDoc) tab = "parts"
            else if (where === "left.file") tab = "file"
            t = panel; break
        case "canvas": t = canvasArea; break
        case "layers": t = layers; break
        case "right": case "right.tabs": case "right.tools": case "right.edge":
            if (!Studio.hasDoc) { flash.note = "The settings panel opens once a theme is open"; t = canvasArea; break }
            rightOpen = true; t = inspector; break
        }
        if (t === null) return
        flash.target = t
        flash.restartFlash()
    }
    // S3: the Test Drive tab. play = start the Test sweep (the Test button next to Save)
    function openTestDrive(play) {
        if (!Studio.hasDoc) return
        testDrive = true
        Drive.active = true
        var start = function () { if (play) { Drive.load("test"); Drive.play() } }
        // the checks borrow the simulator for two seconds (day, then night), so a drive starts after them
        if (!Checks.fresh && !checkRunner.busy) checkRunner.run(start)
        else start()
    }
    function closeTestDrive(itemId) {
        testDrive = false
        Drive.reset(); Drive.mockCarPlay(false)          // the car stands still again, no lamp or app left on in the editor
        if (itemId !== "") selId = itemId
    }
    // S3: export only after the standards checks have run on the theme as it is now
    function doExport(path, into) {
        if (!Studio.hasDoc || path === "") return
        checkRunner.run(function () { Studio.exportTo(path, into === true) })
    }

    // select an item (its settings open on the right)
    function editItem(id) {
        if (!Studio.hasDoc || id === "" || id === "viewport") return
        selId = id
    }
    // add a part from the gallery; cx, cy = where its centre goes (stage fractions), or -1 for its usual place
    function addItem(p, cx, cy) {
        if (!Studio.hasDoc) return
        if (p.type === "saved") {                           // a saved widget: its own items, all selected
            var ids = Studio.insertWidget(p.file, cx, cy)
            if (ids.length > 0) Qt.callLater(function () { win.selId = ids[ids.length - 1]; if (ids.length > 1) win.selIds = ids })
            return
        }
        var n = M.newItemProps(p), r = M.defaultRect(n.style === "shift" ? "line" : p.type, win.pxW / win.pxH, p.id)     // S3k: the shift light strip starts as a thin strip
        if (p.type === "picture" && p.file) {               // S3g: the picture goes into the theme first
            var pic = Studio.useAsset("picture", p.file, "")
            if (pic === "") return
            n.cluster = { pic: pic }
        }
        if (cx >= 0) {
            r.x = Math.max(0, Math.min(1 - r.w, cx - r.w / 2))
            r.y = Math.max(0, Math.min(1 - r.h, cy - r.h / 2))
        } else r = M.freeSpot(r, win.shapes)
        Layouts.setSnap(false)
        var id = Layouts.placeWidget(n.type, r.x, r.y, r.w, r.h, n.shape, n.bare, n.style, n.clip, n.fade)
        if (id !== "" && Object.keys(n.cluster).length > 0) Layouts.updateWidget(id, { cluster: n.cluster })
        if (id !== "" && n.fx) Layouts.updateWidget(id, { fx: n.fx })
        if (id !== "" && n.txt) Layouts.updateWidget(id, { txt: n.txt })          // S3k
        if (id !== "" && n.lim) Layouts.updateWidget(id, { lim: n.lim })
        Layouts.setSnap(true)
        if (id !== "" && n.type === "scene") for (var back = 0; back < win.shapes.length + 1; ++back) Layouts.moveLayer(id, -1)             // a scene goes behind what is already there
        if (id !== "") selId = id
    }
    // a ready-made design: onto the selected gauge, or as a new RPM gauge
    function applyDesign(key) {
        if (!Studio.hasDoc) return
        var d = Theme.clusterDesign(key), parts = d.parts || ({}), o = shapeById(selId)
        var props = { style: M.styleForDesign(parts), cluster: parts, palette: d.colours || "", cols: ({}) }
        if (o !== null && M.isGauge(o.type)) { Layouts.updateWidget(o.id, props); return }
        addItem({ type: "rpm" }, -1, -1)
        if (selId !== "") Layouts.updateWidget(selId, props)
    }
    readonly property var prof: Studio.shownProfile         // S3: the previewed Library theme's screen while one is shown
    readonly property int pxW: prof.width_px || 3840
    readonly property int pxH: prof.height_px || 1100

    // ---- keyboard ----
    Shortcut { sequences: [StandardKey.Undo]; enabled: !win.modelsOpen; onActivated: Studio.undo() }
    Shortcut { sequences: [StandardKey.Redo]; enabled: !win.modelsOpen; onActivated: Studio.redo() }
    Shortcut { sequence: "Ctrl+Y"; enabled: !win.modelsOpen; onActivated: Studio.redo() }
    // S3e: Esc first cancels an R rotation, otherwise closes the selected item
    Shortcut { sequence: "Esc"; enabled: !win.modelsOpen; onActivated: { if (screenMenu.visible) screenMenu.visible = false; else if (overlay.rotKeyOn()) overlay.cancelRotKey(); else if (inspector.pathOnScreen) pathLayer.stepBack(); else if (inspector.ptsOnScreen) inspector.ptsOnScreen = false; else if (inspector.tiltOnScreen) inspector.tiltOnScreen = false; else if (inspector.partsOnScreen) inspector.partsOnScreen = false; else win.selId = "" } }
    // S3e: item keys (Help > Keyboard). They stay off while a text box has the cursor, so typing is never taken.
    readonly property bool typing: activeFocusItem !== null && activeFocusItem !== undefined && ("cursorPosition" in activeFocusItem)
    readonly property bool mine: Studio.hasDoc && Studio.previewPath === ""      // the open theme is the one on show (not a Library preview)
    readonly property bool itemKeys: !win.modelsOpen && Studio.hasDoc && Studio.previewPath === "" && !win.testDrive && !win.typing
    Shortcut { sequences: ["Delete", "Backspace"]; enabled: win.itemKeys && win.selId !== "" && !inspector.pathOnScreen; onActivated: inspector.removeItem() }
    Shortcut { sequences: [StandardKey.Copy]; enabled: win.itemKeys && win.selId !== ""; onActivated: inspector.copyItem() }
    Shortcut { sequences: [StandardKey.Paste]; enabled: win.itemKeys && inspector.itemClip !== null; onActivated: { var nid = inspector.pasteItem(); if (nid !== "") win.selId = nid } }
    Shortcut { sequences: ["Ctrl+D"]; enabled: win.itemKeys && win.selId !== ""; onActivated: { var nid = inspector.duplicateItem(); if (nid !== "") win.selId = nid } }
    Shortcut { sequence: "F"; enabled: win.itemKeys && win.selId !== ""; onActivated: inspector.flipItem(false) }
    Shortcut { sequence: "Shift+F"; enabled: win.itemKeys && win.selId !== ""; onActivated: inspector.flipItem(true) }
    Shortcut { sequence: "R"; enabled: win.itemKeys && win.selId !== "" && overlay.drag === null && !inspector.ptsOnScreen && !inspector.tiltOnScreen && !inspector.partsOnScreen && !inspector.pathOnScreen; onActivated: overlay.startRotKey() }
    Shortcut { sequences: [StandardKey.Save]; enabled: !win.modelsOpen; onActivated: win.doSave("") }

    // Save at once, then add a Library preview grabbed from the canvas (if the grab works on this PC).
    // asName = "" saves in place (a new theme uses its own name).
    function doSave(asName) {
        if (!Studio.hasDoc) return
        if (asName === "" && Studio.docPath === "") { panel.go("saveas"); return }     // a new theme is named when it is first saved
        var ok = asName === "" ? Studio.save("") : Studio.saveAs(asName, "")
        if (!ok) return
        var tmp = Studio.previewTempFile()
        var h = Math.round(1280 * pxH / pxW)
        canvasScreen.grabToImage(function(result) {
            if (result.saveToFile(tmp)) Studio.attachPreview(tmp)
        }, Qt.size(1280, Math.max(1, h)))
    }

    // ================================================================= top bar
    Rectangle {
        id: topBar
        x: 0; y: 0; width: parent.width; height: 48
        color: cPanel
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: cLine }

        // plugin trial: the name and the theme name only use the room the buttons leave, so they never sit under them
        Text {
            id: appName
            x: 20; anchors.verticalCenter: parent.verticalCenter
            visible: barRow.x > x + implicitWidth + S.sp4
            text: "FDC2 Studio"; color: cText; font.pixelSize: S.fs; font.bold: true
        }
        Text {
            x: appName.visible ? appName.x + appName.implicitWidth + S.sp6 : 20
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(300, barRow.x - x - S.sp4); visible: width > 60; elide: Text.ElideRight
            text: Studio.hasDoc ? Studio.docName + (Studio.dirty ? "  (unsaved)" : "") : "No theme open"
            color: Studio.dirty ? cWarn : cDim; font.pixelSize: S.fs
        }
        Row {
            id: barRow
            anchors.right: parent.right; anchors.rightMargin: S.sp4; anchors.verticalCenter: parent.verticalCenter
            spacing: tight > 0 ? S.sp1 + 2 : S.sp2
            // on a narrower window: shorter names, then no dividers, then no car, then no screen (the File tab has both)
            readonly property int tight: win.width >= 1560 ? 0 : win.width >= 1400 ? 1 : win.width >= 1310 ? 2 : win.width >= 1190 ? 3 : 4
            // grouped left to right: editor or test drive | what the theme is for | how the canvas shows it | canvas tools | history and saving
            UiSegment {
                id: editSeg
                options: [{ k: "edit", n: "Edit" }, { k: "test", n: "Test Drive" }]
                current: win.testDrive ? "test" : "edit"
                enabled: win.mine
                tip: H.tip("testdrive")
                onPicked: (k) => { if (k === "test") win.openTestDrive(false); else win.closeTestDrive("") }
            }
            Sep {}
            BarButton { id: screenBtn; visible: barRow.tight < 4; label: (barRow.tight > 0 ? "" : "Screen: ") + (prof.name || "-") + "  ▾"; maxW: barRow.tight > 0 ? 130 : 220; active: screenMenu.visible; tip: H.tip("screen")
                        onClicked: screenMenu.openUnder(screenBtn) }
            BarButton { id: carBtn; visible: barRow.tight < 3; label: (barRow.tight > 0 ? "" : "Car: ") + win.carName; maxW: barRow.tight > 0 ? 110 : 170; tip: H.tip("car"); onClicked: panel.go("car") }
            UiSegment {
                id: modeSeg
                options: [{ k: "head_unit", n: "Head unit" }, { k: "cluster", n: "Cluster" }]
                current: Studio.hasDoc ? Studio.themeMode : ""
                enabled: win.mine
                warnKey: Studio.hasDoc && Studio.themeMode === "cluster" && Studio.clusterMissing.length > 0 ? "cluster" : ""
                tip: H.tip("mode")
                onPicked: (k) => Studio.setThemeMode(k)
            }
            Sep {}
            UiSegment {
                id: daySeg
                options: [{ k: "day", n: "Day" }, { k: "night", n: "Night" }]
                current: Studio.nightView ? "night" : "day"
                enabled: win.mine && !win.testDrive
                tip: H.tip("daynight")
                onPicked: (k) => Studio.setNightView(k === "night")
            }
            UiSegment {
                id: fitSeg
                options: [{ k: "fit", n: "Fit" }, { k: "real", n: "Real size" }]
                current: win.realSize ? "real" : "fit"
                enabled: !win.testDrive
                tip: H.tip("fit")
                onPicked: (k) => { win.realSize = k === "real"; canvasArea.zoom = 1; canvasFlick.contentX = 0; canvasFlick.contentY = 0 }   // S3k: also undoes the zoom
            }
            Sep {}
            BarButton { id: previewBtn; label: "▶ Preview"; enabled: Studio.hasDoc; tip: H.tip("fullpreview"); onClicked: fullPreview.show() }
            Sep {}
            BarButton { id: snapBtn; label: "Snap"; enabled: !win.testDrive; active: win.snapOn; tip: H.tip("snap"); onClicked: win.snapOn = !win.snapOn }
            BarButton { id: zonesBtn; label: "Zones"; enabled: !win.testDrive; active: win.zonesOn; tip: H.tip("zones"); onClicked: win.zonesOn = !win.zonesOn }
            Sep {}
            BarButton { id: undoBtn; label: "Undo"; enabled: win.mine && Studio.canUndo; tip: H.tip("undo"); onClicked: Studio.undo() }
            BarButton { label: "Redo"; enabled: win.mine && Studio.canRedo; tip: H.tip("undo"); onClicked: Studio.redo() }
            BarButton { id: saveBtn; label: "Save"; enabled: win.mine; active: Studio.dirty; tip: H.tip("save"); onClicked: win.doSave("") }
            BarButton { id: helpBtn; label: "?"; tip: H.tip("help"); onClicked: win.tab = "help" }
        }
    }

    // ================================================================= side panel
    Rectangle {
        id: panel
        x: 0; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        width: win.leftOpen ? win.leftW : 0
        visible: win.leftOpen
        color: cPanel
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: cLine }

        property var stack: ["root"]
        readonly property string page: stack[stack.length - 1]
        property string armed: ""               // a row waiting for its second tap
        property var libSel: null               // S2: the Library theme whose page is open
        function go(p) {
            armed = ""; Studio.refresh(); win.tab = "file"
            if (p === "saveas") saName.text = Studio.docPath === "" ? "" : Studio.docName
            stack = stack.concat([p])
        }
        function back() { armed = ""; if (page === "libitem" || page === "library") Studio.endFilePreview(); if (stack.length > 1) stack = stack.slice(0, stack.length - 1) }
        function home() { armed = ""; Studio.endFilePreview(); stack = ["root"] }
        // S3e: a car being made or changed (File > Car > Add a car / Change)
        property var carDraft: null
        property string pickB: ""                 // S3e: the pick list: brand, model, engine ("" = not chosen yet)
        property string pickM: ""
        property string pickE: ""
        property bool carForNew: false            // Add a car was opened from New theme
        property bool picked: false               // the boxes were filled from the list (shows the check note)
        readonly property var carRows: [
            { k: "rpm", n: "RPM", u: "rpm", f: ["min", "max", "danger"] },
            { k: "speed_mph", n: "Speed in mph", u: "mph", f: ["min", "max"] },
            { k: "speed_kmh", n: "Speed in km/h", u: "km/h", f: ["min", "max"] },
            { k: "coolant", n: "Coolant", u: "°C", f: ["min", "max", "danger"] },
            { k: "oil", n: "Oil", u: "°C", f: ["min", "max", "danger"] },
            { k: "fuel", n: "Fuel", u: "%", f: ["min", "max", "low"] },
            { k: "volt", n: "Battery", u: "V", f: ["min", "max", "low"] },
            { k: "throttle", n: "Throttle", u: "%", f: ["min", "max"] } ]
        readonly property var carFieldNames: ({ min: "Starts at", max: "Ends at", danger: "Danger", low: "Low" })
        function editCar(v, asNew) {             // v: a car from Vehicles.list; asNew: start a new car from it
            var d = JSON.parse(JSON.stringify(v))
            panel.carDraft = { id: asNew ? "" : d.id, base: d.id || "", name: asNew ? "" : d.name, engine: asNew ? "" : (d.engine || ""),
                               redline_rpm: d.redline_rpm || 6500, gauges: d.gauges || {} }
            panel.pickB = ""; panel.pickM = ""; panel.pickE = ""; panel.picked = false; panel.carForNew = false
            if (!asNew) { panel.carDraft.gear_ratios = d.gear_ratios || ""; panel.carDraft.final_drive = d.final_drive || 0; panel.carDraft.tyre = d.tyre || ""; panel.carDraft.tank_l = d.tank_l || 0; panel.carDraft.brand = d.brand || ""; panel.carDraft.model = d.model || ""; panel.carDraft.year = d.year || 0; panel.carDraft.obd = d.obd || ""; panel.carDraft.fuel = d.fuel || "" }
            Vehicles.reload()
            go("editcar")
        }
        function setCarG(k, f, txt) {
            var d = JSON.parse(JSON.stringify(panel.carDraft))
            if (!d.gauges[k]) d.gauges[k] = {}
            if (txt === "") { if (f === "danger" || f === "low") d.gauges[k][f] = -1; else delete d.gauges[k][f] }   // empty danger / warning = none
            else d.gauges[k][f] = Number(txt)
            panel.carDraft = d
        }
        function setCar1(k, v) { var d = JSON.parse(JSON.stringify(panel.carDraft)); d[k] = v; panel.carDraft = d }
        readonly property var titles: ({ root: "Theme", library: "Library", old: "Old themes", screen: "Screen",
                                         newprofile: "New screen profile", car: "Car", madefor: "Built for", editcar: "Car details", details: "Theme details", folder: "Themes and parts folder",
                                         saveas: "Save", usb: "Export", libitem: "Theme file", newtheme: "New theme", about: "About and licences", licence: panel.licName })
        property string licName: ""                 // the licence being read
        property string licFile: ""
        property string licWeb: ""
        // opening something else while there are unsaved changes needs a second tap
        function guarded(key, action) {
            if (!Studio.dirty || armed === key) { armed = ""; action(); return }
            armed = key
        }

        // S2: tabs - Parts (the gallery), File (Library, screen, car, save, export) and Help.
        // plugin trial: the kit's UiTabs, so these match every other tab row and carry their tips
        UiTabs {
            id: tabRow
            width: parent.width - 1 - 30
            tabs: Studio.hasDoc ? [ { k: "file", n: "File", tip: H.tip("files") }, { k: "parts", n: "Parts", tip: H.tip("parts") }, { k: "help", n: "Help", tip: H.tip("help") } ]
                                : [ { k: "file", n: "File", tip: H.tip("files") }, { k: "help", n: "Help", tip: H.tip("help") } ]
            current: win.tab
            onPicked: (k) => win.tab = k
        }
        Rectangle {                                 // fold the left panel away
            x: tabRow.width; width: 30; height: tabRow.height
            color: lfm.containsMouse ? cRowHi : cPanel
            Text { anchors.centerIn: parent; text: "\u00AB"; color: cDim; font.pixelSize: S.fsLarge }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: cLine }
            MouseArea { id: lfm; anchors.fill: parent; hoverEnabled: true; onClicked: win.leftOpen = false }
            UiKey { name: "Fold the panel away"; onPress: win.leftOpen = false }
            UiTip { text: H.tip("panels"); hovered: lfm.containsMouse }
        }

        // header: Back always in the same place
        Rectangle {
            id: head
            visible: win.tab === "file"
            y: tabRow.height
            width: parent.width - 1; height: 48; color: cPanel
            BarButton {
                id: backBtn
                visible: panel.stack.length > 1
                x: S.sp2; anchors.verticalCenter: parent.verticalCenter
                label: "‹  Back"; tip: H.tip("back")
                onClicked: panel.back()
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: panel.stack.length > 1 ? 92 : 14
                anchors.verticalCenter: parent.verticalCenter
                text: panel.titles[panel.page] || ""; color: cText; font.pixelSize: S.fsLarge; width: panel.width - 100; elide: Text.ElideRight; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14; font.bold: true
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: cLine }
        }

        Flickable {
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: list; natural: pageCol.height + 20 }
            id: list
            visible: win.tab === "file"
            anchors.top: head.bottom; anchors.bottom: parent.bottom
            width: parent.width - 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: pageCol
                width: parent.width; topPadding: S.sp2
                spacing: 2

                // ---------------- root
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "root"
                    MenuRow { tip: H.tip("newtheme"); label: "New theme"; hint: "Choose the screen, the car and the colours"; accent: true; arrow: true; onClicked: panel.go("newtheme") }
                    MenuRow { tip: H.tip("library"); label: "Library"; hint: Studio.library.length + " saved theme" + (Studio.library.length === 1 ? "" : "s"); arrow: true; onClicked: panel.go("library") }
                    MenuRow { tip: H.tip("screen"); label: "Screen"; hint: (prof.name || "-") + ", " + pxW + " x " + pxH; arrow: true; onClicked: panel.go("screen") }
                    MenuRow { tip: H.tip("car"); label: "Car"; hint: win.carName + (Studio.hasDoc ? "" : ", for new themes"); arrow: true; onClicked: panel.go("car") }
                    MenuRow { tip: H.tip("madefor"); label: "Built for"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("madefor")
                              hint: !Studio.hasDoc ? "No theme open" : win.madeFor.src === "obd" ? "OBD" : win.madeFor.src === "can" ? "CAN bus" : "All" }
                    MenuRow { visible: H.modelEditor; tip: H.tip("modeleditor"); label: "Model editor"; hint: "Upload 3D models and make them move"; arrow: true; onClicked: win.openModels() }
                    MenuRow { tip: H.tip("partsfolder"); label: "Themes and parts folder"; hint: Studio.libraryRoot; arrow: true; onClicked: panel.go("folder") }
                    MenuRow { tip: H.tip("details"); label: "Theme details"; hint: Studio.hasDoc ? Studio.docName + (Studio.docAuthor !== "" ? ", " + Studio.docAuthor : "") : "No theme open"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("details") }
                    MenuRow { tip: H.tip("save"); label: "Save"; hint: !Studio.hasDoc ? "No theme open" : (Studio.dirty ? "Unsaved changes" : "Saved"); enabled: Studio.hasDoc; onClicked: win.doSave("") }
                    MenuRow { tip: H.tip("saveas"); label: "Save as"; hint: "Save a copy under a new name"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("saveas") }
                    MenuRow { tip: H.tip("export"); label: "Export"; hint: "To your phone, a USB stick or any folder"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("usb") }
                    MenuRow { tip: H.tip("about"); label: "About and licences"; hint: "What FDC2 is built with"; arrow: true; onClicked: panel.go("about") }
                    MenuRow { tip: H.tip("autosave"); visible: Studio.autosaveTime !== ""; label: "Restore unsaved work"; hint: "Autosaved " + Studio.autosaveTime; accent: true
                              onClicked: panel.guarded("restore", function() { Studio.restoreAutosave() }) }
                    MenuRow { tip: H.tip("autosave"); visible: Studio.autosaveTime !== ""; label: panel.armed === "discard" ? "Tap again to throw it away" : "Throw away unsaved work"; hint: "Deletes the autosave copy"
                              onClicked: { if (panel.armed === "discard") { panel.armed = ""; Studio.discardAutosave() } else panel.armed = "discard" } }
                }

                // ---------------- library
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "library"
                    MenuRow { visible: Studio.canBrowse; tip: H.tip("library"); label: "Add a theme file…"; hint: "Pick one from your PC: it joins the Library"; accent: true
                              onClicked: { var f = Studio.browseTheme(); if (f !== "") Studio.previewFile(f) } }
                    Repeater {
                        model: panel.page === "library" ? Studio.library : []
                        MenuRow { tip: H.tip("library");
                            label: modelData.name
                            hint: modelData.problem !== "" ? modelData.problem
                                  : lit ? "Showing now. Click again to open it, copy it, rename it or delete it"
                                  : modelData.designedFor + "\nSaved " + modelData.modified
                            shot: modelData.shot || ""
                            marked: modelData.file === Studio.docPath
                            warn: modelData.problem !== ""
                            arrow: modelData.file !== Studio.docPath
                            lit: modelData.file !== Studio.docPath && modelData.file === Studio.previewPath
                            // the first click previews it on the canvas; a click on the one showing: its page (Open, Duplicate, Rename, Delete)
                            onClicked: { if (lit || marked) { panel.libSel = modelData; if (panel.page === "library") panel.go("libitem"); return }
                                         panel.libSel = modelData; if (modelData.file !== Studio.docPath) Studio.previewFile(modelData.file); else Studio.endFilePreview() }
                            onDoubleClicked: { panel.libSel = modelData; if (modelData.file !== Studio.docPath) Studio.previewFile(modelData.file); if (panel.page === "library") panel.go("libitem") }
                        }
                    }
                    InfoText { visible: Studio.library.length === 0; text: "No saved themes yet. Start one with New theme (one step back)." }
                }

                // ---------------- S2: one Library theme: open, duplicate, rename, delete
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "libitem" && panel.libSel !== null
                    readonly property var t: panel.libSel || ({ name: "", file: "" })
                    readonly property bool isOpen: t.file === Studio.docPath
                    InfoText { text: parent.t.name + (parent.isOpen ? "  (open now)" : ""); color: win.cText; font.pixelSize: S.fsLarge }
                    MenuRow { tip: H.tip("library");
                        visible: !parent.isOpen
                        label: panel.armed === "open" ? "Tap again to open anyway" : "Open"
                        hint: panel.armed === "open" ? "Your unsaved changes to " + Studio.docName + " are lost" : "Work on it (it is only being shown now)"
                        warn: panel.armed === "open"; accent: true
                        onClicked: { var f = parent.t.file; panel.guarded("open", function() { if (Studio.openFile(f)) panel.home() }) }
                    }
                    MenuRow { tip: H.tip("library"); label: "Duplicate"; hint: "Save a copy in the Library"; onClicked: { if (Studio.duplicateFile(parent.t.file)) panel.back() } }
                    Field { id: renName; label: "Rename to"; text: parent.t.name }
                    MenuRow { tip: H.tip("library"); label: "Rename"; hint: "Gives the theme the name above"
                              onClicked: { if (Studio.renameFile(parent.t.file, renName.text)) panel.back() } }
                    MenuRow { tip: H.tip("library");
                        label: panel.armed === "del" ? "Tap again to delete" : "Delete"
                        hint: panel.armed === "del" ? "Removes the file from the Library" : (parent.isOpen ? "It stays open, unsaved" : "")
                        warn: panel.armed === "del"
                        onClicked: { if (panel.armed === "del") { panel.armed = ""; if (Studio.deleteFile(parent.t.file)) panel.back() } else panel.armed = "del" }
                    }
                }

                // ---------------- S2: new theme: screen size, resolution, starting colours (named when saved)
                Column {
                    id: nt
                    x: 14; width: parent.width - 28; spacing: S.sp3
                    visible: panel.page === "newtheme"
                    property string size: "14"                 // S3: or "custom" (then the box below)
                    property string res: "3840x1100"
                    property bool resPicked: false              // picked by hand: a new size leaves it alone
                    // the resolution most screens of that size have
                    function usualFor(d) { return d < 7 ? "1024x600" : d <= 10.1 ? "1280x720" : d < 11 || Math.abs(d - 12.3) < 0.1 ? "1920x720" : d === 14 ? "3840x1100" : "1920x1080" }
                    property string colours: "amber"
                    readonly property var sizes: ["5", "5.5", "6", "7", "8", "9", "10.1", "10.25", "11.6", "12.3", "13.3", "14", "15.6", "17.3",
                                                  "19", "21.5", "24", "27", "32", "40"]
                    readonly property var resList: ["800x600", "1024x600", "1024x768", "1280x480", "1280x720", "1280x800", "1366x768", "1440x900",
                                                    "1600x900", "1920x480", "1920x720", "1920x1080", "1920x1200", "2560x720", "2560x1080",
                                                    "2560x1440", "3440x1440", "3840x1080", "3840x1100", "3840x2160"]
                    readonly property int w: res === "custom" ? (parseInt(ntW.text) || 0) : parseInt(res.split("x")[0])
                    readonly property int h: res === "custom" ? (parseInt(ntH.text) || 0) : parseInt(res.split("x")[1])
                    readonly property real diag: size === "custom" ? (Number(ntD.text) || 0) : Number(size)
                    readonly property var pv: Profiles.preview(diag, w, h, 0, 0)
                    Item { width: 1; height: 4 }
                    UiDropdown { tip: H.tip("newtheme");
                        label: "Screen size"
                        options: nt.sizes.map(function (z) { return { k: z, n: z + " inch" } }).concat([{ k: "custom", n: "Custom size…" }])
                        current: nt.size
                        onPicked: (k) => { nt.size = k; if (!nt.resPicked && k !== "custom") nt.res = nt.usualFor(Number(k)) }
                    }
                    UiField { tip: H.tip("newtheme"); id: ntD; visible: nt.size === "custom"; width: parent.width; label: "Diagonal"; suffix: "inch"; numeric: true; placeholder: "10.1" }
                    UiDropdown { tip: H.tip("newtheme");
                        label: "Resolution"
                        options: nt.resList.map(function (r) { return { k: r, n: r.replace("x", " x ") } }).concat([{ k: "custom", n: "Custom resolution…" }])
                        current: nt.res
                        onPicked: (k) => { nt.res = k; nt.resPicked = true }
                    }
                    Row {
                        visible: nt.res === "custom"
                        width: parent.width; spacing: S.sp2
                        UiField { tip: H.tip("newtheme"); id: ntW; width: (parent.width - 8) / 2; label: "Width"; suffix: "px"; numeric: true; placeholder: "1280" }
                        UiField { tip: H.tip("newtheme"); id: ntH; width: (parent.width - 8) / 2; label: "Height"; suffix: "px"; numeric: true; placeholder: "720" }
                    }
                    // S3e: the car, chosen before starting (File > Car adds or changes cars)
                    UiDropdown { tip: H.tip("car");
                        label: "Car"
                        options: panel.page === "newtheme" ? Vehicles.list.map(function (v) { return { k: v.id, n: v.name } }).concat([{ k: "+", n: "+ Add a car" }]) : []
                        current: win.nextCar
                        onPicked: (k) => {
                            if (k !== "+") { win.nextCar = k; win.nextFor = { src: win.nextFor.src, year: 0, speed: "" }; return }
                            var v = Vehicles.get(win.nextCar)
                            panel.editCar(v.id ? v : Vehicles.list[0], true); panel.carForNew = true       // back here afterwards, with it picked
                        }
                    }
                    MadeFor {
                        car: { var l = Vehicles.list; return Vehicles.get(win.nextCar) }
                        src: win.nextFor.src; year: win.nextFor.year; speed: win.nextFor.speed
                        onPicked: (a, y, sp) => win.nextFor = { src: a, year: y, speed: sp }
                    }
                    UiDropdown { tip: H.tip("newtheme");
                        label: "Starting colours"
                        options: panel.page === "newtheme" ? Theme.themeList().map(function (t) { return { k: t.key, n: t.name, c1: "" + t.bg, c2: "" + t.accent } }) : []
                        current: nt.colours
                        onPicked: (k) => nt.colours = k
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap; color: cDim; font.pixelSize: S.fsSmall
                        text: nt.w > 0 && nt.h > 0 && nt.pv.width_mm > 0
                              ? "Screen " + nt.pv.width_mm + " x " + nt.pv.height_mm + " mm, shape " + nt.pv.shape + ", " + nt.pv.px_per_mm.toFixed(1) + " px per mm"
                              : "Enter the width and height in pixels"
                    }
                    MenuRow { tip: H.tip("newtheme");
                        width: parent.width
                        label: panel.armed === "new" ? "Tap again to start anyway" : "Create"
                        hint: panel.armed === "new" ? "Your unsaved changes to " + Studio.docName + " are lost" : "You name it when you save it"
                        inset: 0; warn: panel.armed === "new"; accent: true
                        enabled: nt.w >= 320 && nt.h >= 200 && nt.diag >= 3
                        onClicked: panel.guarded("new", function() { Studio.newTheme(nt.diag, nt.w, nt.h, nt.colours, win.nextCar, win.nextFor.src, win.nextFor.year, win.nextFor.speed); panel.home(); win.tab = "parts" })
                    }
                }

                // ---------------- screen profiles
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "screen"
                    Repeater {
                        model: panel.page === "screen" ? Profiles.list : []
                        MenuRow { tip: H.tip("screen");
                            label: modelData.name
                            hint: modelData.width_px + " x " + modelData.height_px + ", " + modelData.diagonal_in + " in, "
                                  + Math.round(modelData.width_mm) + " x " + Math.round(modelData.height_mm) + " mm" + (modelData.custom ? ", yours" : "")
                            marked: modelData.id === Studio.profileId
                            onClicked: Studio.setProfile(modelData.id)
                        }
                    }
                    MenuRow { tip: H.tip("newprofile"); label: "New profile"; hint: "Diagonal and resolution of another screen"; arrow: true; onClicked: panel.go("newprofile") }
                    InfoText { visible: !Studio.hasDoc; text: "Open a theme to change the screen it is designed for." }
                }

                // ---------------- new profile
                Column {
                    id: np
                    width: parent.width; spacing: S.sp3
                    visible: panel.page === "newprofile"
                    readonly property var pv: Profiles.preview(Number(npDiag.text), (parseInt(npW.text) || 0), (parseInt(npH.text) || 0), 0, 0)
                    Item { width: 1; height: 6 }
                    Field { id: npName; label: "Name"; placeholder: "e.g. Mate's 10in" }
                    Field { id: npDiag; label: "Diagonal (inches)"; placeholder: "10.1"; numeric: true }
                    Field { id: npW; label: "Width (pixels)"; placeholder: "1280"; numeric: true }
                    Field { id: npH; label: "Height (pixels)"; placeholder: "800"; numeric: true }
                    InfoText {
                        text: np.pv.width_px > 0 && np.pv.width_mm > 0
                              ? "Shape " + np.pv.shape + ", " + np.pv.width_mm + " x " + np.pv.height_mm + " mm, "
                                + np.pv.px_per_mm.toFixed(1) + " px per mm"
                              : "Fill in the diagonal and the resolution"
                    }
                    InfoText { visible: Profiles.lastError !== ""; text: Profiles.lastError; color: win.cWarn }
                    MenuRow { tip: H.tip("newprofile");
                        label: "Add profile"; accent: true
                        onClicked: {
                            var id = Profiles.addCustom(npName.text, Number(npDiag.text), (parseInt(npW.text) || 0), (parseInt(npH.text) || 0), 0, 0, 0)
                            if (id !== "") { Studio.setProfile(id); panel.back() }
                        }
                    }
                }

                // ---------------- car
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "car"
                    Repeater {
                        model: panel.page === "car" ? Vehicles.list : []
                        Column {
                            required property var modelData
                            width: parent.width; spacing: 0
                            MenuRow { tip: H.tip("car");
                                label: modelData.name
                                hint: "Redline " + modelData.redline_rpm + " rpm" + (modelData.engine ? ", " + modelData.engine : "")
                                      + (modelData.custom ? ", made by you" : ", built in")
                                marked: modelData.id === win.carId
                                onClicked: win.useCar(modelData.id)
                            }
                            // the car in use can be changed (a built-in car is copied into a new one) or, if you made it, deleted
                            Flow {
                                visible: modelData.id === win.carId
                                x: 12; width: parent.width - 24; spacing: S.sp2; bottomPadding: S.sp2
                                UiButton { label: modelData.custom ? "Change" : "Change a copy"; tip: H.tip("caredit")
                                           onClicked: panel.editCar(modelData, !modelData.custom) }
                                UiButton { visible: modelData.custom; danger: true; tip: H.tip("caredit")
                                           label: panel.armed === "delcar" + modelData.id ? "Click again to delete" : "Delete"
                                           onClicked: {
                                               if (panel.armed !== "delcar" + modelData.id) { panel.armed = "delcar" + modelData.id; return }
                                               panel.armed = ""
                                               var id = modelData.id
                                               win.useCar(Vehicles.list[0].id)
                                               Vehicles.removeCustom(id)
                                           } }
                            }
                        }
                    }
                    MenuRow { tip: H.tip("caradd"); label: "Add a car"; hint: "Name it and set its gauge ranges"; accent: true; arrow: true
                              onClicked: { var v = Vehicles.get(win.carId); panel.editCar(v.id ? v : Vehicles.list[0], true) } }
                }

                // ---------------- what FDC2 is built with, and the licences that come with it
                Column {
                    id: aboutPage
                    width: parent.width; spacing: 2
                    visible: panel.page === "about"
                    readonly property var lic: visible ? Config.licences() : ({ items: [], source: "", version: "" })
                    Item { width: 1; height: 6 }
                    InfoText { color: cText; text: "FDC2 Studio" + (aboutPage.lic.version !== "" ? " " + aboutPage.lic.version : "") }
                    InfoText { text: "Open source: you may use, share and change it under the GNU GPL 3. It comes with no warranty." }
                    InfoText { text: "FDC2 is not made or approved by any car maker. Car names are only there to say which car a theme is for." }
                    InfoText { text: "Click a name to read its licence. Below FDC2 is the work of others that it is built with." }
                    Repeater {
                        model: aboutPage.lic.items
                        MenuRow { required property var modelData
                                  tip: H.tip("about"); label: modelData.name; hint: modelData.licence + ". " + modelData.what; arrow: modelData.file !== ""; enabled: true
                                  onClicked: if (modelData.file !== "") { panel.licName = modelData.licence; panel.licFile = modelData.file; panel.licWeb = modelData.web; panel.go("licence") } }
                    }
                    MenuRow { tip: H.tip("about"); label: "Source code"; hint: "Opens the page it can be downloaded from"; onClicked: Qt.openUrlExternally(aboutPage.lic.source) }
                }
                Column {
                    width: parent.width
                    visible: panel.page === "licence"
                    MenuRow { visible: panel.licWeb !== ""; tip: H.tip("about"); label: "Where it comes from"; hint: panel.licWeb; onClicked: Qt.openUrlExternally(panel.licWeb) }
                    InfoText { text: panel.page === "licence" ? Config.licenceText(panel.licFile) : ""; textFormat: Text.PlainText; font.pixelSize: S.fsSmall }
                }

                // ---------------- S3g: the themes and parts folder
                Column {
                    width: parent.width; spacing: S.sp1
                    visible: panel.page === "folder"
                    Item { width: 1; height: 6 }
                    InfoText { text: "Themes and parts are read from this folder, nothing is built in. Put a file in the right folder and it can be used: themes, colour palettes, faces, needles, rings, patterns, pictures, shapes, gauges, materials, scenes, cogs, lettering, icons and widgets. Each folder has a README on making your own." }
                    Field { id: folderField; label: "Folder"; tip: H.tip("partsfolder"); text: Studio.libraryRoot; onDone: {} }
                    MenuRow { visible: Studio.canBrowse; tip: H.tip("partsfolder"); label: "Browse…"; hint: "Pick the folder in your files"
                              onClicked: { var f = Studio.browseFolder("Themes and parts folder", Studio.libraryRoot); if (f !== "") folderField.text = f } }
                    MenuRow { tip: H.tip("partsfolder"); label: "Use this folder"; hint: "Makes any folders that are missing, with their READMEs"; accent: true
                              onClicked: Studio.setLibraryRoot(folderField.text) }
                    MenuRow { tip: H.tip("partsfolder"); label: "Look again"; hint: "After adding or removing files in the folder"
                              onClicked: { Studio.refresh(); Studio.rescanAssets() } }
                    Repeater {
                        model: panel.page === "folder" ? ["themes", "faces", "needles", "rings", "patterns", "pictures", "shapes", "gauges", "materials", "scenes", "cogs", "lettering", "icons", "widgets"] : []
                        InfoText { required property string modelData
                                   readonly property int n: modelData === "themes" ? Studio.library.length : (modelData === "shapes" ? Studio.customShapes.length : modelData === "gauges" || modelData === "widgets" ? M.madeParts(Studio.savedWidgets, CodeWidgets.list, "", modelData === "gauges").length : (Studio.assets[modelData] || []).length)
                                   text: modelData.charAt(0).toUpperCase() + modelData.slice(1) + ": " + (n === 0 ? "none yet" : n + (n === 1 ? " file" : " files")) }
                    }
                }

                // ---------------- car details (S3e: a new car, or one you made, being changed)
                Column {
                    width: parent.width; spacing: S.sp1
                    visible: panel.page === "editcar" && panel.carDraft !== null
                    Item { width: 1; height: 6 }
                    // S3e: fill the boxes from the pick list: brand, then model, then engine (or type it in)
                    InfoText { text: "Pick the car from the list to fill the boxes below, or type them in." }
                    Column {
                        x: 12; width: parent.width - 24; spacing: S.sp2
                        UiDropdown { tip: H.tip("carlist"); label: "Brand"
                            options: panel.page === "editcar" ? CL.brandOptions() : []
                            current: panel.pickB
                            onPicked: (k) => { panel.pickB = k; panel.pickM = ""; panel.pickE = "" } }
                        UiDropdown { tip: H.tip("carlist"); label: "Model"
                            visible: panel.pickB !== "" && panel.pickB !== CL.NOT
                            options: visible ? CL.modelOptions(panel.pickB) : []
                            current: panel.pickM
                            onPicked: (k) => {
                                panel.pickM = k; panel.pickE = ""
                                if (k === CL.NOT) { panel.setCar1("name", panel.pickB + " "); panel.setCar1("model", "") }
                            } }
                        UiDropdown { tip: H.tip("carlist"); label: "Engine"
                            visible: panel.pickM !== "" && panel.pickM !== CL.NOT
                            options: visible ? CL.engineOptions(panel.pickB, panel.pickM) : []
                            current: panel.pickE
                            onPicked: (k) => {
                                panel.pickE = k
                                var c = CL.carFor(panel.pickB, panel.pickM, k)
                                if (c) {
                                    var d = JSON.parse(JSON.stringify(panel.carDraft))
                                    d.name = c.name; d.brand = c.brand; d.model = c.model; d.engine = c.engine; d.redline_rpm = c.redline_rpm; d.gauges = c.gauges; d.fuel = c.fuel; d.obd = ""; d.checked = c.checked
                                    panel.carDraft = d; panel.picked = true
                                } else panel.setCar1("name", panel.pickB + " " + panel.pickM + " ")
                            } }
                    }
                    InfoText { visible: panel.picked; color: win.cWarn
                               text: "Filled from the list. " + (panel.carDraft && panel.carDraft.checked ? "The redline is a published figure for this engine." : "The redline is only typical for this kind of engine: check it against your own rev counter.") + " Change any box that is different on your car." }
                    Field { label: "Car name"; placeholder: "For example BMW Z4 E85 3.0i"; tip: H.tip("caradd")
                            text: panel.carDraft ? panel.carDraft.name : ""; onDone: panel.setCar1("name", text) }
                    Field { label: "Engine (optional)"; placeholder: "For example M54B30"; tip: H.tip("caradd")
                            text: panel.carDraft ? panel.carDraft.engine : ""; onDone: panel.setCar1("engine", text) }
                    Column {                                    // the list and the year say how quick its OBD is; it can be changed
                        id: carYr
                        x: 12; width: parent.width - 24; spacing: S.sp2
                        readonly property var o: CL.obdFor(panel.carDraft, 0)
                        UiDropdown { tip: H.tip("obdspeed"); label: "Year"
                            options: panel.page === "editcar" && panel.carDraft ? CL.yearOptions(panel.carDraft.brand || "", panel.carDraft.model || "") : []
                            current: carYr.o.year > 0 ? "" + carYr.o.year : ""
                            onPicked: (k) => { panel.setCar1("obd", ""); panel.setCar1("year", Number(k)) } }
                        UiChoice { visible: carYr.o.year > 0; label: "OBD speed"; info: CL.SPEED_INFO
                            options: CL.SPEED_OPTIONS
                            current: carYr.o.speed; onPicked: (k) => panel.setCar1("obd", k) }
                        Text { visible: carYr.o.year > 0; width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall; text: CL.obdNote(carYr.o) }
                        Text { visible: carYr.o.early; width: parent.width; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall; text: CL.EARLY }
                    }
                    Field { label: "Redline (rpm)"; numeric: true; tip: H.tip("caradd")
                            text: panel.carDraft ? "" + panel.carDraft.redline_rpm : ""; onDone: panel.setCar1("redline_rpm", parseInt(text) || 0) }
                    InfoText { text: "Gearing and tank, if you know them (optional). The Gear part learns the gears while you drive; these help it until then. The tank size gives the range over OBD." }
                    Field { label: "Gear ratios, first to top"; placeholder: "3.21 1.82 1.31 1.03 0.82 0.67"; tip: H.tip("gearpart")
                            text: panel.carDraft ? panel.carDraft.gear_ratios || "" : ""; onDone: panel.setCar1("gear_ratios", text.replace(/,\s+/g, " ").replace(/(\d),(\d)/g, "$1.$2")) }
                    Row {
                        width: parent.width
                        Field { width: parent.width / 2; label: "Final drive"; numeric: true; placeholder: "3.94"; tip: H.tip("gearpart"); text: panel.carDraft && panel.carDraft.final_drive ? "" + panel.carDraft.final_drive : ""; onDone: panel.setCar1("final_drive", Number(text) || 0) }
                        Field { width: parent.width / 2; label: "Fuel tank (litres)"; numeric: true; placeholder: "55"; tip: H.tip("trip"); text: panel.carDraft && panel.carDraft.tank_l ? "" + panel.carDraft.tank_l : ""; onDone: panel.setCar1("tank_l", Number(text) || 0) }
                    }
                    Field { label: "Tyre size, driven wheels"; placeholder: "For example 225/45 R17"; tip: H.tip("gearpart"); text: panel.carDraft ? panel.carDraft.tyre || "" : ""; onDone: panel.setCar1("tyre", text) }
                    InfoText { text: "Gauge ranges: where each scale starts and ends, and where its danger or warning starts. Leave a box empty for none." }
                    Repeater {
                        model: panel.page === "editcar" ? panel.carRows : []
                        Column {
                            id: cg
                            required property var modelData
                            width: parent.width; spacing: 0
                            SectionHead { text: cg.modelData.n + "  (" + cg.modelData.u + ")" }
                            Row {
                                width: parent.width
                                Repeater {
                                    model: cg.modelData.f
                                    Field {
                                        required property string modelData
                                        width: parent.width / cg.modelData.f.length
                                        label: panel.carFieldNames[modelData]; numeric: true; tip: H.tip("caradd")
                                        text: { var g = panel.carDraft && panel.carDraft.gauges[cg.modelData.k]
                                                return g && g[modelData] !== undefined && g[modelData] >= 0 ? "" + g[modelData] : "" }
                                        onDone: panel.setCarG(cg.modelData.k, modelData, text)
                                    }
                                }
                            }
                        }
                    }
                    InfoText { visible: Vehicles.lastError !== ""; text: Vehicles.lastError; color: win.cWarn }
                    MenuRow { tip: H.tip("caradd")
                        label: panel.carDraft && panel.carDraft.id !== "" ? "Save changes" : "Add car"; accent: true
                        onClicked: {
                            if (win.activeFocusItem) win.activeFocusItem.focus = false        // keep a box still being typed in
                            Qt.callLater(function () {
                                var id = Vehicles.saveCustom(panel.carDraft)
                                if (id === "") return
                                if (panel.carForNew) { win.nextCar = id; win.nextFor = { src: win.nextFor.src, year: 0, speed: "" } } else win.useCar(id)
                                panel.back()
                            })
                        }
                    }
                }

                // ---------------- what the open theme is built for
                Column {
                    width: parent.width; spacing: S.sp3
                    visible: panel.page === "madefor"
                    Item { width: 1; height: 4 }
                    MadeFor {
                        x: 12; width: parent.width - 24
                        car: win.carNow; src: win.madeFor.src; year: win.madeFor.year; speed: win.madeFor.speed
                        onPicked: (a, y, sp) => Studio.setMadeFor(a, y, sp)
                    }
                    InfoText { visible: win.madeFor.src === "all"; text: "All works with any car data and gives no warnings. The bar at the bottom right still shows how full the theme is." }
                }

                // ---------------- details
                Column {
                    width: parent.width; spacing: S.sp3
                    visible: panel.page === "details"
                    Item { width: 1; height: 6 }
                    Field { id: dName; label: "Theme name"; text: Studio.docName; onDone: Studio.setName(text) }
                    Field { id: dAuthor; label: "Author"; text: Studio.docAuthor; placeholder: "Your name (optional)"; onDone: Studio.setAuthor(text) }
                    InfoText { text: "Changes are kept when you press Enter or leave the box. Undo works on them too." }
                }

                // ---------------- save as
                Column {
                    width: parent.width; spacing: S.sp3
                    visible: panel.page === "saveas"
                    Item { width: 1; height: 6 }
                    Field { id: saName; label: Studio.docPath === "" ? "Name your theme" : "New name"; placeholder: "My theme" }
                    MenuRow { tip: H.tip("saveas"); label: "Save"; accent: true; enabled: saName.text.trim() !== ""
                              onClicked: { win.doSave(saName.text.trim()); panel.home() } }
                    InfoText { text: Studio.docPath === "" ? "It goes into the Library under this name." : "The original file stays as it is." }
                    MenuRow { visible: Studio.canBrowse; tip: H.tip("saveas"); label: "Save a copy somewhere else…"; hint: "Pick the folder and name; the Library is not changed"
                              onClicked: { if (Studio.saveCopyTo()) panel.home() } }
                }

                // ---------------- export to USB
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "usb"
                    InfoText { visible: Studio.dirty || Studio.docPath === ""; text: "Save the theme first."; color: win.cWarn }
                    MenuRow { visible: Studio.canBrowse; tip: H.tip("export"); accent: true; enabled: !Studio.dirty && Studio.docPath !== "" && !checkRunner.busy
                              label: checkRunner.busy ? "Checking the theme…" : "Choose a folder…"; hint: "Opens your files: a phone plugged in, Downloads, anywhere"
                              onClicked: win.doExport(Studio.browseFolder("Export " + Studio.docName + " to"), true) }
                    SectionHead { text: "USB sticks" }
                    Repeater {
                        model: panel.page === "usb" ? Studio.usbTargets : []
                        MenuRow { tip: H.tip("export"); label: modelData.label; hint: "Goes into FDC2/themes on it"; onClicked: win.doExport(modelData.path) }
                    }
                    InfoText { visible: Studio.usbTargets.length === 0; text: "No stick plugged in. Plug one in, then press Back and open Export again." }
                    Field { visible: !Studio.canBrowse; id: usbPath; label: "Folder"; placeholder: "/mnt/e" }
                    MenuRow { tip: H.tip("export"); visible: !Studio.canBrowse; label: checkRunner.busy ? "Checking the theme…" : "Export to this folder"; accent: true; onClicked: win.doExport(usbPath.text, true) }
                    InfoText { text: Studio.themeMode === "cluster"
                                        ? "Before it is written, the theme goes through the standards checks (day and night). A Cluster mode theme with anything to fix is refused; the list is in Test Drive > Checks."
                                        : "The standards checks run first (day and night) as advice. Head unit themes export however you like; anything flagged is listed in Test Drive > Checks." }
                    InfoText { text: "In the car: Menu > Themes > Import from storage." }
                }
            }
        }
    }

    // ================================================================= S2: parts gallery (left, Parts tab)
    PartsPanel {
        id: partsPanel
        visible: win.tab === "parts" && Studio.hasDoc && win.leftOpen
        x: 0; y: panel.y + tabRow.height
        width: panel.width - 1; height: panel.height - tabRow.height
        screenAspect: win.pxW / Math.max(1, win.pxH)
        madeFor: win.madeFor.src
        gaugeSelected: { var o = win.shapeById(win.selId); return o !== null && M.isGauge(o.type) }
        onAddPart: (p) => win.addItem(p, -1, -1)
        onApplyDesign: (k) => win.applyDesign(k)
        onDragMove: (p, sx, sy) => { ghost.part = p; ghost.x = sx - ghost.width / 2; ghost.y = sy - ghost.height / 2; ghost.visible = true }
        onDragEnd: (p, sx, sy) => {
            ghost.visible = false
            var q = overlay.mapFromItem(null, sx, sy)
            if (q.x < 0 || q.y < 0 || q.x > overlay.width || q.y > overlay.height) return       // dropped outside the screen
            win.addItem(p, (q.x - overlay.sx) / overlay.sw, (q.y - overlay.sy) / overlay.sh)
        }
        onDragCancel: ghost.visible = false
    }

    // ================================================================= S2: help (left, Help tab)
    Loader {                                // built the first time Help is opened
        id: helpPanel
        property bool used: false
        active: used
        visible: win.tab === "help" && win.leftOpen
        onVisibleChanged: if (visible) used = true
        Component.onCompleted: if (visible) used = true
        x: 0; y: panel.y + tabRow.height
        width: panel.width - 1; height: panel.height - tabRow.height
        source: "HelpPanel.qml"
        function show(id) { used = true; item.show(id) }
        Connections { target: helpPanel.item; ignoreUnknownSignals: true; function onShowMe(where) { win.showMe(where) } }
    }

    // ================================================================= S2: settings (right)
    Inspector {
        id: inspector
        x: parent.width - width; y: topBar.height
        width: win.rightOpen ? win.rightW : 0; height: parent.height - topBar.height - statusBar.height
        visible: Studio.hasDoc && win.rightOpen && !win.testDrive
        onCollapse: win.rightOpen = false
        item: win.shapeById(win.selId)
        onShapeMade: (id) => Qt.callLater(function () { win.selId = id })
        onSplitDone: (ids) => Qt.callLater(function () { if (ids.length === 0) return; win.selId = ids[ids.length - 1]; if (ids.length > 1) win.selIds = ids })
        screenAspect: win.pxW / win.pxH
        // the item area in mm: the screen's width and height less the head unit's edge margins
        stageRatio: canvasScreen.freeW / Math.max(1, canvasScreen.freeH)
        stageMmW: (prof.width_mm || 344) * canvasScreen.freeW / win.pxW
        stageMmH: (prof.height_mm || 98) * overlay.sh / Math.max(1, win.pxH * canvasArea.k)
        nightView: Studio.nightView
        selCount: win.selIds.length
        onEditModel: (kind, id) => win.openModels(kind, id)
        onSaveWidget: (name) => {
            var ids = win.selIds.length > 0 ? win.selIds.slice() : [win.selId], tmp = Studio.previewTempFile() + ".widget.png", s = canvasScreen
            var st = [s.freeX / win.pxW, s.freeY / win.pxH, s.freeW / win.pxW, s.freeH / win.pxH]
            if (!s.grabToImage(function (r) { r.saveToFile(tmp); Studio.saveWidget(name, ids, tmp, st) }, Qt.size(1920, Math.max(1, Math.round(1920 * win.pxH / win.pxW)))))
                Studio.saveWidget(name, ids, "", st)
        }
        onRemoved: win.selId = ""
        onSelectMade: (id) => win.selId = id
        onClosed: win.selId = ""
        Rectangle { width: 1; height: parent.height; color: cLine }
    }
    Connections {
        target: Studio
        function onCanvasReloaded(opened) { if (opened) { win.selId = ""; win.tab = "parts" } }
    }

    // HELP > Show me: a pulsing frame round the real tool
    Rectangle {
        id: flash
        property Item target: null
        property string note: ""
        z: 9000
        visible: false
        color: "transparent"; border.color: S.warn; border.width: 3; radius: S.radius
        function restartFlash() {
            if (!target) return
            var p = target.mapToItem(null, 0, 0)
            x = p.x - 4; y = p.y - 4; width = target.width + 8; height = target.height + 8
            visible = true; flashAnim.restart(); flashEnd.restart()
        }
        SequentialAnimation on opacity {
            id: flashAnim
            running: false; loops: 4
            NumberAnimation { from: 1; to: 0.25; duration: 350 }
            NumberAnimation { from: 0.25; to: 1; duration: 350 }
        }
        Timer { id: flashEnd; interval: 2900; onTriggered: { flash.visible = false; flash.note = "" } }
        Rectangle {
            visible: flash.note !== ""
            anchors.centerIn: parent; width: nt2.implicitWidth + 20; height: S.ctrlH; radius: S.radius; color: S.tipBg; border.color: S.warn
            Text { id: nt2; anchors.centerIn: parent; text: flash.note; color: S.text; font.pixelSize: S.fs }
        }
    }

    // the card being dragged from the gallery
    Rectangle {
        id: ghost
        property var part: null
        visible: false
        z: 100
        width: 150; height: 40; radius: 6
        color: S.accent; opacity: 0.85
        Text { anchors.centerIn: parent; text: ghost.part ? ghost.part.n : ""; color: S.white; font.pixelSize: S.fs }
    }

    // ================================================================= S2: folded panels and resize edges
    SideStrip {                                     // left panel folded
        visible: !win.leftOpen
        x: 0; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        arrow: "\u00BB"; tip: H.tip("openleft")
        onOpen: win.leftOpen = true
    }
    SideStrip {                                     // right panel folded
        visible: Studio.hasDoc && !win.rightOpen && !win.testDrive
        x: parent.width - width; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        arrow: "\u00AB"; tip: H.tip("openright")
        onOpen: win.rightOpen = true
    }
    Splitter {                                      // drag to resize the left panel
        visible: win.leftOpen
        x: win.leftW - 3; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        onDragTo: (gx) => win.leftW = Math.max(240, Math.min(620, gx))
    }
    Splitter {                                      // drag to resize the settings panel
        visible: Studio.hasDoc && win.rightOpen && !win.testDrive
        x: win.width - win.rightW - 3; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        onDragTo: (gx) => win.rightW = Math.max(280, Math.min(win.width - win.leftEdge - 320, win.width - gx))   // S3: no fixed limit
    }

    // ================================================================= canvas
    Rectangle {
        id: canvasArea
        x: win.leftEdge; y: topBar.height
        width: parent.width - win.leftEdge - win.rightEdge; height: parent.height - topBar.height - statusBar.height
        color: S.canvas

        readonly property real availW: width - 48
        readonly property real layersH: !Studio.hasDoc ? 0 : (layers.folded ? 44 : 176)   // S2: layers list under the canvas (S3: foldable)
        readonly property real availH: height - 90 - layersH
        readonly property real fitScale: Math.min(availW / win.pxW, availH / win.pxH)
        // Real size: the monitor's pixels per mm times the screen's physical width
        readonly property real realScale: Screen.pixelDensity > 0 && prof.width_mm > 0 ? Screen.pixelDensity * prof.width_mm / win.pxW : fitScale
        // S3k: the mouse wheel zooms the canvas in and out round the pointer (Fit or Real size, then zoomed);
        // drag with the middle button, or on the empty space round the screen, to move round a zoomed canvas
        property real zoom: 1
        readonly property real k: (win.realSize ? realScale : fitScale) * zoom
        function zoomAt(px, py, f) {                        // px, py: the pointer in canvasFlick's own space
            var nz = Math.max(0.5, Math.min(12, zoom * f))
            if (Math.abs(nz - zoom) < 1e-6) return
            var fx = (canvasFlick.contentX + px - frame.x) / Math.max(1, frame.width)
            var fy = (canvasFlick.contentY + py - frame.y) / Math.max(1, frame.height)
            zoom = nz
            canvasFlick.contentX = Math.max(0, Math.min(canvasFlick.contentWidth - canvasFlick.width, fx * frame.width + frame.x - px))
            canvasFlick.contentY = Math.max(0, Math.min(canvasFlick.contentHeight - canvasFlick.height, fy * frame.height + frame.y - py))
        }
        Connections { target: win; function onRealSizeChanged() { canvasArea.zoom = 1 } }

        // S3v: middle button: hold and drag anywhere on the canvas to move the view round a zoomed screen (the items
        // stay where they are); the wheel zooms anywhere on it. Sits above everything (also while editing shape points
        // on screen, which used to swallow both) but takes only the middle button and the wheel: left and right
        // clicks, hovering and dragging items go straight through.
        MouseArea {
            id: panMa
            x: canvasFlick.x; y: canvasFlick.y; width: canvasFlick.width; height: canvasFlick.height
            z: 100
            acceptedButtons: Qt.MiddleButton
            hoverEnabled: false
            property real mx: 0; property real my: 0; property real cx: 0; property real cy: 0
            onPressed: (m) => { mx = m.x; my = m.y; cx = canvasFlick.contentX; cy = canvasFlick.contentY }
            onPositionChanged: (m) => {
                if (!pressed) return
                canvasFlick.contentX = Math.max(0, Math.min(canvasFlick.contentWidth - canvasFlick.width, cx - (m.x - mx)))
                canvasFlick.contentY = Math.max(0, Math.min(canvasFlick.contentHeight - canvasFlick.height, cy - (m.y - my)))
            }
            onWheel: (w) => canvasArea.zoomAt(w.x, w.y, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15)
        }

        Flickable {
            id: canvasFlick
            x: 24; y: 24; width: canvasArea.availW; height: canvasArea.availH
            contentWidth: Math.max(width, frame.width); contentHeight: Math.max(height, frame.height)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: false                      // S3k: the wheel zooms; panning is the middle button or the empty space
            MouseArea {                             // the empty space round the screen: wheel zooms, dragging pans
                width: canvasFlick.contentWidth; height: canvasFlick.contentHeight
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                property real px: 0; property real py: 0
                onPressed: (m) => { px = m.x - canvasFlick.contentX; py = m.y - canvasFlick.contentY }
                onPositionChanged: (m) => { var nx = m.x - canvasFlick.contentX, ny = m.y - canvasFlick.contentY
                                            canvasFlick.contentX = Math.max(0, Math.min(canvasFlick.contentWidth - canvasFlick.width, canvasFlick.contentX - (nx - px)))
                                            canvasFlick.contentY = Math.max(0, Math.min(canvasFlick.contentHeight - canvasFlick.height, canvasFlick.contentY - (ny - py)))
                                            px = m.x - canvasFlick.contentX; py = m.y - canvasFlick.contentY }
                onClicked: (m) => { if (m.button === Qt.LeftButton && Studio.hasDoc) win.selId = "" }
                onWheel: (w) => { canvasArea.zoomAt(w.x - canvasFlick.contentX, w.y - canvasFlick.contentY, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15) }
            }

            Rectangle {
                id: frame
                width: win.pxW * canvasArea.k
                height: win.pxH * canvasArea.k
                x: Math.max(0, (canvasFlick.width - width) / 2)
                y: Math.max(0, (canvasFlick.height - height) / 2)
                color: S.black
                border.color: Studio.previewPath !== "" ? S.warn : S.line
                border.width: 2
                // S3b: the editor's screen stops drawing while Test Drive or Preview is showing (the checks still use it)
                visible: (Studio.hasDoc || Studio.previewPath !== "") && ((!win.testDrive && !fullPreview.visible) || checkRunner.busy)
                // S3: the screen stands out from the backdrop: a soft lit ring and its size on two sides
                Rectangle { anchors.fill: parent; anchors.margins: -7; z: -1; radius: 6; color: "transparent"
                            border.color: Qt.rgba(0.30, 0.60, 1.0, 0.22); border.width: 5 }
                Text { anchors.bottom: parent.top; anchors.bottomMargin: S.sp2; anchors.horizontalCenter: parent.horizontalCenter
                       text: "←  " + win.pxW + " px, " + (prof.width_mm || 0) + " mm  →"; color: S.dim; font.pixelSize: S.fsSmall }
                Text { anchors.right: parent.left; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
                       text: win.pxH + " px"; color: S.dim; font.pixelSize: S.fsSmall }

                // the real head-unit screen at the profile's own resolution, scaled down (or up)
                HeadUnitScreen {
                    id: canvasScreen
                    width: win.pxW; height: win.pxH
                    transformOrigin: Item.TopLeft
                    scale: canvasArea.k
                    // the screen is drawn at its full resolution (3840 px wide) and shrunk to fit. Shrunk directly, the
                    // GPU only samples some of the pixels, so fine lines (scale ticks, needles, brushed and scan-line faces)
                    // flicker or vanish and a gauge looks lighter than its preview. Drawn into a mipmapped layer first, the
                    // shrink averages every pixel, so the canvas shows the same colours as the item preview and the car.
                    // Fix (crash / 20-minute start): the first version mipmapped a full 3840 x 1100 layer on every frame,
                    // which is far too heavy when the PC falls back to drawing without its graphics card (the
                    // "ZINK: failed to choose pdev" lines). Now the layer is only twice the size shown, so the shrink
                    // is done in two cheap, evenly-averaged halves and costs almost nothing.
                    layer.enabled: canvasArea.k < 0.95
                    layer.textureSize: Qt.size(Math.max(1, Math.min(Math.ceil(width), Math.ceil(width * canvasArea.k * 2))), Math.max(1, Math.min(Math.ceil(height), Math.ceil(height * canvasArea.k * 2))))
                    layer.smooth: true
                    allowEditor: false
                    previewOnly: true
                    fitToScreen: false         // the canvas has the theme's own shape
                    showMenu: false             // S2: the Edit panel on the left is the editor
                    enabled: false              // taps go to the editing overlay below, not to the car screen
                }

                // ---- S2/S3: select, move, resize and rotate items, with snap and guides ----
                // S3: the blue box hugs what the item really draws (found on an off-screen copy), so a gauge whose box
                // has empty space can still go right up to the screen edge; moving keeps the drawn part on the screen.
                Item {
                    id: overlay
                    anchors.fill: parent
                    focus: true
                    enabled: Studio.previewPath === ""
                    // the stage (where items live) in canvas pixels: the same area the head unit lays items out in
                    readonly property real k: canvasArea.k
                    readonly property real sx: canvasScreen.freeX * k
                    readonly property real sy: canvasScreen.freeY * k
                    readonly property real sw: canvasScreen.freeW * k
                    readonly property real sh: canvasScreen.freeH * k
                    readonly property real minF: 0.03                    // smallest item size the head unit allows (fraction)
                    property var drag: null                              // { id, mode, x0, y0, r0, b0, ink, rot0, cx, cy, l0 }
                    onDragChanged: {
                        Studio.interacting = drag !== null               // moving widgets pause while dragging
                        if (drag === null) Qt.callLater(function () { if (overlay.drag === null) Studio.liveId = "" })   // however the drag ended
                    }
                    property var live: null                              // { x, y, w, h, rot } while dragging (fractions)
                    property var liveMulti: null                         // S3k: id -> { x, y, w, h } while several items are dragged
                    property var gaps: []
                    property var panFrom: null                           // S3k: middle-button pan                                // S3k: spacing marks while moving: { x0, y0, x1, y1, px, eq }
                    property var guidesX: []
                    property var guidesY: []
                    property string hoverId: ""
                    property var inks: ({})                              // id -> [x0, y0, x1, y1]: where it draws, as fractions of its box

                    function inkOf(id) {
                        var i = inks[id] || [0, 0, 1, 1], o = win.shapeById(id)
                        if (!o || Tilt.quad(o) !== null) return i
                        var fx = o.id === win.selId && inspector.tryProps && inspector.tryProps.fx ? inspector.tryProps.fx : o.fx
                        var a = Tilt.angles({ type: o.type, cluster: o.cluster, fx: fx }), r = a[0] !== 0 || a[1] !== 0 ? rectOf(id) : null
                        return r === null ? i : Tilt.leanBox(i, Math.max(1, r.w * sw), Math.max(1, r.h * sh), a[0], a[1])       // leaning: the box follows
                    }
                    function rotOf(id) {
                        if (live !== null && drag !== null && drag.id === id && live.rot !== undefined) return live.rot
                        var o = win.shapeById(id)
                        return o && o.fx && o.fx.rot ? Number(o.fx.rot) : 0
                    }
                    function rectOf(id) {
                        if (liveMulti !== null && liveMulti[id] !== undefined) return liveMulti[id]
                        if (live !== null && drag !== null && drag.id === id) return live
                        var o = win.shapeById(id)
                        return o ? { x: o.x, y: o.y, w: o.w, h: o.h } : null
                    }
                    function boxOf(id) {                                 // the drawn part, in stage fractions
                        var r = rectOf(id)
                        if (r === null) return null
                        var i = inkOf(id)
                        return { x: r.x + i[0] * r.w, y: r.y + i[1] * r.h, w: (i[2] - i[0]) * r.w, h: (i[3] - i[1]) * r.h }
                    }
                    function rectFromBox(b, i) {                         // the item box that draws exactly into b
                        var w = b.w / Math.max(0.05, i[2] - i[0]), h = b.h / Math.max(0.05, i[3] - i[1])
                        return { x: b.x - i[0] * w, y: b.y - i[1] * h, w: w, h: h }
                    }
                    function hit(px, py) {                               // topmost item drawn under the pointer
                        var best = null, bz = -1e9
                        for (var i = 0; i < win.shapes.length; ++i) {
                            var o = win.shapes[i]
                            if (o.id === "viewport") continue
                            var b = boxOf(o.id)
                            var x = sx + b.x * sw, y = sy + b.y * sh
                            if (px >= x - 3 && px <= x + b.w * sw + 3 && py >= y - 3 && py <= y + b.h * sh + 3 && (o.z || 0) >= bz) { best = o; bz = o.z || 0 }
                        }
                        return best
                    }
                    // S3k: the box round every selected item (stage fractions); the selection box when several are selected
                    function groupBox(ids) {
                        var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                        ids.forEach(function (id) { var b = boxOf(id); if (!b) return
                                                    x0 = Math.min(x0, b.x); y0 = Math.min(y0, b.y); x1 = Math.max(x1, b.x + b.w); y1 = Math.max(y1, b.y + b.h) })
                        return x1 < x0 ? null : { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
                    }
                    function selBoxNow() { return win.multiSel ? groupBox(win.selIds) : boxOf(win.selId) }
                    function selRotNow() { return win.multiSel ? 0 : rotOf(win.selId) }
                    function selCentre() { var b = selBoxNow(); return b ? { x: sx + (b.x + b.w / 2) * sw, y: sy + (b.y + b.h / 2) * sh } : { x: 0, y: 0 } }
                    function centreOf(id) { var b = boxOf(id); return { x: sx + (b.x + b.w / 2) * sw, y: sy + (b.y + b.h / 2) * sh } }
                    function turn(px, py, c, deg) {                      // a point turned by deg round c
                        var a = deg * Math.PI / 180, dx = px - c.x, dy = py - c.y
                        return { x: c.x + dx * Math.cos(a) - dy * Math.sin(a), y: c.y + dx * Math.sin(a) + dy * Math.cos(a) }
                    }
                    function rotBelow(b) { return b.y * sh < 44 }        // no room above: the rotate handle goes under the box
                    function handleAt(px, py) {
                        var b = selBoxNow()
                        if (b === null) return ""
                        var p = turn(px, py, selCentre(), -selRotNow())
                        var x0 = sx + b.x * sw, y0 = sy + b.y * sh, x1 = x0 + b.w * sw, y1 = y0 + b.h * sh, t = 10
                        var ry = rotBelow(b) ? y1 + 28 : y0 - 28
                        if (!win.multiSel && Math.abs(p.x - (x0 + x1) / 2) <= t + 2 && Math.abs(p.y - ry) <= t + 2) return "rot"
                        var hs = [["tl", x0, y0], ["t", (x0 + x1) / 2, y0], ["tr", x1, y0], ["r", x1, (y0 + y1) / 2],
                                  ["br", x1, y1], ["b", (x0 + x1) / 2, y1], ["bl", x0, y1], ["l", x0, (y0 + y1) / 2]]
                        for (var i = 0; i < hs.length; ++i)
                            if (Math.abs(p.x - hs[i][1]) <= t && Math.abs(p.y - hs[i][2]) <= t) return hs[i][0]
                        return ""
                    }
                    // snap one moving edge set to the screen edges, the centre lines, the zones and the other items' drawn edges
                    function targets(axis, selfId) {
                        var skip = Array.isArray(selfId) ? selfId : [selfId]
                        var t = [0, 0.5, 1], zs = M.zones(win.pxW / win.pxH)
                        for (var z = 0; z < zs.length; ++z) {
                            if (zs[z].n === "Whole screen") continue
                            var za = axis === "x" ? zs[z].x : zs[z].y, zl = axis === "x" ? zs[z].w : zs[z].h
                            t.push(za, za + zl / 2, za + zl)
                        }
                        for (var i = 0; i < win.shapes.length; ++i) {
                            var o = win.shapes[i]
                            if (skip.indexOf(o.id) >= 0 || o.id === "viewport") continue
                            var b = boxOf(o.id), a = axis === "x" ? b.x : b.y, l = axis === "x" ? b.w : b.h
                            t.push(a, a + l / 2, a + l)
                        }
                        return t
                    }
                    function bestSnap(edges, tg, tol) {                  // edges: positions that may snap; returns { d, at }
                        var best = { d: 0, at: [], dist: tol }
                        for (var i = 0; i < edges.length; ++i)
                            for (var j = 0; j < tg.length; ++j) {
                                var d = tg[j] - edges[i]
                                if (Math.abs(d) < best.dist - 1e-9) best = { d: d, at: [tg[j]], dist: Math.abs(d) }
                                else if (Math.abs(Math.abs(d) - best.dist) < 1e-9 && best.at.indexOf(tg[j]) < 0 && best.at.length > 0 && Math.abs(d - best.d) < 1e-9) best.at.push(tg[j])
                            }
                        return best
                    }
                    // keeps the drawn part on the screen and the item at least the smallest size (used by the arrow keys too)
                    function clampRect(r, id) {
                        var i = inkOf(id || win.selId)
                        r.w = Math.max(minF, Math.min(1, r.w)); r.h = Math.max(minF, Math.min(1, r.h))
                        var bx0 = i[0] * r.w, bx1 = i[2] * r.w, by0 = i[1] * r.h, by1 = i[3] * r.h
                        r.x = Math.max(-bx0, Math.min(1 - bx1, r.x)); r.y = Math.max(-by0, Math.min(1 - by1, r.y))
                        return r
                    }
                    // S3k: equal spacing. While moving, the gaps to the nearest items beside and above / below are shown in
                    // screen pixels; when the gap matches the gap between those items and their own neighbours (3 or more in
                    // a row), the item snaps to it and the matching gaps show in pink. Returns the snap { dx, dy }.
                    function spacing(b, skip, tolX, tolY, doX, doY) {
                        var others = [], out = [], snap = { dx: 0, dy: 0 }
                        for (var i = 0; i < win.shapes.length; ++i) {
                            var o = win.shapes[i]
                            if (skip.indexOf(o.id) >= 0 || o.id === "viewport") continue
                            var ob = boxOf(o.id); if (ob) others.push(ob)
                        }
                        var PW = canvasScreen.freeW, PH = canvasScreen.freeH
                        function axis(ax) {
                            var A = ax === "x" ? "x" : "y", L = ax === "x" ? "w" : "h", B = ax === "x" ? "y" : "x", M = ax === "x" ? "h" : "w"
                            var row = others.filter(function (q) { return q[B] < b[B] + b[M] && q[B] + q[M] > b[B] })     // beside it on this axis
                            var before = row.filter(function (q) { return q[A] + q[L] <= b[A] + 1e-6 }).sort(function (p, q) { return (q[A] + q[L]) - (p[A] + p[L]) })
                            var after = row.filter(function (q) { return q[A] >= b[A] + b[L] - 1e-6 }).sort(function (p, q) { return p[A] - q[A] })
                            var tol = ax === "x" ? tolX : tolY, best = null
                            function chainGap(list, dir) {                  // the gap between the nearest item and the next one
                                if (list.length < 2) return -1
                                var n = list[0], m = list[1]
                                return dir < 0 ? n[A] - (m[A] + m[L]) : m[A] - (n[A] + n[L])
                            }
                            var cands = []
                            if (before.length) { var g1 = chainGap(before, -1); if (g1 > 0) cands.push(before[0][A] + before[0][L] + g1) }      // same gap as the pair behind
                            if (after.length) { var g2 = chainGap(after, 1); if (g2 > 0) cands.push(after[0][A] - g2 - b[L]) }
                            if (before.length && after.length) cands.push((before[0][A] + before[0][L] + after[0][A] - b[L]) / 2)          // centred between
                            for (var c = 0; c < cands.length; ++c) { var d = cands[c] - b[A]; if (Math.abs(d) < tol && (!best || Math.abs(d) < Math.abs(best))) best = d }
                            return { d: best, before: before, after: after, A: A, L: L, B: B, M: M }
                        }
                        var ax = doX ? axis("x") : null, ay = doY ? axis("y") : null
                        if (ax && ax.d !== null) { snap.dx = ax.d; b = { x: b.x + ax.d, y: b.y, w: b.w, h: b.h } }
                        if (ay && ay.d !== null) { snap.dy = ay.d; b = { x: b.x, y: b.y + ay.d, w: b.w, h: b.h } }
                        // the marks: gap to the nearest neighbour each side, and that neighbour's own gap when they are equal
                        function marks(r, ax2) {
                            if (!r) return
                            var A = r.A, L = r.L, B = r.B, M = r.M, P = ax2 === "x" ? PW : PH
                            function mark(a0, a1, cross, eq) {
                                var o = { px: Math.round((a1 - a0) * P), eq: eq }
                                if (ax2 === "x") { o.x0 = a0; o.x1 = a1; o.y0 = o.y1 = cross } else { o.y0 = a0; o.y1 = a1; o.x0 = o.x1 = cross }
                                out.push(o)
                            }
                            function mid(q) { var lo = Math.max(q[B], b[B]), hi = Math.min(q[B] + q[M], b[B] + b[M]); return (lo + hi) / 2 }
                            var gb = r.before.length ? b[A] - (r.before[0][A] + r.before[0][L]) : -1
                            var ga = r.after.length ? r.after[0][A] - (b[A] + b[L]) : -1
                            var gb2 = r.before.length > 1 ? r.before[0][A] - (r.before[1][A] + r.before[1][L]) : -1
                            var ga2 = r.after.length > 1 ? r.after[1][A] - (r.after[0][A] + r.after[0][L]) : -1
                            var P1 = 0.5 / Math.max(1, P)
                            function same(x, y) { return x > 0 && y > 0 && Math.abs(x - y) <= P1 * 2 }
                            var eqB = same(gb, gb2) || same(gb, ga), eqA = same(ga, ga2) || same(ga, gb)
                            if (gb > 0) mark(r.before[0][A] + r.before[0][L], b[A], mid(r.before[0]), eqB)
                            if (ga > 0) mark(b[A] + b[L], r.after[0][A], mid(r.after[0]), eqA)
                            if (same(gb, gb2)) mark(r.before[1][A] + r.before[1][L], r.before[0][A], mid(r.before[1]), true)
                            if (same(ga, ga2)) mark(r.after[0][A] + r.after[0][L], r.after[1][A], mid(r.after[1]), true)
                        }
                        if (ax) { ax = axis("x"); ax.d = null; marks(ax, "x") }
                        if (ay) { ay = axis("y"); marks(ay, "y") }
                        gaps = out
                        return snap
                    }
                    // S3v: rotating is free and fine by default (0.1 degree), with a light catch at straight, 90 and 180;
                    // Shift: 15 degree steps; Ctrl: a tenth of the speed, for the finest turns
                    property int mods: 0
                    function rotFine(d, raw) {
                        if (d.rawA === undefined) { d.rawA = raw; d.rawB = raw }          // where the turn started
                        var dr = raw - d.rawB; dr = ((dr + 540) % 360) - 180            // this step, without the 180 / -180 jump
                        d.rawB = raw
                        d.acc = (d.acc === undefined ? 0 : d.acc) + dr * ((mods & Qt.ControlModifier) ? 0.1 : 1)
                        var a = d.rot0 + d.acc
                        if (mods & Qt.ShiftModifier) a = Math.round(a / 15) * 15
                        else { var n90 = Math.round(a / 90) * 90; if (Math.abs(a - n90) < 0.6) a = n90 }
                        return Math.round((((a + 540) % 360) - 180) * 10) / 10
                    }
                    function dragTo(px, py, free) {
                        var d = drag, m = d.mode
                        if (m === "rotkey") {                            // S3e: R key rotation follows the pointer round the centre
                            var ak = rotFine(d, Math.atan2(py - d.cy, px - d.cx) * 180 / Math.PI)
                            live = { x: d.r0.x, y: d.r0.y, w: d.r0.w, h: d.r0.h, rot: ak }
                            if (!pushTimer.running) pushTimer.start()
                            return
                        }
                        if (m === "rot") {                               // turn round the drawn part's centre
                            var a = rotFine(d, Math.atan2(py - d.cy, px - d.cx) * 180 / Math.PI)
                            live = { x: d.r0.x, y: d.r0.y, w: d.r0.w, h: d.r0.h, rot: a }
                            if (!pushTimer.running) pushTimer.start()
                            return
                        }
                        var p0 = { x: d.x0, y: d.y0 }, p1 = { x: px, y: py }
                        if (m !== "move" && d.rot0 !== 0) { p0 = d.l0; p1 = turn(px, py, { x: d.cx, y: d.cy }, -d.rot0) }   // resize in the item's own frame
                        var dx = (p1.x - p0.x) / sw, dy = (p1.y - p0.y) / sh
                        var b0 = d.b0, b = { x: b0.x, y: b0.y, w: b0.w, h: b0.h }, mb = 0.015
                        if (m === "move") { b.x += dx; b.y += dy }
                        else {
                            if (m.indexOf("l") >= 0) { b.x = Math.min(b0.x + b0.w - mb, b0.x + dx); b.w = b0.x + b0.w - b.x }
                            if (m.indexOf("r") >= 0) b.w = Math.max(mb, b0.w + dx)
                            if (m.indexOf("t") >= 0) { b.y = Math.min(b0.y + b0.h - mb, b0.y + dy); b.h = b0.y + b0.h - b.y }
                            if (m === "b" || m === "bl" || m === "br") b.h = Math.max(mb, b0.h + dy)
                        }
                        var gx = [], gy = [], skip = d.group ? win.selIds : [d.id]
                        gaps = []
                        if (win.snapOn && !free) {
                            var tx = 7 / Math.max(1, sw), ty = 7 / Math.max(1, sh)
                            if (m === "move") {
                                var bx = bestSnap([b.x, b.x + b.w / 2, b.x + b.w], targets("x", skip), tx)
                                var by = bestSnap([b.y, b.y + b.h / 2, b.y + b.h], targets("y", skip), ty)
                                b.x += bx.d; b.y += by.d; gx = bx.at; gy = by.at
                                // S3k: equal spacing with the items beside it (only on an axis that did not snap to an edge)
                                var sp = spacing(b, skip, tx, ty, bx.at.length === 0, by.at.length === 0)
                                b.x += sp.dx; b.y += sp.dy
                            } else {
                                if (m.indexOf("l") >= 0) { var sl = bestSnap([b.x], targets("x", skip), tx); b.x += sl.d; b.w -= sl.d; gx = sl.at }
                                if (m.indexOf("r") >= 0) { var sr = bestSnap([b.x + b.w], targets("x", skip), tx); b.w += sr.d; gx = sr.at }
                                if (m.indexOf("t") >= 0) { var st = bestSnap([b.y], targets("y", skip), ty); b.y += st.d; b.h -= st.d; gy = st.at }
                                if (m === "b" || m === "bl" || m === "br") { var sb = bestSnap([b.y + b.h], targets("y", skip), ty); b.h += sb.d; gy = sb.at }
                            }
                        } else if (m === "move") spacing(b, skip, 0, 0, true, true)        // marks only
                        if (d.group) {                                     // S3k: several items: each keeps its place in the group box
                            b.w = Math.min(1, b.w); b.h = Math.min(1, b.h)
                            b.x = Math.max(0, Math.min(1 - b.w, b.x)); b.y = Math.max(0, Math.min(1 - b.h, b.y))
                            var kx = b.w / Math.max(1e-6, b0.w), ky = b.h / Math.max(1e-6, b0.h), lm = {}
                            d.items.forEach(function (it) {
                                var nb = { x: b.x + (it.b.x - b0.x) * kx, y: b.y + (it.b.y - b0.y) * ky, w: it.b.w * kx, h: it.b.h * ky }
                                var rr = rectFromBox(nb, it.ink); rr.rot = it.rot; lm[it.id] = rr
                            })
                            liveMulti = lm; guidesX = gx; guidesY = gy
                            if (!pushTimer.running) pushTimer.start()
                            return
                        }
                        // the drawn part stays on the screen
                        b.w = Math.min(1, b.w); b.h = Math.min(1, b.h)
                        b.x = Math.max(0, Math.min(1 - b.w, b.x)); b.y = Math.max(0, Math.min(1 - b.h, b.y))
                        var r = rectFromBox(b, d.ink)
                        if (r.w < minF || r.h < minF) { var cr = clampRect({ x: r.x, y: r.y, w: r.w, h: r.h }, d.id); r = cr }
                        r.rot = d.rot0
                        live = r; guidesX = gx; guidesY = gy
                        // the item is drawn here straight away (Studio.liveRect); the layout changes when the mouse is let go
                        Studio.liveRect = { x: r.x, y: r.y, w: r.w, h: r.h }
                        Studio.liveId = d.id
                    }
                    // S3e: R rotates the selected item with the mouse (like Blender): move to turn round its centre,
                    // click to keep it, Esc or right-click to put it back. 15° steps unless Alt is held.
                    function rotKeyOn() { return drag !== null && drag.mode === "rotkey" }
                    function startRotKey() {
                        var id = win.selId
                        if (id === "" || boxOf(id) === null) return
                        var c = centreOf(id), mx = ovMa.mouseX, my = ovMa.mouseY
                        if (Math.abs(mx - c.x) + Math.abs(my - c.y) < 4) mx = c.x + 40                       // pointer on the centre: start from the right
                        drag = { id: id, mode: "rotkey", r0: rectOf(id), rot0: rotOf(id), cx: c.x, cy: c.y,
                                 a0: Math.atan2(my - c.y, mx - c.x) * 180 / Math.PI }
                        live = null
                    }
                    function cancelRotKey() {
                        if (!rotKeyOn()) return
                        var d = drag
                        pushTimer.stop(); drag = null; live = null
                        commit(d.id, { x: d.r0.x, y: d.r0.y, w: d.r0.w, h: d.r0.h, rot: d.rot0 })
                    }
                    function finishRotKey() {
                        if (!rotKeyOn()) return
                        var d = drag, r = live
                        pushTimer.stop(); drag = null; live = null
                        if (r !== null) commit(d.id, r)
                    }
                    function commitAll(lm) {                       // S3k: several items as one undo step
                        if (lm === null) return
                        Layouts.beginBatch()
                        for (var id in lm) commit(id, lm[id])
                        Layouts.endBatch()
                    }
                    function commit(id, r) {
                        if (r === null) return
                        Layouts.setSnap(false)              // the Studio did the snapping (with guides); place exactly here
                        var o = win.shapeById(id), p = { x: r.x, y: r.y, w: r.w, h: r.h }
                        if (r.rot !== undefined && o !== null && Number((o.fx || ({})).rot || 0) !== r.rot)
                            p.fx = M.with1(o.fx || ({}), "rot", r.rot === 0 ? "" : r.rot)
                        Layouts.updateWidget(id, p)
                        Layouts.setSnap(true)
                    }
                    Timer { id: pushTimer; interval: 80
                            onTriggered: { if (overlay.drag !== null && overlay.drag.group) overlay.commitAll(overlay.liveMulti)
                                           else if (overlay.drag !== null && overlay.live !== null) overlay.commit(overlay.drag.id, overlay.live) } }

                    // S3: an off-screen copy of the selected item (no card, no rotation) shows where it really draws
                    Item {
                        id: inkStage
                        x: -30000; y: 0
                        readonly property var src: win.selId !== "" ? win.shapeById(win.selId) : null
                        readonly property bool pieces: src !== null && (inspector.curTab === "style" && inspector.gauge || inspector.curTab === "layout" && (inspector.textParts || inspector.hasParts || ["volume", "lamps", "controls"].indexOf(src.type) >= 0 || inspector.kit))
                        readonly property bool drawnBox: src !== null && src.bare === true && Tilt.quad(src) === null && ["zcar", "carplay", "camera", "shape", "lamps"].indexOf(src.type) < 0
                        readonly property bool wanted: drawnBox || pieces
                        onPiecesChanged: partsRead.restart()
                        // where the item's pieces are, for Move the parts: read from this copy once it has laid itself out
                        function readParts() {
                            var h = inkLoader.item, c = pieces && h ? h.content : null
                            if (!c || !c.partRects || h.width < 4) { inspector.liveParts = []; if (!c) { inspector.liveBox = null; return } }
                            inspector.liveBox = [c.parent.x / h.width, c.parent.y / h.height, c.parent.width / h.width, c.parent.height / h.height]
                            if (c.partRects) { var p = c.partRects(); if (JSON.stringify(p) !== JSON.stringify(inspector.liveParts)) inspector.liveParts = p }
                        }
                        Timer { id: partsRead; interval: 30; onTriggered: { inkStage.readParts(); partsAgain.restart() } }
                        Timer { id: partsAgain; interval: 220; onTriggered: inkStage.readParts() }      // texts settle a moment later
                        // only the look and the size matter: moving the item changes nothing here
                        readonly property string key: src ? JSON.stringify([src.id, Math.round(src.w * 1000), Math.round(src.h * 1000), src.type, src.style,
                                                                            src.cluster, src.txt, src.lim, src.shape, src.bare, Tilt.quad(src) !== null]) : ""
                        property var probeCfg: ({})
                        property bool grabbing: false
                        onKeyChanged: {
                            if (src !== null) {
                                probeCfg = Object.assign({}, src, { id: "ink_probe", fx: ({}), x: 0, y: 0, w: 1, h: 1 })
                                width = Math.max(8, src.w * overlay.sw / Math.max(0.01, overlay.k))
                                height = Math.max(8, src.h * overlay.sh / Math.max(0.01, overlay.k))
                            }
                            inkTimer.restart(); partsRead.restart()
                        }
                        width: 8; height: 8
                        Loader {
                            id: inkLoader
                            anchors.fill: parent
                            active: true                // kept alive (destroying it while a picture is being taken could crash)
                            sourceComponent: WidgetHost { enabled: false; visible: inkStage.wanted; cfg: inkStage.wanted ? inkStage.probeCfg : ({ type: "shape", bare: true }) }
                        }
                    }
                    Timer {
                        id: inkTimer
                        interval: 500
                        onTriggered: {
                            var id = win.selId
                            if (id === "" || inkStage.grabbing) return
                            if (!inkStage.drawnBox || inkLoader.item === null) {
                                if (overlay.inks[id] === undefined) return
                                var m0 = M.copy(overlay.inks); delete m0[id]; overlay.inks = m0
                                return
                            }
                            inkStage.grabbing = true
                            var ok = inkLoader.item.grabToImage(function (res) {
                                inkStage.grabbing = false
                                if (win.selId !== id) return
                                var b = Studio.inkBounds(res.image), old = overlay.inks[id]
                                if (old && Math.abs(old[0] - b[0]) + Math.abs(old[1] - b[1]) + Math.abs(old[2] - b[2]) + Math.abs(old[3] - b[3]) < 0.004) return
                                var m = M.copy(overlay.inks); m[id] = b; overlay.inks = m
                            })
                            if (!ok) inkStage.grabbing = false
                        }
                    }

                    // zones (spec: inner / outer top and bottom, middle, left and right) - the editor's own placement zones
                    Repeater {
                        model: win.zonesOn || (inspector.showZonesMoving && overlay.drag !== null && overlay.live !== null) ? M.zones(win.pxW / win.pxH) : []
                        Rectangle {
                            required property var modelData
                            visible: modelData.n !== "Whole screen" && modelData.n !== "Full height"
                            x: overlay.sx + modelData.x * overlay.sw; y: overlay.sy + modelData.y * overlay.sh
                            width: modelData.w * overlay.sw; height: modelData.h * overlay.sh
                            color: "transparent"; border.color: S.zoneLine; border.width: 1
                            Text { x: 4; width: parent.width - 8; elide: Text.ElideRight; color: S.zoneText; font.pixelSize: S.fsSmall
                                   // the sides and the centre share corners with the rows: their names go along the bottom
                                   y: parent.modelData.g === "Centre" || /side/.test(parent.modelData.g) ? parent.height - height - 2 : 2
                                   horizontalAlignment: parent.modelData.g === "Centre" ? Text.AlignHCenter : Text.AlignLeft
                                   text: parent.modelData.g + " " + parent.modelData.n.toLowerCase() }
                        }
                    }
                    // hover outline
                    Rectangle {
                        readonly property var b: overlay.hoverId !== "" && overlay.hoverId !== win.selId ? overlay.boxOf(overlay.hoverId) : null
                        visible: b !== null && !tiltLayer.on
                        x: b ? overlay.sx + b.x * overlay.sw : 0; y: b ? overlay.sy + b.y * overlay.sh : 0
                        width: b ? b.w * overlay.sw : 0; height: b ? b.h * overlay.sh : 0
                        rotation: overlay.hoverId !== "" ? overlay.rotOf(overlay.hoverId) : 0
                        color: S.ghostFill; border.color: S.ghostLine; border.width: 1; radius: 2
                    }
                    // guides
                    Repeater {
                        model: overlay.drag !== null ? overlay.guidesX : []
                        Rectangle { required property var modelData; x: overlay.sx + modelData * overlay.sw; y: 0; width: 1; height: overlay.height; color: S.guide }
                    }
                    Repeater {
                        model: overlay.drag !== null ? overlay.guidesY : []
                        Rectangle { required property var modelData; x: 0; y: overlay.sy + modelData * overlay.sh; width: overlay.width; height: 1; color: S.guide }
                    }
                    // S3k: each item of a multiple selection gets its own outline
                    Repeater {
                        model: win.multiSel ? win.selIds : []
                        Rectangle {
                            required property string modelData
                            readonly property var b: { var x = overlay.liveMulti; return overlay.boxOf(modelData) }
                            visible: b !== null
                            x: b ? overlay.sx + b.x * overlay.sw : 0; y: b ? overlay.sy + b.y * overlay.sh : 0
                            width: b ? b.w * overlay.sw : 0; height: b ? b.h * overlay.sh : 0
                            rotation: overlay.rotOf(modelData)
                            color: "transparent"; border.color: win.cAccent; border.width: 1; opacity: 0.8
                        }
                    }
                    // S3k: spacing marks while moving: the gap in screen pixels; pink where gaps are equal
                    Repeater {
                        model: overlay.drag !== null ? overlay.gaps : []
                        Item {
                            required property var modelData
                            readonly property bool across: modelData.y0 === modelData.y1
                            readonly property color col: modelData.eq ? S.guide : S.dim
                            x: overlay.sx + Math.min(modelData.x0, modelData.x1) * overlay.sw
                            y: overlay.sy + Math.min(modelData.y0, modelData.y1) * overlay.sh
                            width: Math.max(1, Math.abs(modelData.x1 - modelData.x0) * overlay.sw)
                            height: Math.max(1, Math.abs(modelData.y1 - modelData.y0) * overlay.sh)
                            Rectangle { anchors.centerIn: parent; width: parent.across ? parent.width : 1; height: parent.across ? 1 : parent.height; color: parent.col }
                            Rectangle { visible: parent.across; x: 0; y: -5; width: 1; height: 11; color: parent.col }
                            Rectangle { visible: parent.across; x: parent.width - 1; y: -5; width: 1; height: 11; color: parent.col }
                            Rectangle { visible: !parent.across; x: -5; y: 0; width: 11; height: 1; color: parent.col }
                            Rectangle { visible: !parent.across; x: -5; y: parent.height - 1; width: 11; height: 1; color: parent.col }
                            Rectangle {
                                anchors.centerIn: parent; anchors.verticalCenterOffset: parent.across ? -12 : 0; anchors.horizontalCenterOffset: parent.across ? 0 : 22
                                width: gt.implicitWidth + 10; height: 18; radius: 9; color: parent.modelData.eq ? S.guide : S.tipBg
                                Text { id: gt; anchors.centerIn: parent; text: parent.parent.modelData.px + " px"; color: S.white; font.pixelSize: S.fsSmall; font.bold: parent.parent.modelData.eq }
                            }
                        }
                    }
                    // selection box, handles and the rotate handle
                    Item {
                        id: selBox
                        readonly property var b: { var x = overlay.liveMulti; return overlay.selBoxNow() }
                        readonly property bool below: b !== null && overlay.rotBelow(b)
                        visible: b !== null && !tiltLayer.on && !partsLayer.on && !pathLayer.on
                        x: b ? overlay.sx + b.x * overlay.sw : 0; y: b ? overlay.sy + b.y * overlay.sh : 0
                        width: b ? b.w * overlay.sw : 0; height: b ? b.h * overlay.sh : 0
                        rotation: overlay.selRotNow()
                        Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.color: win.cAccent; border.width: 2 }   // S3e: outline only, no tint over the design
                        Repeater {
                            model: [[0, 0], [0.5, 0], [1, 0], [1, 0.5], [1, 1], [0.5, 1], [0, 1], [0, 0.5]]
                            Rectangle {
                                required property var modelData
                                width: 13; height: 13; radius: 2; color: S.white; border.color: win.cAccent; border.width: 2
                                x: modelData[0] * selBox.width - 6.5; y: modelData[1] * selBox.height - 6.5
                            }
                        }
                        Rectangle {                     // stem of the rotate handle
                            visible: !win.multiSel
                            x: selBox.width / 2 - 1; y: selBox.below ? selBox.height : -22
                            width: 2; height: 22; color: win.cAccent
                        }
                        Rectangle {                     // rotate handle: drag to turn the item
                            id: rotKnob
                            visible: !win.multiSel
                            x: selBox.width / 2 - 11; y: selBox.below ? selBox.height + 17 : -39
                            width: 22; height: 22; radius: 11; color: S.white; border.color: win.cAccent; border.width: 2
                            Text { anchors.centerIn: parent; text: "↻"; color: win.cAccent; font.pixelSize: S.fs; font.bold: true }
                        }
                        Rectangle {                     // name tag
                            id: nameTag
                            visible: selBox.b !== null && opacity > 0.01
                            rotation: -selBox.rotation
                            // S3v: shows while the item is picked, moved, sized or turned, then fades 3 s after the last change
                            opacity: tagShow.running || overlay.drag !== null ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 400 } }
                            property string watch: tagText.text + "|" + win.selId
                            onWatchChanged: tagShow.restart()
                            Timer { id: tagShow; interval: 3000 }
                            y: selBox.below ? -24 : selBox.height + 6
                            height: 22; width: tagText.implicitWidth + 14; radius: 4; color: win.cAccent
                            Text { id: tagText; anchors.centerIn: parent; color: S.white; font.pixelSize: S.fsSmall; font.bold: true
                                   text: { if (win.multiSel) return win.selIds.length + " items: move or resize them together"
                                           var o = win.shapeById(win.selId), r = overlay.rectOf(win.selId), a = overlay.rotOf(win.selId)
                                           return o && r ? M.itemName(o) + "  " + Math.round(r.w * 100) + " x " + Math.round(r.h * 100) + " %" + (a !== 0 ? "  " + a + "°" : "") : "" } }
                        }
                    }

                    MouseArea {
                        id: ovMa
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        enabled: Studio.hasDoc && Studio.previewPath === "" && !inspector.ptsOnScreen && !inspector.partsOnScreen && !inspector.pathOnScreen
                        cursorShape: overlay.drag !== null ? (overlay.drag.mode === "rot" || overlay.drag.mode === "rotkey" ? Qt.CrossCursor : Qt.ClosedHandCursor)
                                     : (overlay.handleAt(mouseX, mouseY) === "rot" ? Qt.PointingHandCursor : Qt.ArrowCursor)
                        onWheel: (w) => { var p = mapToItem(canvasFlick, w.x, w.y); canvasArea.zoomAt(p.x, p.y, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15) }     // S3k
                        onPositionChanged: (mouse) => {
                            if (overlay.panFrom !== null) {               // S3k: middle button pans a zoomed canvas
                                var gp = mapToItem(canvasArea, mouse.x, mouse.y), g0 = overlay.panFrom
                                if (g0.gx === undefined) { g0.gx = gp.x; g0.gy = gp.y }
                                canvasFlick.contentX = Math.max(0, Math.min(canvasFlick.contentWidth - canvasFlick.width, g0.cx - (gp.x - g0.gx)))
                                canvasFlick.contentY = Math.max(0, Math.min(canvasFlick.contentHeight - canvasFlick.height, g0.cy - (gp.y - g0.gy)))
                                return
                            }
                            if (overlay.drag !== null) { overlay.mods = mouse.modifiers; overlay.dragTo(mouse.x, mouse.y, (mouse.modifiers & Qt.AltModifier) !== 0); return }
                            var o = overlay.hit(mouse.x, mouse.y)
                            overlay.hoverId = o ? o.id : ""
                        }
                        onExited: overlay.hoverId = ""
                        onPressed: (mouse) => {
                            if (overlay.rotKeyOn()) {                    // S3e: R rotation: left click keeps it, right click puts it back
                                if (mouse.button === Qt.RightButton) overlay.cancelRotKey(); else overlay.finishRotKey()
                                return
                            }
                            if (mouse.button === Qt.MiddleButton) { overlay.panFrom = { x: mouse.x - canvasFlick.contentX * 0, y: mouse.y, cx: canvasFlick.contentX, cy: canvasFlick.contentY, mx: mouse.x, my: mouse.y }; return }
                            if (mouse.button === Qt.RightButton) return
                            overlay.forceActiveFocus()
                            var h = overlay.handleAt(mouse.x, mouse.y), id = win.selId
                            // S3k: Shift+click adds an item to the selection (or takes it away); nothing moves
                            if ((mouse.modifiers & Qt.ShiftModifier) && h === "") {
                                var so = overlay.hit(mouse.x, mouse.y)
                                if (so) win.toggleSel(so.id)
                                return
                            }
                            if (h === "") {
                                var o = overlay.hit(mouse.x, mouse.y)
                                id = o ? o.id : ""
                                if (!(id !== "" && win.multiSel && win.selIds.indexOf(id) >= 0)) win.selId = id      // a click inside the group keeps it
                            }
                            if (id === "") return
                            if (win.multiSel) {                          // S3k: move or resize every selected item together
                                var gb = overlay.groupBox(win.selIds)
                                overlay.drag = { id: win.selId, group: true, mode: h === "" ? "move" : h, x0: mouse.x, y0: mouse.y, b0: gb, rot0: 0,
                                                 items: win.selIds.map(function (sid) { return { id: sid, b: overlay.boxOf(sid), ink: overlay.inkOf(sid), rot: overlay.rotOf(sid) } }) }
                                overlay.live = null; overlay.liveMulti = null
                                return
                            }
                            var c = overlay.centreOf(id), rot = overlay.rotOf(id)
                            overlay.drag = { id: id, mode: h === "" ? "move" : h, x0: mouse.x, y0: mouse.y, r0: overlay.rectOf(id),
                                             b0: overlay.boxOf(id), ink: overlay.inkOf(id), rot0: rot, cx: c.x, cy: c.y,
                                             below: overlay.rotBelow(overlay.boxOf(id)), l0: overlay.turn(mouse.x, mouse.y, c, -rot) }
                            overlay.live = null
                        }
                        onReleased: {
                            overlay.panFrom = null
                            pushTimer.stop()
                            var d = overlay.drag, r = overlay.live
                            if (d !== null && d.group) { var lm = overlay.liveMulti; overlay.drag = null; overlay.commitAll(lm); overlay.liveMulti = null; overlay.gaps = []; overlay.guidesX = []; overlay.guidesY = []; return }
                            overlay.drag = null
                            overlay.gaps = []
                            if (d !== null && r !== null) overlay.commit(d.id, r)
                            Studio.liveId = ""                            // after the commit, so the item does not jump back
                            overlay.live = null; overlay.guidesX = []; overlay.guidesY = []
                        }
                    }
                    // ---- S3e: card shape points edited on the canvas (Shape tab > Edit on screen) ----
                    // The dots sit on the item itself so they can be lined up with the rest of the screen: a dot snaps to
                    // the other dots and to other items' edges and centres, with a guide line across the canvas. While
                    // this is on, the canvas does nothing else (the item cannot be moved or another one selected).
                    Item {
                        id: ptsLayer
                        anchors.fill: parent
                        z: 50
                        readonly property bool on: inspector.ptsOnScreen && win.selId !== "" && inspector.item !== null
                        visible: on
                        readonly property var r: on ? overlay.rectOf(win.selId) : null           // the item's box (fractions of the stage)
                        readonly property real rot: on ? overlay.rotOf(win.selId) : 0
                        readonly property real bx: r ? overlay.sx + r.x * overlay.sw : 0
                        readonly property real by: r ? overlay.sy + r.y * overlay.sh : 0
                        readonly property real bw: r ? r.w * overlay.sw : 1
                        readonly property real bh: r ? r.h * overlay.sh : 1
                        readonly property var c: ({ x: bx + bw / 2, y: by + bh / 2 })
                        readonly property var pts: on ? (inspector.ptsDrag ? inspector.ptsDrag : inspector.tryProps && inspector.tryProps.shapeadj ? inspector.tryProps.shapeadj.pts
                                                                                                             : M.shapeNorm(inspector.item, inspector.itemAspect)) : []
                        property real gx: -1                   // guide lines (fractions of the item box; -1 = none)
                        property real gy: -1
                        function toScreen(fx, fy) { return overlay.turn(bx + fx * bw, by + fy * bh, c, rot) }
                        function toFrac(px, py) { var p = overlay.turn(px, py, c, -rot); return { x: (p.x - bx) / bw, y: (p.y - by) / bh } }
                        // other items' edges and centres as lines inside this item's box (worked out once per drag)
                        property var exX: []
                        property var exY: []
                        function extra(axis) {
                            var t = overlay.targets(axis, win.selId), out = []
                            for (var i = 0; i < t.length; ++i) out.push(axis === "x" ? (t[i] - r.x) / r.w : (t[i] - r.y) / r.h)
                            return out
                        }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true }   // the canvas stays still
                        Canvas {
                            id: ptsScreenCv
                            anchors.fill: parent
                            property var key: [ptsLayer.pts, ptsLayer.gx, ptsLayer.gy, ptsLayer.bx, ptsLayer.by, ptsLayer.bw, ptsLayer.bh, ptsLayer.rot, inspector.adjSmooth, ptsLayer.on]
                            onKeyChanged: requestPaint()
                            onPaint: {
                                var g = getContext("2d"); g.reset()
                                var p = ptsLayer.pts
                                if (!ptsLayer.on || !p || p.length < 6) return
                                g.save()
                                g.translate(ptsLayer.c.x, ptsLayer.c.y); g.rotate(ptsLayer.rot * Math.PI / 180); g.translate(-ptsLayer.bw / 2, -ptsLayer.bh / 2)
                                inspector.tracePts(g, p, ptsLayer.bw, ptsLayer.bh, inspector.adjSmooth)
                                g.strokeStyle = S.white; g.lineWidth = 2; g.stroke()
                                g.strokeStyle = S.guide; g.lineWidth = 1
                                if (ptsLayer.gx >= 0) { g.beginPath(); g.moveTo(ptsLayer.gx * ptsLayer.bw, -ptsLayer.by - 4000); g.lineTo(ptsLayer.gx * ptsLayer.bw, 4000); g.stroke() }
                                if (ptsLayer.gy >= 0) { g.beginPath(); g.moveTo(-ptsLayer.bx - 4000, ptsLayer.gy * ptsLayer.bh); g.lineTo(4000, ptsLayer.gy * ptsLayer.bh); g.stroke() }
                                g.restore()
                            }
                        }
                        Repeater {
                            model: ptsLayer.on ? ptsLayer.pts.length / 2 : 0
                            Rectangle {
                                id: sdot
                                required property int index
                                readonly property var at: ptsLayer.toScreen(ptsLayer.pts[index * 2], ptsLayer.pts[index * 2 + 1])
                                x: at.x - 8; y: at.y - 8; width: 16; height: 16; radius: 8
                                color: sdm.pressed ? S.white : S.accent; border.color: S.white; border.width: 2
                                MouseArea {
                                    id: sdm
                                    anchors.fill: parent; anchors.margins: -5
                                    preventStealing: true
                                    function moveTo(m) {
                                        var p = mapToItem(ptsLayer, m.x, m.y), f = ptsLayer.toFrac(p.x, p.y)
                                        var res = inspector.snapPt(ptsLayer.pts, sdot.index, f.x, f.y, 7 / Math.max(1, ptsLayer.bw), 7 / Math.max(1, ptsLayer.bh),
                                                                   ptsLayer.exX, ptsLayer.exY)
                                        ptsLayer.gx = res.gx; ptsLayer.gy = res.gy
                                        return res.pts
                                    }
                                    onPressed: { ptsLayer.exX = ptsLayer.extra("x"); ptsLayer.exY = ptsLayer.extra("y") }
                                    onPositionChanged: (m) => { if (pressed) inspector.ptsMove(moveTo(m)) }
                                    onReleased: (m) => { var f = moveTo(m); ptsLayer.gx = -1; ptsLayer.gy = -1; inspector.ptsDone(f) }
                                }
                            }
                        }
                        Rectangle {                     // how to leave
                            x: Math.max(4, Math.min(parent.width - width - 4, ptsLayer.bx)); y: Math.max(4, ptsLayer.by - 34)
                            height: 28; width: ptsHint.implicitWidth + S.sp4; radius: S.radius; color: S.tipBg
                            Text { id: ptsHint; anchors.centerIn: parent; color: S.text; font.pixelSize: S.fsSmall
                                   text: "Editing the shape on screen: drag a dot. Done editing on screen (Card tab) or Esc to finish." }
                        }
                    }
                    // ---- Style tab > Gauge shape > Edit on screen: the gauge's own line, point by point ----
                    PathLayer { id: pathLayer; anchors.fill: parent; z: 50; insp: inspector; ov: overlay; sel: win.selId; onZoom: (x, y, k) => { var p = mapToItem(canvasFlick, x, y); canvasArea.zoomAt(p.x, p.y, k) } }
                    // ---- Music player > Move parts on screen: a box round every part, leaned and turned with the player ----
                    Item {
                        id: partsLayer
                        anchors.fill: parent
                        z: 50
                        readonly property bool on: inspector.partsOnScreen && win.selId !== "" && inspector.item !== null && inspector.hasParts
                        visible: on
                        onOnChanged: if (on) Qt.callLater(function () { partsMa.forceActiveFocus() })
                        readonly property var o: on ? inspector.item : null
                        readonly property var box: on ? overlay.rectOf(win.selId) : null
                        readonly property var keys: on ? inspector.partKeys : []
                        property var held: null                // the part's box while it is dragged: { p, r }
                        property var guides: []
                        function rect(p) { return held && held.p === p ? held.r : inspector.partRect(p) }
                        // a point of the player (0..1) in canvas pixels, and back
                        function toPx(fx, fy) {
                            var W = overlay.sw / overlay.sh, bw = box.w * W, bh = box.h, m = Math.min(bw, bh), R = Math.PI / 180
                            var pad = o.bare === true ? 0.01 : 0.04 + 0.012 * Number((o.fx || ({})).radius || 1), cs = Number((o.fx || ({})).cscale || 1)
                            var lb = inspector.liveBox || [pad * m / bw, pad * m / bh, 1 - 2 * pad * m / bw, 1 - 2 * pad * m / bh]        // what the item draws in
                            var kx = (lb[0] + fx * lb[2] - 0.5) * cs * 2, ky = (lb[1] + fy * lb[3] - 0.5) * cs * 2
                            var q = TiltFit.on(o, (box.x + box.w / 2) * W, box.y + box.h / 2, bw, bh, kx, ky)
                            return { x: overlay.sx + q[0] * overlay.sh, y: overlay.sy + q[1] * overlay.sh }
                        }
                        function toFrac(px, py) {
                            var x = 0.5, y = 0.5, e = 0.002
                            for (var i = 0; i < 8; ++i) {
                                var a = toPx(x, y), b = toPx(x + e, y), c = toPx(x, y + e)
                                var xx = (b.x - a.x) / e, xy = (c.x - a.x) / e, yx = (b.y - a.y) / e, yy = (c.y - a.y) / e, d = xx * yy - xy * yx, dx = px - a.x, dy = py - a.y
                                if (Math.abs(d) < 1e-6) break
                                x += (dx * yy - dy * xy) / d; y += (dy * xx - dx * yx) / d
                            }
                            return { x: x, y: y }
                        }
                        function corners(p) { var r = rect(p); return [toPx(r[0], r[1]), toPx(r[0] + r[2], r[1]), toPx(r[0] + r[2], r[1] + r[3]), toPx(r[0], r[1] + r[3])] }
                        function handleAt(px, py) {
                            var s = inspector.partSel
                            if (s === "" || keys.indexOf(s) < 0) return -1
                            var c = corners(s)
                            for (var i = 0; i < 4; ++i) if (Math.hypot(c[i].x - px, c[i].y - py) < 11) return i
                            return -1
                        }
                        // the part under the mouse: the smallest one there, so a button on a big cover can be reached
                        function partAt(px, py) {
                            var f = toFrac(px, py), best = "", ba = 1e9
                            keys.forEach(function (p) { var r = rect(p), a = r[2] * r[3]
                                                        if (f.x >= r[0] && f.x <= r[0] + r[2] && f.y >= r[1] && f.y <= r[1] + r[3] && a < ba) { ba = a; best = p } })
                            return best
                        }
                        // lines to catch on: the player's edges and middle, and the other parts'
                        function catches(p, axis) {
                            var out = [0, 0.5, 1]
                            keys.forEach(function (k) { if (k !== p) { var r = rect(k); out.push(r[axis], r[axis] + r[axis + 2] / 2, r[axis] + r[axis + 2]) } })
                            return out
                        }
                        function near(v, list, tol) { var b = tol, r = null; list.forEach(function (t) { if (Math.abs(t - v) < b) { b = Math.abs(t - v); r = t } }); return r }
                        function drag(d, px, py, free) {
                            var f = toFrac(px, py), dx = f.x - d.f.x, dy = f.y - d.f.y, r = d.r.slice(), g = [], i
                            var size = [Math.hypot(toPx(1, 0.5).x - toPx(0, 0.5).x, toPx(1, 0.5).y - toPx(0, 0.5).y), Math.hypot(toPx(0.5, 1).x - toPx(0.5, 0).x, toPx(0.5, 1).y - toPx(0.5, 0).y)]
                            var by = [dx, dy]
                            for (i = 0; i < 2; ++i) {
                                var tol = free ? 0 : 6 / Math.max(1, size[i]), list = catches(d.p, i), t
                                if (d.h < 0) {
                                    r[i] = d.r[i] + by[i]
                                    var best = null
                                    ;[0, 0.5, 1].forEach(function (k) { var e = near(r[i] + r[i + 2] * k, list, tol); if (e !== null && (best === null || Math.abs(e - r[i] - r[i + 2] * k) < Math.abs(best.by))) best = { by: e - r[i] - r[i + 2] * k, at: e } })
                                    if (best) { r[i] += best.by; g.push([i, best.at]) }
                                    if (!inspector.textParts) r[i] = Math.max(0, Math.min(1 - r[i + 2], r[i]))                  // a part stays inside the player: a leaned one would cut it off
                                } else {
                                    var far = i === 0 ? d.h === 1 || d.h === 2 : d.h >= 2, a = d.r[i], b = d.r[i] + d.r[i + 2], v = (far ? b : a) + by[i]
                                    t = near(v, list, tol); if (t !== null) { v = t; g.push([i, t]) }
                                    if (!inspector.textParts) v = Math.max(0, Math.min(1, v))
                                    if (far) b = Math.max(a + 0.02, v); else a = Math.min(b - 0.02, v)
                                    r[i] = a; r[i + 2] = b - a
                                }
                            }
                            if (inspector.textParts && d.h >= 0) {          // a gauge's piece keeps its shape: as big as the longer pull, from the far corner
                                var k = Math.max(0.1, Math.max(r[2] / d.r[2], r[3] / d.r[3])), nw = d.r[2] * k, nh = d.r[3] * k, right = d.h === 1 || d.h === 2, low = d.h >= 2
                                r = [right ? d.r[0] : d.r[0] + d.r[2] - nw, low ? d.r[1] : d.r[1] + d.r[3] - nh, nw, nh]; g = []
                            }
                            guides = g; held = { p: d.p, r: r, from: d.from }
                            partsPush.start_()
                        }
                        property int mark: -1
                        Timer { id: partsPush; interval: 60; function start_() { if (!running) start() } onTriggered: if (partsLayer.held) inspector.put(inspector.partProps(partsLayer.held.p, partsLayer.held.r, partsLayer.held.from)) }
                        Canvas {
                            anchors.fill: parent
                            property var key: [partsLayer.on, partsLayer.o, partsLayer.held, partsLayer.guides, inspector.liveParts, inspector.liveBox, inspector.partSel, partsMa.over, overlay.sw, overlay.sh, overlay.sx, overlay.sy]
                            onKeyChanged: requestPaint()
                            onPaint: {
                                var g = getContext("2d"); g.reset()
                                if (!partsLayer.on || !partsLayer.box) return
                                function quad(c) { g.beginPath(); g.moveTo(c[0].x, c[0].y); for (var i = 1; i < 4; ++i) g.lineTo(c[i].x, c[i].y); g.closePath() }
                                partsLayer.guides.forEach(function (d) { var a = d[0] === 0 ? partsLayer.toPx(d[1], -0.08) : partsLayer.toPx(-0.08, d[1]), b = d[0] === 0 ? partsLayer.toPx(d[1], 1.08) : partsLayer.toPx(1.08, d[1])
                                                                         g.strokeStyle = S.guide; g.lineWidth = 1; g.beginPath(); g.moveTo(a.x, a.y); g.lineTo(b.x, b.y); g.stroke() })
                                partsLayer.keys.forEach(function (p) {
                                    if (p === inspector.partSel) return
                                    quad(partsLayer.corners(p)); g.lineWidth = 3; g.strokeStyle = "rgba(0,0,0,0.45)"; g.stroke()
                                    g.lineWidth = p === partsMa.over ? 2 : 1; g.strokeStyle = p === partsMa.over ? S.accentHi : "rgba(255,255,255,0.65)"; g.stroke()
                                })
                                if (partsLayer.keys.indexOf(inspector.partSel) >= 0) {
                                    var c = partsLayer.corners(inspector.partSel)
                                    quad(c); g.lineWidth = 4; g.strokeStyle = "rgba(0,0,0,0.5)"; g.stroke(); g.lineWidth = 2; g.strokeStyle = S.accent; g.stroke()
                                    c.forEach(function (k) { g.fillStyle = S.white; g.strokeStyle = S.accent; g.lineWidth = 2; g.beginPath(); g.rect(k.x - 5, k.y - 5, 10, 10); g.fill(); g.stroke() })
                                }
                            }
                        }
                        MouseArea {
                            id: partsMa
                            anchors.fill: parent
                            hoverEnabled: true; preventStealing: true; acceptedButtons: Qt.AllButtons
                            property var d: null
                            property string over: ""
                            property int hh: -1
                            Accessible.role: Accessible.Canvas; Accessible.name: "Parts of the item"
                            cursorShape: d ? Qt.ClosedHandCursor : hh >= 0 ? (hh % 2 === 0 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor) : over !== "" ? Qt.SizeAllCursor : Qt.ArrowCursor
                            onPressed: (m) => {
                                forceActiveFocus()
                                if (m.button !== Qt.LeftButton) return
                                var h = partsLayer.handleAt(m.x, m.y), p = h >= 0 ? inspector.partSel : partsLayer.partAt(m.x, m.y)
                                if (p === "") return
                                inspector.partSel = p
                                d = { p: p, h: h, f: partsLayer.toFrac(m.x, m.y), r: inspector.partRect(p).slice(), x: m.x, y: m.y, went: false,
                                      from: { r: inspector.partRect(p).slice(), t: M.copy(inspector.txt()) } }
                                partsLayer.mark = Studio.undoMark()
                            }
                            onPositionChanged: (m) => {
                                if (d) { if (!d.went && Math.hypot(m.x - d.x, m.y - d.y) < 3) return
                                         d.went = true; partsLayer.drag(d, m.x, m.y, (m.modifiers & Qt.AltModifier) !== 0); return }
                                hh = partsLayer.handleAt(m.x, m.y); over = partsLayer.partAt(m.x, m.y)
                            }
                            onReleased: finish()
                            onCanceled: finish()
                            function finish() {
                                partsPush.stop()
                                if (d && d.went && partsLayer.held) { inspector.partPut(partsLayer.held.p, partsLayer.held.r, partsLayer.held.from); Studio.undoJoin(partsLayer.mark) }
                                d = null; partsLayer.held = null; partsLayer.guides = []
                            }
                            onWheel: (w) => { var p = mapToItem(canvasFlick, w.x, w.y); canvasArea.zoomAt(p.x, p.y, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15) }
                            Timer { id: nudgeEnd; interval: 700; onTriggered: { Studio.undoJoin(partsLayer.mark); partsLayer.mark = -1 } }
                            Keys.onPressed: (e) => {                     // arrows move the part by a pixel (Shift: ten), as one Undo step
                                var s = (e.modifiers & Qt.ShiftModifier) ? 10 : 1, p = inspector.partSel
                                var v = e.key === Qt.Key_Left ? [-s, 0] : e.key === Qt.Key_Right ? [s, 0] : e.key === Qt.Key_Up ? [0, -s] : e.key === Qt.Key_Down ? [0, s] : null
                                if (!v || p === "") return
                                e.accepted = true
                                if (!nudgeEnd.running) partsLayer.mark = Studio.undoMark()
                                var r = inspector.partRect(p).slice(), a = partsLayer.toPx(r[0], r[1]), f = partsLayer.toFrac(a.x + v[0], a.y + v[1])
                                r[0] = f.x; r[1] = f.y
                                inspector.partPut(p, r); nudgeEnd.restart()
                            }
                        }
                        Rectangle {                     // which part it is
                            readonly property var c: partsLayer.on && partsLayer.box && partsLayer.keys.indexOf(inspector.partSel) >= 0 ? partsLayer.corners(inspector.partSel) : null
                            visible: c !== null
                            height: 22; width: partTag.implicitWidth + 14; radius: 4; color: S.accent
                            x: c ? Math.max(4, Math.min(parent.width - width - 4, Math.min(c[0].x, c[3].x))) : 0
                            y: c ? (Math.min(c[0].y, c[1].y) > 34 ? Math.min(c[0].y, c[1].y) - 30 : Math.max(c[2].y, c[3].y) + 8) : 0
                            Text { id: partTag; anchors.centerIn: parent; color: S.bg; font.pixelSize: S.fsSmall; font.bold: true; text: inspector.partName(inspector.partSel) }
                        }
                    }
                    // ---- 3D tilt > Match lines on screen: a pin with two lines, laid over what is drawn in the picture ----
                    Item {
                        id: tiltLayer
                        anchors.fill: parent
                        z: 50
                        readonly property bool on: inspector.tiltOnScreen && inspector.tiltPins !== null && win.selId !== "" && inspector.item !== null
                        visible: on
                        onOnChanged: if (on) Qt.callLater(function () { var d = tiltDots.itemAt(3); if (d) d.forceActiveFocus() })     // the arrows move the pin straight away
                        readonly property var q: on ? inspector.tiltPins : null
                        readonly property var fit: inspector.tiltFit
                        // the corner across: where it was put, or where the match says it is
                        readonly property var across: !on || !q ? [0, 0] : q.d ? q.d : ([q.a[0] + q.b[0] - q.p[0], q.a[1] + q.b[1] - q.p[1]])
                        function px(c) { return !c ? { x: 0, y: 0 } : { x: overlay.sx + c[0] * overlay.sh, y: overlay.sy + c[1] * overlay.sh } }
                        function where(k) { return !q ? null : k === "d" ? across : q[k] }
                        function shift(k, dx, dy) {              // canvas pixels; k "all": the whole shape
                            var n = { p: q.p.slice(), a: q.a.slice(), b: q.b.slice(), d: q.d ? q.d.slice() : null }, W = overlay.sw / overlay.sh
                            if (k === "d" || (k === "p" && !q.d)) n.d = across.slice()        // the pin alone moves: the corner across stays where it is
                            var ks = k === "all" ? ["p", "a", "b", "d"] : [k], mx = dx / overlay.sh, my = dy / overlay.sh
                            // a dot can go a little past the screen, no further, so it can always be picked up again
                            ks.forEach(function (i) { if (!n[i]) return
                                                      mx = Math.max(-0.02 - n[i][0], Math.min(W + 0.02 - n[i][0], mx)); my = Math.max(-0.02 - n[i][1], Math.min(1.02 - n[i][1], my)) })
                            ks.forEach(function (i) { if (n[i]) { n[i][0] += mx; n[i][1] += my } })
                            inspector.tiltPins = n; inspector.tiltTry()
                        }
                        MouseArea { id: tiltAll; anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true       // the canvas stays still
                                    property real lx: 0
                                    property real ly: 0
                                    property bool held: false
                                    property bool went: false
                                    // inside the four corners (not on a dot): the whole shape moves
                                    function inside(x, y) {
                                        if (!tiltLayer.q) return false
                                        var c = ["p", "a", "d", "b"].map(function (k) { return tiltLayer.px(tiltLayer.where(k)) }), odd = false
                                        for (var i = 0, j = 3; i < 4; j = i++)
                                            if ((c[i].y > y) !== (c[j].y > y) && x < (c[j].x - c[i].x) * (y - c[i].y) / (c[j].y - c[i].y) + c[i].x) odd = !odd
                                        return odd
                                    }
                                    cursorShape: held || inside(mouseX, mouseY) ? Qt.SizeAllCursor : Qt.ArrowCursor
                                    onPressed: (m) => { held = m.button === Qt.LeftButton && inside(m.x, m.y); went = false; lx = m.x; ly = m.y }
                                    onPositionChanged: (m) => { if (!held) return
                                                                tiltLayer.shift("all", m.x - lx, m.y - ly); lx = m.x; ly = m.y; went = true }
                                    onReleased: { if (held && went) inspector.tiltApply(); held = false }
                                    onWheel: (w) => { var p = mapToItem(canvasFlick, w.x, w.y); canvasArea.zoomAt(p.x, p.y, w.angleDelta.y > 0 ? 1.15 : 1 / 1.15) } }
                        Canvas {
                            anchors.fill: parent
                            property var key: [tiltLayer.q, tiltLayer.fit, overlay.sw, overlay.sh, overlay.sx, overlay.sy, tiltLayer.on]
                            onKeyChanged: requestPaint()
                            onPaint: {
                                var g = getContext("2d"); g.reset()
                                if (!tiltLayer.on || !tiltLayer.q) return
                                var q = tiltLayer.q, f = tiltLayer.fit, i
                                function line(a, b, col, w) {
                                    var s = tiltLayer.px(a), e = tiltLayer.px(b)
                                    g.beginPath(); g.moveTo(s.x, s.y); g.lineTo(e.x, e.y)
                                    if (w > 1.5) { g.strokeStyle = S.bg; g.lineWidth = w + 2; g.stroke() }
                                    g.strokeStyle = col; g.lineWidth = w; g.stroke()
                                }
                                function dashes(a, b) {
                                    var s = tiltLayer.px(a), e = tiltLayer.px(b), n = Math.max(1, Math.round(Math.hypot(e.x - s.x, e.y - s.y) / 10))
                                    for (var j = 0; j < n; ++j) line([a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n],
                                                                     [a[0] + (b[0] - a[0]) * (j + 0.55) / n, a[1] + (b[1] - a[1]) * (j + 0.55) / n], S.accent, 2)
                                }
                                if (f) {                       // the flat grid the match sees, lying on the picture
                                    var W2 = Tilt.warp([].concat.apply([], f)), at = function (x, y) { return Tilt.warped(W2, (x + 1) / 2, (y + 1) / 2) }
                                    for (i = -1; i < 1.01; i += 0.5) { line(at(i, -1), at(i, 1), S.accentHi, 1); line(at(-1, i), at(1, i), S.accentHi, 1) }
                                }
                                dashes(q.a, tiltLayer.across); dashes(q.b, tiltLayer.across)
                                line(q.p, q.a, S.accent, 3); line(q.p, q.b, S.accent, 3)
                            }
                        }
                        Repeater {
                            id: tiltDots
                            model: tiltLayer.on ? [{ k: "a", n: "End of the first line" }, { k: "b", n: "End of the second line" }, { k: "d", n: "Last corner" }, { k: "p", n: "First corner" }] : []
                            Rectangle {                     // a ring, so the corner under it can be seen
                                id: tdot
                                required property var modelData
                                readonly property bool pin: modelData.k === "p"
                                readonly property var c: tiltLayer.px(tiltLayer.where(modelData.k))
                                width: pin ? 26 : 20; height: width; radius: width / 2
                                x: c.x - width / 2; y: c.y - height / 2
                                color: "transparent"; border.color: tdm.pressed || activeFocus ? S.white : S.accent; border.width: pin ? 4 : 3
                                opacity: modelData.k === "d" && tiltLayer.q && !tiltLayer.q.d ? 0.6 : 1
                                Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: S.white }
                                activeFocusOnTab: true
                                Accessible.role: Accessible.Slider; Accessible.name: modelData.n
                                Keys.onPressed: (e) => {              // Tab to a dot, arrows move it by a pixel (Shift: ten)
                                    var s = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
                                    var d = e.key === Qt.Key_Left ? [-s, 0] : e.key === Qt.Key_Right ? [s, 0] : e.key === Qt.Key_Up ? [0, -s] : e.key === Qt.Key_Down ? [0, s] : null
                                    if (!d) return
                                    e.accepted = true; tiltLayer.shift(modelData.k, d[0], d[1]); tiltKeys.restart()
                                }
                                MouseArea {
                                    id: tdm
                                    anchors.fill: parent; anchors.margins: -5
                                    preventStealing: true; hoverEnabled: true
                                    cursorShape: pressed ? Qt.BlankCursor : Qt.PointingHandCursor
                                    property real lx: 0
                                    property real ly: 0
                                    property bool went: false
                                    onPressed: (m) => { var p = mapToItem(tiltLayer, m.x, m.y); lx = p.x; ly = p.y; went = false; tdot.forceActiveFocus() }
                                    onPositionChanged: (m) => { if (!pressed) return
                                                                var p = mapToItem(tiltLayer, m.x, m.y); if (p.x === lx && p.y === ly) return
                                                                tiltLayer.shift(tdot.modelData.k, p.x - lx, p.y - ly); lx = p.x; ly = p.y; went = true }
                                    onReleased: if (went) inspector.tiltApply()
                                }
                                UiTip { text: tdot.modelData.n; hovered: tdm.containsMouse && !tdm.pressed }
                            }
                        }
                        Timer { id: tiltKeys; interval: 400; onTriggered: inspector.tiltApply() }
                    }
                    // arrow keys nudge the selected item by one screen pixel (Shift: ten)
                    Keys.onPressed: (event) => {
                        if (win.selId === "" || overlay.drag !== null) return
                        var step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
                        var dx = 0, dy = 0
                        if (event.key === Qt.Key_Left) dx = -step
                        else if (event.key === Qt.Key_Right) dx = step
                        else if (event.key === Qt.Key_Up) dy = -step
                        else if (event.key === Qt.Key_Down) dy = step
                        else return
                        // S3k: every selected item moves together
                        var lm = {}
                        win.selIds.forEach(function (id) { var r = overlay.rectOf(id); if (r !== null)
                            lm[id] = overlay.clampRect({ x: r.x + dx * overlay.k / overlay.sw, y: r.y + dy * overlay.k / overlay.sh, w: r.w, h: r.h, rot: overlay.rotOf(id) }, id) })
                        overlay.commitAll(lm)
                        event.accepted = true
                    }
                }
            }
        }

        Rectangle {                             // S3: a Library theme is only being shown
            visible: Studio.previewPath !== ""
            x: canvasFlick.x; y: 2; height: 20; width: pvText.implicitWidth + 20; radius: 10; color: S.warn
            Text { id: pvText; anchors.centerIn: parent; text: "Preview only: click it again in the Library to open it"; color: S.bg; font.pixelSize: S.fsSmall; font.bold: true }
        }
        Column {
            visible: !Studio.hasDoc && Studio.previewPath === ""
            anchors.centerIn: canvasFlick
            width: canvasFlick.width * 0.6; spacing: S.sp3
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                   text: "No theme open"; color: S.text; font.pixelSize: S.fsLarge; font.bold: true }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                   text: "Start a new one, or open one you have saved."; color: S.dim; font.pixelSize: S.fs }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: S.sp2
                UiButton { label: "New theme"; primary: true; tip: H.tip("newtheme"); onClicked: { win.leftOpen = true; panel.home(); panel.go("newtheme") } }
                UiButton { label: "Open the Library"; tip: H.tip("library"); onClicked: { win.leftOpen = true; panel.home(); panel.go("library") } }
            }
        }

        // ---- S2: layers (front first). Click selects; Back / Front move it behind or in front ----
        // S3: each card shows where the item is on the screen, its layer number in large, and the strip folds away
        Item {
            id: layers
            visible: Studio.hasDoc
            property bool folded: false
            x: 24; y: canvasFlick.y + canvasFlick.height + 12
            width: canvasArea.availW; height: canvasArea.layersH - 12
            readonly property var order: {
                var arr = []
                for (var i = 0; i < win.shapes.length; ++i) if (win.shapes[i].id !== "viewport") arr.push({ o: win.shapes[i], n: i })
                arr.sort(function (a, b) { return ((b.o.z || 0) - (a.o.z || 0)) || (a.n - b.n) })
                return arr.map(function (e) { return e.o })
            }
            Row {
                id: layHeadRow
                spacing: S.sp3; height: 26
                Rectangle {
                    width: 26; height: 26; radius: 13; color: lfold.containsMouse ? S.hover : S.row; border.color: S.line
                    Text { anchors.centerIn: parent; text: layers.folded ? "▸" : "▾"; color: S.text; font.pixelSize: S.fs }
                    MouseArea { id: lfold; anchors.fill: parent; hoverEnabled: true; onClicked: layers.folded = !layers.folded }
                    UiKey { name: "Layers"; on: layers.folded ? "no" : "yes"; onPress: layers.folded = !layers.folded }
                    UiTip { text: layers.folded ? "Show the layers" : "Fold the layers away"; hovered: lfold.containsMouse }
                }
                Text { id: layHead; anchors.verticalCenter: parent.verticalCenter; text: "Layers (" + layers.order.length + " item" + (layers.order.length === 1 ? "" : "s") + ", front first)"
                       color: S.text; font.pixelSize: S.fsHead; font.bold: true }
                UiInfo { anchors.verticalCenter: parent.verticalCenter; tip: H.tip("layers") }
            }
            Text { visible: !layers.folded && layers.order.length === 0; y: 34; text: "Nothing placed yet: click or drag a part from Parts."; color: cDim; font.pixelSize: S.fs }
            ListView {
                interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
                UiScrollBar { target: layList; horizontal: true }
                id: layList
                visible: !layers.folded
                y: 32; width: parent.width; height: parent.height - 32
                orientation: ListView.Horizontal
                spacing: S.sp2; clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: layers.order
                delegate: Rectangle {
                    id: lcard
                    required property var modelData
                    required property int index
                    readonly property bool sel: win.selId === modelData.id
                    readonly property int num: layers.order.length - index
                    width: 250; height: layList.height
                    radius: S.radius
                    color: sel ? S.accentDim : (lcm.containsMouse ? S.hover : S.row)
                    border.color: sel ? cAccent : cLine; border.width: sel ? 2 : 1
                    MouseArea { id: lcm; anchors.fill: parent; hoverEnabled: true; onClicked: win.selId = lcard.modelData.id }
                    UiKey { name: "Layer " + (lcard.modelData.type || ""); on: win.selId === lcard.modelData.id ? "yes" : "no"; onPress: win.selId = lcard.modelData.id }
                    // layer number, big
                    Rectangle {
                        x: 8; y: 8; width: 34; height: 34; radius: 17
                        color: lcard.sel ? cAccent : S.panel2; border.color: S.line
                        Text { anchors.centerIn: parent; text: lcard.num; color: S.text; font.pixelSize: S.fs; font.bold: true }
                    }
                    Column {
                        x: 50; y: 8; width: parent.width - 50 - 84; spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: M.itemName(lcard.modelData); color: cText; font.pixelSize: S.fs; font.bold: true }
                        Text { width: parent.width; elide: Text.ElideRight; color: cDim; font.pixelSize: S.fsSmall
                               text: lcard.index === 0 ? "Front (layer " + lcard.num + " of " + layers.order.length + ")"
                                     : (lcard.num === 1 ? "Back (layer 1 of " + layers.order.length + ")" : "Layer " + lcard.num + " of " + layers.order.length) }
                        Text { width: parent.width; elide: Text.ElideRight; text: M.zoneOf(lcard.modelData, win.pxW / win.pxH); color: cDim; font.pixelSize: S.fsSmall }
                    }
                    // where it is on the screen
                    Rectangle {
                        id: mini
                        anchors.right: parent.right; anchors.rightMargin: S.sp2; y: 10
                        width: 74; height: Math.max(18, Math.min(50, width * win.pxH / win.pxW)); color: S.black; border.color: S.line
                        Rectangle {
                            x: Math.max(0, lcard.modelData.x) * mini.width; y: Math.max(0, lcard.modelData.y) * mini.height
                            width: Math.max(3, Math.min(1, lcard.modelData.w) * mini.width); height: Math.max(3, Math.min(1, lcard.modelData.h) * mini.height)
                            color: lcard.sel ? cAccent : S.dim; opacity: 0.9
                        }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.bottom: parent.bottom; anchors.bottomMargin: S.sp2
                        spacing: S.sp2
                        BarButton { label: "▼ Back"; enabled: lcard.index < layers.order.length - 1; tip: H.tip("layerorder")
                                    onClicked: { win.selId = lcard.modelData.id; Layouts.moveLayer(lcard.modelData.id, -1) } }
                        BarButton { label: "▲ Front"; enabled: lcard.index > 0; tip: H.tip("layerorder")
                                    onClicked: { win.selId = lcard.modelData.id; Layouts.moveLayer(lcard.modelData.id, 1) } }
                    }
                }
            }
        }

        Text {
            x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
            width: parent.width - 48; elide: Text.ElideRight
            color: cDim; font.pixelSize: S.fs
            text: (prof.name || "") + ", " + win.pxW + " x " + win.pxH + " px, "
                  + (prof.width_mm || 0) + " x " + (prof.height_mm || 0) + " mm, "
                  + (win.realSize ? "Real size (monitor " + Screen.pixelDensity.toFixed(2) + " px/mm, so check with a ruler)"
                                  : "Fit " + Math.round(canvasArea.k * 100) + " %")
                  + (Math.abs(canvasArea.zoom - 1) > 0.01 ? ", zoomed " + Math.round(canvasArea.zoom * 100) + " % (wheel to zoom, hold the middle button and drag to move round, Fit to go back)" : "")
        }
    }

    // ================================================================= S3: Test Drive tab (over the canvas and the settings panel)
    Loader {                                // built the first time Test Drive is opened
        id: testDriveTab
        property bool used: false
        active: used
        visible: win.testDrive && Studio.hasDoc
        onVisibleChanged: if (visible) used = true
        z: 30
        x: win.leftEdge; y: topBar.height
        width: parent.width - win.leftEdge; height: parent.height - topBar.height - statusBar.height
        source: "TestDrive.qml"
        onLoaded: {
            item.prof = Qt.binding(function () { return win.prof })
            item.pxW = Qt.binding(function () { return win.pxW })
            item.pxH = Qt.binding(function () { return win.pxH })
            item.selId = Qt.binding(function () { return win.selId })
            item.paused = Qt.binding(function () { return fullPreview.visible })
        }
        function showMe(where) { used = true; return item.showMe(where) }
        Connections { target: testDriveTab.item; ignoreUnknownSignals: true
            function onBackToEdit(itemId) { win.closeTestDrive(itemId) }
            function onFullScreen() { fullPreview.show() }
            function onRunChecks() { checkRunner.run(null) } }
    }
    Connections {
        target: Studio
        function onDocChanged() { if (!Studio.hasDoc) win.testDrive = false }
    }

    // S3: one run of the standards checks on the canvas screen: a day picture, then a night picture (the simulator
    // switches the car's lights on, so the Head Unit's own night look is what gets measured), then the results.
    // The canvas is used (not the Test Drive view) so a preview screen or an open menu never changes the result.
    Item {
        id: checkRunner
        property bool busy: false
        property var after: null
        property var saved: null
        property bool nightPass: false
        readonly property real ppm: win.pxW / Math.max(1, prof.width_mm || 344)
        function lights(d, low) { var on = Drive.playing; Drive.set("dimmer", d); Drive.set("lowbeam", low); if (on) Drive.play() }     // setting one stops a drive: it goes on
        function run(cb) {
            if (busy || !Studio.hasDoc) return
            busy = true
            after = cb || null
            saved = { night: Studio.nightView, active: Drive.active, dimmer: Drive.values.dimmer || 0, lowbeam: Drive.values.lowbeam === true }
            if (Studio.nightView) Studio.setNightView(false)       // day colours in their own place
            Drive.active = true
            lights(0, false)
            Checks.begin()
            nightPass = false
            settle.restart()                                        // colours fade over 400 ms: let them finish
        }
        Timer { id: settle; interval: 900; onTriggered: checkRunner.grab() }
        function grab() {
            var night = nightPass
            var ok = canvasScreen.grabToImage(function (r) { checkRunner.measured(night, r.image) }, Qt.size(win.pxW, win.pxH))
            if (!ok) measured(night, null)                          // no picture: sizes are still measured
        }
        function measured(night, img) {
            Checks.measure(canvasScreen, img, night, ppm, prof.viewing_mm || 750)
            if (!night) {
                lights(160, true)   // lights on: the Head Unit's night look
                nightPass = true
                settle.restart()
                return
            }
            lights(saved.dimmer, saved.lowbeam)
            if (!Drive.playing) Drive.active = saved.active
            if (saved.night) Studio.setNightView(true)
            Checks.finish()
            busy = false
            var cb = after
            after = null
            if (cb) cb()
        }
    }

    TipBubble {}

    // ================================================================= the Model editor: a page of its own over everything
    Loader {
        id: modelsPage
        anchors.fill: parent; z: 80
        active: win.modelsOpen
        source: "ModelEditor.qml"
        onStatusChanged: if (status === Loader.Error) win.modelsOpen = false
        Connections { target: modelsPage.item; ignoreUnknownSignals: true
            function onClosed() { win.modelsOpen = false }
            function onHelp(id) { win.modelsOpen = false; win.leftOpen = true; win.tab = "help"; helpPanel.show(id) } }
    }

    // ================================================================= S3: Screen drop-down (top bar)
    MouseArea {                                 // a click anywhere else closes it
        anchors.fill: parent; z: 59
        visible: screenMenu.visible
        onClicked: { screenMenu.visible = false; screenMenu.customOpen = false }
    }
    Rectangle {
        id: screenMenu
        visible: false
        z: 60
        property bool customOpen: false
        // drops down from the button: measured on every click (the top bar is laid out after start-up)
        function openUnder(btn) {
            if (visible) { visible = false; return }
            var p = btn.mapToItem(win.contentItem, 0, btn.height)
            x = Math.max(4, Math.min(p.x, win.width - width - 8))
            y = p.y + 4
            visible = true
            Qt.callLater(function () { screenMenu.goTo(Math.max(0, Profiles.list.findIndex(function (o) { return o.id === Studio.profileId }))) })
        }
        // the keys go into the open list (arrows, Home, End, Enter) and Esc closes it
        function goTo(i) {
            i = (i + smList.count) % smList.count
            smList.positionViewAtIndex(i, ListView.Contain)
            var it = smList.itemAtIndex(i); if (it) it.keyItem.forceActiveFocus()
        }
        x: 4; y: topBar.height - 2
        width: 340; height: Math.min(9, smList.count) * 40 + 8
        radius: S.radius; color: S.panel2; border.color: S.accent
        onVisibleChanged: if (!visible) customOpen = false
        ListView {
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: smList }
            id: smList
            anchors.fill: parent; anchors.margins: S.sp1; clip: true; boundsBehavior: Flickable.StopAtBounds
            model: screenMenu.visible ? Profiles.list.concat([{ id: "__custom", name: "Custom resolution…", custom_row: true }]) : []
            delegate: Rectangle {
                required property var modelData
                required property int index
                property alias keyItem: smk
                width: ListView.view.width; height: 40; radius: S.radius
                readonly property bool cur: modelData.id === Studio.profileId
                color: cur ? S.accentDim : (smm.containsMouse ? S.hover : "transparent")
                Text { x: 10; y: 4; width: parent.width - 20; elide: Text.ElideRight; text: parent.modelData.name; color: parent.modelData.custom_row ? S.accentHi : S.text; font.pixelSize: S.fs }
                Text { visible: parent.cur; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "✓"; color: S.text; font.pixelSize: S.fs }
                Text { x: 10; y: 22; visible: !parent.modelData.custom_row; width: parent.width - 20; elide: Text.ElideRight; color: S.faint; font.pixelSize: S.fsSmall
                       text: parent.modelData.custom_row ? "" : parent.modelData.width_px + " x " + parent.modelData.height_px + ", " + parent.modelData.diagonal_in + " in" + (parent.modelData.custom ? ", yours" : "") }
                MouseArea {
                    id: smm; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        if (parent.modelData.custom_row) { screenMenu.customOpen = !screenMenu.customOpen; return }
                        if (Studio.hasDoc) Studio.setProfile(parent.modelData.id)
                        screenMenu.visible = false
                    }
                }
                UiKey { id: smk; roving: true; stop: parent.cur; name: parent.modelData.name; role: Accessible.MenuItem; onPress: smm.clicked(null)
                        onGo: (by) => screenMenu.goTo(parent.index + by); onEdge: (by) => screenMenu.goTo(by < 0 ? 0 : -1) }
            }
        }
        // the custom screen pops out sideways
        Rectangle {
            visible: screenMenu.customOpen
            x: screenMenu.x + parent.width + 6 + width < win.width ? parent.width + 6 : -width - 6
            y: parent.height - height
            width: 500; height: 92; radius: S.radius; color: S.panel2; border.color: S.accent
            Text { x: 12; y: 8; text: "Custom screen"; color: S.text; font.pixelSize: S.fs; font.bold: true }
            Row {
                x: 12; y: 34; spacing: S.sp2
                UiField { tip: H.tip("screen"); id: cW; width: 120; label: "W"; labelW: 18; suffix: "px"; numeric: true; placeholder: "1280" }
                UiField { tip: H.tip("screen"); id: cH; width: 120; label: "H"; labelW: 18; suffix: "px"; numeric: true; placeholder: "720" }
                UiField { tip: H.tip("screen"); id: cD; width: 120; label: "⌀"; labelW: 18; suffix: "in"; numeric: true; placeholder: "10.1" }
                UiButton { tip: H.tip("screen");
                    label: "Use"; primary: true
                    enabled: (parseInt(cW.text) || 0) >= 320 && (parseInt(cH.text) || 0) >= 200 && (Number(cD.text) || 0) >= 3
                    onClicked: {
                        var w = parseInt(cW.text), h = parseInt(cH.text), d = Number(cD.text)
                        var id = Profiles.addCustom(w + " x " + h + "  " + d + " in", d, w, h, 0, 0, 0)
                        if (id !== "" && Studio.hasDoc) Studio.setProfile(id)
                        screenMenu.visible = false
                    }
                }
            }
            Text { x: 12; y: 72; text: Profiles.lastError; visible: Profiles.lastError !== ""; color: S.warn; font.pixelSize: S.fsSmall }
        }
    }

    // ================================================================= S3: full-screen preview with the floating test menu
    FullPreview {
        id: fullPreview
        prof: win.prof
        pxW: win.pxW; pxH: win.pxH
    }

    // ================================================================= status bar
    Rectangle {
        id: statusBar
        x: 0; y: parent.height - height; width: parent.width; height: 36
        color: cPanel
        Rectangle { width: parent.width; height: 1; color: cLine }
        LimitBar { id: limitBar; visible: Studio.hasDoc && !(win.tab === "file" && panel.page === "newtheme")      // there it would still be the open theme's
                   load: win.themeLoad; src: win.madeFor.src
                   anchors.right: parent.right; anchors.rightMargin: S.sp4; anchors.verticalCenter: parent.verticalCenter }
        Text {
            x: 20; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 60 - (limitBar.visible ? limitBar.width : 0); elide: Text.ElideRight
            text: checkRunner.busy ? "Checking the theme on the real screen, by day and at night…" : Studio.status
            color: cDim; font.pixelSize: S.fs
            // S3v: a message ("Changed", "Undone" ...) fades 3 s after it shows; a running check stays
            opacity: checkRunner.busy || statusShow.running ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400 } }
            onTextChanged: statusShow.restart()
            Timer { id: statusShow; interval: 3000; running: true }
        }
    }

    // ================================================================= parts
    // plugin trial: these pieces now take every colour, size and corner from UiStyle.js, the same as the shared
    // Ui* kit (they used to write the S2 colours out by hand), so the File panel and top bar match the settings panel
    component BarButton: UiButton { tight: true }

    // a folded side panel: a thin strip with an arrow that opens it again
    component SideStrip: Rectangle {
        id: ss
        property string arrow: "\u00BB"
        property string tip: ""
        signal open()
        width: 24
        color: ssm.containsMouse ? S.hover : S.panel
        border.color: S.line
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: S.sp2; text: ss.arrow; color: S.text; font.pixelSize: S.fsLarge }
        MouseArea { id: ssm; anchors.fill: parent; hoverEnabled: true; onClicked: ss.open() }
        UiKey { name: "Open the panel"; onPress: ss.open() }
        UiTip { text: ss.tip; hovered: ssm.containsMouse }
    }
    // the edge between a side panel and the canvas: drag it to resize the panel
    component Splitter: Item {
        id: sp
        signal dragTo(real gx)
        width: 8
        z: 20
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: spm.containsMouse || spm.pressed ? 3 : 0; height: parent.height; color: S.accent }
        MouseArea {
            id: spm
            anchors.fill: parent; hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            onPositionChanged: (m) => { if (pressed) sp.dragTo(mapToItem(null, m.x, 0).x) }
        }
        UiTip { text: H.tip("panels"); hovered: spm.containsMouse && !spm.pressed }
    }

    component Sep: Rectangle { visible: win.width >= 1400; width: 1; height: S.sp6; color: S.line; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }

    // one line of the File pages: a card like every drop-down row and part, or (accent, no arrow) the page's main button
    component MenuRow: Item {
        id: mr
        property string label: ""
        property string hint: ""
        property bool arrow: false
        property bool marked: false              // the one in use now
        property bool accent: false              // with an arrow: a page to go to first; without: the page's main action, a button
        readonly property bool act: accent && !arrow
        property real inset: 12
        property bool warn: false
        property bool lit: false                 // being previewed (Library)
        property string shot: ""                 // a picture in front of the words (Library)
        property string tip: ""
        signal clicked()
        signal doubleClicked()
        width: parent ? parent.width : 400
        height: act ? S.ctrlH + S.sp2 + (hint !== "" ? mrHint.height + S.sp1 : 0) + S.sp1 : cardBox.height + 2
        opacity: enabled ? 1 : 0.4
        UiButton {
            id: mrBtn
            visible: mr.act
            x: mr.inset; y: S.sp2; label: mr.label; primary: true; warn: mr.warn; enabled: mr.enabled; tip: mr.tip
            maxW: mr.width - 2 * mr.inset
            onClicked: mr.clicked()
        }
        Text { id: mrHint; visible: mr.act && mr.hint !== ""; x: mr.inset; y: S.sp2 + S.ctrlH + S.sp1; width: mr.width - 2 * mr.inset; wrapMode: Text.WordWrap
               text: mr.hint; color: mr.warn ? S.warn : S.dim; font.pixelSize: S.fsSmall }
        Rectangle {
            id: cardBox
            visible: !mr.act
            x: mr.inset; width: mr.width - 2 * mr.inset; height: Math.max(S.rowH, words.height + 14); radius: S.radius
            color: mrMa.pressed ? S.btnPress : (mrMa.containsMouse ? S.hover : S.row)
            border.color: mr.marked ? S.accent : (mr.lit ? S.warn : S.line); border.width: mr.marked || mr.lit ? 2 : 1
            Column {
                id: words
                x: mr.shot !== "" ? 98 : 12; width: parent.width - 36 - x; anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { width: parent.width; elide: Text.ElideRight; text: mr.label; color: mr.accent ? S.accentHi : S.text; font.pixelSize: S.fs; font.bold: true }
                Text { visible: mr.hint !== ""; width: parent.width; wrapMode: Text.WordWrap; text: mr.hint
                       color: mr.warn ? S.warn : S.dim; font.pixelSize: S.fsSmall }
            }
            Rectangle { visible: mr.shot !== ""; x: 8; anchors.verticalCenter: parent.verticalCenter; width: 80; height: 48; radius: 3; color: S.bg; clip: true
                        Image { anchors.fill: parent; source: mr.shot; fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true } }
            Text { visible: mr.arrow; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
                   text: "›"; color: S.text; font.pixelSize: S.fsLarge }
            Text { visible: mr.marked; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
                   text: "✓"; color: S.accent; font.pixelSize: S.fs; font.bold: true }
            MouseArea { id: mrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mr.clicked(); onDoubleClicked: mr.doubleClicked() }
            UiKey { name: mr.label + (mr.hint !== "" ? ", " + mr.hint : ""); onPress: mr.clicked(); onOpen: mr.doubleClicked() }
            UiTip { text: mr.tip; hovered: mrMa.containsMouse }
        }
    }

    // a heading inside the File panel: the kit's section-heading type (sentence case, bold)
    component SectionHead: Text {
        width: parent ? parent.width : 400
        leftPadding: 12; topPadding: S.sp4; bottomPadding: S.sp1
        color: S.dim; font.pixelSize: S.fsHead; font.bold: true
    }

    component InfoText: Text {
        width: parent ? parent.width : 400
        leftPadding: 12; rightPadding: 12; topPadding: S.sp2; bottomPadding: S.sp2
        wrapMode: Text.WordWrap
        color: S.dim; font.pixelSize: S.fs
    }

    // a labelled text box (the kit's UiField, with the File panel's side margins). done() on Enter or leaving it.
    component Field: Item {
        id: fd
        property string label: ""
        property alias text: uf.text
        property string placeholder: ""
        property bool numeric: false
        property string tip: ""
        signal done()
        width: parent ? parent.width : 400
        height: uf.height + S.sp3
        UiField { id: uf; x: 12; y: S.sp1; width: parent.width - 24
                  label: fd.label; placeholder: fd.placeholder; tip: fd.tip
                  validator: fd.numeric ? posNum : null              // sizes: no minus sign
                  RegularExpressionValidator { id: posNum; regularExpression: /^[0-9]*\.?[0-9]*$/ }
                  onDone: fd.done() }
    }

    // S3v: the pipette. A colour picker's pipette button froze a picture of this window (Studio.startPipette); this
    // cover shows it with a loupe and the colour under the pointer. Click: use it. Right-click or Esc: cancel.
    Item {
        id: pipette
        anchors.fill: parent
        z: 100000
        visible: Studio.pipetteOn
        onVisibleChanged: if (visible) forceActiveFocus()
        focus: visible
        Keys.onEscapePressed: Studio.endPipette("")
        property real px: -1000
        property real py: -1000
        readonly property string col: Studio.pipetteOn && px >= 0 ? Studio.colourAt(px, py) : ""
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor
            onPositionChanged: (m) => { pipette.px = m.x; pipette.py = m.y }
            onEntered: { pipette.px = mouseX; pipette.py = mouseY }
            onClicked: (m) => { if (m.button === Qt.RightButton) { Studio.endPipette(""); return }
                                Studio.endPipette(Studio.colourAt(m.x, m.y)) }
            onWheel: (w) => w.accepted = true
        }
        // the loupe: the colour, its code, and how to leave
        Rectangle {
            visible: pipette.col !== ""
            x: Math.min(pipette.width - width - 8, pipette.px + 22)
            y: Math.min(pipette.height - height - 8, pipette.py + 22)
            width: 190; height: 64; radius: S.radius
            color: S.tipBg; border.color: S.line
            Rectangle { x: 8; y: 8; width: 48; height: 48; radius: 6; color: pipette.col || "transparent"; border.color: S.white; border.width: 2 }
            Column {
                x: 66; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { text: pipette.col; color: S.text; font.pixelSize: S.fs; font.family: "monospace"; font.bold: true }
                Text { text: "Click to use it"; color: S.dim; font.pixelSize: S.fsSmall }
                Text { text: "Esc or right-click: cancel"; color: S.faint; font.pixelSize: S.fsSmall }
            }
        }
        Rectangle {                           // a hint at the top while it is on
            anchors.horizontalCenter: parent.horizontalCenter; y: 10
            width: pipHint.implicitWidth + S.sp4 * 2; height: 30; radius: S.radius; color: S.tipBg; border.color: S.accent
            Text { id: pipHint; anchors.centerIn: parent; color: S.text; font.pixelSize: S.fsSmall
                   text: "Pipette: click any colour on the Studio to use it" }
        }
    }
}
