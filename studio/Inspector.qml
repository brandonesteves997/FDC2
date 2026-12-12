import QtQuick
import E85
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Settings panel (S2), right of the canvas.
// With an item selected: a toolbar, a live preview, then tabs (Layout, Style, Shape, Text, Colours, Data) showing
// only what that item really has, each a short page. Design parts open one part at a time.
// Lists of looks (gauge type, design parts, artwork, card shape) follow the spec's rule: click previews it here,
// S3l: one click uses it (Undo takes it back). Switches and sliders change the item straight away.
// Nothing selected: the theme's own settings (colour set, colours, look, icons and buttons).
// Every change goes to the canvas theme through the shared library, so the Studio's Undo, Save and autosave cover it.
// S3: the preview has a tester (move the value, light the lamps, drive the Z4) that only acts in the preview;
// Layout has position, size and rotation sliders; Style and Shape show their choices as pictures; edges get
// distance sliders; cards get effects; warnings get their own effect; boost picks bar or psi; the Z4 an intensity.
Rectangle {
    id: ins
    color: S.panel
    gradient: Gradient { GradientStop { position: 0; color: S.panelTop } GradientStop { position: 1; color: S.panelBottom } }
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
    // S3e: the speed unit plus the chosen car's ranges, for the gauge limit sliders: when the car or its ranges
    // change, everything worked out from them is worked out again
    readonly property string limUnit: { M.setCar(Vehicles.ranges); return Config.speedUnit + "|" + JSON.stringify(Vehicles.ranges) }
    property var lookClip: null                 // copied look (design, text, colours)
    // ---- S3e: card shape points ----
    property bool ptsOnScreen: false            // the dots are edited on the canvas (StudioMain draws them there)
    property string savedNote: ""
    onPtsOnScreenChanged: savedNote = ""
    readonly property bool adjSmooth: item !== null && item.shapeadj !== undefined && item.shapeadj !== null && item.shapeadj.smooth === true
    function adjWith(pts) { var a = { pts: pts }; if (adjSmooth) a.smooth = true; return a }
    // the outline through the points (fractions), straight or smooth: the same curve the card draws (ShapeCard)
    function tracePts(c, p, w, h, smooth) {
        var n = Math.floor(p.length / 2)
        function X(i) { i = (i + n) % n; return p[i * 2] * w }
        function Y(i) { i = (i + n) % n; return p[i * 2 + 1] * h }
        c.beginPath(); c.moveTo(X(0), Y(0))
        for (var i = 0; i < n; ++i) {
            if (smooth) c.bezierCurveTo(X(i) + (X(i + 1) - X(i - 1)) / 6, Y(i) + (Y(i + 1) - Y(i - 1)) / 6,
                                        X(i + 1) - (X(i + 2) - X(i)) / 6, Y(i + 1) - (Y(i + 2) - Y(i)) / 6, X(i + 1), Y(i + 1))
            else if (i + 1 < n) c.lineTo(X(i + 1), Y(i + 1))
        }
        c.closePath()
    }
    // move point i to (x, y) (fractions), snapping to another point's x or y (and to the edges / centre) within tx, ty;
    // extra: more x / y lines to snap to (e.g. other items' edges when editing on the canvas). Returns { pts, gx, gy }.
    function snapPt(pts, i, x, y, tx, ty, extraX, extraY) {
        x = Math.max(0, Math.min(1, x)); y = Math.max(0, Math.min(1, y))
        var lx = [0, 0.5, 1].concat(extraX || []), ly = [0, 0.5, 1].concat(extraY || [])
        for (var j = 0; j * 2 < pts.length; ++j) if (j !== i) { lx.push(pts[j * 2]); ly.push(pts[j * 2 + 1]) }
        var gx = -1, gy = -1, bx = tx, by = ty
        for (var a = 0; a < lx.length; ++a) if (Math.abs(lx[a] - x) < bx) { bx = Math.abs(lx[a] - x); gx = lx[a] }
        for (var b = 0; b < ly.length; ++b) if (Math.abs(ly[b] - y) < by) { by = Math.abs(ly[b] - y); gy = ly[b] }
        if (gx >= 0) x = gx
        if (gy >= 0) y = gy
        var f = pts.slice()
        f[i * 2] = Math.round(x * 1000) / 1000; f[i * 2 + 1] = Math.round(y * 1000) / 1000
        return { pts: f, gx: gx, gy: gy }
    }

    // ---- S3e: item actions, shared by the buttons and the keys (Help > Keyboard) ----
    property var itemClip: null                 // Ctrl+C: a whole item, for Ctrl+V
    function placeCopy(o, dx, dy) {                 // a new item like o, offset by dx, dy (fractions); returns its id
        if (!o || M.singleTypes.indexOf(o.type) >= 0) return ""
        Layouts.setSnap(false)
        var nid = Layouts.placeWidget(o.type, Math.max(0, Math.min(1 - o.w, o.x + dx)), Math.max(0, Math.min(1 - o.h, o.y + dy)), o.w, o.h,
                                      o.shape || "", o.bare === true, o.style || "", o.clip === true, o.fade || 0)
        if (nid !== "") Layouts.updateWidget(nid, { palette: o.palette || "", cols: o.cols || ({}), cluster: o.cluster || ({}), txt: o.txt || ({}),
                                                   lim: o.lim || ({}), shapeadj: o.shapeadj || ({}), align: o.align || "", tfit: o.tfit !== false,
                                                   wrap: o.wrap === true, fx: o.fx || ({}) })
        Layouts.setSnap(true)
        return nid
    }
    function duplicateItem() { return item ? placeCopy(item, 0.03, 0.03) : "" }
    function copyItem() { if (item) itemClip = JSON.parse(JSON.stringify(item)) }
    function pasteItem() {
        if (itemClip === null) return ""
        var nid = placeCopy(itemClip, 0.03, 0.03)
        if (nid !== "") { var c = JSON.parse(JSON.stringify(itemClip)); c.x = Math.min(1 - c.w, c.x + 0.03); c.y = Math.min(1 - c.h, c.y + 0.03); itemClip = c }
        return nid
    }
    function flipItem() {
        if (!item || !M.invertRelevant(item)) return
        put({ lim: M.with1(item.lim || ({}), "inv", item.lim && item.lim.inv === true ? "" : true) })
    }
    function removeItem() { if (!item) return; var id = itemId; removed(); Layouts.removePlaced(id) }

    // ---- tabs: only the ones the selected item (or the theme) has ----
    property string tab: "layout"
    property string themeTab: "colours"
    property string openPart: ""                // Style tab: the design part whose styles are open ("" = the list)
    readonly property bool hasStyle: gauge || type === "gforce" || type === "lamps" || type === "controls" || type === "zcar" || M.isInfoType(type)
    readonly property var itemTabs: {
        if (!item) return []
        var t = [{ k: "layout", n: "Layout", tip: H.tip("tab_layout") }]
        if (hasStyle) t.push({ k: "style", n: "Style", tip: H.tip("tab_style") })
        t.push({ k: "shape", n: "Card", tip: H.tip("tab_shape") })
        if (gauge || type === "gforce") t.push({ k: "text", n: "Text", tip: H.tip("tab_text") })
        if (M.colourRoles(item).length > 0) t.push({ k: "colours", n: "Colours", tip: H.tip("tab_colours") })
        if (gauge) t.push({ k: "data", n: "Data", tip: H.tip("tab_data") })
        return t
    }
    readonly property string curTab: {
        for (var i = 0; i < itemTabs.length; ++i) if (itemTabs[i].k === tab) return tab
        return itemTabs.length > 0 ? itemTabs[0].k : ""
    }
    // S3e: no Look tab: clock and trip styles moved to those items, corner rounding to each item's Shape tab,
    // and Outlines to the top of Colours
    readonly property var themeTabs: [ { k: "colours", n: "Colours", tip: H.tip("theme_colours") }, { k: "icons", n: "Icons", tip: H.tip("theme_icons") } ]
    // S3e: the theme colours that something on the screen uses now (the Colours tab only lists these).
    // The menu colours (BRAND, CONTROLS, menu panel, background) always show: the car's own menus use them.
    readonly property var usedThemeRoles: {
        var shapes = Studio.hasDoc && Layouts.freeWidgets !== null ? Layouts.currentShapes() : []
        var u = { bg: true, bg2: true, panel: true, accent: true, on_accent: true, secondary: true, backlight: true,
                  button: true, outline: true, icon: true, text: true, dim_text: true, good: true }
        function snake(k) { return k.replace(/[A-Z]/g, function (c) { return "_" + c.toLowerCase() }) }
        for (var i = 0; i < shapes.length; ++i) {
            var o = shapes[i], rs = M.colourRoles(o)
            for (var j = 0; j < rs.length; ++j) u[snake(rs[j].k)] = true
            if (o.type === "lamps") ["lamp_off", "lamp_signal", "lamp_beam", "lamp_high", "lamp_alert", "lamp_info"].forEach(function (k) { u[k] = true })
            if (o.type === "carplay") { u.carplay_frame = true; u.viewport = true }
            if (o.type === "roof") u.roof_panel = true
            if (M.isGauge(o.type)) { u.needle = true; u.track = true }
        }
        return u
    }
    readonly property var themeRowsShown: Theme.editRows().filter(function (row) { return usedThemeRoles[row.key] === true })
    function isTab(k) { return item !== null && curTab === k }
    function isThemeTab(k) { return item === null && Studio.hasDoc && themeTab === k }

    // ---- S3l: one click uses a look straight away (Undo, top bar, takes it back); tryProps stays for live drags ----
    property string tryTag: ""
    property var tryProps: null
    onItemIdChanged: { tryTag = ""; tryProps = null; openRole = ""; themeRole = ""; openPart = ""; ptsOnScreen = false }
    function clearTry() { tryTag = ""; tryProps = null }
    function put(p) {                            // change the item on the canvas
        if (itemId === "") return
        Layouts.setSnap(false)
        Layouts.updateWidget(itemId, p)
        Layouts.setSnap(true)
    }
    function tryOrUse(tag, p) { clearTry(); put(p) }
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
        txt: shownItem.txt || ({}), fx: M.with1(shownItem.fx || ({}), "rot", ""),
        testv: testOn && gauge ? testV : "", testlit: shownItem.type === "lamps" && (!testOn || testLit),
        ztest: testOn && shownItem.type === "zcar" ? ({ speed: testSpeed, steer: testSteer, brake: testBrake }) : null,
        demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }) : ({})
    readonly property real itemAspect: item ? Math.max(0.3, Math.min(6, item.w * screenAspect / Math.max(0.01, item.h))) : 1

    // ---- S3: the preview tester (only the preview changes; the canvas and the theme do not) ----
    property bool testOn: false
    property real testV: 0                      // gauge: the value shown (in the gauge's own unit)
    property bool testLit: true                 // lamps: lit
    property real testSpeed: 30                 // Z4: road speed (mph), steering (degrees), brake
    property real testSteer: 0
    property bool testBrake: false
    onTypeChanged: testOn = false
    function testRange() {
        if (!item || !gauge) return [0, 1]
        return [M.limVal(item, "min", ins.limUnit), M.limVal(item, "max", ins.limUnit)]
    }
    function fxOf(o) { return (o && o.fx) ? o.fx : ({}) }
    function setFx(k, v) { put({ fx: M.with1(fxOf(item), k, v) }) }
    // ---- picture tiles: built from the item's LOOK only (not its place, a preview or a test value), so they are
    // made again only when the look really changes - never on a drag step or a tester tick
    readonly property string lookKey: item ? JSON.stringify([item.id, item.type, item.style || "", item.cluster || ({}), item.txt || ({}),
        item.lim || ({}), item.cols || ({}), item.palette || "", item.shape || "", item.shapeadj || ({}), item.bare === true,
        item.clip === true, item.fade || 0, (item.fx || {}).card || "", (item.fx || {}).edge || ({}), item.align || ""]) : ""
    property var baseCfg: ({})
    onLookKeyChanged: {
        if (!item) { baseCfg = ({}); return }
        var o = item
        baseCfg = { id: "tile", type: o.type, style: o.style || "", region: "free", bare: o.bare === true, shape: o.shape || "",
                    shapeadj: o.shapeadj || ({}), clip: o.clip === true, fade: o.fade || 0, align: o.align || "", tfit: o.tfit !== false,
                    wrap: o.wrap === true, palette: o.palette || "", cols: o.cols || ({}), lim: o.lim || ({}), cluster: o.cluster || ({}),
                    txt: o.txt || ({}), fx: { card: (o.fx || {}).card || "", edge: (o.fx || {}).edge || ({}) },
                    testlit: o.type === "lamps", demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }
        // tiles hold still (a fixed value, the Z4 parked) so a page of them stays quick
        if (M.isGauge(o.type)) baseCfg.testv = M.limVal(o, "min", ins.limUnit) + (M.limVal(o, "max", ins.limUnit) - M.limVal(o, "min", ins.limUnit)) * 0.62
        if (o.type === "zcar") baseCfg.still = true
    }
    function bcl() { return baseCfg.cluster || ({}) }
    function cfgWith(patch, extra) {           // a tile: the item's look with one choice on top
        var c = M.copy(baseCfg)
        for (var k in patch) c[k] = patch[k]
        for (var e in (extra || {})) c[e] = extra[e]
        return c
    }

    // the look as shown (with a slider being dragged on top), so values beside sliders follow the drag
    function cl() { return (shownItem && shownItem.cluster) ? shownItem.cluster : ({}) }
    function txt() { return (shownItem && shownItem.txt) ? shownItem.txt : ({}) }
    // writes always start from the saved look (a preview being shown is dropped first)
    function setCl(k, v) { clearTry(); put({ cluster: M.with1((item && item.cluster) || ({}), k, v) }) }
    function setTxt(k, v) { clearTry(); put({ txt: M.with1((item && item.txt) || ({}), k, v) }) }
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

    // S3b: the title, tools, preview, tester and tabs stay put at the top; only the settings under them scroll
    Column {
        id: pinned
        x: 0; y: 0; width: parent.width
        z: 2
        bottomPadding: 2
        // ================================================================ header + preview
        Item {
            width: parent.width; height: 46
            Text { id: insTitle; x: 12; y: 8; width: Math.min(implicitWidth, parent.width - 110); elide: Text.ElideRight
                   text: ins.item ? M.itemName(ins.item) : "Theme"; color: S.text; font.pixelSize: S.fsLarge; font.bold: true }
            Rectangle {                         // fold the panel away
                x: parent.width - 36; y: 6; width: 28; height: 28; radius: S.radius
                color: fm.containsMouse ? S.hover : "transparent"
                Text { anchors.centerIn: parent; text: "\u00BB"; color: S.dim; font.pixelSize: S.fsLarge }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.collapse() }
                UiTip { text: H.tip("panels"); hovered: fm.containsMouse }
            }
            Rectangle {                         // X: close the item, back to the theme settings
                visible: ins.item !== null
                x: parent.width - 68; y: 6; width: 28; height: 28; radius: S.radius
                color: xm.containsMouse ? S.hover : "transparent"; border.color: xm.containsMouse ? S.line : "transparent"
                Text { anchors.centerIn: parent; text: "\u2715"; color: S.text; font.pixelSize: S.fs }
                MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.closed() }
                UiTip { text: H.tip("closeitem"); hovered: xm.containsMouse }
            }
            UiInfo { x: insTitle.x + insTitle.width + 8; y: 11; tip: ins.item ? H.tip("itemtools") + " Pick a tab below for the item's settings." : "Nothing is selected, so these settings change the whole theme. Click an item on the canvas for its own settings." }
            Text { x: 12; y: 28; width: parent.width - 24; elide: Text.ElideRight; color: S.faint; font.pixelSize: S.fsSmall
                   text: ins.item ? M.zoneOf(ins.item, ins.screenAspect) + "  ·  layer " + ((ins.item.z || 0) + 1)
                                  : (ins.nightView ? "Night colours are showing: colour changes go to the night palette" : "Nothing selected: these settings are for the whole theme") }
        }
        // item tools
        Flow {
            visible: ins.item !== null
            x: 12; width: parent.width - 24; spacing: S.sp1; bottomPadding: S.sp2
            UiButton { visible: ins.item !== null && M.invertRelevant(ins.item); icon: "\u21C4"; label: "Flip"; active: ins.item !== null && ins.item.lim !== undefined && ins.item.lim.inv === true
                       tip: ins.item && M.invertRelevant(ins.item) ? "Now: " + M.flipLabel(ins.item).toLowerCase() + ". Click to flip it (the numbers stay readable). Key: F" : ""
                       onClicked: ins.flipItem() }
            UiButton { label: "Duplicate"; visible: M.singleTypes.indexOf(ins.type) < 0; tip: H.tip("duplicate")
                       onClicked: ins.duplicateItem() }
            UiButton { visible: ins.gauge || ins.type === "gforce"; label: "Copy look"; tip: H.tip("copylook")
                       onClicked: ins.lookClip = { cluster: ins.item.cluster || ({}), txt: ins.item.txt || ({}), palette: ins.item.palette || "", cols: ins.item.cols || ({}) } }
            UiButton { visible: ins.gauge || ins.type === "gforce"; enabled: ins.lookClip !== null; label: "Paste look"; tip: H.tip("copylook")
                       onClicked: ins.put(ins.lookClip) }
            UiButton { visible: ins.gauge; label: "To all gauges"; tip: H.tip("lookall")
                       onClicked: {
                           var all = Layouts.currentShapes(), lk = { cluster: ins.item.cluster || ({}), txt: ins.item.txt || ({}), palette: ins.item.palette || "", cols: ins.item.cols || ({}) }
                           Layouts.beginBatch()
                           for (var i = 0; i < all.length; ++i) if (all[i].id !== ins.itemId && M.isGauge(all[i].type)) Layouts.updateWidget(all[i].id, lk)
                           Layouts.endBatch()
                       } }
            UiButton { label: "Reset"; tip: H.tip("resetitem")
                       onClicked: { var n = M.newItemProps({ type: ins.type, cluster: null })
                                    var keep = (ins.type === "lamps" || ins.type === "controls") ? ins.cl() : ({})
                                    ins.put({ style: n.style, bare: n.bare, shape: n.shape, shapeadj: ({}), clip: n.clip, fade: n.fade, palette: "", cols: ({}), lim: ({}), txt: ({}), cluster: keep }) } }
            UiButton { label: "Remove"; danger: true; tip: H.tip("remove")
                       onClicked: ins.removeItem() }
        }
        Rectangle {
            visible: ins.item !== null
            x: 12; width: parent.width - 24; height: Math.min(Math.max(150, parent.width * 0.42), width / Math.max(1, ins.itemAspect) + 16); radius: S.radius
            color: Theme.bg; border.color: ins.tryTag !== "" ? S.warn : (ins.testOn ? S.accent : S.line); border.width: ins.testOn ? 2 : 1; clip: true
            WidgetHost {
                anchors.centerIn: parent
                width: Math.min(parent.width - 16, (parent.height - 16) * ins.itemAspect)
                height: width / ins.itemAspect
                cfg: ins.previewCfg
                enabled: false
            }
        }
        // ---- S3: tester for the preview above ----
        Column {
            visible: ins.item !== null && (ins.gauge || ins.type === "lamps" || ins.type === "zcar")
            x: 12; width: parent.width - 24; spacing: S.sp2; topPadding: S.sp2
            Row {
                spacing: S.sp2
                UiButton { label: ins.testOn ? "Testing: preview only" : "Test it here"; active: ins.testOn; tip: H.tip("tester")
                           onClicked: { ins.testOn = !ins.testOn; if (ins.testOn && ins.gauge) ins.testV = ins.testRange()[0] + (ins.testRange()[1] - ins.testRange()[0]) * 0.6 } }
                UiInfo { anchors.verticalCenter: parent.verticalCenter; tip: H.tip("tester") }
            }
            UiSlider { tip: H.tip("tester");
                visible: ins.testOn && ins.gauge
                readonly property var rg: ins.testRange()
                label: "Value"; value: (ins.testV - rg[0]) / Math.max(0.001, rg[1] - rg[0])
                valueText: ins.testV.toFixed(ins.type === "volt" || ins.type === "boost" ? 1 : 0) + " " + M.limInfo(ins.type, ins.limUnit, ins.item).unit
                onMoved: (v) => ins.testV = rg[0] + v * (rg[1] - rg[0])
            }
            Flow {
                visible: ins.testOn && ins.gauge
                width: parent.width; spacing: S.sp1
                UiButton { tip: H.tip("tester"); label: "Bottom"; onClicked: ins.testV = ins.testRange()[0] }
                UiButton { tip: H.tip("tester"); label: "Top"; onClicked: ins.testV = ins.testRange()[1] }
                UiButton { tip: H.tip("tester"); visible: ins.item !== null && M.limVal(ins.item, "red", ins.limUnit) >= 0; label: "Danger"
                           onClicked: ins.testV = Math.min(ins.testRange()[1], M.limVal(ins.item, "red", ins.limUnit) + (ins.testRange()[1] - ins.testRange()[0]) * 0.03) }
                UiButton { tip: H.tip("tester"); visible: ins.item !== null && M.limVal(ins.item, "low", ins.limUnit) >= 0; label: "Low warning"
                           onClicked: ins.testV = Math.max(ins.testRange()[0], M.limVal(ins.item, "low", ins.limUnit) - (ins.testRange()[1] - ins.testRange()[0]) * 0.03) }
                UiButton { tip: H.tip("tester"); visible: ins.item !== null && M.limVal(ins.item, "high", ins.limUnit) >= 0; label: "High warning"
                           onClicked: ins.testV = Math.min(ins.testRange()[1], M.limVal(ins.item, "high", ins.limUnit) + (ins.testRange()[1] - ins.testRange()[0]) * 0.03) }
                UiButton { tip: H.tip("tester"); label: sweepAnim.running ? "Stop sweep" : "Sweep"; onClicked: sweepAnim.running ? sweepAnim.stop() : sweepAnim.start() }
            }
            SequentialAnimation {
                id: sweepAnim
                loops: Animation.Infinite
                NumberAnimation { target: ins; property: "testV"; to: ins.testRange()[1]; duration: 1600; easing.type: Easing.InOutQuad }
                NumberAnimation { target: ins; property: "testV"; to: ins.testRange()[0]; duration: 1600; easing.type: Easing.InOutQuad }
            }
            UiSwitch { tip: H.tip("tester"); visible: ins.testOn && ins.type === "lamps"; label: "Lamps lit"; checked: ins.testLit; onToggled: (on) => ins.testLit = on }
            UiSlider { tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Road speed"; value: ins.testSpeed / 120; valueText: Math.round(ins.testSpeed) + " mph"
                       onMoved: (v) => ins.testSpeed = v * 120 }
            UiSlider { tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Steering"; value: (ins.testSteer + 360) / 720; valueText: Math.round(ins.testSteer) + "°"
                       onMoved: (v) => ins.testSteer = v * 720 - 360 }
            UiSwitch { tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Brake"; checked: ins.testBrake; onToggled: (on) => ins.testBrake = on }
        }
        Rectangle {
            visible: ins.tryTag !== ""
            x: 12; width: parent.width - 24; height: 32; color: "transparent"
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Previewing - click it again to use it"; color: S.warn; font.pixelSize: S.fs }
            UiButton { tip: H.tip("tester"); anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; label: "Cancel"; onClicked: ins.clearTry() }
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
    }
    Rectangle { x: 0; y: pinned.height; width: parent.width; height: 1; color: S.line; z: 2 }

    Flickable {
        interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
        UiScrollBar { target: fl }
        id: fl
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.top: pinned.bottom
        contentHeight: col.height + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 0


            // ================================================================ ITEM: position and size
            // S3e: one section (it used to be two: "Position and size" with the mm boxes, and "Move and size" with
            // the sliders - the same four values twice). Exact boxes first, then the sliders, rotation and nudges.
            UiSection {
                id: moveSec
                title: "Position and size"
                tip: H.tip("exactpos")
                shown: ins.isTab("layout")
                note: ins.item ? Math.round(ins.item.w * ins.stageMmW) + " x " + Math.round(ins.item.h * ins.stageMmH) + " mm" : ""
                Grid {
                    columns: 2; columnSpacing: 8; rowSpacing: 6; width: parent.width
                    UiField { tip: H.tip("exactpos"); width: (parent.width - 8) / 2; labelW: 22; label: "X"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.x * ins.stageMmW).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.r3(Number(text) / ins.stageMmW), y: ins.item.y, w: ins.item.w, h: ins.item.h }) }
                    UiField { tip: H.tip("exactpos"); width: (parent.width - 8) / 2; labelW: 22; label: "Y"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.y * ins.stageMmH).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.r3(Number(text) / ins.stageMmH), w: ins.item.w, h: ins.item.h }) }
                    UiField { tip: H.tip("exactpos"); width: (parent.width - 8) / 2; labelW: 22; label: "W"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.w * ins.stageMmW).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.item.y, w: ins.r3(Number(text) / ins.stageMmW), h: ins.item.h }) }
                    UiField { tip: H.tip("exactpos"); width: (parent.width - 8) / 2; labelW: 22; label: "H"; suffix: "mm"; numeric: true
                              text: ins.item ? (ins.item.h * ins.stageMmH).toFixed(1) : ""
                              onDone: if (ins.item) ins.put({ x: ins.item.x, y: ins.item.y, w: ins.item.w, h: ins.r3(Number(text) / ins.stageMmH) }) }
                }
                // slider moves are gathered and sent about 12 times a second (each send redraws the whole screen)
                property var pending: null
                function geo(k, v) {
                    if (!ins.item) return
                    var base = pending !== null ? pending : { x: ins.item.x, y: ins.item.y, w: ins.item.w, h: ins.item.h }
                    var r = { x: base.x, y: base.y, w: base.w, h: base.h }
                    r[k] = ins.r3(v)
                    pending = r
                    if (!geoTimer.running) geoTimer.start()
                }
                property var pendingRot: undefined
                function rot(a) { pendingRot = a; if (!geoTimer.running) geoTimer.start() }
                function flush() {
                    if (pending !== null) { var r = pending; pending = null; ins.put(r) }
                    if (pendingRot !== undefined) { var a = pendingRot; pendingRot = undefined; ins.setFx("rot", a) }
                }
                Timer { id: geoTimer; interval: 80; onTriggered: moveSec.flush() }
                UiSlider { tip: H.tip("layout_sliders"); label: "Left / right"; value: ins.item ? ins.item.x / Math.max(0.001, 1 - ins.item.w) : 0
                           valueText: ins.item ? (ins.item.x * ins.stageMmW).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("x", v * (1 - ins.item.w)); onReleased: moveSec.flush() }
                UiSlider { tip: H.tip("layout_sliders"); label: "Up / down"; value: ins.item ? ins.item.y / Math.max(0.001, 1 - ins.item.h) : 0
                           valueText: ins.item ? (ins.item.y * ins.stageMmH).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("y", v * (1 - ins.item.h)); onReleased: moveSec.flush() }
                UiSlider { label: "Width"; value: ins.item ? (ins.item.w - 0.06) / 0.94 : 0
                           valueText: ins.item ? (ins.item.w * ins.stageMmW).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("w", 0.06 + v * 0.94); onReleased: moveSec.flush() }
                UiSlider { label: "Height"; value: ins.item ? (ins.item.h - 0.06) / 0.94 : 0
                           valueText: ins.item ? (ins.item.h * ins.stageMmH).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("h", 0.06 + v * 0.94); onReleased: moveSec.flush() }
                UiSlider { label: "Rotation"; tip: H.tip("rotate")
                           value: ins.item ? (Number(ins.fxOf(ins.item).rot || 0) + 180) / 360 : 0.5
                           valueText: ins.item ? Math.round(Number(ins.fxOf(ins.item).rot || 0)) + "°" : ""
                           onMoved: (v) => { var a = Math.round(v * 360 - 180); if (Math.abs(a % 45) < 3) a = Math.round(a / 45) * 45; moveSec.rot(a === 0 ? "" : a) }
                           onReleased: moveSec.flush() }
                Flow {
                    width: parent.width; spacing: S.sp1
                    UiButton { icon: "◀"; tip: H.tip("nudge"); onClicked: moveSec.geo("x", ins.item.x - 1 / Math.max(1, ins.stageMmW * 11)) }
                    UiButton { icon: "▶"; tip: H.tip("nudge"); onClicked: moveSec.geo("x", ins.item.x + 1 / Math.max(1, ins.stageMmW * 11)) }
                    UiButton { icon: "▲"; tip: H.tip("nudge"); onClicked: moveSec.geo("y", ins.item.y - 1 / Math.max(1, ins.stageMmH * 11)) }
                    UiButton { icon: "▼"; tip: H.tip("nudge"); onClicked: moveSec.geo("y", ins.item.y + 1 / Math.max(1, ins.stageMmH * 11)) }
                    UiButton { icon: "↺"; label: "Straight"; tip: H.tip("rotate"); onClicked: ins.setFx("rot", "") }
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
                           tip: H.tip("zonesdrag")
                           checked: ins.showZonesMoving; onToggled: (on) => ins.showZonesMoving = on }
            }
            UiSection {
                title: "Layer"
                tip: H.tip("layers")
                shown: ins.isTab("layout")
                note: ins.item ? "layer " + ((ins.item.z || 0) + 1) + " of " + Layouts.currentShapes().length : ""
                Row {
                    spacing: S.sp2
                    UiButton { label: "Bring forward"; tip: H.tip("layerorder"); onClicked: Layouts.moveLayer(ins.itemId, 1) }
                    UiButton { label: "Send back"; tip: H.tip("layerorder"); onClicked: Layouts.moveLayer(ins.itemId, -1) }
                }
            }

            // ================================================================ ITEM: gauge type
            UiSection {
                title: "Gauge type"
                tip: H.tip("type")
                shown: ins.isTab("style") && ins.gauge
                note: ins.item && ins.gauge ? M.typeList[M.typeIndex(ins.item)].n : ""
                Grid {
                    columns: 3; spacing: S.sp2; width: parent.width
                    Repeater {
                        model: ins.gauge && ins.curTab === "style" ? M.typeList : []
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
                                    anchors.fill: parent; anchors.margins: S.sp1; enabled: false
                                    cfg: { var b = ins.baseCfg, w = M.withType(b.type !== undefined ? b : ({ type: "rpm" }), tcell.index)
                                           return { id: "type_pv_" + tcell.index, type: ins.type, style: w.style, region: "free", bare: true, shape: "",
                                                    cluster: w.cluster, palette: b.palette || "", cols: b.cols || ({}),
                                                    lim: b.lim || ({}), txt: ({}), testv: b.testv !== undefined ? b.testv : "", x: 0, y: 0, w: 1, h: 1, z: 0 } }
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
            // ================================================================ ITEM: design parts
            // S3e: each design part is its own drop-down, on the same level as Gauge type (they used to be a list
            // inside one "Design" section that swapped to the part's page). Each opens to its styles as pictures.
            Item {
                id: designSec
                visible: false
                readonly property bool shownHere: ins.isTab("style") && (ins.gauge || ins.type === "gforce")
                readonly property var catalogue: Theme.clusterParts()
                readonly property var groups: ins.baseCfg.type !== undefined && ins.curTab === "style" && (ins.gauge || ins.type === "gforce") ? M.partGroups(ins.baseCfg, catalogue, Theme.clusterGroups()) : []
                readonly property var art: ins.baseCfg.type !== undefined && ins.curTab === "style" && ins.gauge ? M.artFor(ins.baseCfg, catalogue) : []
                readonly property var artOptions: art.length > 0 ? [{ key: "", label: "Plain (drawn)", family: "" }].concat(art.map(function (a) { return { key: a.key, label: a.label, family: "" } })) : []
                // artwork first (when this type has any), then every part this gauge shape uses.
                // S3e: the angled path's Artwork is how its bar is built (slits, blocks ...), not a colour run
                readonly property bool isStep: ins.item !== null && ins.gauge && M.gaugeComp(ins.item) === "step"
                readonly property var rows: (isStep ? [{ key: "stepbar", label: "Artwork", options: M.stepBars }]
                                             : (art.length > 0 ? [{ key: "art", label: "Artwork", options: artOptions }] : [])).concat(groups)
                // S3e: the Repeater below follows only which parts there are, so using a style does not rebuild
                // (and close) the open part's section
                readonly property string rowKeys: rows.map(function (r) { return r.key }).join(",")
                function rowFor(k) { for (var i = 0; i < rows.length; ++i) if (rows[i].key === k) return rows[i]; return { key: k, label: "", options: [] } }
                function currentLabel(r) {
                    var v = r.key === "art" ? (ins.cl().art || "") : M.partValue(ins.item, r.key)
                    for (var i = 0; i < r.options.length; ++i) if (r.options[i].key === v) return r.options[i].label
                    return "Standard"
                }
            }
            Component {
                id: partEditor
                Column {
                    id: ed
                    property var row: ({ key: "", label: "", options: [] })
                    width: parent ? parent.width : 300
                    spacing: S.sp2
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: "Click a style to preview it, click it again to use it. Undo (top bar) takes it back." }
                        // plugin trial: Edge shading and Glow are effects, so they get an on/off switch (off by default);
                        // their styles and settings only appear once it is on, and the tiles no longer carry an "Off" tile
                        UiSwitch {
                            id: fxSwitch
                            readonly property bool fxPart: partTiles.part === "vignette" || partTiles.part === "glow"
                            visible: fxPart && ins.item !== null
                            label: partTiles.part === "glow" ? "Glow" : "Edge shading"
                            hint: checked ? "On: pick its style below" : "Off (standard)"
                            tip: H.tip("fxswitch")
                            checked: ins.item !== null && (ins.cl()[partTiles.part] || "off") !== "off"
                            onToggled: (on) => {
                                var first = ed.row.options.filter(function (op) { return op.key !== "off" })[0] || null
                                ins.clearTry()
                                if (on && first) ins.put({ cluster: partTiles.clFor(first.key) })
                                else if (!on) ins.put({ cluster: partTiles.clFor("off") })
                            }
                        }
                        // S3: every style as a picture in one grid (the family shows when you point at a tile)
                        UiTiles { tip: H.tip("design");
                            id: partTiles
                            visible: !fxSwitch.fxPart || fxSwitch.checked
                            readonly property string part: ed.row.key
                            function clFor(k) {
                                var c
                                if (part === "art") c = M.with1(ins.bcl(), "art", k)
                                else { var def = M.partDefault[part] || ""; c = M.with1(ins.bcl(), part, k === def ? "" : k); if (part === "dialv") delete c.art }
                                return c
                            }
                            columns: 3
                            options: ed.row.options.filter(function (op) { return !fxSwitch.fxPart || op.key !== "off" }).map(function (op) {
                                return { k: op.key, n: op.label, h: op.family !== "" ? op.family : "Standard", cfg: ins.cfgWith({ cluster: partTiles.clFor(op.key) }) } })
                            current: part === "art" ? (ins.cl().art || "") : M.partValue(ins.item, part)
                            trying: { var t = ins.tryTag; return t.indexOf("part:" + part + "|") === 0 ? t.split("|")[1] : "" }
                            onPicked: (k) => { if (k === current) return; ins.tryOrUse("part:" + part + "|" + k, { cluster: clFor(k) }) }
                        }
                        // S3b: edge shading gets sliders: how dark, how far in (or each side on its own)
                        Column {
                            id: vigCol
                            visible: partTiles.part === "vignette" && ins.item !== null && (ins.cl().vignette || "off") !== "off"
                            width: parent.width; spacing: S.sp1
                            function v(k) { var c = ins.cl(); return c[k] !== undefined && c[k] !== null ? Number(c[k]) : 1 }
                            function setV(k, x) { ins.setCl(k, Math.abs(x - 1) < 0.01 ? "" : Math.round(x * 100) / 100) }
                            // S3: what the edges fade into (see-through by default)
                            FadeTone {
                                tone: ins.cl().vig_tone || ""; col: ins.cl().vig_col || ""
                                function withTone(base, t, c) { return M.with1(M.with1(base, "vig_tone", t), "vig_col", c) }
                                onChosen: (t, c) => { ins.clearTry(); ins.put({ cluster: withTone((ins.item && ins.item.cluster) || ({}), t, c) }) }
                                onPicking: (t, c) => ins.tryProps = { cluster: withTone((ins.item && ins.item.cluster) || ({}), t, c) }
                            }
                            UiSlider { tip: H.tip("design"); label: "Strength"; value: vigCol.v("vig_amt") / 2; valueText: Math.round(vigCol.v("vig_amt") * 100) + " %"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "vig_amt", Math.round(x * 200) / 100) }
                                       onReleased: (x) => { ins.tryProps = null; vigCol.setV("vig_amt", x * 2) } }
                            UiSwitch { tip: H.tip("design"); label: "Each side on its own"; checked: ins.cl().vig_split === true
                                       onToggled: (on) => ins.setCl("vig_split", on ? true : "") }
                            Repeater {
                                model: ins.cl().vig_split === true
                                       ? [{ k: "vig_l", t: "Left reach" }, { k: "vig_r", t: "Right reach" }, { k: "vig_t", t: "Top reach" }, { k: "vig_b", t: "Bottom reach" }]
                                       : ((ins.cl().vignette || "") === "curved" ? [{ k: "vig_h", t: "Left and right reach" }]
                                                                                : [{ k: "vig_h", t: "Left and right reach" }, { k: "vig_v", t: "Top and bottom reach" }])
                                UiSlider { tip: H.tip("design");
                                    required property var modelData
                                    label: modelData.t
                                    value: vigCol.v(modelData.k) / 3; valueText: Math.round(vigCol.v(modelData.k) * 100) + " %"
                                    onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), modelData.k, Math.round(x * 300) / 100) }
                                    onReleased: (x) => { ins.tryProps = null; vigCol.setV(modelData.k, x * 3) }
                                }
                            }
                            UiButton { label: "Standard shading"; onClicked: { var c = M.copy(ins.cl()); ["vig_amt", "vig_h", "vig_v", "vig_split", "vig_l", "vig_r", "vig_t", "vig_b", "vig_tone", "vig_col"].forEach(function (k) { delete c[k] }); ins.put({ cluster: c }) } }
                        }
                        // S3: glow direction (the Glow part and the warning glow)
                        UiChoice {
                            visible: partTiles.part === "glow" && ins.item !== null && (ins.cl().glow || "off") !== "off"
                            label: "Glow direction"; tip: H.tip("glowdir")
                            options: M.glowDirs
                            current: ins.cl().glowdir || ""
                            onPicked: (k) => ins.setCl("glowdir", k)
                        }
                        // the pattern always stays inside the face (outside it is the card's job), so no edge choice;
                        // instead, how strong it is: 0 % gone, 100 % full (the standard)
                        UiSlider {
                            readonly property real amt: { var a = ins.cl().bg_amt; return a !== undefined && a !== null && a !== "" ? Number(a) : 1 }
                            visible: ed.row.key === "bg" && ins.item !== null && !!ins.cl().bg && ins.cl().bg !== "plain"
                            label: "Pattern strength"; tip: H.tip("patternamt")
                            value: amt; valueText: Math.round(amt * 100) + " %"
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "bg_amt", Math.round(x * 100) / 100) }
                            onReleased: (x) => { ins.tryProps = null; ins.setCl("bg_amt", x >= 0.995 ? "" : Math.round(x * 100) / 100) }
                        }

                }
            }
            Repeater {
                model: designSec.shownHere && designSec.rowKeys !== "" ? designSec.rowKeys.split(",") : []
                UiSection {
                    id: partSec
                    required property string modelData
                    readonly property var row: designSec.rowFor(modelData)
                    title: row.label
                    tip: H.tip("design")
                    note: designSec.currentLabel(row)
                    Loader {
                        width: parent.width
                        active: partSec.open
                        sourceComponent: partEditor
                        onLoaded: item.row = Qt.binding(function () { return partSec.row })
                    }
                }
            }
            // S3e: the angled path's bar colour: one colour, or a colour shift of up to 5 points (each at an rpm,
            // speed ... in the gauge's own unit), shown on the whole bar or painted along it
            UiSection {
                id: barCol
                title: "Bar colour"
                tip: H.tip("colourshift")
                shown: designSec.shownHere && designSec.isStep
                note: (ins.cl().stepfill || "") === "shift" ? "Colour shift" : "One colour"
                readonly property real lo: ins.item ? Number(M.limVal(ins.item, "min", ins.limUnit)) : 0
                readonly property real hi: ins.item ? Math.max(lo + 1, Number(M.limVal(ins.item, "max", ins.limUnit))) : 1
                readonly property var info: ins.item ? M.limInfo(ins.item.type, ins.limUnit, ins.item) : ({ unit: "", st: 1 })
                readonly property var pts: { var a = ins.cl().cshift; return a && a.length ? a : [] }
                property int openPt: -1
                function setPts(a) { ins.setCl("cshift", a.length ? a : "") }
                function fmt(v) { return (info.st < 1 ? Math.round(v * 10) / 10 : Math.round(v)) + " " + info.unit }
                UiChoice { tip: H.tip("colourshift"); options: [{ k: "", n: "One colour" }, { k: "shift", n: "Colour shift" }]
                           current: ins.cl().stepfill || ""
                           onPicked: (k) => {
                               var c = M.copy(ins.cl())
                               if (k === "shift") {
                                   c.stepfill = "shift"
                                   if (!c.cshift || !c.cshift.length)                  // start with two points: low and high
                                       c.cshift = [{ v: barCol.lo, c: "" + Theme.accent }, { v: Math.round(barCol.lo + (barCol.hi - barCol.lo) * 0.8), c: "" + Theme.redZone }]
                               } else delete c.stepfill
                               ins.put({ cluster: c })
                           } }
                UiChoice { visible: (ins.cl().stepfill || "") === "shift"; tip: H.tip("colourshift"); label: "How it shows"
                           options: [{ k: "whole", n: "Whole bar changes" }, { k: "along", n: "Painted along it" }]
                           current: ins.cl().cshiftmode || "whole"; onPicked: (k) => ins.setCl("cshiftmode", k === "whole" ? "" : k) }
                Repeater {
                    model: (ins.cl().stepfill || "") === "shift" ? barCol.pts : []
                    Column {
                        id: cp
                        required property var modelData
                        required property int index
                        width: parent.width; spacing: S.sp1
                        Row {
                            width: parent.width; spacing: S.sp2
                            Rectangle { width: S.ctrlH; height: S.ctrlH; radius: S.radius; color: cp.modelData.c; border.color: S.line
                                        MouseArea { id: cpm; anchors.fill: parent; hoverEnabled: true; onClicked: barCol.openPt = barCol.openPt === cp.index ? -1 : cp.index }
                                        UiTip { text: H.tip("colourshift"); hovered: cpm.containsMouse } }
                            UiSlider { width: parent.width - S.ctrlH * 2 - S.sp2 * 2; label: "Colour " + (cp.index + 1) + " at"; tip: H.tip("colourshift")
                                       value: (Number(cp.modelData.v) - barCol.lo) / (barCol.hi - barCol.lo); valueText: barCol.fmt(Number(cp.modelData.v))
                                       onReleased: (x) => { var a = JSON.parse(JSON.stringify(barCol.pts)), st = barCol.info.st || 1
                                                            a[cp.index].v = Math.round((barCol.lo + x * (barCol.hi - barCol.lo)) / st) * st; barCol.setPts(a) } }
                            UiButton { icon: "✕"; tip: H.tip("colourshift"); visible: barCol.pts.length > 1
                                       onClicked: { var a = JSON.parse(JSON.stringify(barCol.pts)); a.splice(cp.index, 1); barCol.openPt = -1; barCol.setPts(a) } }
                        }
                        ColourPicker {
                            visible: barCol.openPt === cp.index
                            value: cp.modelData.c
                            onPicked: (c) => { var a = JSON.parse(JSON.stringify(barCol.pts)); a[cp.index].c = "" + c; barCol.setPts(a) }
                        }
                    }
                }
                UiButton { visible: (ins.cl().stepfill || "") === "shift" && barCol.pts.length < 5; icon: "+"; label: "Add a colour point"; tip: H.tip("colourshift")
                           onClicked: { var a = JSON.parse(JSON.stringify(barCol.pts)), last = a.length ? Number(a[a.length - 1].v) : barCol.lo
                                        a.push({ v: Math.min(barCol.hi, Math.round(last + (barCol.hi - last) / 2)), c: "" + Theme.warningZone }); barCol.setPts(a) } }
            }
            UiSection {
                title: "Design position"
                tip: H.tip("shapepos")
                shown: designSec.shownHere && ins.gauge
                UiSlider { label: "Shape position left / right"; tip: H.tip("shapepos")
                           value: ((ins.txt().bx || 0) + 0.3) / 0.6; valueText: Math.round((ins.txt().bx || 0) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "bx", Math.round((v * 0.6 - 0.3) * 100) / 100) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("bx", Math.round((v * 0.6 - 0.3) * 100) / 100) } }
                UiSlider { label: "Shape position up / down"; tip: H.tip("shapepos")
                           value: ((ins.txt().by || 0) + 0.3) / 0.6; valueText: Math.round((ins.txt().by || 0) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "by", Math.round((v * 0.6 - 0.3) * 100) / 100) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("by", Math.round((v * 0.6 - 0.3) * 100) / 100) } }
                UiButton { label: "Reset design"; tip: H.tip("resetdesign"); onClicked: { ins.clearTry(); ins.put({ cluster: ({}) }) } }
            }

            // ================================================================ ITEM: limits
            UiSection {
                title: "Limits and marker"
                tip: H.tip("tab_data")
                shown: ins.isTab("data")
                flat: true
                note: ins.item && ins.item.lim && Object.keys(ins.item.lim).length > 0 ? "Customised" : "Normal for this gauge"
                UiChoice {
                    visible: ins.type === "boost"
                    label: "Boost shown in"; tip: H.tip("boost")
                    options: M.boostUnits
                    current: ins.item && ins.item.lim && ins.item.lim.unit === "psi" ? "psi" : "bar"
                    // the scale numbers belong to one unit, so a unit change starts the limits again
                    onPicked: (k) => ins.put({ lim: ins.item.lim && ins.item.lim.inv === true ? ({ unit: k === "psi" ? "psi" : "", inv: true }) : (k === "psi" ? ({ unit: "psi" }) : ({})) })
                }
                Repeater {
                    model: ins.gauge ? M.limRows(ins.type) : []
                    Column {
                        id: limRow
                        required property var modelData
                        width: parent.width; spacing: S.sp1
                        readonly property bool fxShown: modelData.fx !== undefined && ins.item !== null && M.limVal(ins.item, modelData.k, ins.limUnit) >= 0
                        readonly property string fxNow: (ins.item && ins.item.lim ? ins.item.lim[modelData.fx] : "") || ""
                        Item {
                            width: parent.width; height: limSl.height
                            UiSlider { tip: H.tip("tab_data");
                                id: limSl
                                width: parent.width
                                label: limRow.modelData.t
                                value: ins.shownItem ? M.limPos(ins.shownItem, limRow.modelData.k, ins.limUnit) : 0
                                valueText: ins.shownItem ? M.limText(ins.shownItem, limRow.modelData.k, ins.limUnit) : ""
                                onMoved: (v) => ins.tryProps = { lim: M.with1(ins.item.lim || ({}), limRow.modelData.k, M.limFromPos(ins.item, limRow.modelData.k, v, ins.limUnit)) }
                                onReleased: (v) => { var l = M.with1(ins.item.lim || ({}), limRow.modelData.k, M.limFromPos(ins.item, limRow.modelData.k, v, ins.limUnit)); ins.tryProps = null; ins.put({ lim: l }) }
                            }
                        }
                        // plugin trial: the effect is an on/off switch (off = steady colour, the standard); its styles show once on
                        UiSwitch {
                            visible: limRow.fxShown
                            label: "Warning effect"
                            hint: limRow.fxNow === "" ? "Off: the colour only" : M.nameIn(M.warnFx, limRow.fxNow, "")
                            tip: H.tip("warnfx")
                            checked: limRow.fxNow !== ""
                            onToggled: (on) => ins.put({ lim: M.with1(ins.item.lim || ({}), limRow.modelData.fx, on ? "flash" : "") })
                        }
                        UiTiles { tip: H.tip("tab_data");
                            visible: limRow.fxShown && limRow.fxNow !== ""
                            columns: 3; tileAspect: 0.45
                            options: M.warnFx.filter(function (f) { return f.k !== "" }).map(function (f) { return { k: f.k, n: f.n, h: f.h, anim: f.k } })
                            current: limRow.fxNow
                            onPicked: (k) => ins.put({ lim: M.with1(ins.item.lim || ({}), limRow.modelData.fx, k) })
                        }
                        // the glow's direction is one setting: it is shown here only while the Design > Glow part is off
                        // (when that part is on, its own Glow direction is the one place to change it)
                        UiChoice {
                            visible: limRow.fxShown && limRow.fxNow === "glow" && (ins.cl().glow || "off") === "off"
                            label: "Glow direction"; tip: H.tip("glowdir")
                            options: M.glowDirs
                            current: ins.cl().glowdir || ""
                            onPicked: (k) => ins.setCl("glowdir", k)
                        }
                        Text {
                            visible: limRow.fxShown && limRow.fxNow === "glow" && (ins.cl().glow || "off") !== "off"
                            width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                            text: "The glow goes the way set under Design > Glow > Glow direction."
                        }
                    }
                }
                Row {
                    visible: ins.item !== null && ins.gauge && M.limVal(ins.item, "mark", ins.limUnit) >= 0
                    spacing: S.sp2
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Marker colour"; color: S.text; font.pixelSize: S.fs }
                    Repeater {
                        model: M.limMarkCols
                        Rectangle {
                            required property var modelData
                            width: 22; height: 22; radius: 11; color: modelData
                            border.color: ins.item && ins.item.lim && ins.item.lim.markCol === modelData ? S.white : S.line; border.width: 2
                            MouseArea { anchors.fill: parent; onClicked: ins.put({ lim: M.with1(ins.item.lim || ({}), "markCol", parent.modelData) }) }
                        }
                    }
                }
                UiButton { label: "Back to normal limits"; tip: H.tip("normallimits")
                           onClicked: ins.put({ lim: ins.item.lim && ins.item.lim.inv === true ? ({ inv: true }) : ({}) }) }
            }

            // ================================================================ ITEM: text and label
            UiSection {
                title: "Text and label"
                tip: H.tip("tab_text")
                shown: ins.isTab("text")
                flat: true
                UiSwitch { tip: H.tip("tab_text"); label: "Value text"; checked: ins.txt().val !== false; onToggled: (on) => ins.setTxt("val", on ? "" : false) }
                UiChoice { tip: H.tip("tab_text");
                    label: "Label"
                    options: M.labelIconOk(ins.type) ? [{ k: "text", n: "Text" }, { k: "icon", n: "Icon" }, { k: "off", n: "Off" }] : [{ k: "text", n: "Text" }, { k: "off", n: "Off" }]
                    current: ins.item ? M.labelMode(ins.item) : "text"
                    onPicked: (k) => ins.setTxt("lab", k === "off" ? false : (k === "icon" ? "icon" : ""))
                }
                UiSlider { tip: H.tip("tab_text"); label: "Value size"; value: ((ins.txt().size || 1) - 0.6) / 1.2; valueText: Math.round((ins.txt().size || 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "size", Math.round((0.6 + v * 1.2) * 20) / 20) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("size", Math.round((0.6 + v * 1.2) * 20) / 20) } }
                UiSlider { tip: H.tip("tab_text"); visible: ins.txt().lab !== false; label: "Label size"; value: ((ins.txt().lsize || 1) - 0.6) / 1.2; valueText: Math.round((ins.txt().lsize || 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), "lsize", Math.round((0.6 + v * 1.2) * 20) / 20) }
                           onReleased: (v) => { ins.tryProps = null; ins.setTxt("lsize", Math.round((0.6 + v * 1.2) * 20) / 20) } }
                Repeater {
                    model: [ { k: "dx", t: "Value left / right", on: ins.txt().val !== false }, { k: "dy", t: "Value up / down", on: ins.txt().val !== false },
                             { k: "ldx", t: "Label left / right", on: ins.txt().lab !== false }, { k: "ldy", t: "Label up / down", on: ins.txt().lab !== false } ]
                    UiSlider { tip: H.tip("tab_text");
                        required property var modelData
                        visible: modelData.on
                        label: modelData.t
                        value: ((ins.txt()[modelData.k] || 0) + 0.5) / 1.0
                        valueText: Math.round((ins.txt()[modelData.k] || 0) * 100) + " %"
                        onMoved: (v) => ins.tryProps = { txt: M.with1(ins.txt(), modelData.k, Math.round((v - 0.5) * 100) / 100) }
                        onReleased: (v) => { ins.tryProps = null; ins.setTxt(modelData.k, Math.round((v - 0.5) * 100) / 100) }
                    }
                }
                UiButton { tip: H.tip("tab_text"); label: "Reset text"
                           onClicked: { var t = ({}), o = ins.txt()           // the shape position belongs to the design, so it stays
                                        if (o.bx) t.bx = o.bx
                                        if (o.by) t.by = o.by
                                        ins.put({ txt: t }) } }
            }

            // ================================================================ ITEM: lamps
            UiSection {
                title: "Lamps"
                tip: H.tip("lampsitem")
                shown: ins.isTab("style") && ins.type === "lamps"
                note: "Colours are fixed (ISO 2575)"
                UiTiles { tip: H.tip("lampsitem"); label: "Which lamps"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpGroups.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "group", g.k), bare: true, shape: "" }, { testlit: true }) } })
                          current: ins.cl().group || "all"; onPicked: (k) => ins.setCl("group", k) }
                UiTiles { tip: H.tip("lampsitem"); visible: (ins.bcl().group || "all") === "one"; label: "Lamp"; columns: 4; tileAspect: 0.8
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpLamps.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(M.with1(ins.bcl(), "group", "one"), "lamp", g.k), bare: true, shape: "" }, { testlit: true }) } })
                          current: ins.cl().lamp || "left"; onPicked: (k) => ins.setCl("lamp", k) }
                UiTiles { tip: H.tip("lampsitem"); label: "Style"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpLooks.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "look", g.k), bare: true, shape: "" }, { testlit: true }) } })
                          current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
                UiTiles { tip: H.tip("lampsitem"); label: "When to show"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpShows.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "show", g.k), bare: true, shape: "" }, { testlit: false }) } })
                          current: ins.cl().show || "always"; onPicked: (k) => ins.setCl("show", k) }
            }

            // ================================================================ ITEM: controls
            UiSection {
                title: "Controls"
                tip: H.tip("controlsitem")
                shown: ins.isTab("style") && ins.type === "controls"
                UiTiles { tip: H.tip("controlsitem"); label: "Control group"; columns: 3
                          options: !(ins.curTab === "style" && ins.type === "controls") ? [] : M.ctlGroups.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "group", g.k) }) } })
                          current: ins.cl().group || "roof"; onPicked: (k) => ins.setCl("group", k) }
                UiTiles { tip: H.tip("controlsitem"); label: "Buttons"; columns: 3
                          options: !(ins.curTab === "style" && ins.type === "controls") ? [] : M.ctlVariants.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "variant", g.k) }) } })
                          current: ins.cl().variant || "full"; onPicked: (k) => ins.setCl("variant", k) }
                UiTiles { tip: H.tip("controlsitem"); label: "Style"; columns: 2
                          options: !(ins.curTab === "style" && ins.type === "controls") ? [] : M.ctlLooks.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "look", g.k) }) } })
                          current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
            }

            // ================================================================ ITEM: info text
            UiSection {
                title: "Text layout"
                tip: H.tip("textitem")
                shown: ins.isTab("style") && M.isInfoType(ins.type)
                UiTiles { tip: H.tip("textitem"); label: "Align"; columns: 4; tileAspect: 0.7
                          options: !(ins.curTab === "style" && (ins.type === "clock" || ins.type === "obc")) ? [] : M.alignList.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ align: g.k }) } })
                          current: ins.item ? (ins.item.align || "") : ""; onPicked: (k) => ins.put({ align: k }) }
                // S3e: moved here from the theme's Look page (they are still one style per theme)
                UiChoice { visible: ins.type === "clock"; tip: H.tip("textitem"); label: "Clock style"
                           options: [{ k: "stacked", n: "Stacked" }, { k: "big", n: "Big" }, { k: "inline", n: "One line" }]
                           current: Theme.clockStyle; onPicked: (k) => ins.themeLook(function () { Theme.setEditClockStyle(k) }) }
                UiChoice { visible: ins.type === "obc"; tip: H.tip("textitem"); label: "Trip info style"
                           options: [{ k: "list", n: "List" }, { k: "columns", n: "Columns" }]
                           current: Theme.obcStyle; onPicked: (k) => ins.themeLook(function () { Theme.setEditObcStyle(k) }) }
                UiSwitch { label: "Keep text inside the shape"; checked: ins.item !== null && ins.item.tfit !== false; onToggled: (on) => ins.put({ tfit: on }) }
                UiSwitch { label: "Wrap text onto more lines"; checked: ins.item !== null && ins.item.wrap === true; onToggled: (on) => ins.put({ wrap: on }) }
            }

            // ================================================================ ITEM: Z4 car
            UiSection {
                title: "Z4 car"
                tip: H.tip("zcaritem")
                shown: ins.isTab("style") && ins.type === "zcar"
                note: "The car's Widgets menu can change these"
                UiSlider { label: "Intensity"; tip: H.tip("zc_intensity")
                           value: (ins.cl().zc_intensity !== undefined ? Number(ins.cl().zc_intensity) : 1) / 2
                           valueText: Math.round((ins.cl().zc_intensity !== undefined ? Number(ins.cl().zc_intensity) : 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { cluster: M.with1(ins.cl(), "zc_intensity", Math.round(v * 40) / 20) }
                           onReleased: (v) => { var x = Math.round(v * 40) / 20; ins.tryProps = null; ins.setCl("zc_intensity", Math.abs(x - 1) < 0.01 ? "" : x) } }
                Repeater {
                    model: ins.type === "zcar" ? M.zcSettings : []
                    UiSwitch { tip: H.tip("zcaritem");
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
                flat: true
                UiSwitch { visible: ins.type !== "shape"; label: "Card behind"; hint: "A panel behind the item"; tip: H.tip("cardbehind"); checked: ins.item !== null && ins.item.bare !== true
                           onToggled: (on) => ins.put({ bare: !on }) }
                // S3e: the drawing's size inside the card (the card stays; a hard edge cuts off what reaches past it)
                UiSlider { visible: ins.type !== "shape"; label: "Content size"; tip: H.tip("contentsize")
                           readonly property real cs: { var v = ins.fxOf(ins.item).cscale; return v !== undefined && v !== null && v !== "" ? Number(v) : 1 }
                           value: (cs - 0.5) / 1.5; valueText: Math.round(cs * 100) + " %"
                           onMoved: (v) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "cscale", Math.round((0.5 + v * 1.5) * 100) / 100) }
                           onReleased: (v) => { ins.tryProps = null; var c = Math.round((0.5 + v * 1.5) * 100) / 100; ins.setFx("cscale", Math.abs(c - 1) < 0.015 ? "" : c) } }
                // S3e: corner rounding is per item now (it was one value for the whole theme, on the Look page)
                UiSlider { visible: ins.item !== null && ins.item.bare !== true; label: "Corner rounding"; tip: H.tip("cornerround")
                           readonly property bool own: { var v = ins.fxOf(ins.item).radius; return v !== undefined && v !== null && v !== "" }
                           readonly property real rv: own ? Number(ins.fxOf(ins.item).radius) : Theme.radius
                           value: rv / 3; valueText: own ? rv.toFixed(1) : rv.toFixed(1) + " (theme)"
                           onMoved: (v) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "radius", Math.round(v * 30) / 10) }
                           onReleased: (v) => { ins.tryProps = null; ins.setFx("radius", Math.round(v * 30) / 10) } }
                UiFold { tip: H.tip("tab_shape");                                 // S3: drop-downs keep the Shape tab short
                    id: shapeFold
                    label: "Shape"
                    value: ins.item ? M.nameIn(M.shapeList, ins.item.shape || "", "Rectangle") : ""
                Grid {
                    columns: 4; spacing: S.sp2; width: parent.width
                    Repeater {
                        model: ins.item && shapeFold.open ? M.shapeList : []
                        Rectangle {
                            id: shc
                            required property var modelData
                            readonly property bool now: ins.item && (ins.item.shape || "") === modelData.k
                            readonly property bool trying: ins.tryTag === "shape:" + modelData.k
                            width: (parent.width - 18) / 4; height: width * 0.75 + 18; radius: S.radius
                            color: sm2.containsMouse ? S.hover : S.row
                            border.color: trying ? S.warn : (now ? S.accent : S.line); border.width: now || trying ? 2 : 1
                            ShapeCard { x: 6; y: 6; width: parent.width - 12; height: parent.height - 26; shape: shc.modelData.k === "" ? "rect" : shc.modelData.k
                                        fill: S.hover; stroke: S.dim; strokeW: 1 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 17; width: parent.width - 4; elide: Text.ElideRight
                                   horizontalAlignment: Text.AlignHCenter; text: shc.modelData.n; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: sm2; anchors.fill: parent; hoverEnabled: true
                                        onClicked: if (!shc.now) ins.tryOrUse("shape:" + shc.modelData.k, { shape: shc.modelData.k, shapeadj: ({}) }) }
                        }
                    }
                    // S3e: shapes saved from the points editor
                    Repeater {
                        model: ins.item && shapeFold.open ? Studio.customShapes : []
                        Rectangle {
                            id: csh
                            required property var modelData
                            required property int index
                            width: (parent.width - 18) / 4; height: width * 0.75 + 18; radius: S.radius
                            color: cshm.containsMouse ? S.hover : S.row
                            border.color: S.line; border.width: 1
                            ShapeCard { x: 6; y: 6; width: parent.width - 12; height: parent.height - 26; shape: "rect"
                                        adjPts: csh.modelData.pts || []; adjSmooth: csh.modelData.smooth === true
                                        fill: S.hover; stroke: S.dim; strokeW: 1 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 17; width: parent.width - 4; elide: Text.ElideRight
                                   horizontalAlignment: Text.AlignHCenter; text: csh.modelData.name; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: cshm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: (m) => {
                                            if (m.button === Qt.RightButton) { Studio.deleteCustomShape(csh.index); return }
                                            var a = { pts: csh.modelData.pts }; if (csh.modelData.smooth === true) a.smooth = true
                                            ins.put({ shape: (ins.item.shape || "") === "" ? "rect" : ins.item.shape, shapeadj: a })
                                        } }
                            UiTip { text: H.tip("customshape"); hovered: cshm.containsMouse }
                        }
                    }
                }
                }
                UiFold {
                    id: fxFold
                    visible: ins.item !== null && ins.item.bare !== true
                    label: "Card effect"; tip: H.tip("cardfx")
                    value: ins.item ? M.nameIn(M.cardFxList, ins.fxOf(ins.item).card || "", "Plain") : ""
                UiTiles { tip: H.tip("cardfx"); columns: 5; tileAspect: 0.7
                          options: !(ins.curTab === "shape" && fxFold.open) ? [] : M.cardFxList.map(function (f) { return { k: f.k, n: f.n, card: { shape: ins.baseCfg.shape || "rect", fx: f.k, fill: (ins.baseCfg.cols || {}).card || Theme.card } } })
                          current: ins.item ? (ins.fxOf(ins.item).card || "") : ""
                          onPicked: (k) => ins.setFx("card", k) }
                }
                // S3: the card's own layers, inside the card shape, separate from the gauge's
                UiFold {
                    visible: ins.item !== null && ins.item.bare !== true
                    label: "Card layers"; tip: H.tip("cardlayers")
                    value: { var f = ins.fxOf(ins.item), n = []
                             if (f.cpat) n.push(M.nameIn(M.cardPatterns, f.cpat, "")); if (f.ctex) n.push("scan lines")
                             if (f.cfin) n.push(f.cfin + " sheen"); if (f.cglow) n.push(f.cglow + " glow")
                             return n.length ? n.join(", ") : "None" }
                Column {
                    id: cardLay
                    width: parent.width; spacing: S.sp2
                    readonly property var f: ins.fxOf(ins.shownItem)
                    function set1(k, v) { ins.setFx(k, v) }
                    UiChoice { label: "Pattern"; tip: H.tip("cardlayers"); options: M.cardPatterns; current: cardLay.f.cpat || ""; onPicked: (k) => cardLay.set1("cpat", k) }
                    // plugin trial: each effect is an off-by-default switch; its choices show once it is on
                    UiSwitch { label: "Scan lines"; hint: "A screen effect over the card"; tip: H.tip("fxswitch"); checked: !!cardLay.f.ctex; onToggled: (on) => cardLay.set1("ctex", on ? "scan" : "") }
                    UiSwitch { label: "Sheen"; hint: cardLay.f.cfin ? "" : "Off: a flat card"; tip: H.tip("fxswitch"); checked: !!cardLay.f.cfin; onToggled: (on) => cardLay.set1("cfin", on ? "soft" : "") }
                    UiChoice { visible: !!cardLay.f.cfin; options: [ { k: "soft", n: "Soft sheen" }, { k: "rich", n: "Rich sheen" } ]; current: cardLay.f.cfin || ""; onPicked: (k) => cardLay.set1("cfin", k) }
                    UiSwitch { label: "Card glow"; tip: H.tip("fxswitch"); checked: !!cardLay.f.cglow; onToggled: (on) => cardLay.set1("cglow", on ? "soft" : "") }
                    UiChoice { visible: !!cardLay.f.cglow; options: [ { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" } ]; current: cardLay.f.cglow || ""; onPicked: (k) => cardLay.set1("cglow", k) }
                    UiChoice { visible: !!cardLay.f.cglow; label: "Glow direction"; tip: H.tip("glowdir"); options: M.glowDirs; current: cardLay.f.cglowdir || ""; onPicked: (k) => cardLay.set1("cglowdir", k) }
                    UiButton {
                        visible: ins.gauge
                        label: "Copy from the gauge"
                        tip: H.tip("cardmatch")
                        onClicked: {
                            var c = ins.cl(), f = M.copy(ins.fxOf(ins.item))
                            function setK(k, v) { if (v) f[k] = v; else delete f[k] }
                            setK("cpat", c.bg && c.bg !== "plain" ? c.bg : "")
                            setK("ctex", c.texture && c.texture !== "none" ? c.texture : "")
                            setK("cfin", c.depth && c.depth !== "flat" ? c.depth : "")
                            setK("cglow", c.glow && c.glow !== "off" ? c.glow : "")
                            setK("cglowdir", c.glowdir || "")
                            ins.put({ fx: f })
                        }
                    }
                }
                }
                UiFold {
                    id: edgeFold
                    label: "Edge"; tip: H.tip("edge")
                    value: ins.item ? M.edgeList[M.edgeIndex(ins.item)].n + ((ins.fxOf(ins.item).edgeTone || "") === "" ? "" : (ins.fxOf(ins.item).edgeTone === "dark" ? ", darken" : ", colour")) : ""
                UiTiles { tip: H.tip("edge"); columns: 5; tileAspect: 0.7
                          options: !(ins.curTab === "shape" && edgeFold.open) ? [] : M.edgeList.map(function (e, i) { return { k: "" + i, n: e.n, cfg: ins.cfgWith({ clip: e.clip, fade: e.fade }) } })
                          current: ins.item ? "" + M.edgeIndex(ins.item) : "0"
                          onPicked: (k) => { var e = M.edgeList[parseInt(k)]; ins.put({ clip: e.clip, fade: e.fade }) } }
                // S3: how far the soft edge reaches in (the buttons set its strength)
                Column {
                    id: edgeCol
                    visible: ins.item !== null && M.edgeIndex(ins.item) >= 2
                    width: parent.width; spacing: S.sp1
                    readonly property var ed: ins.shownItem ? (ins.fxOf(ins.shownItem).edge || ({})) : ({})
                    function ev(k) { return ed[k] !== undefined ? Number(ed[k]) : 1 }
                    function setE(k, v) {
                        var e = M.copy(ed); e[k] = Math.round(v * 100) / 100
                        ins.setFx("edge", e)
                    }
                    // S3: what the soft edge fades into (see-through by default)
                    FadeTone {
                        tone: ins.fxOf(ins.shownItem).edgeTone || ""; col: ins.fxOf(ins.shownItem).edgeCol || ""
                        function withTone(t, c) { return M.with1(M.with1(ins.fxOf(ins.item), "edgeTone", t), "edgeCol", c) }
                        onChosen: (t, c) => { ins.clearTry(); ins.put({ fx: withTone(t, c) }) }
                        onPicking: (t, c) => ins.tryProps = { fx: withTone(t, c) }
                    }
                    UiSwitch { tip: H.tip("edge"); label: "Each side on its own"; hint: "Off: left and right together, top and bottom together"
                               checked: edgeCol.ed.split === true
                               onToggled: (on) => { var e = M.copy(edgeCol.ed); if (on) { e.split = true; e.l = edgeCol.ev("h"); e.r = edgeCol.ev("h"); e.t = edgeCol.ev("v"); e.b = edgeCol.ev("v") } else delete e.split; ins.setFx("edge", e) } }
                    Repeater {
                        model: edgeCol.ed.split === true
                               ? [{ k: "l", t: "Left edge distance" }, { k: "r", t: "Right edge distance" }, { k: "t", t: "Top edge distance" }, { k: "b", t: "Bottom edge distance" }]
                               : [{ k: "h", t: "Left and right distance" }, { k: "v", t: "Top and bottom distance" }]
                        UiSlider { tip: H.tip("edge");
                            required property var modelData
                            label: modelData.t
                            value: edgeCol.ev(modelData.k) / 3
                            valueText: Math.round(edgeCol.ev(modelData.k) * 100) + " %"
                            onMoved: (v) => { var e = M.copy(edgeCol.ed); e[modelData.k] = Math.round(v * 300) / 100; ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "edge", e) } }
                            onReleased: (v) => { var e = M.copy(edgeCol.ed); ins.tryProps = null; e[modelData.k] = Math.round(v * 300) / 100; ins.setFx("edge", e) }
                        }
                    }
                    UiButton { tip: H.tip("edge"); label: "Standard distances"; onClicked: ins.setFx("edge", "") }
                }
                }
                // shape points: drag a dot to reshape the card
                Column {
                    visible: ins.item !== null && (ins.item.shape || "") !== "" && ins.item.bare !== true
                    width: parent.width; spacing: S.sp2
                    Text { text: "Shape points (drag a dot)"; color: S.text; font.pixelSize: S.fs }
                    Rectangle {
                        id: ptsBox
                        width: parent.width; height: Math.min(150, width / Math.max(0.5, ins.itemAspect)); color: S.bg; radius: S.radius
                        readonly property var pts: ins.item ? (ins.tryProps && ins.tryProps.shapeadj ? ins.tryProps.shapeadj.pts : M.shapeNorm(ins.item, ins.itemAspect)) : []
                        property real gx: -1                    // S3e: guide lines while a dot lines up with another (fractions; -1 = none)
                        property real gy: -1
                        Canvas {
                            id: ptsCv
                            anchors.fill: parent; anchors.margins: S.sp3
                            property var p: ptsBox.pts
                            property bool sm: ins.adjSmooth
                            property real gx: ptsBox.gx
                            property real gy: ptsBox.gy
                            onPChanged: requestPaint()
                            onSmChanged: requestPaint()
                            onGxChanged: requestPaint()
                            onGyChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onPaint: {
                                var c = getContext("2d"); c.reset()
                                if (!p || p.length < 6) return
                                ins.tracePts(c, p, width, height, sm)
                                c.fillStyle = S.row; c.fill(); c.strokeStyle = S.dim; c.lineWidth = 1.5; c.stroke()
                                c.strokeStyle = S.guide; c.lineWidth = 1
                                if (gx >= 0) { c.beginPath(); c.moveTo(gx * width, -S.sp3); c.lineTo(gx * width, height + S.sp3); c.stroke() }
                                if (gy >= 0) { c.beginPath(); c.moveTo(-S.sp3, gy * height); c.lineTo(width + S.sp3, gy * height); c.stroke() }
                            }
                        }
                        Repeater {
                            model: ptsBox.pts ? ptsBox.pts.length / 2 : 0
                            Rectangle {
                                required property int index
                                width: 12; height: 12; radius: 6; color: S.accent; border.color: S.white
                                x: S.sp3 + ptsBox.pts[index * 2] * ptsCv.width - 6
                                y: S.sp3 + ptsBox.pts[index * 2 + 1] * ptsCv.height - 6
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
                                    preventStealing: true
                                    function moveTo(m) {
                                        var p = mapToItem(ptsCv, m.x, m.y)
                                        var r = ins.snapPt(ptsBox.pts, index, p.x / ptsCv.width, p.y / ptsCv.height, 6 / Math.max(1, ptsCv.width), 6 / Math.max(1, ptsCv.height))
                                        ptsBox.gx = r.gx; ptsBox.gy = r.gy
                                        return r.pts
                                    }
                                    onPositionChanged: (m) => { if (pressed) ins.tryProps = { shapeadj: ins.adjWith(moveTo(m)) } }
                                    onReleased: (m) => { var f = moveTo(m); ptsBox.gx = -1; ptsBox.gy = -1; ins.tryProps = null; ins.put({ shapeadj: ins.adjWith(f) }) }
                                }
                            }
                        }
                    }
                    // S3e: Smooth: one curve through the dots instead of straight lines between them (e.g. 9 dots in a
                    // half circle make a clean arc). More points gives a finer curve.
                    UiSwitch { label: "Smooth"; hint: "Rounds the outline through the dots: no sharp corners"; tip: H.tip("shapesmooth")
                               checked: ins.adjSmooth
                               onToggled: (on) => { var a = { pts: ptsBox.pts }; if (on) a.smooth = true; ins.put({ shapeadj: a }) } }
                    Flow {
                        width: parent.width; spacing: S.sp1
                        UiButton { tip: H.tip("edge"); label: "More points"; onClicked: ins.put({ shapeadj: ins.adjWith(M.shapeMore(ptsBox.pts)) }) }
                        UiButton { tip: H.tip("edge"); label: "Reset points"; onClicked: { ins.ptsOnScreen = false; ins.put({ shapeadj: ({}) }) } }
                        // S3e: the dots go onto the item on the canvas, so they can be lined up with the rest of the screen
                        UiButton { tip: H.tip("ptsonscreen"); icon: "✥"; label: ins.ptsOnScreen ? "Done editing on screen" : "Edit on screen"; active: ins.ptsOnScreen
                                   onClicked: ins.ptsOnScreen = !ins.ptsOnScreen }
                        UiButton { tip: H.tip("customshape"); label: "Save as custom shape"
                                   onClicked: { var n = Studio.saveCustomShape(ptsBox.pts, ins.adjSmooth); if (n !== "") ins.savedNote = n + " saved: it is in the Shape list" } }
                    }
                    Text { visible: ins.savedNote !== ""; width: parent.width; wrapMode: Text.WordWrap; text: ins.savedNote; color: S.ok; font.pixelSize: S.fsSmall }
                }
            }

            // ================================================================ ITEM: own colours
            UiSection {
                title: "Colours"
                tip: H.tip("tab_colours")
                shown: ins.isTab("colours")
                flat: true
                UiSwitch { label: "Own colours"; tip: H.tip("owncolours"); hint: ins.ownColours ? "This item keeps its own colours" : "Follows the theme's colours"
                           checked: ins.ownColours; onToggled: (on) => ins.setOwnColours(on) }
                Repeater {
                    model: ins.item && ins.ownColours ? M.colourRoles(ins.item) : []
                    Column {
                        id: rr
                        required property var modelData
                        width: parent.width; spacing: S.sp2
                        Rectangle {
                            width: parent.width; height: 30; radius: S.radius; color: rm.containsMouse ? S.hover : "transparent"
                            Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 4
                                        color: ins.roleColour(rr.modelData.k); border.color: S.line }
                            Text { x: 34; anchors.verticalCenter: parent.verticalCenter; text: rr.modelData.n; color: S.text; font.pixelSize: S.fs }
                            Text { anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
                                   text: "" + ins.roleColour(rr.modelData.k); color: S.faint; font.pixelSize: S.fsSmall; font.family: "monospace" }
                            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.openRole = ins.openRole === rr.modelData.k ? "" : rr.modelData.k }
                        }
                        ColourPicker {
                            visible: ins.openRole === rr.modelData.k
                            value: ins.roleColour(rr.modelData.k)
                            onChanging: (c) => { var m = M.copy((ins.item && ins.item.cols) || ({})); m[rr.modelData.k] = "" + c; ins.tryProps = { cols: m } }
                            onPicked: (c) => { ins.tryProps = null; ins.setRole(rr.modelData.k, c) }
                        }
                        UiButton { tip: H.tip("tab_colours"); visible: ins.openRole === rr.modelData.k; label: "Use the theme's colour"
                                   onClicked: ins.setRole(rr.modelData.k, ins.themeColour(rr.modelData.k)) }
                    }
                }
            }

            // ================================================================ THEME: colour set
            UiSection {
                title: "Colour set"
                tip: H.tip("colourset")
                shown: ins.isThemeTab("colours")
                note: ""
                Grid {
                    columns: 3; spacing: S.sp2; width: parent.width
                    Repeater {
                        model: ins.item === null ? Theme.themeList() : []
                        Rectangle {
                            id: setc
                            required property var modelData
                            readonly property bool trying: ins.trySet === modelData.key
                            width: (parent.width - 12) / 3; height: 46; radius: S.radius
                            color: stm.containsMouse ? S.hover : S.row; border.color: trying ? S.warn : S.line; border.width: trying ? 2 : 1
                            Row { x: 6; y: 6; spacing: S.sp1
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.bg; border.color: S.line }
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.accent } }
                            Text { x: 6; y: 26; width: parent.width - 12; elide: Text.ElideRight; text: setc.modelData.name; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: stm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            ins.endSetPreview(); Theme.select(setc.modelData.key)
                                        } }
                        }
                    }
                }
                UiButton { visible: ins.trySet !== ""; label: "Cancel preview"; onClicked: ins.endSetPreview() }
            }

            // ================================================================ THEME: colours
            UiSection {
                title: ins.nightView ? "Night colours" : "Theme colours"
                tip: H.tip("colourslots")
                shown: ins.isThemeTab("colours")
                // S3e: moved here from the old Look page
                UiSwitch { tip: H.tip("theme_look"); label: "Outlines"; hint: "A thin line round cards and the CarPlay area"; checked: Theme.outlines
                           onToggled: (on) => ins.themeLook(function () { Theme.setEditOutlines(on) }) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Only the colours the items on the screen use are listed, plus the menu colours the car always uses." }
                Repeater {
                    model: ins.item === null ? ins.themeRowsShown : []
                    Column {
                        id: tr
                        required property var modelData
                        required property int index
                        width: parent.width; spacing: S.sp2
                        Text { visible: tr.index === 0 || ins.themeRowsShown[tr.index - 1].group !== tr.modelData.group
                               topPadding: S.sp2; text: "" + tr.modelData.group; color: S.faint; font.pixelSize: S.fsHead; font.bold: true }
                        Rectangle {
                            width: parent.width; height: 28; radius: S.radius; color: trm.containsMouse ? S.hover : "transparent"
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
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: pk.modelData.n; color: S.text; font.pixelSize: S.fs }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
                            ShapeCard { width: 30; height: 30; shape: "notch"; packOverride: pk.modelData.k; fill: Theme.button; stroke: Theme.accent }
                            Repeater {
                                model: ["menu", "speaker", "settings"]
                                MenuIcon { required property var modelData; width: 26; height: 26; name: modelData; pack: pk.modelData.k; color: S.text }
                            }
                        }
                        MouseArea { id: pkm; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { if (pk.now) return
                                                 packSec.tryPack = ""; Theme.setLookValue("icon_pack", pk.modelData.k) } }
                    }
                }
            }

            Text {
                visible: !Studio.hasDoc
                x: 12; width: parent.width - 24; topPadding: 20; wrapMode: Text.WordWrap
                text: "Open a theme or start a new one (File > New theme or Library)."; color: S.faint; font.pixelSize: S.fs
            }
        }
    }

}
