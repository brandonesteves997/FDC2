import QtQuick
import E85
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Settings panel (S2), right of the canvas.
// With an item selected: a toolbar, a live preview, then tabs (Layout, Style, Shape, Text, Colours, Data) showing
// only what that item really has, each a short page. Design parts open one part at a time.
// Lists of looks (gauge type, design parts, artwork, card shape) follow the spec's rule: click previews it here,
// click the same one again uses it. Switches and sliders change the item straight away.
// Nothing selected: the theme's own settings (colour set, colours, look, icons and buttons).
// Every change goes to the canvas theme through the shared library, so the Studio's Undo, Save and autosave cover it.
Rectangle {
    id: ins
    color: S.panel
    property var item: null                    // the selected item (LayoutManager.currentShapes() entry) or null
    property real screenAspect: 3.5            // the canvas screen's width / height
    property real stageMmW: 300                // the item area in mm (for the size boxes)
    property real stageMmH: 90
    property bool nightView: false
    signal browseDesigns()
    signal removed()
    signal closed()                             // X: back to the theme's own settings (nothing selected)
    signal collapse()                           // fold this panel away
    property bool showZonesMoving: false        // the zones show on the canvas while an item is dragged

    readonly property string itemId: item ? item.id : ""
    readonly property string type: item ? item.type : ""
    readonly property bool gauge: M.isGauge(type)
    readonly property string unit: Config.speedUnit
    property var lookClip: null                 // copied look (design, text, colours)

    // ---- tabs: only the ones the selected item (or the theme) has ----
    property string tab: "layout"
    property string themeTab: "colours"
    property string openPart: ""                // Style tab: the design part whose styles are open ("" = the list)
    readonly property bool hasStyle: gauge || type === "gforce" || type === "lamps" || type === "controls" || type === "zcar" || M.isInfoType(type)
    readonly property var itemTabs: {
        if (!item) return []
        var t = [{ k: "layout", n: "Layout", tip: H.tip("tab_layout") }]
        if (hasStyle) t.push({ k: "style", n: "Style", tip: H.tip("tab_style") })
        t.push({ k: "shape", n: "Shape", tip: H.tip("tab_shape") })
        if (gauge || type === "gforce") t.push({ k: "text", n: "Text", tip: H.tip("tab_text") })
        if (M.colourRoles(item).length > 0) t.push({ k: "colours", n: "Colours", tip: H.tip("tab_colours") })
        if (gauge) t.push({ k: "data", n: "Data", tip: H.tip("tab_data") })
        return t
    }
    readonly property string curTab: {
        for (var i = 0; i < itemTabs.length; ++i) if (itemTabs[i].k === tab) return tab
        return itemTabs.length > 0 ? itemTabs[0].k : ""
    }
    readonly property var themeTabs: [ { k: "colours", n: "Colours", tip: H.tip("theme_colours") }, { k: "look", n: "Look", tip: H.tip("theme_look") },
                                       { k: "icons", n: "Icons", tip: H.tip("theme_icons") } ]
    function isTab(k) { return item !== null && curTab === k }
    function isThemeTab(k) { return item === null && Studio.hasDoc && themeTab === k }

    // ---- click previews, click again uses ----
    property string tryTag: ""
    property var tryProps: null
    onItemIdChanged: { tryTag = ""; tryProps = null; openRole = ""; themeRole = ""; openPart = "" }
    function clearTry() { tryTag = ""; tryProps = null }
    function put(p) {                            // change the item on the canvas
        if (itemId === "") return
        Layouts.setSnap(false)
        Layouts.updateWidget(itemId, p)
        Layouts.setSnap(true)
    }
    function tryOrUse(tag, p) {
        if (tryTag === tag) { put(p); clearTry() }
        else { tryTag = tag; tryProps = p }
    }
    // the item as the preview shows it (with an option being previewed on top)
    readonly property var shownItem: {
        if (!item) return null
        var o = M.copy(item)
        if (tryProps) for (var k in tryProps) o[k] = tryProps[k]
        return o
    }
    readonly property var previewCfg: shownItem ? ({ id: "inspector_preview", type: shownItem.type, style: shownItem.style || "", region: "free",
        bare: shownItem.bare === true, shape: shownItem.shape || "", shapeadj: shownItem.shapeadj || ({}), clip: shownItem.clip === true,
        fade: shownItem.fade || 0, align: shownItem.align || "", tfit: shownItem.tfit !== false, wrap: shownItem.wrap === true,
        palette: shownItem.palette || "", cols: shownItem.cols || ({}), lim: shownItem.lim || ({}), cluster: shownItem.cluster || ({}),
        txt: shownItem.txt || ({}), demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }) : ({})
    readonly property real itemAspect: item ? Math.max(0.3, Math.min(6, item.w * screenAspect / Math.max(0.01, item.h))) : 1

    function cl() { return (item && item.cluster) ? item.cluster : ({}) }
    function txt() { return (item && item.txt) ? item.txt : ({}) }
    function setCl(k, v) { put({ cluster: M.with1(cl(), k, v) }) }
    function setTxt(k, v) { put({ txt: M.with1(txt(), k, v) }) }
    function r3(v) { return Math.round(v * 1000) / 1000 }


    // ---- own colours ----
    property string openRole: ""
    readonly property var stepPresetCols: ({ step_bmw: ["#2F7BFF", "#FF2A2A"], step_ice: ["#D6F6FF", "#3AA4FF"],
                                             step_fire: ["#FFC000", "#FF2400"], step_neon: ["#00F0FF", "#B04DFF"] })
    function themeColour(k) {
        if (k === "artFrom" || k === "artTo") { var sp = stepPresetCols[cl().art || ""]; return sp ? sp[k === "artFrom" ? 0 : 1] : (k === "artFrom" ? Theme.needle : Theme.redZone) }
        if (k === "pattern") return Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)
        return Theme[k]
    }
    function roleColour(k) {
        var c = (item && item.cols) ? item.cols : ({})
        return c[k] !== undefined ? c[k] : themeColour(k)
    }
    readonly property bool ownColours: item ? (item.palette || "") !== "" : false
    function setOwnColours(on) {
        if (on) {                               // start from the colours on screen now, so nothing jumps
            var snap = {}, rs = M.colourRoles(item)
            for (var i = 0; i < rs.length; ++i) snap[rs[i].k] = "" + themeColour(rs[i].k)
            put({ palette: Config.theme, cols: snap })
        } else {
            put({ palette: "", cols: ({}) })
        }
        openRole = ""
    }
    function setRole(k, c) { var m = M.copy((item && item.cols) || ({})); m[k] = "" + c; put({ cols: m }) }

    // ---- theme colours (nothing selected): the shared colour editor, opened only while a colour is changed ----
    property string themeRole: ""
    property int themeTick: 0
    Connections { target: Theme; function onChanged() { ins.themeTick++ } }
    function themeValue(k) { return themeTick >= 0 ? Theme.editValue(k) : "#808080" }
    function themeEdit(k, c, done) {
        if (!Theme.editing) Theme.startEdit()
        Theme.setEditColor(k, Math.max(0, c.hsvHue), c.hsvSaturation, c.hsvValue, c.a)
        if (done) Theme.saveEdit()              // stored in the theme (the Studio reads it back as one undo step)
    }
    function themeLook(fn) { if (!Theme.editing) Theme.startEdit(); fn(); Theme.saveEdit() }
    property string trySet: ""                  // colour set being previewed on the canvas
    function endSetPreview() { if (trySet !== "") { Layouts.endPreview(); trySet = "" } }
    onItemChanged: if (item) endSetPreview()

    Flickable {
        id: fl
        anchors.fill: parent
        contentHeight: col.height + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 0

            // ================================================================ header + preview
            Item {
                width: parent.width; height: 46
                Text { id: insTitle; x: 12; y: 8; width: Math.min(implicitWidth, parent.width - 110); elide: Text.ElideRight
                       text: ins.item ? M.itemName(ins.item) : "Theme"; color: S.text; font.pixelSize: 16; font.bold: true }
                Rectangle {                         // fold the panel away
                    x: parent.width - 36; y: 6; width: 28; height: 28; radius: 14
                    color: fm.containsMouse ? S.hover : "transparent"
                    Text { anchors.centerIn: parent; text: "\u00BB"; color: S.dim; font.pixelSize: 16 }
                    MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.collapse() }
                    UiTip { text: "Fold this panel away (drag its edge to resize it)"; hovered: fm.containsMouse }
                }
                Rectangle {                         // X: close the item, back to the theme settings
                    visible: ins.item !== null
                    x: parent.width - 68; y: 6; width: 28; height: 28; radius: 14
                    color: xm.containsMouse ? S.hover : "transparent"; border.color: xm.containsMouse ? S.line : "transparent"
                    Text { anchors.centerIn: parent; text: "\u2715"; color: S.text; font.pixelSize: 14 }
                    MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.closed() }
                    UiTip { text: "Close this item and go back to the theme's settings (Esc)"; hovered: xm.containsMouse }
                }
                UiInfo { x: insTitle.x + insTitle.width + 8; y: 11; tip: ins.item ? H.tip("itemtools") + " Pick a tab below for the item's settings." : "Nothing is selected, so these settings change the whole theme. Click an item on the canvas for its own settings." }
                Text { x: 12; y: 28; width: parent.width - 24; elide: Text.ElideRight; color: S.faint; font.pixelSize: S.fsSmall
                       text: ins.item ? M.zoneOf(ins.item, ins.screenAspect) + "  ·  layer " + ((ins.item.z || 0) + 1)
                                      : (ins.nightView ? "Night colours are showing: colour changes go to the night palette" : "Nothing selected: these settings are for the whole theme") }
            }
            // item tools
            Flow {
                visible: ins.item !== null
                x: 12; width: parent.width - 24; spacing: 4; bottomPadding: 8
                UiButton { visible: ins.item !== null && M.invertRelevant(ins.item); label: "\u21C4  Flip"; active: ins.item !== null && ins.item.lim !== undefined && ins.item.lim.inv === true
                           tip: ins.item && M.invertRelevant(ins.item) ? "Now: " + M.flipLabel(ins.item).toLowerCase() + ". Click to flip it (the numbers stay readable)." : ""
                           onClicked: ins.put({ lim: M.with1(ins.item.lim || ({}), "inv", ins.item.lim && ins.item.lim.inv === true ? "" : true) }) }
                UiButton { label: "Duplicate"; visible: M.singleTypes.indexOf(ins.type) < 0; tip: "Add a copy of this item next to it"
                           onClicked: {
                               var o = ins.item
                               Layouts.setSnap(false)
                               var nid = Layouts.placeWidget(o.type, Math.min(1 - o.w, o.x + 0.03), Math.min(1 - o.h, o.y + 0.03), o.w, o.h, o.shape || "", o.bare === true, o.style || "", o.clip === true, o.fade || 0)
                               if (nid !== "") Layouts.updateWidget(nid, { palette: o.palette || "", cols: o.cols || ({}), cluster: o.cluster || ({}), txt: o.txt || ({}), lim: o.lim || ({}), shapeadj: o.shapeadj || ({}), align: o.align || "", tfit: o.tfit !== false, wrap: o.wrap === true })
                               Layouts.setSnap(true)
                           } }
                UiButton { visible: ins.gauge || ins.type === "gforce"; label: "Copy look"; tip: "Remember this gauge's design, text and colours"
                           onClicked: ins.lookClip = { cluster: ins.item.cluster || ({}), txt: ins.item.txt || ({}), palette: ins.item.palette || "", cols: ins.item.cols || ({}) } }
                UiButton { visible: ins.gauge || ins.type === "gforce"; enabled: ins.lookClip !== null; label: "Paste look"; tip: "Put the copied look on this gauge"
                           onClicked: ins.put(ins.lookClip) }
                UiButton { visible: ins.gauge; label: "To all gauges"; tip: "Give every gauge this gauge's look"
                           onClicked: {
                               var all = Layouts.currentShapes(), lk = { cluster: ins.item.cluster || ({}), txt: ins.item.txt || ({}), palette: ins.item.palette || "", cols: ins.item.cols || ({}) }
                               Layouts.beginBatch()
                               for (var i = 0; i < all.length; ++i) if (all[i].id !== ins.itemId && M.isGauge(all[i].type)) Layouts.updateWidget(all[i].id, lk)
                               Layouts.endBatch()
                           } }
                UiButton { label: "Reset"; tip: "Back to how the item looked when it was added"
                           onClicked: { var n = M.newItemProps({ type: ins.type, cluster: null })
                                        var keep = (ins.type === "lamps" || ins.type === "controls") ? ins.cl() : ({})
                                        ins.put({ style: n.style, bare: n.bare, shape: n.shape, shapeadj: ({}), clip: n.clip, fade: n.fade, palette: "", cols: ({}), lim: ({}), txt: ({}), cluster: keep }) } }
                UiButton { label: "Remove"; danger: true; tip: "Take this item off the theme (Undo brings it back)"
                           onClicked: { var id = ins.itemId; ins.removed(); Layouts.removePlaced(id) } }
            }
            Rectangle {
                visible: ins.item !== null
                x: 12; width: parent.width - 24; height: Math.min(150, width / Math.max(1, ins.itemAspect) + 16); radius: S.radius
                color: Theme.bg; border.color: ins.tryTag !== "" ? S.warn : S.line; clip: true
                WidgetHost {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 16, (parent.height - 16) * ins.itemAspect)
                    height: width / ins.itemAspect
                    cfg: ins.previewCfg
                    enabled: false
                }
            }
            Rectangle {
                visible: ins.tryTag !== ""
                x: 12; width: parent.width - 24; height: 32; color: "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Previewing - click it again to use it"; color: S.warn; font.pixelSize: S.fs }
                UiButton { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; label: "Cancel"; onClicked: ins.clearTry() }
            }
            Item { width: 1; height: 8 }
            UiTabs {
                visible: ins.item !== null
                tabs: ins.itemTabs; current: ins.curTab
                onPicked: (k) => { ins.tab = k; ins.openPart = ""; fl.contentY = 0 }
            }
            UiTabs {
                visible: ins.item === null && Studio.hasDoc
                tabs: ins.themeTabs; current: ins.themeTab
                onPicked: (k) => { ins.themeTab = k; fl.contentY = 0 }
            }

            // ================================================================ ITEM: position and size
            UiSection {
                title: "Position and size"
                tip: "Type exact positions and sizes in mm, or drag the item on the canvas."
                shown: ins.isTab("layout")
                note: ins.item ? Math.round(ins.item.w * ins.stageMmW) + " x " + Math.round(ins.item.h * ins.stageMmH) + " mm" : ""
                Grid {
                    columns: 2; columnSpacing: 8; rowSpacing: 6; width: parent.width
                    UiField { width: (parent.width - 8) / 2; labelW: 22; label: "X"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.x * ins.stageMmW).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.r3(Number(text) / ins.stageMmW), y: ins.item.y, w: ins.item.w, h: ins.item.h }) }
                    UiField { width: (parent.width - 8) / 2; labelW: 22; label: "Y"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.y * ins.stageMmH).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.r3(Number(text) / ins.stageMmH), w: ins.item.w, h: ins.item.h }) }
                    UiField { width: (parent.width - 8) / 2; labelW: 22; label: "W"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.w * ins.stageMmW).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.item.y, w: ins.r3(Number(text) / ins.stageMmW), h: ins.item.h }) }
                    UiField { width: (parent.width - 8) / 2; labelW: 22; label: "H"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.h * ins.stageMmH).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.item.y, w: ins.item.w, h: ins.r3(Number(text) / ins.stageMmH) }) }
                }
            }
            UiSection {
                title: "Put it in a zone"
                tip: H.tip("zonepicker")
                shown: ins.isTab("layout")
                ZonePicker {
                    aspect: ins.screenAspect
                    mmW: ins.stageMmW; mmH: ins.stageMmH
                    item: ins.item
                    others: ins.item ? Layouts.currentShapes() : []
                    onPicked: (z) => ins.put({ x: z.x, y: z.y, w: Math.max(0.06, z.w), h: Math.max(0.06, z.h) })
                }
                UiSwitch { label: "Show zones on the canvas while moving"; hint: "Handy with Snap on"
                           tip: "On: the zones appear on the canvas while you drag an item. Off: they stay hidden (the Zones button in the top bar shows them all the time)."
                           checked: ins.showZonesMoving; onToggled: (on) => ins.showZonesMoving = on }
            }
            UiSection {
                title: "Layer"
                tip: H.tip("layers")
                shown: ins.isTab("layout")
                note: ins.item ? "layer " + ((ins.item.z || 0) + 1) : ""
                Row {
                    spacing: 6
                    UiButton { label: "Bring forward"; tip: "In front of the item above it"; onClicked: Layouts.moveLayer(ins.itemId, 1) }
                    UiButton { label: "Send back"; tip: "Behind the item below it"; onClicked: Layouts.moveLayer(ins.itemId, -1) }
                }
            }

            // ================================================================ ITEM: gauge type
            UiSection {
                title: "Gauge type"
                tip: H.tip("type")
                shown: ins.isTab("style") && ins.gauge
                note: ins.item && ins.gauge ? M.typeList[M.typeIndex(ins.item)].n : ""
                Grid {
                    columns: 3; spacing: 6; width: parent.width
                    Repeater {
                        model: ins.gauge ? M.typeList : []
                        Rectangle {
                            id: tcell
                            required property var modelData
                            required property int index
                            readonly property bool now: ins.item && M.typeIndex(ins.item) === index
                            readonly property bool trying: ins.tryTag === "type:" + index
                            width: (parent.width - 12) / 3; height: width * 0.8 + 18; radius: S.radius
                            color: tm.containsMouse ? S.hover : S.row
                            border.color: trying ? S.warn : (now ? S.accent : S.line); border.width: now || trying ? 2 : 1
                            Rectangle {
                                x: 4; y: 4; width: parent.width - 8; height: parent.height - 24; radius: 3; color: Theme.bg; clip: true
                                WidgetHost {
                                    anchors.fill: parent; anchors.margins: 3; enabled: false
                                    cfg: { var w = M.withType(ins.item || ({ type: "rpm" }), tcell.index)
                                           return { id: "type_pv_" + tcell.index, type: ins.type, style: w.style, region: "free", bare: true, shape: "",
                                                    cluster: w.cluster, palette: ins.item ? (ins.item.palette || "") : "", cols: ins.item ? (ins.item.cols || ({})) : ({}),
                                                    lim: ins.item ? (ins.item.lim || ({})) : ({}), txt: ({}), x: 0, y: 0, w: 1, h: 1, z: 0 } }
                                }
                            }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 17; text: parent.modelData.n; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: if (!tcell.now) ins.tryOrUse("type:" + tcell.index, M.withType(ins.item, tcell.index)) }
                        }
                    }
                }
            }

            // ================================================================ ITEM: design (one part open at a time)
            UiSection {
                id: designSec
                title: ins.openPart === "" ? "Design" : "Design - " + partName(ins.openPart)
                tip: H.tip("design")
                shown: ins.isTab("style") && (ins.gauge || ins.type === "gforce")
                readonly property var catalogue: Theme.clusterParts()
                readonly property var groups: ins.item && shown ? M.partGroups(ins.item, catalogue, Theme.clusterGroups()) : []
                readonly property var art: ins.item && ins.gauge ? M.artFor(ins.item, catalogue) : []
                readonly property var artOptions: art.length > 0 ? [{ key: "", label: "Plain (drawn)", family: "" }].concat(art.map(function (a) { return { key: a.key, label: a.label, family: "" } })) : []
                // the parts list: artwork first (when this type has any), then every part this gauge shape uses
                readonly property var rows: (art.length > 0 ? [{ key: "art", label: "Artwork", options: artOptions }] : []).concat(groups)
                function partName(k) { for (var i = 0; i < rows.length; ++i) if (rows[i].key === k) return rows[i].label; return "" }
                function currentLabel(r) {
                    var v = r.key === "art" ? (ins.cl().art || "") : M.partValue(ins.item, r.key)
                    for (var i = 0; i < r.options.length; ++i) if (r.options[i].key === v) return r.options[i].label
                    return "Standard"
                }
                readonly property var openRow: { for (var i = 0; i < rows.length; ++i) if (rows[i].key === ins.openPart) return rows[i]; return null }

                // --- the list
                Column {
                    visible: ins.openPart === ""
                    width: parent.width; spacing: 2
                    UiButton { visible: ins.gauge; label: "Browse ready-made designs"; tip: H.tip("designs"); onClicked: ins.browseDesigns() }
                    Item { width: 1; height: 4 }
                    Repeater {
                        model: ins.openPart === "" ? designSec.rows : []
                        Rectangle {
                            id: prow
                            required property var modelData
                            width: parent.width; height: 32; radius: 4
                            color: prm.containsMouse ? S.hover : S.row
                            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: prow.modelData.label; color: S.text; font.pixelSize: S.fs }
                            Text { anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter
                                   width: parent.width * 0.5; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                                   text: designSec.currentLabel(prow.modelData); color: S.dim; font.pixelSize: S.fsSmall }
                            Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "›"; color: S.dim; font.pixelSize: 16 }
                            MouseArea { id: prm; anchors.fill: parent; hoverEnabled: true; onClicked: { ins.clearTry(); ins.openPart = prow.modelData.key } }
                        }
                    }
                    Item { width: 1; height: 6 }
                    UiSlider { visible: ins.gauge; label: "Shape position left / right"; tip: "Slides the drawn gauge inside its box"
                               value: ((ins.txt().bx || 0) + 0.3) / 0.6; valueText: Math.round((ins.txt().bx || 0) * 100) + " %"
                               onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "bx", Math.round((v * 0.6 - 0.3) * 100) / 100) }
                               onReleased: (v) => { ins.tryProps = null; ins.setTxt("bx", Math.round((v * 0.6 - 0.3) * 100) / 100) } }
                    UiSlider { visible: ins.gauge; label: "Shape position up / down"; tip: "Slides the drawn gauge inside its box"
                               value: ((ins.txt().by || 0) + 0.3) / 0.6; valueText: Math.round((ins.txt().by || 0) * 100) + " %"
                               onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "by", Math.round((v * 0.6 - 0.3) * 100) / 100) }
                               onReleased: (v) => { ins.tryProps = null; ins.setTxt("by", Math.round((v * 0.6 - 0.3) * 100) / 100) } }
                    UiButton { label: "Reset design"; tip: "Every design part back to standard"; onClicked: { ins.clearTry(); ins.put({ cluster: ({}) }) } }
                }

                // --- one part open
                Column {
                    visible: ins.openPart !== "" && designSec.openRow !== null
                    width: parent.width; spacing: 6
                    UiButton { label: "‹  All design parts"; onClicked: { ins.clearTry(); ins.openPart = "" } }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: "Click a style to preview it above, click it again to use it." }
                    Flow {
                        width: parent.width; spacing: 4
                        Repeater {
                            model: designSec.openRow ? designSec.openRow.options : []
                            OptionChip {
                                required property var modelData
                                required property int index
                                readonly property string part: designSec.openRow ? designSec.openRow.key : ""
                                label: modelData.label
                                family: modelData.family
                                newFamily: index === 0 || designSec.openRow.options[index - 1].family !== modelData.family
                                now: part === "art" ? (ins.cl().art || "") === modelData.key : M.partValue(ins.item, part) === modelData.key
                                trying: ins.tryTag === "part:" + part + "|" + modelData.key
                                onPicked: {
                                    if (now) return
                                    var c
                                    if (part === "art") c = M.with1(ins.cl(), "art", modelData.key)
                                    else {
                                        var def = M.partDefault[part] || ""
                                        c = M.with1(ins.cl(), part, modelData.key === def ? "" : modelData.key)
                                        if (part === "dialv") delete c.art
                                    }
                                    ins.tryOrUse("part:" + part + "|" + modelData.key, { cluster: c })
                                }
                            }
                        }
                    }
                    UiChoice {
                        visible: designSec.openRow !== null && designSec.openRow.key === "bg" && ins.item !== null && !!ins.cl().bg && ins.cl().bg !== "plain"
                        label: "Pattern edge"
                        options: ins.item ? M.bgFitText(ins.item) : []
                        current: ins.cl().bgfit || "inside"
                        onPicked: (k) => ins.setCl("bgfit", k === "inside" ? "" : k)
                    }
                }
            }

            // ================================================================ ITEM: limits
            UiSection {
                title: "Limits and marker"
                tip: H.tip("tab_data")
                shown: ins.isTab("data")
                note: ins.item && ins.item.lim && Object.keys(ins.item.lim).length > 0 ? "Customised" : "Normal for this gauge"
                Repeater {
                    model: ins.gauge ? M.limRows(ins.type) : []
                    UiSlider {
                        required property var modelData
                        label: modelData.t
                        value: ins.shownItem ? M.limPos(ins.shownItem, modelData.k, ins.unit) : 0
                        valueText: ins.shownItem ? M.limText(ins.shownItem, modelData.k, ins.unit) : ""
                        onMoved: (v) => ins.tryProps = { lim: M.with1(ins.item.lim || ({}), modelData.k, M.limFromPos(ins.item, modelData.k, v, ins.unit)) }
                        onReleased: (v) => { var l = M.with1(ins.item.lim || ({}), modelData.k, M.limFromPos(ins.item, modelData.k, v, ins.unit)); ins.tryProps = null; ins.put({ lim: l }) }
                    }
                }
                Row {
                    visible: ins.item !== null && ins.gauge && M.limVal(ins.item, "mark", ins.unit) >= 0
                    spacing: 6
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Marker colour"; color: S.text; font.pixelSize: S.fs }
                    Repeater {
                        model: M.limMarkCols
                        Rectangle {
                            required property var modelData
                            width: 22; height: 22; radius: 11; color: modelData
                            border.color: ins.item && ins.item.lim && ins.item.lim.markCol === modelData ? "#FFFFFF" : S.line; border.width: 2
                            MouseArea { anchors.fill: parent; onClicked: ins.put({ lim: M.with1(ins.item.lim || ({}), "markCol", parent.modelData) }) }
                        }
                    }
                }
                UiButton { label: "Back to normal limits"; tip: "The car's own values (Flip stays as it is)"
                           onClicked: ins.put({ lim: ins.item.lim && ins.item.lim.inv === true ? ({ inv: true }) : ({}) }) }
            }

            // ================================================================ ITEM: text and label
            UiSection {
                title: "Text and label"
                tip: H.tip("tab_text")
                shown: ins.isTab("text")
                UiSwitch { label: "Value text"; checked: ins.txt().val !== false; onToggled: (on) => ins.setTxt("val", on ? "" : false) }
                UiChoice {
                    label: "Label"
                    options: M.labelIconOk(ins.type) ? [{ k: "text", n: "Text" }, { k: "icon", n: "Icon" }, { k: "off", n: "Off" }] : [{ k: "text", n: "Text" }, { k: "off", n: "Off" }]
                    current: ins.item ? M.labelMode(ins.item) : "text"
                    onPicked: (k) => ins.setTxt("lab", k === "off" ? false : (k === "icon" ? "icon" : ""))
                }
                UiSlider { label: "Value size"; value: ((ins.txt().size || 1) - 0.6) / 1.2; valueText: Math.round((ins.txt().size || 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "size", Math.round((0.6 + v * 1.2) * 20) / 20) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("size", Math.round((0.6 + v * 1.2) * 20) / 20) } }
                UiSlider { visible: ins.txt().lab !== false; label: "Label size"; value: ((ins.txt().lsize || 1) - 0.6) / 1.2; valueText: Math.round((ins.txt().lsize || 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "lsize", Math.round((0.6 + v * 1.2) * 20) / 20) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("lsize", Math.round((0.6 + v * 1.2) * 20) / 20) } }
                Repeater {
                    model: [ { k: "dx", t: "Value left / right", on: ins.txt().val !== false }, { k: "dy", t: "Value up / down", on: ins.txt().val !== false },
                             { k: "ldx", t: "Label left / right", on: ins.txt().lab !== false }, { k: "ldy", t: "Label up / down", on: ins.txt().lab !== false } ]
                    UiSlider {
                        required property var modelData
                        visible: modelData.on
                        label: modelData.t
                        value: ((ins.txt()[modelData.k] || 0) + 0.5) / 1.0
                        valueText: Math.round((ins.txt()[modelData.k] || 0) * 100) + " %"
                        onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), modelData.k, Math.round((v - 0.5) * 100) / 100) }
                        onReleased: (v) => { ins.tryProps = null; ins.setTxt(modelData.k, Math.round((v - 0.5) * 100) / 100) }
                    }
                }
                UiButton { label: "Reset text"
                           onClicked: { var t = ({}), o = ins.txt()           // the shape position belongs to the design, so it stays
                                        if (o.bx) t.bx = o.bx
                                        if (o.by) t.by = o.by
                                        ins.put({ txt: t }) } }
            }

            // ================================================================ ITEM: lamps
            UiSection {
                title: "Lamps"
                tip: "Which lamps this item shows and the look around them. The symbols and their colours are the fixed warning-lamp set."
                shown: ins.isTab("style") && ins.type === "lamps"
                note: "Colours are fixed (ISO 2575)"
                UiChoice { label: "Which lamps"; options: M.lmpGroups; current: ins.cl().group || "all"; onPicked: (k) => ins.setCl("group", k) }
                UiChoice { visible: (ins.cl().group || "all") === "one"; label: "Lamp"; options: M.lmpLamps; current: ins.cl().lamp || "left"; onPicked: (k) => ins.setCl("lamp", k) }
                UiChoice { label: "Style"; options: M.lmpLooks; current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
                UiChoice { label: "When to show"; options: M.lmpShows; current: ins.cl().show || "always"; onPicked: (k) => ins.setCl("show", k) }
            }

            // ================================================================ ITEM: controls
            UiSection {
                title: "Controls"
                tip: "Which buttons this item holds and their style."
                shown: ins.isTab("style") && ins.type === "controls"
                UiChoice { label: "Control group"; options: M.ctlGroups; current: ins.cl().group || "roof"; onPicked: (k) => ins.setCl("group", k) }
                UiChoice { label: "Buttons"; options: M.ctlVariants; current: ins.cl().variant || "full"; onPicked: (k) => ins.setCl("variant", k) }
                UiChoice { label: "Style"; options: M.ctlLooks; current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
            }

            // ================================================================ ITEM: info text
            UiSection {
                title: "Text layout"
                tip: "How the clock or trip text sits in its box."
                shown: ins.isTab("style") && M.isInfoType(ins.type)
                UiChoice { label: "Align"; options: M.alignList; current: ins.item ? (ins.item.align || "") : ""; onPicked: (k) => ins.put({ align: k }) }
                UiSwitch { label: "Keep text inside the shape"; checked: ins.item !== null && ins.item.tfit !== false; onToggled: (on) => ins.put({ tfit: on }) }
                UiSwitch { label: "Wrap text onto more lines"; checked: ins.item !== null && ins.item.wrap === true; onToggled: (on) => ins.put({ wrap: on }) }
            }

            // ================================================================ ITEM: Z4 car
            UiSection {
                title: "Z4 car"
                tip: "What is drawn round the wireframe car. In the car the Widgets menu can change trees, lamp posts, speed lines and glow."
                shown: ins.isTab("style") && ins.type === "zcar"
                note: "The car's Widgets menu can change these"
                Repeater {
                    model: ins.type === "zcar" ? M.zcSettings : []
                    UiSwitch {
                        required property var modelData
                        label: modelData.n
                        checked: ins.item !== null && M.zcOn(ins.item, modelData.k)
                        onToggled: (on) => ins.setCl("zc_" + modelData.k, on)
                    }
                }
            }

            // ================================================================ ITEM: card and edge
            UiSection {
                id: cardSec
                title: "Card and edge"
                tip: H.tip("tab_shape")
                shown: ins.isTab("shape")
                UiSwitch { label: "Card behind"; hint: "A panel behind the item"; tip: "Draws a panel behind the item in the card colour"; checked: ins.item !== null && ins.item.bare !== true
                           onToggled: (on) => ins.put({ bare: !on }) }
                Text { text: "Shape"; color: S.text; font.pixelSize: S.fs }
                Grid {
                    columns: 4; spacing: 6; width: parent.width
                    Repeater {
                        model: ins.item ? M.shapeList : []
                        Rectangle {
                            id: shc
                            required property var modelData
                            readonly property bool now: ins.item && (ins.item.shape || "") === modelData.k
                            readonly property bool trying: ins.tryTag === "shape:" + modelData.k
                            width: (parent.width - 18) / 4; height: width * 0.75 + 16; radius: S.radius
                            color: sm2.containsMouse ? S.hover : S.row
                            border.color: trying ? S.warn : (now ? S.accent : S.line); border.width: now || trying ? 2 : 1
                            ShapeCard { x: 6; y: 6; width: parent.width - 12; height: parent.height - 26; shape: shc.modelData.k === "" ? "rect" : shc.modelData.k
                                        fill: S.hover; stroke: S.dim; strokeW: 1 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 15; width: parent.width - 4; elide: Text.ElideRight
                                   horizontalAlignment: Text.AlignHCenter; text: shc.modelData.n; color: S.text; font.pixelSize: 10 }
                            MouseArea { id: sm2; anchors.fill: parent; hoverEnabled: true
                                        onClicked: if (!shc.now) ins.tryOrUse("shape:" + shc.modelData.k, { shape: shc.modelData.k, shapeadj: ({}) }) }
                        }
                    }
                }
                UiChoice { label: "Edge"; tip: "Cuts what is inside to the shape, with a hard or soft edge (used to blend CarPlay into a shape)"; options: M.edgeList.map(function (e, i) { return { k: "" + i, n: e.n } })
                           current: ins.item ? "" + M.edgeIndex(ins.item) : "0"
                           onPicked: (k) => { var e = M.edgeList[parseInt(k)]; ins.put({ clip: e.clip, fade: e.fade }) } }
                // shape points: drag a dot to reshape the card
                Column {
                    visible: ins.item !== null && (ins.item.shape || "") !== "" && ins.item.bare !== true
                    width: parent.width; spacing: 6
                    Text { text: "Shape points (drag a dot)"; color: S.text; font.pixelSize: S.fs }
                    Rectangle {
                        id: ptsBox
                        width: parent.width; height: Math.min(150, width / Math.max(0.5, ins.itemAspect)); color: S.bg; radius: 4
                        readonly property var pts: ins.item ? (ins.tryProps && ins.tryProps.shapeadj ? ins.tryProps.shapeadj.pts : M.shapeNorm(ins.item, ins.itemAspect)) : []
                        Canvas {
                            id: ptsCv
                            anchors.fill: parent; anchors.margins: 10
                            property var p: ptsBox.pts
                            onPChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onPaint: {
                                var c = getContext("2d"); c.reset()
                                if (!p || p.length < 6) return
                                c.beginPath(); c.moveTo(p[0] * width, p[1] * height)
                                for (var i = 2; i < p.length; i += 2) c.lineTo(p[i] * width, p[i + 1] * height)
                                c.closePath(); c.fillStyle = "#2E343C"; c.fill(); c.strokeStyle = "#9AA0A8"; c.lineWidth = 1.5; c.stroke()
                            }
                        }
                        Repeater {
                            model: ptsBox.pts ? ptsBox.pts.length / 2 : 0
                            Rectangle {
                                required property int index
                                width: 12; height: 12; radius: 6; color: S.accent; border.color: "#FFFFFF"
                                x: 10 + ptsBox.pts[index * 2] * ptsCv.width - 6
                                y: 10 + ptsBox.pts[index * 2 + 1] * ptsCv.height - 6
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
                                    function moveTo(m) {
                                        var p = mapToItem(ptsCv, m.x, m.y), f = ptsBox.pts.slice()
                                        f[index * 2] = Math.round(Math.max(0, Math.min(1, p.x / ptsCv.width)) * 1000) / 1000
                                        f[index * 2 + 1] = Math.round(Math.max(0, Math.min(1, p.y / ptsCv.height)) * 1000) / 1000
                                        return f
                                    }
                                    onPositionChanged: (m) => { if (pressed) ins.tryProps = { shapeadj: { pts: moveTo(m) } } }
                                    onReleased: (m) => { var f = moveTo(m); ins.tryProps = null; ins.put({ shapeadj: { pts: f } }) }
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 6
                        UiButton { label: "More points"; onClicked: ins.put({ shapeadj: { pts: M.shapeMore(ptsBox.pts) } }) }
                        UiButton { label: "Reset points"; onClicked: ins.put({ shapeadj: ({}) }) }
                    }
                }
            }

            // ================================================================ ITEM: own colours
            UiSection {
                title: "Colours"
                tip: H.tip("tab_colours")
                shown: ins.isTab("colours")
                UiSwitch { label: "Own colours"; tip: "On: this item keeps its own colours. Off: it follows the theme"; hint: ins.ownColours ? "This item keeps its own colours" : "Follows the theme's colours"
                           checked: ins.ownColours; onToggled: (on) => ins.setOwnColours(on) }
                Repeater {
                    model: ins.item && ins.ownColours ? M.colourRoles(ins.item) : []
                    Column {
                        id: rr
                        required property var modelData
                        width: parent.width; spacing: 6
                        Rectangle {
                            width: parent.width; height: 30; radius: 4; color: rm.containsMouse ? S.hover : "transparent"
                            Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 4
                                        color: ins.roleColour(rr.modelData.k); border.color: S.line }
                            Text { x: 34; anchors.verticalCenter: parent.verticalCenter; text: rr.modelData.n; color: S.text; font.pixelSize: S.fs }
                            Text { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                                   text: "" + ins.roleColour(rr.modelData.k); color: S.faint; font.pixelSize: S.fsSmall; font.family: "monospace" }
                            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.openRole = ins.openRole === rr.modelData.k ? "" : rr.modelData.k }
                        }
                        ColourPicker {
                            visible: ins.openRole === rr.modelData.k
                            value: ins.roleColour(rr.modelData.k)
                            onChanging: (c) => { var m = M.copy((ins.item && ins.item.cols) || ({})); m[rr.modelData.k] = "" + c; ins.tryProps = { cols: m } }
                            onPicked: (c) => { ins.tryProps = null; ins.setRole(rr.modelData.k, c) }
                        }
                        UiButton { visible: ins.openRole === rr.modelData.k; label: "Use the theme's colour"
                                   onClicked: ins.setRole(rr.modelData.k, ins.themeColour(rr.modelData.k)) }
                    }
                }
            }

            // ================================================================ THEME: colour set
            UiSection {
                title: "Colour set"
                tip: "Click a set to preview it on the canvas, click it again to use it."
                shown: ins.isThemeTab("colours")
                note: ins.trySet !== "" ? "Previewing - click again to use" : ""
                Grid {
                    columns: 3; spacing: 6; width: parent.width
                    Repeater {
                        model: ins.item === null ? Theme.themeList() : []
                        Rectangle {
                            id: setc
                            required property var modelData
                            readonly property bool trying: ins.trySet === modelData.key
                            width: (parent.width - 12) / 3; height: 46; radius: S.radius
                            color: stm.containsMouse ? S.hover : S.row; border.color: trying ? S.warn : S.line; border.width: trying ? 2 : 1
                            Row { x: 6; y: 6; spacing: 3
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.bg; border.color: S.line }
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.accent } }
                            Text { x: 6; y: 26; width: parent.width - 12; elide: Text.ElideRight; text: setc.modelData.name; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: stm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            if (ins.trySet === setc.modelData.key) { Layouts.endPreview(); ins.trySet = ""; Theme.select(setc.modelData.key) }
                                            else { ins.trySet = setc.modelData.key; Layouts.previewPreset(setc.modelData.key) }
                                        } }
                        }
                    }
                }
                UiButton { visible: ins.trySet !== ""; label: "Cancel preview"; onClicked: ins.endSetPreview() }
            }

            // ================================================================ THEME: colours
            UiSection {
                title: ins.nightView ? "Night colours" : "Theme colours"
                tip: "Click a colour to open the picker. In Night view these are the night colours."
                shown: ins.isThemeTab("colours")
                Repeater {
                    model: ins.item === null ? Theme.editRows() : []
                    Column {
                        id: tr
                        required property var modelData
                        required property int index
                        width: parent.width; spacing: 6
                        Text { visible: tr.index === 0 || Theme.editRows()[tr.index - 1].group !== tr.modelData.group
                               topPadding: 6; text: ("" + tr.modelData.group).toUpperCase(); color: S.faint; font.pixelSize: S.fsSmall; font.bold: true }
                        Rectangle {
                            width: parent.width; height: 28; radius: 4; color: trm.containsMouse ? S.hover : "transparent"
                            Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 4
                                        color: ins.themeValue(tr.modelData.key); border.color: S.line }
                            Text { x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; elide: Text.ElideRight
                                   text: tr.modelData.label; color: S.text; font.pixelSize: S.fs }
                            MouseArea { id: trm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: ins.themeRole = ins.themeRole === tr.modelData.key ? "" : tr.modelData.key }
                        }
                        ColourPicker {
                            visible: ins.themeRole === tr.modelData.key
                            value: ins.themeValue(tr.modelData.key)
                            onChanging: (c) => ins.themeEdit(tr.modelData.key, c, false)
                            onPicked: (c) => ins.themeEdit(tr.modelData.key, c, true)
                        }
                    }
                }
            }

            // ================================================================ THEME: look
            UiSection {
                title: "Look"
                tip: H.tip("theme_look")
                shown: ins.isThemeTab("look")
                UiSlider { label: "Corner rounding"; value: Theme.radius / 3; valueText: (Math.round(Theme.radius * 10) / 10).toFixed(1)
                           onReleased: (v) => ins.themeLook(function () { Theme.setEditRadius(Math.round(v * 30) / 10) }) }
                UiSwitch { label: "Outlines"; hint: "A thin line round cards and the CarPlay area"; checked: Theme.outlines
                           onToggled: (on) => ins.themeLook(function () { Theme.setEditOutlines(on) }) }
                UiChoice { label: "Clock style"; options: [{ k: "stacked", n: "Stacked" }, { k: "big", n: "Big" }, { k: "inline", n: "One line" }]
                           current: Theme.clockStyle; onPicked: (k) => ins.themeLook(function () { Theme.setEditClockStyle(k) }) }
                UiChoice { label: "Trip info style"; options: [{ k: "list", n: "List" }, { k: "columns", n: "Columns" }]
                           current: Theme.obcStyle; onPicked: (k) => ins.themeLook(function () { Theme.setEditObcStyle(k) }) }
            }

            // ================================================================ THEME: icons and buttons
            UiSection {
                title: "Icons and buttons"
                tip: H.tip("theme_icons")
                shown: ins.isThemeTab("icons")
                note: "Warning lamps never change"
                property string tryPack: ""
                id: packSec
                Repeater {
                    model: [ { k: "oem", n: "FDC2 OEM" }, { k: "cartoon", n: "Cartoon" }, { k: "realistic", n: "Realistic" }, { k: "neon", n: "Neon" },
                             { k: "blueprint", n: "Blueprint" }, { k: "retro", n: "Retro pixel" }, { k: "glass", n: "Glass" } ]
                    Rectangle {
                        id: pk
                        required property var modelData
                        readonly property bool now: Theme.iconPack === modelData.k
                        readonly property bool trying: packSec.tryPack === modelData.k
                        width: parent.width; height: 44; radius: S.radius
                        color: pkm.containsMouse ? S.hover : S.row
                        border.color: trying ? S.warn : (now ? S.accent : S.line); border.width: now || trying ? 2 : 1
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: pk.modelData.n + (pk.trying ? "  (click again to use)" : ""); color: S.text; font.pixelSize: S.fs }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            ShapeCard { width: 30; height: 30; shape: "notch"; packOverride: pk.modelData.k; fill: Theme.button; stroke: Theme.accent }
                            Repeater {
                                model: ["menu", "speaker", "settings"]
                                MenuIcon { required property var modelData; width: 26; height: 26; name: modelData; pack: pk.modelData.k; color: S.text }
                            }
                        }
                        MouseArea { id: pkm; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { if (pk.now) return
                                                 if (packSec.tryPack === pk.modelData.k) { packSec.tryPack = ""; Theme.setLookValue("icon_pack", pk.modelData.k) }
                                                 else packSec.tryPack = pk.modelData.k } }
                    }
                }
            }

            Text {
                visible: !Studio.hasDoc
                x: 12; width: parent.width - 24; topPadding: 20; wrapMode: Text.WordWrap
                text: "Open a theme or start a new one (FILE > New theme or Library)."; color: S.faint; font.pixelSize: S.fs
            }
        }
    }

    // a look option to preview (first click) and use (second click)
    component OptionChip: Item {
        id: oc
        property string label: ""
        property string family: ""
        property bool newFamily: false
        property bool now: false
        property bool trying: false
        signal picked()
        width: newFamily && family !== "" ? parent.width : chip.width
        height: (newFamily && family !== "" ? 18 : 0) + chip.height
        Text { visible: oc.newFamily && oc.family !== ""; text: oc.family; color: S.faint; font.pixelSize: S.fsSmall }
        Rectangle {
            id: chip
            y: oc.newFamily && oc.family !== "" ? 18 : 0
            height: 26; width: ot.implicitWidth + 18; radius: S.radius
            color: oc.now ? S.accentDim : (om.containsMouse ? S.hover : S.row)
            border.color: oc.trying ? S.warn : (oc.now ? S.accent : S.line); border.width: oc.trying || oc.now ? 2 : 1
            Text { id: ot; anchors.centerIn: parent; text: oc.label; color: S.text; font.pixelSize: S.fs }
            MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: oc.picked() }
        }
    }
}
