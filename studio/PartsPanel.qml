// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/FDC2/Speeds.js" as Speeds

// Parts gallery: everything that can go on a theme, as live previews in one drop-down for each kind of thing.
// Click a card to add it; drag a card onto the canvas to put it exactly there. A search looks through every group.
Rectangle {
    id: pp
    color: S.panel
    gradient: Gradient { GradientStop { position: 0; color: S.panelTop } GradientStop { position: 1; color: S.panelBottom } }
    property string madeFor: "all"                  // what the theme is built for: its filter is set for you, and can be turned off
    onMadeForChanged: { var f = Object.assign({}, flt, { obd: madeFor === "obd", can: madeFor === "can" }); flt = f }
    property var flt: ({})                          // the filter: obd, can, petrol, diesel, fast, medium, slow (nothing on = every part)
    property bool filterOpen: false
    readonly property string carFuel: Vehicles.list.length > 0 ? Vehicles.get(carId).fuel || "" : ""       // the theme's car: "p" petrol, "d" diesel, "" not known
    property string carId: ""
    readonly property int fltOn: ["obd", "can", "petrol", "diesel", "fast", "medium", "slow"].filter(function (k) { return flt[k] === true }).length
    function flip(k) { var f = Object.assign({}, flt); f[k] = !f[k]; flt = f }
    function speedOf(p) { return p.type === "saved" ? "" : Speeds.standard(p, Vehicle, p.type === "custom" ? (CodeWidgets.info((p.cluster || {}).wid || "").reads || []) : []) }
    readonly property string noteFor: flt.obd && !flt.can ? "obd" : ""
    property string query: ""
    property var openGroups: ({ engine: true })     // which drop-downs are open
    property bool gaugeSelected: false              // a gauge is selected: designs go onto it
    property real screenAspect: 16 / 9              // the theme's screen: a card shows a part in the shape it is added in
    function toggle(k) { var o = {}; for (var i in openGroups) o[i] = openGroups[i]; o[k] = !o[k]; openGroups = o }
    signal addPart(var part)                        // click
    signal applyDesign(string key)                  // click on a design
    signal dragMove(var part, real sx, real sy)     // scene position while dragging a card
    signal dragEnd(var part, real sx, real sy)
    signal dragCancel()

    readonly property var pics: Studio.assets.pictures || []
    function shapeOf(p) {                           // width / height of the box a click adds it in
        var n = M.newItemProps(p), r = M.defaultRect(n.style === "shift" ? "line" : p.type, screenAspect, p.id)
        return Math.max(0.9, Math.min(3.2, r.w * screenAspect / r.h))
    }
    function previewCfg(p) {
        var n = M.newItemProps(p)
        var c = { id: "pv_" + p.id, type: n.type, style: n.style, region: "free", bare: n.bare, shape: n.shape, clip: n.clip, fade: n.fade,
                  cluster: n.cluster, palette: "", cols: ({}), lim: ({}), txt: n.txt || ({}), x: 0, y: 0, w: 1, h: 1, z: 0 }
        if (n.type === "lamps") c.testlit = true           // lit, so the set can be seen (placed lamps follow the car)
        // a still value: the gallery does not follow the car (drawing 30 moving previews is slow without a graphics card)
        if (M.isGauge(n.type)) c.testv = M.limVal(c, "min", "mph") + (M.limVal(c, "max", "mph") - M.limVal(c, "min", "mph")) * 0.62
        if (n.type === "zcar") c.still = true
        if (n.fx) c.fx = n.fx
        return c
    }

    Column {
        id: head
        x: 12; y: 12; width: parent.width - 24
        spacing: S.sp3
        Item {
            width: parent.width; height: S.ctrlH
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
                Text { text: "Parts"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
                UiInfo { tip: H.tip("parts") }
            }
            UiButton { anchors.right: parent.right; label: pp.fltOn > 0 ? "Filter (" + pp.fltOn + ")" : "Filter"; active: pp.fltOn > 0; tip: H.tip("categories")
                       onClicked: pp.filterOpen = !pp.filterOpen }
        }
        Rectangle {                          // what the filter lets through: nothing on shows everything
            visible: pp.filterOpen
            width: parent.width; height: fcol.height + S.sp4; radius: S.radius; color: S.panel2; border.color: S.line
            Column {
                id: fcol
                x: S.sp3; y: S.sp2; width: parent.width - 2 * S.sp3; spacing: S.sp2
                Text { text: "Works with"; color: S.dim; font.pixelSize: S.fsSmall }
                Flow { width: parent.width; spacing: S.sp1
                       UiButton { label: "OBD"; active: pp.flt.obd === true; onClicked: pp.flip("obd") }
                       UiButton { label: "CAN bus"; active: pp.flt.can === true; onClicked: pp.flip("can") } }
                Text { text: "Engine"; color: S.dim; font.pixelSize: S.fsSmall }
                Flow { width: parent.width; spacing: S.sp1
                       UiButton { label: "Petrol"; active: pp.flt.petrol === true; tip: H.tip("fuelfilter"); onClicked: pp.flip("petrol") }
                       UiButton { label: "Diesel"; active: pp.flt.diesel === true; tip: H.tip("fuelfilter"); onClicked: pp.flip("diesel") } }
                Text { text: "Read speed"; color: S.dim; font.pixelSize: S.fsSmall }
                Flow { width: parent.width; spacing: S.sp1
                       Repeater { model: Speeds.SPEEDS
                                  UiButton { required property string modelData; label: Speeds.NAMES[modelData]; active: pp.flt[modelData] === true; onClicked: pp.flip(modelData) } } }
                UiButton { visible: pp.fltOn > 0; label: "Clear the filter"; onClicked: pp.flt = {} }
            }
        }
        // plugin trial: the kit's UiField (same box, height and tip as every other text box), with a clear button
        UiField {
            id: qf
            width: parent.width
            suffix: "   "                    // room for the clear button
            placeholder: "Search: rpm, arc, retro, lamps…"
            tip: H.tip("search")
            onEdited: { if (text.trim() === "") { typing.stop(); pp.query = "" } else typing.restart() }
            Timer { id: typing; interval: 350; onTriggered: pp.query = qf.text.trim() }        // once you stop typing: every letter drew a whole new list
            Text { visible: qf.text !== ""; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
                   text: "✕"; color: S.dim; font.pixelSize: S.fs
                   MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { qf.text = ""; pp.query = "" } } }
        }
    }

    Flickable {
        id: flick
        interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
        UiScrollBar { target: flick }
        anchors.top: head.bottom; anchors.topMargin: S.sp3; anchors.bottom: parent.bottom
        x: 0; width: parent.width
        clip: true; boundsBehavior: Flickable.StopAtBounds
        contentWidth: width; contentHeight: groupsCol.height + S.sp4
        Column {
            id: groupsCol
            x: 12; width: flick.width - 24; topPadding: 2
            spacing: S.sp1
            Repeater {
                model: pp.query !== "" ? [{ k: "", n: "Found" }] : M.partGroupList
                Column {
                    id: grp
                    required property var modelData
                    readonly property bool searching: pp.query !== ""
                    readonly property var list: M.galleryParts(modelData.k, pp.flt, pp.query, pp.pics, Studio.savedWidgets, CodeWidgets.list, pp.speedOf)
                    readonly property bool isOpen: searching || pp.openGroups[modelData.k] === true
                    width: groupsCol.width; spacing: S.sp1
                    visible: searching || list.length > 0 || (modelData.k === "pictures" && pp.fltOn === 0)
                    UiFoldRow { visible: !grp.searching; label: grp.modelData.n; sub: grp.modelData.h || ""; value: "" + grp.list.length
                                open: grp.isOpen; onPressed: pp.toggle(grp.modelData.k) }
                    UiButton {                                   // S3g: copy a picture from the computer into the pictures folder
                        visible: grp.isOpen && grp.modelData.k === "pictures"
                        icon: "+"; label: "Add from your computer"; tip: H.tip("addfile")
                        onClicked: Studio.addFromComputer("pictures")
                    }
                    Flow {
                        visible: grp.isOpen && grp.modelData.k === "widgets"; width: parent.width; spacing: S.sp1
                        UiButton { visible: Studio.canBrowse; icon: "+"; label: "Add a widget"; tip: H.tip("mywidgets"); onClicked: Studio.addWidgetFile() }
                        UiButton { label: "Open the folder"; tip: H.tip("mywidgets"); onClicked: Studio.openFolder("widgets/my widgets") }
                    }
                    Text { visible: grp.isOpen && grp.list.length === 0; width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs
                           text: grp.searching ? "Nothing matches \"" + pp.query + "\"" + (pp.fltOn === 0 ? "." : ". Try clearing the filter.")
                                 : "No pictures yet. Add one here, or put PNG, JPG or SVG files in the pictures folder." }
                    Grid {
                        id: grid
                        visible: grp.isOpen
                        columns: Math.max(2, Math.floor(parent.width / 200)); columnSpacing: S.sp2; rowSpacing: S.sp2
                        readonly property real cw: Math.floor((parent.width - (columns - 1) * columnSpacing) / columns)
                        Repeater { model: grp.isOpen ? grp.list : []; delegate: cardC }
                    }
                }
            }
        }
    }

    Component {
        id: cardC
        Item {
            id: card
            required property var modelData
            readonly property string note: M.sourceNote(modelData, pp.noteFor, pp.carFuel)
            readonly property string speed: pp.speedOf(modelData)
            readonly property int under: 24 + (note !== "" ? 16 : 0) + (speed !== "" ? 16 : 0)      // the name, then a line each for the note and the speed
            width: parent ? parent.cw : 100; height: Math.round(width * 0.62) + under
            Rectangle {
                anchors.fill: parent; radius: S.radius
                color: cma.containsMouse ? S.hover : S.row
                border.color: cma.containsMouse ? S.accent : S.line
                Rectangle {
                    id: pvBox
                    x: 6; y: 6; width: parent.width - 12; height: parent.height - card.under - 6; radius: 4
                    color: card.modelData.type === "shape" ? Qt.tint(Theme.bg, Qt.rgba(0.5, 0.55, 0.62, 0.45)) : Theme.bg; clip: true       // shapes are as dark as the background: something lighter behind them
                    Image {                          // S3g: a picture card shows the picture itself
                        anchors.fill: parent; anchors.margins: 4
                        visible: card.modelData.type === "picture" || card.modelData.type === "saved"
                        source: card.modelData.url || ""
                        sourceSize.width: width; sourceSize.height: height
                        fillMode: Image.PreserveAspectFit; asynchronous: true
                    }
                    Loader {                         // the real widget drawing, with this card's settings
                        visible: card.modelData.type !== "picture" && card.modelData.type !== "saved"
                        anchors.centerIn: parent
                        readonly property real asp: pp.shapeOf(card.modelData)      // the shape it is added in
                        width: Math.min(parent.width - 8, (parent.height - 8) * asp)
                        height: width / asp
                        asynchronous: true; active: visible       // one by one while the page is already usable
                        source: "TileHost.qml"; onLoaded: item.cfg = Qt.binding(function () { return card.modelData ? pp.previewCfg(card.modelData) : ({}) })
                    }
                }
                Text { x: 8; y: parent.height - card.under + 3; width: parent.width - 16; elide: Text.ElideRight
                       text: card.modelData.n; color: S.text; font.pixelSize: S.fs }
                Text { x: 8; y: parent.height - card.under + 20; width: parent.width - 16; elide: Text.ElideRight
                       visible: card.note !== ""; text: card.note; color: S.warn; font.pixelSize: S.fsSmall }
            }
            SpeedTag { id: spTag; speed: card.speed; anchors.right: parent.right; anchors.rightMargin: 8; y: card.height - 20 }
            UiKey { name: card.modelData.n + (card.modelData.h ? ", " + card.modelData.h : "") + (card.speed !== "" ? ", read " + card.speed : ""); onPress: pp.addPart(card.modelData) }
            UiTip { text: (card.modelData.h ? card.modelData.h + ". " : "") + "Click to add, or drag onto the canvas"; hovered: cma.containsMouse && !cma.pressed }
            MouseArea {
                id: cma
                anchors.fill: parent; hoverEnabled: true
                cursorShape: Qt.OpenHandCursor
                property bool dragging: false
                property bool wasDrag: false
                property real px: 0
                property real py: 0
                onPressed: (m) => { px = m.x; py = m.y; dragging = false; wasDrag = false }
                onPositionChanged: (m) => {
                    if (!pressed) return
                    if (!dragging && Math.abs(m.x - px) + Math.abs(m.y - py) > 8) dragging = true
                    if (dragging) { var p = mapToItem(null, m.x, m.y); pp.dragMove(card.modelData, p.x, p.y) }
                }
                onReleased: (m) => {
                    if (dragging) { var p = mapToItem(null, m.x, m.y); dragging = false; wasDrag = true; pp.dragEnd(card.modelData, p.x, p.y) }
                }
                onCanceled: { if (dragging) { dragging = false; pp.dragCancel() } }
                onClicked: {
                    if (!wasDrag) pp.addPart(card.modelData)
                }
            }
            Rectangle {                              // your own widgets can be deleted; it asks first
                id: del
                property bool sure: false
                readonly property string file: card.modelData.type === "saved" ? card.modelData.file : (card.modelData.type === "custom" ? card.modelData.dir : "")
                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4
                visible: file !== "" && (cma.containsMouse || delMa.containsMouse || sure || delKey.activeFocus)
                width: sure ? 64 : 22; height: 22; radius: 4; color: sure ? S.danger : S.panel2; border.color: S.line
                Text { anchors.centerIn: parent; text: del.sure ? "Delete?" : "✕"; color: del.sure ? S.bg : S.text; font.pixelSize: S.fsSmall; font.bold: del.sure }
                function go() { if (sure) Studio.deleteWidget(file); else { sure = true; unsure.restart() } }
                Timer { id: unsure; interval: 4000; onTriggered: del.sure = false }
                MouseArea { id: delMa; anchors.fill: parent; hoverEnabled: true; onClicked: del.go() }
                UiKey { id: delKey; radius: 4; name: (del.sure ? "Really delete " : "Delete ") + card.modelData.n; onPress: del.go() }
            }
        }
    }
}
