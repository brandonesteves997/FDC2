import QtQuick
import QtQuick.Window
import E85

// E85 Theme Studio, phase S1: canvas, screens and files.
// Left: iDrive-style side panel (same place for Back on every page). Right: the canvas, which runs the
// real head-unit screen (HeadUnitScreen.qml) at the chosen screen profile's resolution, scaled to fit
// or drawn at real physical size.
Window {
    id: win
    visible: true
    width: Math.min(1680, Screen.width * 0.92)
    height: Math.min(980, Screen.height * 0.9)
    title: "E85 Theme Studio" + (Studio.hasDoc ? " - " + Studio.docName + (Studio.dirty ? " *" : "") : "")
    color: "#0B0E13"

    // ---- look ----
    readonly property color cBg: "#0B0E13"
    readonly property color cPanel: "#11161D"
    readonly property color cRow: "#161C24"
    readonly property color cRowHi: "#1E2733"
    readonly property color cLine: "#263140"
    readonly property color cText: "#E6EDF3"
    readonly property color cDim: "#8B98A8"
    readonly property color cAccent: "#1C69D4"
    readonly property color cWarn: "#FFB000"

    property bool realSize: false
    readonly property var prof: Studio.profile
    readonly property int pxW: prof.width_px || 3840
    readonly property int pxH: prof.height_px || 1100

    // ---- keyboard ----
    Shortcut { sequence: StandardKey.Undo; onActivated: Studio.undo() }
    Shortcut { sequence: StandardKey.Redo; onActivated: Studio.redo() }
    Shortcut { sequence: "Ctrl+Y"; onActivated: Studio.redo() }
    Shortcut { sequence: StandardKey.Save; onActivated: win.doSave("") }

    // Save at once, then add a Library preview grabbed from the canvas (if the grab works on this PC).
    // asName = "" saves in place (a new theme uses its own name).
    function doSave(asName) {
        if (!Studio.hasDoc) return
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
        x: 0; y: 0; width: parent.width; height: 60
        color: cPanel
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: cLine }

        Text {
            id: appName
            x: 20; anchors.verticalCenter: parent.verticalCenter
            text: "E85 THEME STUDIO"; color: cText; font.pixelSize: 18; font.bold: true; font.letterSpacing: 1.5
        }
        Text {
            anchors.left: appName.right; anchors.leftMargin: 24; anchors.verticalCenter: parent.verticalCenter
            width: 300; elide: Text.ElideRight
            text: Studio.hasDoc ? Studio.docName + (Studio.dirty ? "  (unsaved)" : "") : "No theme open"
            color: Studio.dirty ? cWarn : cDim; font.pixelSize: 16
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            BarButton { label: "Screen: " + (prof.name || "-"); onClicked: panel.go("screen") }
            BarButton { label: "Car: " + Studio.vehicleName; enabled: Studio.hasDoc; onClicked: panel.go("car") }
            BarButton { label: "Fit"; active: !win.realSize; onClicked: win.realSize = false }
            BarButton { label: "Real size"; active: win.realSize; onClicked: win.realSize = true }
            BarButton { label: "Undo"; enabled: Studio.canUndo; onClicked: Studio.undo() }
            BarButton { label: "Redo"; enabled: Studio.canRedo; onClicked: Studio.redo() }
            BarButton { label: "Save"; enabled: Studio.hasDoc; active: Studio.dirty; onClicked: win.doSave("") }
        }
    }

    // ================================================================= side panel
    Rectangle {
        id: panel
        x: 0; y: topBar.height; width: 400; height: parent.height - topBar.height - statusBar.height
        color: cPanel
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: cLine }

        property var stack: ["root"]
        readonly property string page: stack[stack.length - 1]
        property string armed: ""               // a row waiting for its second tap
        function go(p) { armed = ""; Studio.refresh(); stack = stack.concat([p]) }
        function back() { armed = ""; if (stack.length > 1) stack = stack.slice(0, stack.length - 1) }
        function home() { armed = ""; stack = ["root"] }
        readonly property var titles: ({ root: "THEME", library: "LIBRARY", old: "OLD THEMES", screen: "SCREEN",
                                         newprofile: "NEW SCREEN PROFILE", car: "CAR", details: "THEME DETAILS",
                                         saveas: "SAVE AS", usb: "EXPORT TO USB" })
        // opening something else while there are unsaved changes needs a second tap
        function guarded(key, action) {
            if (!Studio.dirty || armed === key) { armed = ""; action(); return }
            armed = key
        }

        // header: Back always in the same place
        Rectangle {
            id: head
            width: parent.width - 1; height: 64; color: cPanel
            Rectangle {
                id: backBtn
                visible: panel.stack.length > 1
                x: 8; y: 8; width: 96; height: 48; radius: 4
                color: backMa.pressed ? cRowHi : "transparent"
                border.color: cLine
                Text { anchors.centerIn: parent; text: "‹  Back"; color: cText; font.pixelSize: 17 }
                MouseArea { id: backMa; anchors.fill: parent; onClicked: panel.back() }
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: panel.stack.length > 1 ? 120 : 20
                anchors.verticalCenter: parent.verticalCenter
                text: panel.titles[panel.page] || ""; color: cText; font.pixelSize: 17; font.bold: true; font.letterSpacing: 1.2
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: cAccent }
        }

        Flickable {
            id: list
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
                    MenuRow { label: "Library"; hint: Studio.library.length + " saved theme" + (Studio.library.length === 1 ? "" : "s"); arrow: true; onClicked: panel.go("library") }
                    MenuRow { label: "Old themes"; hint: "Open or convert a step 18/19 theme"; arrow: true; onClicked: panel.go("old") }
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
                            hint: panel.armed === "lib" + index ? "Unsaved changes - tap again to open anyway"
                                  : (modelData.problem !== "" ? modelData.problem
                                     : "Made for " + modelData.designedFor + "  ·  " + modelData.modified)
                            marked: modelData.file === Studio.docPath
                            warn: modelData.problem !== "" || panel.armed === "lib" + index
                            onClicked: panel.guarded("lib" + index, function() { if (Studio.openFile(modelData.file)) panel.home() })
                        }
                    }
                    InfoText { visible: Studio.library.length === 0; text: "No saved themes yet. Convert your old themes (Old themes), or open one and Save it." }
                }

                // ---------------- old themes
                Column {
                    width: parent.width; spacing: 2
                    visible: panel.page === "old"
                    MenuRow { label: "Convert all into the Library"; hint: "Themes already in the Library are kept"; accent: true; onClicked: Studio.convertAll() }
                    SectionHead { text: "OPEN ONE (CONVERTED, NOT SAVED YET)" }
                    Repeater {
                        model: panel.page === "old" ? Studio.legacyThemes : []
                        MenuRow {
                            label: modelData.name
                            hint: panel.armed === "old" + index ? "Unsaved changes - tap again to open anyway" : modelData.key
                            warn: panel.armed === "old" + index
                            onClicked: panel.guarded("old" + index, function() { if (Studio.openLegacy(modelData.key)) panel.home() })
                        }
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
                    Field { id: saName; label: "New name"; text: Studio.docName }
                    MenuRow { label: "Save"; accent: true; onClicked: { win.doSave(saName.text); panel.home() } }
                    InfoText { text: "The original file stays as it is." }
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

    // ================================================================= canvas
    Rectangle {
        id: canvasArea
        x: panel.width; y: topBar.height
        width: parent.width - panel.width; height: parent.height - topBar.height - statusBar.height
        color: "#06080B"

        readonly property real availW: width - 48
        readonly property real availH: height - 90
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
                    enabled: false              // S1: the canvas shows the theme; editing tools arrive in S2
                }
            }
        }

        Text {
            visible: !Studio.hasDoc
            anchors.centerIn: canvasFlick
            width: canvasFlick.width * 0.6
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: "Open a theme from the Library, or convert an old one (Old themes)"
            color: cDim; font.pixelSize: 20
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
        signal clicked()
        height: 40; width: Math.max(72, bbText.implicitWidth + 28); radius: 4
        color: !enabled ? "transparent" : (bbMa.pressed ? "#1E2733" : (active ? "#1C69D4" : "#161C24"))
        border.color: "#263140"
        opacity: enabled ? 1 : 0.4
        Text { id: bbText; anchors.centerIn: parent; text: bb.label; color: "#E6EDF3"; font.pixelSize: 15 }
        MouseArea { id: bbMa; anchors.fill: parent; onClicked: bb.clicked() }
    }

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
        height: hint !== "" ? 72 : 60
        color: mrMa.pressed ? "#1E2733" : "#161C24"
        opacity: enabled ? 1 : 0.4
        Rectangle { visible: mr.marked || mr.accent; width: 4; height: parent.height; color: mr.marked ? "#1C69D4" : "#2F7DE1" }
        Column {
            anchors.left: parent.left; anchors.leftMargin: 20
            anchors.right: parent.right; anchors.rightMargin: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text { width: parent.width; elide: Text.ElideRight; text: mr.label; color: mr.accent ? "#7FB2FF" : "#E6EDF3"; font.pixelSize: 18 }
            Text { visible: mr.hint !== ""; width: parent.width; elide: Text.ElideRight; text: mr.hint
                   color: mr.warn ? "#FFB000" : "#8B98A8"; font.pixelSize: 14 }
        }
        Text { visible: mr.arrow; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
               text: "›"; color: "#8B98A8"; font.pixelSize: 26 }
        Text { visible: mr.marked; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
               text: "✓"; color: "#1C69D4"; font.pixelSize: 20 }
        MouseArea { id: mrMa; anchors.fill: parent; onClicked: mr.clicked() }
    }

    component SectionHead: Text {
        width: parent ? parent.width : 400
        leftPadding: 20; topPadding: 14; bottomPadding: 6
        color: "#8B98A8"; font.pixelSize: 13; font.bold: true; font.letterSpacing: 1
    }

    component InfoText: Text {
        width: parent ? parent.width : 400
        leftPadding: 20; rightPadding: 20; topPadding: 10; bottomPadding: 10
        wrapMode: Text.WordWrap
        color: "#8B98A8"; font.pixelSize: 14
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
        Text { x: 20; y: 0; text: fd.label; color: "#8B98A8"; font.pixelSize: 14 }
        Rectangle {
            x: 20; y: 22; width: parent.width - 40; height: 46; radius: 4
            color: "#161C24"; border.color: input.activeFocus ? "#1C69D4" : "#263140"
            TextInput {
                id: input
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                color: "#E6EDF3"; font.pixelSize: 17; clip: true
                selectByMouse: true
                validator: fd.numeric ? numVal : null
                onAccepted: fd.done()
                onActiveFocusChanged: if (!activeFocus) fd.done()
            }
            Text { visible: input.text === "" && !input.activeFocus; anchors.verticalCenter: parent.verticalCenter; x: 12
                   text: fd.placeholder; color: "#55606E"; font.pixelSize: 17 }
            RegularExpressionValidator { id: numVal; regularExpression: /^[0-9]*\.?[0-9]*$/ }
        }
    }
}
