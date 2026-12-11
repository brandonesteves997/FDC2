import QtQuick
import QtQuick.Window
import E85
import "ItemModel.js" as M
import "UiStyle.js" as S
import "HelpText.js" as H

// E85 Theme Studio. S1: canvas, screens and files. S2: layout and items.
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
    title: "E85 Theme Studio" + (Studio.hasDoc ? " - " + Studio.docName + (Studio.dirty ? " *" : "") : "")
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

    property bool realSize: false
    // S2: side panels can be dragged wider or narrower at their inner edge, and folded to a thin strip
    property real leftW: 330
    property real rightW: 360
    property bool leftOpen: true
    property bool rightOpen: true
    readonly property real stripW: 22
    readonly property real leftEdge: leftOpen ? leftW : stripW
    readonly property real rightEdge: !Studio.hasDoc ? 0 : (rightOpen ? rightW : stripW)     // hidden until a theme is open
    property string tab: "file"             // parts | file | help (starts on FILE; PARTS appears once a theme is open)
    property bool snapOn: true              // S2: snap to screen edges, centre lines and other items (hold Alt to place freely)
    property bool zonesOn: false            // S2: show the layout zones on the canvas
    property string selId: ""               // S2: item selected on the canvas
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
    // select an item (its settings open on the right)
    function editItem(id) {
        if (!Studio.hasDoc || id === "" || id === "viewport") return
        selId = id
    }
    // add a part from the gallery; cx, cy = where its centre goes (stage fractions), or -1 for its usual place
    function addItem(p, cx, cy) {
        if (!Studio.hasDoc) return
        var n = M.newItemProps(p), r = M.defaultRect(p.type, win.pxW / win.pxH)
        if (cx >= 0) {
            r.x = Math.max(0, Math.min(1 - r.w, cx - r.w / 2))
            r.y = Math.max(0, Math.min(1 - r.h, cy - r.h / 2))
        }
        Layouts.setSnap(false)
        var id = Layouts.placeWidget(n.type, r.x, r.y, r.w, r.h, n.shape, n.bare, n.style, n.clip, n.fade)
        if (id !== "" && Object.keys(n.cluster).length > 0) Layouts.updateWidget(id, { cluster: n.cluster })
        Layouts.setSnap(true)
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
    readonly property var prof: Studio.profile
    readonly property int pxW: prof.width_px || 3840
    readonly property int pxH: prof.height_px || 1100

    // ---- keyboard ----
    Shortcut { sequence: StandardKey.Undo; onActivated: Studio.undo() }
    Shortcut { sequence: StandardKey.Redo; onActivated: Studio.redo() }
    Shortcut { sequence: "Ctrl+Y"; onActivated: Studio.redo() }
    Shortcut { sequence: "Esc"; onActivated: win.selId = "" }          // close the selected item
    Shortcut { sequence: StandardKey.Save; onActivated: win.doSave("") }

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

        Text {
            id: appName
            x: 20; anchors.verticalCenter: parent.verticalCenter
            text: "E85 Theme Studio"; color: cText; font.pixelSize: 15; font.bold: true
        }
        Text {
            anchors.left: appName.right; anchors.leftMargin: 24; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(80, Math.min(300, parent.width - 1180 - appName.width)); elide: Text.ElideRight
            text: Studio.hasDoc ? Studio.docName + (Studio.dirty ? "  (unsaved)" : "") : "No theme open"
            color: Studio.dirty ? cWarn : cDim; font.pixelSize: 16
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            // grouped left to right: what the theme is for | how the canvas shows it | canvas tools | history and saving
            BarButton { id: screenBtn; label: "Screen: " + (prof.name || "-"); maxW: 200; tip: H.tip("screen"); onClicked: panel.go("screen") }
            BarButton { id: carBtn; label: "Car: " + Studio.vehicleName; maxW: 170; enabled: Studio.hasDoc; tip: H.tip("car"); onClicked: panel.go("car") }
            Segment {
                id: modeSeg
                options: [{ k: "head_unit", n: "Head unit" }, { k: "cluster", n: "Cluster" }]
                current: Studio.hasDoc ? Studio.themeMode : ""
                enabled: Studio.hasDoc
                warnKey: Studio.hasDoc && Studio.themeMode === "cluster" && Studio.clusterMissing.length > 0 ? "cluster" : ""
                tip: H.tip("mode")
                onPicked: (k) => Studio.setThemeMode(k)
            }
            Sep {}
            Segment {
                id: daySeg
                options: [{ k: "day", n: "Day" }, { k: "night", n: "Night" }]
                current: Studio.nightView ? "night" : "day"
                enabled: Studio.hasDoc
                tip: H.tip("daynight")
                onPicked: (k) => Studio.setNightView(k === "night")
            }
            Segment {
                id: fitSeg
                options: [{ k: "fit", n: "Fit" }, { k: "real", n: "Real size" }]
                current: win.realSize ? "real" : "fit"
                tip: H.tip("fit")
                onPicked: (k) => win.realSize = k === "real"
            }
            Sep {}
            BarButton { id: snapBtn; label: "Snap"; active: win.snapOn; tip: H.tip("snap"); onClicked: win.snapOn = !win.snapOn }
            BarButton { id: zonesBtn; label: "Zones"; active: win.zonesOn; tip: H.tip("zones"); onClicked: win.zonesOn = !win.zonesOn }
            Sep {}
            BarButton { id: undoBtn; label: "Undo"; enabled: Studio.canUndo; tip: H.tip("undo"); onClicked: Studio.undo() }
            BarButton { label: "Redo"; enabled: Studio.canRedo; tip: H.tip("undo"); onClicked: Studio.redo() }
            BarButton { id: saveBtn; label: "Save"; enabled: Studio.hasDoc; active: Studio.dirty; tip: H.tip("save"); onClicked: win.doSave("") }
            BarButton { id: helpBtn; label: "?"; tip: "Help: every tool explained"; onClicked: win.tab = "help" }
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
        function back() { armed = ""; if (stack.length > 1) stack = stack.slice(0, stack.length - 1) }
        function home() { armed = ""; stack = ["root"] }
        readonly property var titles: ({ root: "THEME", library: "LIBRARY", old: "OLD THEMES", screen: "SCREEN",
                                         newprofile: "NEW SCREEN PROFILE", car: "CAR", details: "THEME DETAILS",
                                         saveas: "SAVE", usb: "EXPORT TO USB", libitem: "THEME FILE", newtheme: "NEW THEME" })
        // opening something else while there are unsaved changes needs a second tap
        function guarded(key, action) {
            if (!Studio.dirty || armed === key) { armed = ""; action(); return }
            armed = key
        }

        // S2: two tabs - PARTS (the gallery) and FILE (Library, screen, car, save, export)
        Row {
            id: tabRow
            width: parent.width - 1 - 30; height: 40
            Repeater {
                model: Studio.hasDoc ? [ { k: "parts", n: "PARTS" }, { k: "file", n: "FILE" }, { k: "help", n: "HELP" } ]
                                     : [ { k: "file", n: "FILE" }, { k: "help", n: "HELP" } ]
                Rectangle {
                    required property var modelData
                    width: tabRow.width / (Studio.hasDoc ? 3 : 2); height: tabRow.height
                    color: win.tab === modelData.k ? cRowHi : cPanel
                    Text { anchors.centerIn: parent; text: modelData.n; color: win.tab === parent.modelData.k ? cText : cDim
                           font.pixelSize: 12; font.bold: true; font.letterSpacing: 1 }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 3; color: win.tab === parent.modelData.k ? cAccent : cLine }
                    MouseArea { anchors.fill: parent; onClicked: win.tab = parent.modelData.k }
                }
            }
        }
        Rectangle {                                 // fold the left panel away
            x: tabRow.width; width: 30; height: tabRow.height
            color: lfm.containsMouse ? cRowHi : cPanel
            Text { anchors.centerIn: parent; text: "\u00AB"; color: cDim; font.pixelSize: 16 }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 3; color: cLine }
            MouseArea { id: lfm; anchors.fill: parent; hoverEnabled: true; onClicked: win.leftOpen = false }
            UiTip { text: "Fold this panel away (drag its edge to resize it)"; hovered: lfm.containsMouse }
        }

        // header: Back always in the same place
        Rectangle {
            id: head
            visible: win.tab === "file"
            y: tabRow.height
            width: parent.width - 1; height: 48; color: cPanel
            Rectangle {
                id: backBtn
                visible: panel.stack.length > 1
                x: 8; y: 8; width: 72; height: 32; radius: 6
                color: backMa.pressed ? cRowHi : "transparent"
                border.color: cLine
                Text { anchors.centerIn: parent; text: "‹  Back"; color: cText; font.pixelSize: 13 }
                MouseArea { id: backMa; anchors.fill: parent; onClicked: panel.back() }
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: panel.stack.length > 1 ? 92 : 14
                anchors.verticalCenter: parent.verticalCenter
                text: panel.titles[panel.page] || ""; color: cDim; font.pixelSize: 12; font.bold: true; font.letterSpacing: 0.8
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: cLine }
        }

        Flickable {
            id: list
            visible: win.tab === "file"
            anchors.top: head.bottom; anchors.bottom: parent.bottom
            width: parent.width - 1
            contentHeight: pageCol.height + 20
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: pageCol
                width: parent.width
                spacing: 2

                // ---------------- root
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "root"
                    MenuRow { label: "New theme"; hint: "Choose the screen and starting colours"; accent: true; arrow: true; onClicked: panel.go("newtheme") }
                    MenuRow { label: "Library"; hint: Studio.library.length + " saved theme" + (Studio.library.length === 1 ? "" : "s"); arrow: true; onClicked: panel.go("library") }
                    MenuRow { label: "Screen"; hint: (prof.name || "-") + "  ·  " + pxW + " x " + pxH; arrow: true; onClicked: panel.go("screen") }
                    MenuRow { label: "Car"; hint: Studio.vehicleName; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("car") }
                    MenuRow { label: "Theme details"; hint: Studio.hasDoc ? Studio.docName + (Studio.docAuthor !== "" ? "  ·  " + Studio.docAuthor : "") : "No theme open"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("details") }
                    MenuRow { label: "Save"; hint: !Studio.hasDoc ? "No theme open" : (Studio.dirty ? "Unsaved changes" : "Saved"); enabled: Studio.hasDoc; onClicked: win.doSave("") }
                    MenuRow { label: "Save as"; hint: "Save a copy under a new name"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("saveas") }
                    MenuRow { label: "Export to USB"; hint: "Copy this theme to E85/themes on a stick"; arrow: true; enabled: Studio.hasDoc; onClicked: panel.go("usb") }
                    MenuRow { visible: Studio.autosaveTime !== ""; label: "Restore unsaved work"; hint: "Autosaved " + Studio.autosaveTime; accent: true
                              onClicked: panel.guarded("restore", function() { Studio.restoreAutosave() }) }
                    MenuRow { visible: Studio.autosaveTime !== ""; label: panel.armed === "discard" ? "Tap again to throw it away" : "Throw away unsaved work"; hint: "Deletes the autosave copy"
                              onClicked: { if (panel.armed === "discard") { panel.armed = ""; Studio.discardAutosave() } else panel.armed = "discard" } }
                }

                // ---------------- library
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "library"
                    Repeater {
                        model: panel.page === "library" ? Studio.library : []
                        MenuRow {
                            label: modelData.name
                            hint: modelData.problem !== "" ? modelData.problem
                                  : "Made for " + modelData.designedFor + "  ·  " + modelData.modified
                            marked: modelData.file === Studio.docPath
                            warn: modelData.problem !== ""
                            arrow: modelData.file !== Studio.docPath
                            onClicked: { panel.libSel = modelData; panel.go("libitem") }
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
                    InfoText { text: parent.t.name + (parent.isOpen ? "  (open now)" : ""); color: win.cText; font.pixelSize: 17 }
                    MenuRow {
                        visible: !parent.isOpen
                        label: panel.armed === "open" ? "Tap again to open anyway" : "Open"
                        hint: panel.armed === "open" ? "Your unsaved changes to " + Studio.docName + " are lost" : "Show it on the canvas"
                        warn: panel.armed === "open"; accent: true
                        onClicked: { var f = parent.t.file; panel.guarded("open", function() { if (Studio.openFile(f)) panel.home() }) }
                    }
                    MenuRow { label: "Duplicate"; hint: "Save a copy in the Library"; onClicked: { if (Studio.duplicateFile(parent.t.file)) panel.back() } }
                    Field { id: renName; label: "Rename to"; text: parent.t.name }
                    MenuRow { label: "Rename"; hint: "Gives the theme the name above"
                              onClicked: { if (Studio.renameFile(parent.t.file, renName.text)) panel.back() } }
                    MenuRow {
                        label: panel.armed === "del" ? "Tap again to delete" : "Delete"
                        hint: panel.armed === "del" ? "Removes the file from the Library" : (parent.isOpen ? "It stays open, unsaved" : "")
                        warn: panel.armed === "del"
                        onClicked: { if (panel.armed === "del") { panel.armed = ""; if (Studio.deleteFile(parent.t.file)) panel.back() } else panel.armed = "del" }
                    }
                }

                // ---------------- S2: new theme: screen size, resolution, starting colours (named when saved)
                Column {
                    id: nt
                    x: 14; width: parent.width - 28; spacing: 12
                    visible: panel.page === "newtheme"
                    property string size: "14"
                    property string res: "3840x1100"
                    property string colours: "ember"
                    readonly property var sizes: ["5", "5.5", "6", "7", "8", "9", "10.1", "10.25", "11.6", "12.3", "13.3", "14", "15.6", "17.3",
                                                  "19", "21.5", "24", "27", "32", "40"]
                    readonly property var resList: ["800x600", "1024x600", "1024x768", "1280x480", "1280x720", "1280x800", "1366x768", "1440x900",
                                                    "1600x900", "1920x480", "1920x720", "1920x1080", "1920x1200", "2560x720", "2560x1080",
                                                    "2560x1440", "3440x1440", "3840x1080", "3840x1100", "3840x2160"]
                    readonly property int w: res === "custom" ? (parseInt(ntW.text) || 0) : parseInt(res.split("x")[0])
                    readonly property int h: res === "custom" ? (parseInt(ntH.text) || 0) : parseInt(res.split("x")[1])
                    readonly property var pv: Profiles.preview(Number(size), w, h, 0, 0)
                    Item { width: 1; height: 4 }
                    UiDropdown {
                        label: "Screen size"
                        options: nt.sizes.map(function (z) { return { k: z, n: z + " inch" } })
                        current: nt.size
                        onPicked: (k) => nt.size = k
                    }
                    UiDropdown {
                        label: "Resolution"
                        options: nt.resList.map(function (r) { return { k: r, n: r.replace("x", " x ") } }).concat([{ k: "custom", n: "Custom resolution ..." }])
                        current: nt.res
                        onPicked: (k) => nt.res = k
                    }
                    Row {
                        visible: nt.res === "custom"
                        width: parent.width; spacing: 8
                        UiField { id: ntW; width: (parent.width - 8) / 2; label: "Width"; suffix: "px"; numeric: true; placeholder: "1280" }
                        UiField { id: ntH; width: (parent.width - 8) / 2; label: "Height"; suffix: "px"; numeric: true; placeholder: "720" }
                    }
                    UiDropdown {
                        label: "Starting colours"
                        options: panel.page === "newtheme" ? Theme.themeList().map(function (t) { return { k: t.key, n: t.name, c1: "" + t.bg, c2: "" + t.accent } }) : []
                        current: nt.colours
                        onPicked: (k) => nt.colours = k
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap; color: cDim; font.pixelSize: 12
                        text: nt.w > 0 && nt.h > 0 && nt.pv.width_mm > 0
                              ? "Screen " + nt.pv.width_mm + " x " + nt.pv.height_mm + " mm  ·  shape " + nt.pv.shape + "  ·  " + nt.pv.px_per_mm.toFixed(1) + " px per mm"
                              : "Enter the width and height in pixels"
                    }
                    MenuRow {
                        width: parent.width
                        label: panel.armed === "new" ? "Tap again to start anyway" : "Create"
                        hint: panel.armed === "new" ? "Your unsaved changes to " + Studio.docName + " are lost" : "You name it when you save it"
                        warn: panel.armed === "new"; accent: true
                        enabled: nt.w >= 320 && nt.h >= 200
                        onClicked: panel.guarded("new", function() { Studio.newTheme(Number(nt.size), nt.w, nt.h, nt.colours); panel.home(); win.tab = "parts" })
                    }
                }

                // ---------------- screen profiles
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "screen"
                    Repeater {
                        model: panel.page === "screen" ? Profiles.list : []
                        MenuRow {
                            label: modelData.name
                            hint: modelData.width_px + " x " + modelData.height_px + "  ·  " + modelData.diagonal_in + " in  ·  "
                                  + Math.round(modelData.width_mm) + " x " + Math.round(modelData.height_mm) + " mm" + (modelData.custom ? "  ·  yours" : "")
                            marked: modelData.id === Studio.profileId
                            onClicked: Studio.setProfile(modelData.id)
                        }
                    }
                    MenuRow { label: "New profile"; hint: "Diagonal and resolution of another screen"; arrow: true; onClicked: panel.go("newprofile") }
                    InfoText { visible: !Studio.hasDoc; text: "Open a theme to change the screen it is designed for." }
                }

                // ---------------- new profile
                Column {
                    id: np
                    width: parent.width; spacing: 10
                    visible: panel.page === "newprofile"
                    readonly property var pv: Profiles.preview(Number(npDiag.text), (parseInt(npW.text) || 0), (parseInt(npH.text) || 0),
                                                               Number(npWmm.text || 0), Number(npHmm.text || 0))
                    Item { width: 1; height: 6 }
                    Field { id: npName; label: "Name"; placeholder: "e.g. Mate's 10in" }
                    Field { id: npDiag; label: "Diagonal (inches)"; placeholder: "10.1"; numeric: true }
                    Field { id: npW; label: "Width (pixels)"; placeholder: "1280"; numeric: true }
                    Field { id: npH; label: "Height (pixels)"; placeholder: "800"; numeric: true }
                    SectionHead { text: "OPTIONAL, FROM THE SCREEN'S DATASHEET" }
                    Field { id: npWmm; label: "Active width (mm)"; placeholder: "worked out"; numeric: true }
                    Field { id: npHmm; label: "Active height (mm)"; placeholder: "worked out"; numeric: true }
                    Field { id: npIns; label: "Bezel inset (mm)"; placeholder: "0"; numeric: true }
                    InfoText {
                        text: np.pv.width_px > 0 && np.pv.width_mm > 0
                              ? "Shape " + np.pv.shape + "  ·  " + np.pv.width_mm + " x " + np.pv.height_mm + " mm  ·  "
                                + np.pv.px_per_mm.toFixed(1) + " px per mm"
                              : "Fill in the diagonal and the resolution"
                    }
                    InfoText { visible: Profiles.lastError !== ""; text: Profiles.lastError; color: win.cWarn }
                    MenuRow {
                        label: "Add profile"; accent: true
                        onClicked: {
                            var id = Profiles.addCustom(npName.text, Number(npDiag.text), (parseInt(npW.text) || 0), (parseInt(npH.text) || 0),
                                                        Number(npWmm.text || 0), Number(npHmm.text || 0), Number(npIns.text || 0))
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
                        MenuRow {
                            label: modelData.name
                            hint: "Redline " + modelData.redline_rpm + " rpm  ·  gauge ranges and signal map from this car"
                            marked: modelData.id === Studio.vehicleId
                            onClicked: Studio.setVehicle(modelData.id)
                        }
                    }
                    InfoText { text: "Only the Z4 E85 2.5i is built for now. More cars can be added later as files in vehicles/." }
                }

                // ---------------- details
                Column {
                    width: parent.width; spacing: 10
                    visible: panel.page === "details"
                    Item { width: 1; height: 6 }
                    Field { id: dName; label: "Theme name"; text: Studio.docName; onDone: Studio.setName(text) }
                    Field { id: dAuthor; label: "Author"; text: Studio.docAuthor; placeholder: "Your name (optional)"; onDone: Studio.setAuthor(text) }
                    InfoText { text: "Changes are kept when you press Enter or leave the box. Undo works on them too." }
                }

                // ---------------- save as
                Column {
                    width: parent.width; spacing: 10
                    visible: panel.page === "saveas"
                    Item { width: 1; height: 6 }
                    Field { id: saName; label: Studio.docPath === "" ? "Name your theme" : "New name"; placeholder: "My theme" }
                    MenuRow { label: "Save"; accent: true; enabled: saName.text.trim() !== ""
                              onClicked: { win.doSave(saName.text.trim()); panel.home() } }
                    InfoText { text: Studio.docPath === "" ? "It goes into the Library under this name." : "The original file stays as it is." }
                }

                // ---------------- export to USB
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "usb"
                    InfoText { visible: Studio.dirty || Studio.docPath === ""; text: "Save the theme first."; color: win.cWarn }
                    Repeater {
                        model: panel.page === "usb" ? Studio.usbTargets : []
                        MenuRow { label: modelData.label; hint: "Writes E85/themes/ here"; onClicked: Studio.exportTo(modelData.path) }
                    }
                    SectionHead { text: "OR ANOTHER FOLDER" }
                    Field { id: usbPath; label: "Folder"; placeholder: "/mnt/e" }
                    MenuRow { label: "Export to this folder"; accent: true; onClicked: Studio.exportTo(usbPath.text) }
                    InfoText { text: "In the car: Themes > Library > Import from USB." }
                }
            }
        }
    }

    // ================================================================= S2: parts gallery (left, PARTS tab)
    PartsPanel {
        id: partsPanel
        visible: win.tab === "parts" && Studio.hasDoc && win.leftOpen
        x: 0; y: panel.y + tabRow.height
        width: panel.width - 1; height: panel.height - tabRow.height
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

    // ================================================================= S2: help (left, HELP tab)
    HelpPanel {
        id: helpPanel
        onShowMe: (where) => win.showMe(where)
        visible: win.tab === "help" && win.leftOpen
        x: 0; y: panel.y + tabRow.height
        width: panel.width - 1; height: panel.height - tabRow.height
    }

    // ================================================================= S2: settings (right)
    Inspector {
        id: inspector
        x: parent.width - width; y: topBar.height
        width: win.rightOpen ? win.rightW : 0; height: parent.height - topBar.height - statusBar.height
        visible: Studio.hasDoc && win.rightOpen
        onCollapse: win.rightOpen = false
        item: win.shapeById(win.selId)
        screenAspect: win.pxW / win.pxH
        // the item area in mm: the screen's width and height less the head unit's edge margins
        stageMmW: (prof.width_mm || 344) * canvasScreen.innerW / win.pxW
        stageMmH: (prof.height_mm || 98) * overlay.sh / Math.max(1, win.pxH * canvasArea.k)
        nightView: Studio.nightView
        onBrowseDesigns: { win.tab = "parts"; partsPanel.cat = "designs" }
        onRemoved: win.selId = ""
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
        color: "transparent"; border.color: "#F5B83D"; border.width: 3; radius: 6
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
            anchors.centerIn: parent; width: nt2.implicitWidth + 20; height: 30; radius: 5; color: "#2B3139"; border.color: "#F5B83D"
            Text { id: nt2; anchors.centerIn: parent; text: flash.note; color: "#E8EAED"; font.pixelSize: 13 }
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
        Text { anchors.centerIn: parent; text: ghost.part ? ghost.part.n : ""; color: "#FFFFFF"; font.pixelSize: 14 }
    }

    // ================================================================= S2: folded panels and resize edges
    SideStrip {                                     // left panel folded
        visible: !win.leftOpen
        x: 0; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        arrow: "\u00BB"; tip: "Open the left panel (Parts, File, Help)"
        onOpen: win.leftOpen = true
    }
    SideStrip {                                     // right panel folded
        visible: Studio.hasDoc && !win.rightOpen
        x: parent.width - width; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        arrow: "\u00AB"; tip: "Open the settings panel"
        onOpen: win.rightOpen = true
    }
    Splitter {                                      // drag to resize the left panel
        visible: win.leftOpen
        x: win.leftW - 3; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        onDragTo: (gx) => win.leftW = Math.max(240, Math.min(620, gx))
    }
    Splitter {                                      // drag to resize the settings panel
        visible: Studio.hasDoc && win.rightOpen
        x: win.width - win.rightW - 3; y: topBar.height; height: parent.height - topBar.height - statusBar.height
        onDragTo: (gx) => win.rightW = Math.max(280, Math.min(640, win.width - gx))
    }

    // ================================================================= canvas
    Rectangle {
        id: canvasArea
        x: win.leftEdge; y: topBar.height
        width: parent.width - win.leftEdge - win.rightEdge; height: parent.height - topBar.height - statusBar.height
        color: "#06080B"

        readonly property real availW: width - 48
        readonly property real layersH: Studio.hasDoc ? 150 : 0         // S2: layers list under the canvas
        readonly property real availH: height - 90 - layersH
        readonly property real fitScale: Math.min(availW / win.pxW, availH / win.pxH)
        // Real size: the monitor's pixels per mm times the screen's physical width
        readonly property real realScale: Screen.pixelDensity > 0 && prof.width_mm > 0 ? Screen.pixelDensity * prof.width_mm / win.pxW : fitScale
        readonly property real k: win.realSize ? realScale : fitScale

        Flickable {
            id: canvasFlick
            x: 24; y: 24; width: canvasArea.availW; height: canvasArea.availH
            contentWidth: Math.max(width, frame.width); contentHeight: Math.max(height, frame.height)
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {
                id: frame
                width: win.pxW * canvasArea.k
                height: win.pxH * canvasArea.k
                x: Math.max(0, (canvasFlick.width - width) / 2)
                y: Math.max(0, (canvasFlick.height - height) / 2)
                color: "#000000"
                border.color: cLine
                visible: Studio.hasDoc

                // the real head-unit screen at the profile's own resolution, scaled down (or up)
                HeadUnitScreen {
                    id: canvasScreen
                    width: win.pxW; height: win.pxH
                    transformOrigin: Item.TopLeft
                    scale: canvasArea.k
                    allowEditor: false
                    previewOnly: true
                    showMenu: false             // S2: the Edit panel on the left is the editor
                    enabled: false              // taps go to the editing overlay below, not to the car screen
                }

                // ---- S2: select, move and resize items, with snap and guides ----
                Item {
                    id: overlay
                    anchors.fill: parent
                    focus: true
                    // the stage (where items live) in canvas pixels: the same area the head unit lays items out in
                    readonly property real k: canvasArea.k
                    readonly property real sx: canvasScreen.pad * k
                    readonly property real sy: (canvasScreen.pad + canvasScreen.topInset) * k
                    readonly property real sw: canvasScreen.innerW * k
                    readonly property real sh: (win.pxH - canvasScreen.pad - canvasScreen.topInset - canvasScreen.pad) * k
                    readonly property real minF: 0.06                    // smallest item size the head unit allows (fraction)
                    property var drag: null                              // { id, mode, x0, y0, r0 }
                    property var live: null                              // rectangle while dragging (fractions)
                    property var guidesX: []
                    property var guidesY: []
                    property string hoverId: ""

                    function rectOf(id) {
                        if (live !== null && drag !== null && drag.id === id) return live
                        var o = win.shapeById(id)
                        return o ? { x: o.x, y: o.y, w: o.w, h: o.h } : null
                    }
                    function hit(px, py) {                               // topmost item under the pointer
                        var best = null, bz = -1e9
                        for (var i = 0; i < win.shapes.length; ++i) {
                            var o = win.shapes[i]
                            if (o.id === "viewport") continue
                            var x = sx + o.x * sw, y = sy + o.y * sh
                            if (px >= x && px <= x + o.w * sw && py >= y && py <= y + o.h * sh && (o.z || 0) >= bz) { best = o; bz = o.z || 0 }
                        }
                        return best
                    }
                    function handleAt(px, py) {
                        var r = rectOf(win.selId)
                        if (r === null) return ""
                        var x0 = sx + r.x * sw, y0 = sy + r.y * sh, x1 = x0 + r.w * sw, y1 = y0 + r.h * sh, t = 9
                        var hs = [["tl", x0, y0], ["t", (x0 + x1) / 2, y0], ["tr", x1, y0], ["r", x1, (y0 + y1) / 2],
                                  ["br", x1, y1], ["b", (x0 + x1) / 2, y1], ["bl", x0, y1], ["l", x0, (y0 + y1) / 2]]
                        for (var i = 0; i < hs.length; ++i)
                            if (Math.abs(px - hs[i][1]) <= t && Math.abs(py - hs[i][2]) <= t) return hs[i][0]
                        return ""
                    }
                    // snap one moving edge set to the screen edges, the centre lines and the other items
                    function targets(axis, selfId) {
                        var t = [0, 0.5, 1], zs = M.zones(win.pxW / win.pxH)
                        for (var z = 0; z < zs.length; ++z) {           // the zones' edges and centres
                            if (zs[z].n === "Whole screen") continue
                            var za = axis === "x" ? zs[z].x : zs[z].y, zl = axis === "x" ? zs[z].w : zs[z].h
                            t.push(za, za + zl / 2, za + zl)
                        }
                        for (var i = 0; i < win.shapes.length; ++i) {
                            var o = win.shapes[i]
                            if (o.id === selfId || o.id === "viewport") continue
                            var a = axis === "x" ? o.x : o.y, l = axis === "x" ? o.w : o.h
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
                    function clampRect(r) {
                        r.w = Math.max(minF, Math.min(1, r.w)); r.h = Math.max(minF, Math.min(1, r.h))
                        r.x = Math.max(0, Math.min(1 - r.w, r.x)); r.y = Math.max(0, Math.min(1 - r.h, r.y))
                        return r
                    }
                    function dragTo(px, py, free) {
                        var d = drag, r0 = d.r0, dx = (px - d.x0) / sw, dy = (py - d.y0) / sh
                        var r = { x: r0.x, y: r0.y, w: r0.w, h: r0.h }, m = d.mode
                        if (m === "move") { r.x += dx; r.y += dy }
                        else {
                            if (m.indexOf("l") >= 0) { r.x = Math.min(r0.x + r0.w - minF, r0.x + dx); r.w = r0.x + r0.w - r.x }
                            if (m.indexOf("r") >= 0) r.w = Math.max(minF, r0.w + dx)
                            if (m.indexOf("t") >= 0) { r.y = Math.min(r0.y + r0.h - minF, r0.y + dy); r.h = r0.y + r0.h - r.y }
                            if (m === "b" || m === "bl" || m === "br") r.h = Math.max(minF, r0.h + dy)
                        }
                        var gx = [], gy = []
                        if (win.snapOn && !free) {
                            var tx = 7 / Math.max(1, sw), ty = 7 / Math.max(1, sh)
                            if (m === "move") {
                                var bx = bestSnap([r.x, r.x + r.w / 2, r.x + r.w], targets("x", d.id), tx)
                                var by = bestSnap([r.y, r.y + r.h / 2, r.y + r.h], targets("y", d.id), ty)
                                r.x += bx.d; r.y += by.d; gx = bx.at; gy = by.at
                            } else {
                                if (m.indexOf("l") >= 0) { var sl = bestSnap([r.x], targets("x", d.id), tx); r.x += sl.d; r.w -= sl.d; gx = sl.at }
                                if (m.indexOf("r") >= 0) { var sr = bestSnap([r.x + r.w], targets("x", d.id), tx); r.w += sr.d; gx = sr.at }
                                if (m.indexOf("t") >= 0) { var st = bestSnap([r.y], targets("y", d.id), ty); r.y += st.d; r.h -= st.d; gy = st.at }
                                if (m === "b" || m === "bl" || m === "br") { var sb = bestSnap([r.y + r.h], targets("y", d.id), ty); r.h += sb.d; gy = sb.at }
                            }
                        }
                        live = clampRect(r); guidesX = gx; guidesY = gy
                        if (!pushTimer.running) pushTimer.start()        // the real item follows about 12 times a second
                    }
                    function commit(id, r) {
                        if (r === null) return
                        Layouts.setSnap(false)              // the Studio did the snapping (with guides); place exactly here
                        Layouts.updateWidget(id, { x: r.x, y: r.y, w: r.w, h: r.h })
                        Layouts.setSnap(true)
                    }
                    Timer { id: pushTimer; interval: 80; onTriggered: if (overlay.drag !== null && overlay.live !== null) overlay.commit(overlay.drag.id, overlay.live) }

                    // zones (spec: inner / outer top and bottom, middle, left and right) - the editor's own placement zones
                    Repeater {
                        model: win.zonesOn || (inspector.showZonesMoving && overlay.drag !== null && overlay.live !== null) ? M.zones(win.pxW / win.pxH) : []
                        Rectangle {
                            required property var modelData
                            visible: modelData.n !== "Whole screen" && modelData.n !== "Full height"
                            x: overlay.sx + modelData.x * overlay.sw; y: overlay.sy + modelData.y * overlay.sh
                            width: modelData.w * overlay.sw; height: modelData.h * overlay.sh
                            color: "transparent"; border.color: "#4060A0FF"; border.width: 1
                            Text { x: 4; y: 2; width: parent.width - 8; elide: Text.ElideRight; color: "#9060A0FF"; font.pixelSize: 11
                                   text: parent.modelData.g + " " + parent.modelData.n.toLowerCase() }
                        }
                    }
                    // hover outline
                    Rectangle {
                        readonly property var r: overlay.hoverId !== "" && overlay.hoverId !== win.selId ? overlay.rectOf(overlay.hoverId) : null
                        visible: r !== null
                        x: r ? overlay.sx + r.x * overlay.sw : 0; y: r ? overlay.sy + r.y * overlay.sh : 0
                        width: r ? r.w * overlay.sw : 0; height: r ? r.h * overlay.sh : 0
                        color: "transparent"; border.color: "#80FFFFFF"; border.width: 1
                    }
                    // guides
                    Repeater {
                        model: overlay.drag !== null ? overlay.guidesX : []
                        Rectangle { required property var modelData; x: overlay.sx + modelData * overlay.sw; y: 0; width: 1; height: overlay.height; color: "#FF2FD0" }
                    }
                    Repeater {
                        model: overlay.drag !== null ? overlay.guidesY : []
                        Rectangle { required property var modelData; x: 0; y: overlay.sy + modelData * overlay.sh; width: overlay.width; height: 1; color: "#FF2FD0" }
                    }
                    // selection box and handles
                    Item {
                        id: selBox
                        readonly property var r: overlay.rectOf(win.selId)
                        visible: r !== null
                        x: r ? overlay.sx + r.x * overlay.sw : 0; y: r ? overlay.sy + r.y * overlay.sh : 0
                        width: r ? r.w * overlay.sw : 0; height: r ? r.h * overlay.sh : 0
                        Rectangle { anchors.fill: parent; color: "transparent"; border.color: win.cAccent; border.width: 2 }
                        Repeater {
                            model: [[0, 0], [0.5, 0], [1, 0], [1, 0.5], [1, 1], [0.5, 1], [0, 1], [0, 0.5]]
                            Rectangle {
                                required property var modelData
                                width: 11; height: 11; color: "#FFFFFF"; border.color: win.cAccent; border.width: 2
                                x: modelData[0] * selBox.width - 5.5; y: modelData[1] * selBox.height - 5.5
                            }
                        }
                        Rectangle {                     // name tag
                            visible: selBox.r !== null
                            y: selBox.y > 26 ? -24 : selBox.height + 4
                            height: 20; width: tagText.implicitWidth + 12; radius: 3; color: win.cAccent
                            Text { id: tagText; anchors.centerIn: parent; color: "#FFFFFF"; font.pixelSize: 12
                                   text: { var o = win.shapeById(win.selId); return o ? M.itemName(o) + "  " + Math.round(selBox.r.w * 100) + " x " + Math.round(selBox.r.h * 100) + " %" : "" } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: Studio.hasDoc
                        cursorShape: overlay.drag !== null ? Qt.ClosedHandCursor : Qt.ArrowCursor
                        onPositionChanged: (mouse) => {
                            if (overlay.drag !== null) { overlay.dragTo(mouse.x, mouse.y, (mouse.modifiers & Qt.AltModifier) !== 0); return }
                            var o = overlay.hit(mouse.x, mouse.y)
                            overlay.hoverId = o ? o.id : ""
                        }
                        onExited: overlay.hoverId = ""
                        onPressed: (mouse) => {
                            overlay.forceActiveFocus()
                            var h = overlay.handleAt(mouse.x, mouse.y), id = win.selId
                            if (h === "") {
                                var o = overlay.hit(mouse.x, mouse.y)
                                id = o ? o.id : ""
                                win.selId = id
                            }
                            if (id === "") return
                            var r = overlay.rectOf(id)
                            overlay.drag = { id: id, mode: h === "" ? "move" : h, x0: mouse.x, y0: mouse.y, r0: r }
                            overlay.live = null
                        }
                        onReleased: {
                            pushTimer.stop()
                            var d = overlay.drag, r = overlay.live
                            overlay.drag = null
                            if (d !== null && r !== null) overlay.commit(d.id, r)
                            overlay.live = null; overlay.guidesX = []; overlay.guidesY = []
                        }
                        onDoubleClicked: (mouse) => { var o = overlay.hit(mouse.x, mouse.y); if (o) win.editItem(o.id) }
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
                        var r = overlay.rectOf(win.selId)
                        if (r === null) return
                        overlay.commit(win.selId, overlay.clampRect({ x: r.x + dx * overlay.k / overlay.sw, y: r.y + dy * overlay.k / overlay.sh, w: r.w, h: r.h }))
                        event.accepted = true
                    }
                }
            }
        }

        Text {
            visible: !Studio.hasDoc
            anchors.centerIn: canvasFlick
            width: canvasFlick.width * 0.6
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: "Open a theme from the Library, or start one with New theme (FILE tab)"
            color: cDim; font.pixelSize: 20
        }

        // ---- S2: layers (front first). Click selects, double-click edits, the arrows move it in front or behind ----
        Item {
            id: layers
            visible: Studio.hasDoc
            x: 24; y: canvasFlick.y + canvasFlick.height + 12
            width: canvasArea.availW; height: canvasArea.layersH - 12
            readonly property var order: {
                var arr = []
                for (var i = 0; i < win.shapes.length; ++i) if (win.shapes[i].id !== "viewport") arr.push({ o: win.shapes[i], n: i })
                arr.sort(function (a, b) { return ((b.o.z || 0) - (a.o.z || 0)) || (a.n - b.n) })
                return arr.map(function (e) { return e.o })
            }
            function zoneOf(o) {                        // the zone the item sits in most
                var zs = M.zones(win.pxW / win.pxH), best = "", ba = 0
                for (var i = 0; i < zs.length; ++i) {
                    var z = zs[i]
                    if (z.n === "Whole screen" || z.n === "Full height" || z.n === "Centre stage") continue
                    var w = Math.min(o.x + o.w, z.x + z.w) - Math.max(o.x, z.x), h = Math.min(o.y + o.h, z.y + z.h) - Math.max(o.y, z.y)
                    if (w > 0 && h > 0 && w * h > ba) { ba = w * h; best = z.g + " " + z.n.toLowerCase() }
                }
                return best === "" ? "Middle" : best
            }
            Text { id: layHead; text: "LAYERS  (front first)"; color: cDim; font.pixelSize: 12; font.bold: true; font.letterSpacing: 0.8 }
            UiInfo { x: layHead.implicitWidth + 8; y: -1; tip: H.tip("layers") }
            Text { visible: layers.order.length === 0; y: 30; text: "Nothing placed yet: click or drag a part from PARTS."; color: cDim; font.pixelSize: 14 }
            ListView {
                id: layList
                y: 22; width: parent.width; height: parent.height - 22
                orientation: ListView.Horizontal
                spacing: 6; clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: layers.order
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: 200; height: layList.height
                    radius: 4
                    color: win.selId === modelData.id ? cRowHi : cRow
                    border.color: win.selId === modelData.id ? cAccent : cLine
                    Column {
                        x: 10; y: 8; width: parent.width - 20; spacing: 3
                        Text { width: parent.width; elide: Text.ElideRight; text: M.itemName(modelData); color: cText; font.pixelSize: 15 }
                        Text { width: parent.width; elide: Text.ElideRight; text: "Layer " + (layers.order.length - index) + " of " + layers.order.length; color: cDim; font.pixelSize: 12 }
                        Text { width: parent.width; elide: Text.ElideRight; text: layers.zoneOf(modelData); color: cDim; font.pixelSize: 12 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: win.selId = modelData.id
                        onDoubleClicked: win.editItem(modelData.id)
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                        spacing: 6
                        BarButton { label: "Behind"; height: 30; enabled: index < layers.order.length - 1; onClicked: { win.selId = modelData.id; Layouts.moveLayer(modelData.id, -1) } }
                        BarButton { label: "In front"; height: 30; enabled: index > 0; onClicked: { win.selId = modelData.id; Layouts.moveLayer(modelData.id, 1) } }
                    }
                }
            }
        }

        Text {
            x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
            width: parent.width - 48; elide: Text.ElideRight
            color: cDim; font.pixelSize: 14
            text: (prof.name || "") + "  ·  " + win.pxW + " x " + win.pxH + " px  ·  "
                  + (prof.width_mm || 0) + " x " + (prof.height_mm || 0) + " mm  ·  "
                  + (win.realSize ? "Real size (monitor " + Screen.pixelDensity.toFixed(2) + " px/mm, so check with a ruler)"
                                  : "Fit " + Math.round(canvasArea.k * 100) + " %")
        }
    }

    // ================================================================= status bar
    Rectangle {
        id: statusBar
        x: 0; y: parent.height - height; width: parent.width; height: 36
        color: cPanel
        Rectangle { width: parent.width; height: 1; color: cLine }
        Text {
            x: 20; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 40; elide: Text.ElideRight
            text: Studio.status; color: cDim; font.pixelSize: 14
        }
    }

    // ================================================================= parts
    // (inline components have their own id scope, so their colours are written out here)
    component BarButton: Rectangle {
        id: bb
        property string label: ""
        property bool active: false
        property bool warn: false
        property real maxW: 1000
        property string tip: ""
        signal clicked()
        height: 30; width: Math.min(maxW, Math.max(56, bbText.implicitWidth + 20)); radius: 4
        color: !enabled ? "transparent" : (bbMa.pressed ? "#2E343C" : (warn ? "#8A5A00" : (active ? "#3D8BFD" : "#252A31")))
        border.color: "#323840"
        opacity: enabled ? 1 : 0.4
        Text { id: bbText; anchors.centerIn: parent; width: Math.min(implicitWidth, bb.maxW - 16); elide: Text.ElideRight
               text: bb.label; color: "#E8EAED"; font.pixelSize: 13 }
        MouseArea { id: bbMa; anchors.fill: parent; hoverEnabled: true; onClicked: bb.clicked() }
        UiTip { text: bb.tip; hovered: bbMa.containsMouse }
    }

    // a folded side panel: a thin strip with an arrow that opens it again
    component SideStrip: Rectangle {
        id: ss
        property string arrow: "\u00BB"
        property string tip: ""
        signal open()
        width: 22
        color: ssm.containsMouse ? "#2E343C" : "#1A1D22"
        border.color: "#323840"
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 10; text: ss.arrow; color: "#E8EAED"; font.pixelSize: 16 }
        MouseArea { id: ssm; anchors.fill: parent; hoverEnabled: true; onClicked: ss.open() }
        UiTip { text: ss.tip; hovered: ssm.containsMouse }
    }
    // the edge between a side panel and the canvas: drag it to resize the panel
    component Splitter: Item {
        id: sp
        signal dragTo(real gx)
        width: 6
        z: 20
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: spm.containsMouse || spm.pressed ? 3 : 0; height: parent.height; color: "#3D8BFD" }
        MouseArea {
            id: spm
            anchors.fill: parent; hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            onPositionChanged: (m) => { if (pressed) sp.dragTo(mapToItem(null, m.x, 0).x) }
        }
    }

    // a few options side by side, one lit (e.g. Day | Night)
    component Segment: Row {
        id: seg
        property var options: []
        property string current: ""
        property string warnKey: ""
        property string tip: ""
        signal picked(string k)
        spacing: 0
        opacity: enabled ? 1 : 0.4
        Repeater {
            model: seg.options
            Rectangle {
                id: sb
                required property var modelData
                required property int index
                readonly property bool on: seg.current === modelData.k
                height: 30; width: sbt.implicitWidth + 20
                radius: 4
                color: seg.warnKey === modelData.k ? "#8A5A00" : (on ? "#3D8BFD" : (sbm.containsMouse ? "#2E343C" : "#252A31"))
                border.color: "#323840"
                Text { id: sbt; anchors.centerIn: parent; text: sb.modelData.n; color: "#E8EAED"; font.pixelSize: 13 }
                MouseArea { id: sbm; anchors.fill: parent; hoverEnabled: true; enabled: seg.enabled; onClicked: seg.picked(sb.modelData.k) }
                UiTip { text: seg.tip; hovered: sbm.containsMouse }
            }
        }
    }
    component Sep: Rectangle { width: 1; height: 24; color: "#323840"; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }

    component MenuRow: Rectangle {
        id: mr
        property string label: ""
        property string hint: ""
        property bool arrow: false
        property bool marked: false              // the one in use now
        property bool accent: false              // a "do it" row
        property bool warn: false
        signal clicked()
        width: parent ? parent.width : 400
        height: hint !== "" ? 52 : 40
        color: mrMa.pressed || mrMa.containsMouse ? "#2E343C" : "#1A1D22"
        opacity: enabled ? 1 : 0.4
        Rectangle { visible: mr.marked || mr.accent; width: 4; height: parent.height; color: mr.marked ? "#3D8BFD" : "#3D8BFD" }
        Column {
            anchors.left: parent.left; anchors.leftMargin: 20
            anchors.right: parent.right; anchors.rightMargin: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text { width: parent.width; elide: Text.ElideRight; text: mr.label; color: mr.accent ? "#8DB8FF" : "#E8EAED"; font.pixelSize: 14 }
            Text { visible: mr.hint !== ""; width: parent.width; elide: Text.ElideRight; text: mr.hint
                   color: mr.warn ? "#F5B83D" : "#9AA0A8"; font.pixelSize: 12 }
        }
        Text { visible: mr.arrow; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
               text: "›"; color: "#9AA0A8"; font.pixelSize: 20 }
        Text { visible: mr.marked; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
               text: "✓"; color: "#3D8BFD"; font.pixelSize: 15 }
        MouseArea { id: mrMa; anchors.fill: parent; hoverEnabled: true; onClicked: mr.clicked() }
    }

    component SectionHead: Text {
        width: parent ? parent.width : 400
        leftPadding: 20; topPadding: 14; bottomPadding: 6
        color: "#9AA0A8"; font.pixelSize: 13; font.bold: true; font.letterSpacing: 1
    }

    component InfoText: Text {
        width: parent ? parent.width : 400
        leftPadding: 20; rightPadding: 20; topPadding: 10; bottomPadding: 10
        wrapMode: Text.WordWrap
        color: "#9AA0A8"; font.pixelSize: 14
    }

    // a labelled text box; numeric = numbers only. done() fires on Enter or when the box loses focus.
    component Field: Item {
        id: fd
        property string label: ""
        property alias text: input.text
        property string placeholder: ""
        property bool numeric: false
        signal done()
        width: parent ? parent.width : 400
        height: 74
        Text { x: 20; y: 0; text: fd.label; color: "#9AA0A8"; font.pixelSize: 14 }
        Rectangle {
            x: 20; y: 22; width: parent.width - 40; height: 46; radius: 4
            color: "#252A31"; border.color: input.activeFocus ? "#3D8BFD" : "#323840"
            TextInput {
                id: input
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                color: "#E8EAED"; font.pixelSize: 17; clip: true
                selectByMouse: true
                validator: fd.numeric ? numVal : null
                onAccepted: fd.done()
                onActiveFocusChanged: if (!activeFocus) fd.done()
            }
            Text { visible: input.text === "" && !input.activeFocus; anchors.verticalCenter: parent.verticalCenter; x: 12
                   text: fd.placeholder; color: "#5F6670"; font.pixelSize: 17 }
            RegularExpressionValidator { id: numVal; regularExpression: /^[0-9]*\.?[0-9]*$/ }
        }
    }
}
