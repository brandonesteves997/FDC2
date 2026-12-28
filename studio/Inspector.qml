// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "qrc:/FDC2/PathShape.js" as PS
import "HelpText.js" as H
import "qrc:/FDC2/ZcSlots.js" as Z
import "qrc:/FDC2/GaugeLayers.js" as GL
import "qrc:/FDC2/Tilt.js" as Tilt
import "TiltFit.js" as TiltFit
import "qrc:/FDC2/Speeds.js" as Speeds
import "qrc:/FDC2/VisDefaults.js" as VD
import "qrc:/FDC2/VolDefaults.js" as VL
import "qrc:/FDC2/PlayerDefaults.js" as PL
import "qrc:/FDC2/PartKit.js" as Kit
import "qrc:/FDC2/Materials.js" as Mat
import "qrc:/FDC2/Scenes.js" as Scenes
import "qrc:/FDC2/Cogs.js" as Cogs
import "qrc:/FDC2/MenuLook.js" as ML
import "qrc:/FDC2/Fonts.js" as Fonts
import "StudioFonts.js" as SF
import "qrc:/FDC2/Made.js" as Made
import "qrc:/FDC2/CardLayers.js" as CL
import "qrc:/FDC2/Moves.js" as Mv

// Settings panel (S2), right of the canvas. Three tabs along its top: Theme (the whole theme), Design (the selected item) and
// Layers (every item, front first). Clicking an item opens Design, clicking empty canvas goes back to Theme.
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
    signal selectMade(string id)               // a copy was made: it is the one to work on now
    signal closed()                             // X: back to the theme's own settings (nothing selected)
    signal collapse()                           // fold this panel away
    property bool showZonesMoving: false        // the zones show on the canvas while an item is dragged

    // the tabs along the top
    property string panelTab: "theme"
    property var selIds: []                     // every selected item (Shift+click)
    property bool toolsOpen: true                // the buttons under the item's name (the arrow beside it folds them away)
    property real previewH: 0                    // the preview's height once it was dragged (0: the usual one)
    readonly property real previewStd: Math.max(150, (width - 24) * 0.42)
    // it never takes the last 200 px: a few settings always stay in sight
    readonly property real previewMax: Math.max(90, height - mainTabs.height - 50 - toolsFlow.height - nameRow.height - testCol.height - 12 - 40 - 200)
    readonly property real previewNow: Math.max(90, Math.min(previewMax, previewH > 0 ? previewH : previewStd))
    property string matShow: ""                  // Card tab > Material and pattern: which of the two is showing ("": the one the card has)
    property bool keepTab: false                // selected from the Layers list: that list stays
    signal layerPicked(string id, bool add)
    signal partsAsked()                         // an empty page's button: open Parts
    signal pageAsked(string page)               // a page of the File tab
    signal carPicked(string id)
    property string carId: ""
    function pickLayer(id, add) { keepTab = true; layerPicked(id, add); keepTab = false }
    readonly property bool designing: item !== null && panelTab === "design"
    onPanelTabChanged: { if (panelTab !== "design") { ptsOnScreen = false; testOn = false } fl.contentY = 0; Qt.callLater(flBar.settle) }
    readonly property alias forSection: forSec
    readonly property string itemId: item ? item.id : ""
    readonly property string type: item ? item.type : ""
    readonly property bool gauge: M.isGauge(type)
    readonly property string unit: Config.speedUnit
    // S3e: the speed unit plus the chosen car's ranges, for the gauge limit sliders: when the car or its ranges
    // change, everything worked out from them is worked out again
    readonly property string limUnit: { M.setCar(Vehicles.ranges); return Config.speedUnit + "|" + JSON.stringify(Vehicles.ranges) }
    // a look copied in another theme can be set in lettering this one does not have yet: it is added, from the Studio's own or your folder
    function bringFonts(look) {
        var need = {}, m = JSON.stringify(look || {}).match(/"own_[a-z0-9_-]+"/g) || []
        for (var i = 0; i < m.length; ++i) need[m[i].slice(1, -1)] = true
        for (var k in need) {
            if (Theme.fonts[k]) continue
            var st = SF.list.filter(function (f) { return SF.key(f) === k })[0]
            var own = ins.ownOf("lettering").filter(function (f) { return "own_" + Studio.slugOf(f.name) === k })[0]
            if (st) Studio.useMade("lettering", ":/studiofonts/" + st.file + ".ttf")
            else if (own) Studio.useMade("lettering", own.file)
        }
    }
    property var lookClip: null                 // copied look (design, text, colours)
    // ---- S3e: card shape points ----
    property bool ptsOnScreen: false            // the dots are edited on the canvas (StudioMain draws them there)
    property string savedNote: ""
    onPtsOnScreenChanged: savedNote = ""
    readonly property bool adjSmooth: item !== null && item.shapeadj !== undefined && item.shapeadj !== null && item.shapeadj.smooth === true
    function adjWith(pts) { var a = { pts: pts }; if (adjSmooth) a.smooth = true; return a }
    // S3v: the canvas shows a Buttons item's sub menu open while its sub menu settings are open (Move or Style tab)
    // and the theme's menu, while its look is edited (Style tab, or its colours)
    readonly property bool menuEditing: item !== null && (menuLooking || subEditing)
    // this item opens FDC2's menu and keeps its look (one item in a theme does)
    readonly property bool keepsMenu: item !== null && ML.opens(item) && (ML.owner(Layouts.freeWidgets) || { id: "" }).id === item.id
    readonly property bool menuLooking: keepsMenu && ((curTab === "style" && (mnSec.open || mnBox.open)) || (curTab === "colours" && mnCols.open))
    readonly property bool subEditing: item !== null && type === "controls" && (((cl().variant || "full") === "menu"
                                        && ((curTab === "layout" && subMenuSec.open) || (curTab === "style" && ctlAnimSec.open)))
                                        || (cl().tray === true && cl().at_mode === "button" && ((curTab === "layout" && traySizeSec.open) || (curTab === "style" && trayStyleSec.open))))
    Binding { target: Studio; property: "showMenuFor"; value: ins.menuLooking ? "look:" + ins.itemId : ins.subEditing ? ins.itemId : "" }
    // S3v: a shape point being dragged (Card tab or on screen). Only the dots and the outline follow the pointer on
    // every move; the item's own preview (the whole panel and the card drawn again) catches up 5 times a second, and
    // the shape is kept when the dot is let go. Before, every pointer move redrew all of it, which got slow with
    // many points.
    property var ptsDrag: null
    property bool ptsDirty: false
    function ptsMove(p) { ptsDrag = p; ptsDirty = true }
    function ptsDone(p) { ptsPush.stop(); ptsDrag = null; ptsDirty = false; tryProps = null; put({ shapeadj: adjWith(p) }) }
    Timer {
        id: ptsPush
        interval: 200; repeat: true; running: ins.ptsDrag !== null
        onTriggered: if (ins.ptsDirty && ins.ptsDrag) { ins.ptsDirty = false; ins.tryProps = { shapeadj: ins.adjWith(ins.ptsDrag) } }
    }
    // ---- 3D tilt > Match lines on screen: a pin on a corner in the picture and the two edges leaving it (StudioMain draws
    // them on the canvas); TiltFit.js works out the turn and lean from them. Positions are in heights of the screen.
    property bool tiltOnScreen: false
    property real stageRatio: 1                 // the stage's width / height
    property var tiltPins: null                 // { p: the pin, a, b: the far ends of its lines, d: the corner across, null until it is placed }
    property real tiltRot: 0                    // the item's turn when the tool was opened: it stays the same way up
    readonly property var tiltFit: tiltOnScreen && tiltPins ? TiltFit.match(tiltPins.p, tiltPins.a, tiltPins.b, tiltPins.d, tiltRot) : null
    onCurTabChanged: { if (curTab !== "layout") { tiltOnScreen = false; partsOnScreen = false } if (curTab !== "style") pathOnScreen = false }        // their buttons are on that tab
    // ---- Move the parts: every item that has pieces can have them moved, resized and split off (StudioMain draws the boxes on
    // the canvas). Items made of parts know their places (PartKit.js); a gauge, G-force, Volume, Lamps and Buttons are asked where
    // their pieces are drawn (partRects, from the hidden copy of the item that StudioMain keeps: liveParts, liveBox).
    property bool partsOnScreen: false
    property string partSel: ""                 // the part being moved, here and on the canvas
    property var liveParts: []                  // [{ key, label, r: [x, y, w, h] }] in fractions of what the item draws in
    property var liveBox: null                  // where that is in the item: [x, y, w, h]
    readonly property bool kit: Kit.has(type) && Kit.styled(type, cl())
    readonly property bool textParts: gauge || type === "gforce"        // the drawing, the number and the label: their places are in txt
    readonly property string atKey: kit ? Kit.pre(type) + "at" : ({ volume: "vl_at", lamps: "lm_at", controls: "ct_at" })[type] || ""
    readonly property var partKeys: !item || (kit && Kit.only(type, cl()) !== "") ? [] : kit ? Kit.shown(type, cl()) : Kit.has(type) ? [] : liveParts.map(function (p) { return p.key })
    readonly property bool hasParts: partKeys.length > 1 && (cl().only || "") === ""
    function partName(p) { if (kit) return Kit.partName(type, p); for (var i = 0; i < liveParts.length; ++i) if (liveParts[i].key === p) return liveParts[i].label; return p }
    onPartsOnScreenChanged: if (partsOnScreen) { ptsOnScreen = false; tiltOnScreen = false; if (partKeys.indexOf(partSel) < 0) partSel = partKeys[0] || "" }
    onHasPartsChanged: if (!hasParts) partsOnScreen = false
    function partRect(p) {
        if (kit) return Kit.place(type, cl(), p) || [0, 0, 1, 1]
        for (var i = 0; i < liveParts.length; ++i) if (liveParts[i].key === p) return liveParts[i].r || [0, 0, 1, 1]
        return [0, 0, 1, 1]
    }
    readonly property var pieceKeys: ({ body: ["bx", "by", "bs"], value: ["dx", "dy", "size"], label: ["ldx", "ldy", "lsize"] })
    // the change that puts part p at r; from: { r, t } where it was and the text settings it had then
    function partProps(p, r, from) {
        function r4(v) { return Math.round(v * 10000) / 10000 }
        if (textParts) {
            var f = from || { r: partRect(p), t: txt() }, k = pieceKeys[p], t = M.copy((item && item.txt) || ({})), n = [0, 1, 2]
            if (!k) return ({})
            n[0] = Number(f.t[k[0]] || 0) + r[0] + r[2] / 2 - f.r[0] - f.r[2] / 2
            n[1] = Number(f.t[k[1]] || 0) + r[1] + r[3] / 2 - f.r[1] - f.r[3] / 2
            n[2] = Math.max(0.3, Math.min(3, (f.t[k[2]] || 1) * Math.sqrt(Math.max(0.0001, r[2] * r[3]) / Math.max(0.0001, f.r[2] * f.r[3]))))
            for (var i = 0; i < 3; ++i) { var v = Math.round(n[i] * 1000) / 1000; if (Math.abs(v - (i === 2 ? 1 : 0)) < 0.0015) delete t[k[i]]; else t[k[i]] = v }
            return { txt: t }
        }
        var c = M.copy((item && item.cluster) || ({})), a = M.copy(c[atKey] || ({}))
        var w = Math.min(1, r[2]), h = Math.min(1, r[3])          // always inside the item
        a[p] = [Math.max(0, Math.min(1 - w, r[0])), Math.max(0, Math.min(1 - h, r[1])), w, h].map(r4)
        c[atKey] = a
        return { cluster: c }
    }
    function partPut(p, r, from) { tryProps = null; put(partProps(p, r, from)) }
    function partMoved(p) {
        if (textParts) return pieceKeys[p] !== undefined && pieceKeys[p].some(function (k, i) { var v = txt()[k]; return v !== undefined && v !== "" && Number(v) !== (i === 2 ? 1 : 0) })
        return (cl()[atKey] || ({}))[p] !== undefined
    }
    readonly property bool anyMoved: partKeys.some(function (p) { return partMoved(p) })
    function partBack(p) {                       // one part (or all, p = "") where the style puts it
        if (textParts) { var t = M.copy(txt()); (p === "" ? ["body", "value", "label"] : [p]).forEach(function (q) { pieceKeys[q].forEach(function (k) { delete t[k] }) }); put({ txt: t }); return }
        var c = M.copy(cl()), a = M.copy(c[atKey] || ({}))
        if (p !== "") delete a[p]
        if (p !== "" && Object.keys(a).length) c[atKey] = a; else delete c[atKey]
        put({ cluster: c })
    }
    function setPl(k, v) { setKit(k, v) }
    function setKit(k, v) { var m = M.copy(cl()), q = Kit.pre(type) + k; if (v === Kit.standard(type, m, k)) delete m[q]; else m[q] = v
        if (type === "clock" && k === "h24") m.ck_show = M.with1(m.ck_show || ({}), "ampm", !v)
        put({ cluster: m }) }
    function showPart(p, on) {
        var q = Kit.pre(type) + "show", m = M.copy(cl()), s = M.copy(m[q] || ({}))
        s[p] = on; m[q] = s
        if (type === "clock" && p === "ampm" && on) m.ck_h24 = false            // am and pm go with a 12-hour time
        put({ cluster: m })
        if (on) partSel = p; else if (partSel === p) partSel = ""
    }
    // the box in the shape a style is drawn for, covering as much of the screen as it does now
    function boxFor(st) {
        var h = Math.sqrt(item.w * stageRatio * item.h / st.aspect), w = h * st.aspect / stageRatio
        if (w > 0.98) { w = 0.98; h = w * stageRatio / st.aspect }
        if (h > 0.92) { h = 0.92; w = h * st.aspect / stageRatio }
        if (h < 0.03) { h = 0.03; w = Math.min(0.98, h * st.aspect / stageRatio) }
        var cx = item.x + item.w / 2, cy = item.y + item.h / 2
        return { x: r5(Math.max(0, Math.min(1 - w, cx - w / 2))), y: r5(Math.max(0, Math.min(1 - h, cy - h / 2))), w: r5(w), h: r5(h) }
    }
    function boxFits(st) { return item !== null && Math.abs(Math.log(item.w * stageRatio / item.h / st.aspect)) < 0.12 }
    // every part becomes an item of its own, where it is now; one Undo step
    function splitItem() {
        if (!item || !hasParts) return
        var o = item, ratio = stageRatio, fx = M.copy(fxOf(o)), rot = Number(fx.rot || 0) * Math.PI / 180, cs = fx.cscale !== undefined && fx.cscale !== "" ? Number(fx.cscale) : 1
        var lb = liveBox || [0, 0, 1, 1], base = M.copy(cl()), list = [], made = kit
        if (kit) list = Kit.split(type, cl())
        else liveParts.forEach(function (p) {
            var c = M.copy(base); delete c[atKey]
            if (type === "lamps") { c.group = "one"; c.lamp = p.key; delete c.lm_size }
            else if (type === "controls") { c.buttons = [p.key]; delete c.layout }
            else c.only = p.key
            list.push({ part: p.key, r: p.r.slice(), cl: c })
        })
        var mk = Studio.undoMark(), ids = []
        partsOnScreen = false
        Layouts.setSnap(false); Layouts.beginBatch()
        var bareFx = M.copy(fx); delete bareFx.cscale
        ;["card", "cpat", "ctex", "cfin", "cglow", "cglass", "cvig", "cshim", "cstart", "grad", "cardpic", "edge", "edgeTone", "edgeCol", "radius"].concat(M.matKeys).forEach(function (k) { delete bareFx[k] })
        if (o.bare !== true) {                   // the card it stood on stays behind the pieces, as a plain shape
            var cid = Layouts.placeWidget("shape", o.x, o.y, o.w, o.h, o.shape || "rect", false, "", o.clip === true, o.fade || 0)
            if (cid !== "") { var cf = M.copy(fx); delete cf.cscale; Layouts.updateWidget(cid, { palette: o.palette || "", cols: o.cols || ({}), fx: cf, shapeadj: o.shapeadj || ({}), x: o.x, y: o.y, w: o.w, h: o.h }); ids.push(cid) }
        }
        list.forEach(function (p) {
            var pw = p.r[2] * lb[2] * o.w * cs, ph = p.r[3] * lb[3] * o.h * cs, w = Math.max(0.03, pw), h = Math.max(0.03, ph)       // no item is smaller than this
            // the middle of the part, sized and turned with the item
            var dx = (lb[0] + (p.r[0] + p.r[2] / 2) * lb[2] - 0.5) * o.w * ratio * cs, dy = (lb[1] + (p.r[1] + p.r[3] / 2) * lb[3] - 0.5) * o.h * cs
            var cx = o.x + o.w / 2 + (dx * Math.cos(rot) - dy * Math.sin(rot)) / ratio, cy = o.y + o.h / 2 + dx * Math.sin(rot) + dy * Math.cos(rot)
            if (made) { if (w > pw || h > ph) p.cl[Kit.pre(o.type) + "in"] = [(1 - pw / w) / 2, (1 - ph / h) / 2, pw / w, ph / h] }
            else if (p.cl.only) {                // a window on the whole: the piece is drawn just as it was
                var kw = p.r[2] * w / pw, kh = p.r[3] * h / ph
                p.cl.win = [p.r[0] + (p.r[2] - kw) / 2, p.r[1] + (p.r[3] - kh) / 2, kw, kh].map(function (v) { return Math.round(v * 100000) / 100000 })
            }
            var pfx = bareFx, laid = Tilt.quad(o)
            if (laid) {
                var fw = w * ratio, dq = TiltFit.CORNERS.map(function (k) { return TiltFit.on(o, (o.x + o.w / 2) * ratio, o.y + o.h / 2, o.w * ratio, o.h, (dx + k[0] * fw / 2) / (o.w * ratio / 2), (dy + k[1] * h / 2) / (o.h / 2)) })
                var bx = TiltFit.box(dq, ratio); pfx = M.with1(M.with1(bareFx, "rot", ""), "quad", bx.quad); w = bx.w; h = bx.h; cx = bx.x + w / 2; cy = bx.y + h / 2
            }
            var id = Layouts.placeWidget(o.type, cx - w / 2, cy - h / 2, w, h, "", true, o.style || "", false, 0)
            if (id === "") return
            Layouts.updateWidget(id, { cluster: p.cl, palette: o.palette || "", cols: o.cols || ({}), txt: o.txt || ({}), lim: o.lim || ({}), fx: pfx, x: r5(cx - w / 2), y: r5(cy - h / 2), w: r5(w), h: r5(h) })
            ids.push(id)
        })
        Layouts.removePlaced(o.id)
        Layouts.endBatch(); Layouts.setSnap(true)
        Studio.undoJoin(mk)
        splitDone(ids)
    }
    signal splitDone(var ids)
    onTiltOnScreenChanged: {
        if (!tiltOnScreen || !item) { tiltPins = null; return }
        ptsOnScreen = false; partsOnScreen = false
        var me = item, c = TiltFit.CORNERS.map(function (k) { return TiltFit.on(me, (me.x + me.w / 2) * stageRatio, me.y + me.h / 2, me.w * stageRatio, me.h, k[0], k[1]) })
        tiltRot = Tilt.quad(item) ? 0 : Number(fxOf(item).rot || 0)
        tiltPins = { p: c[0], a: c[1], b: c[3], d: Tilt.quad(item) || tiltAngled ? c[2] : null }
    }
    // lean the item (and what else is in more: fx keys such as rot), as one step; an older theme's gauge, button or card
    // tilt becomes the item's own
    function tiltPut(lr, ud, more, place) {
        var f = M.with1(M.with1(fxOf(item), "tiltlr", lr === 0 ? "" : lr), "tiltud", ud === 0 ? "" : ud)
        delete f.ctilt; delete f.ctiltdeg; delete f.quad
        for (var k in more) f = M.with1(f, k, more[k])
        var p = { fx: f }, c = cl()
        if (c && (c.tilt !== undefined || c.tiltdeg !== undefined || c.btilt !== undefined || c.btiltdeg !== undefined)) {
            c = JSON.parse(JSON.stringify(c)); delete c.tilt; delete c.tiltdeg; delete c.btilt; delete c.btiltdeg
            p.cluster = c
        }
        for (k in place) p[k] = place[k]
        put(p)
    }
    readonly property bool tiltAngled: { var t = item ? Tilt.angles(item) : [0, 0]; return t[0] !== 0 || t[1] !== 0 }
    // the item laid onto the four dots, exactly: as they are dragged (tiltTry), and kept when they are let go
    function tiltTry() { if (!tiltTryT.running) tiltTryT.start() }
    Timer { id: tiltTryT; interval: 40; onTriggered: if (ins.tiltFit && ins.item && ins.tiltOnScreen) { var b = TiltFit.box(ins.tiltFit, ins.stageRatio), f = M.with1(M.with1(M.with1(M.with1(ins.fxOf(ins.item), "rot", ""), "tiltlr", ""), "tiltud", ""), "quad", b.quad)
                                                         delete f.ctilt; delete f.ctiltdeg; ins.tryProps = { x: b.x, y: b.y, w: b.w, h: b.h, fx: f } } }
    function tiltApply() {
        tiltTryT.stop(); tryProps = null
        if (!tiltFit || !item) return
        var b = TiltFit.box(tiltFit, stageRatio)
        tiltPut(0, 0, { rot: "", quad: b.quad }, { x: b.x, y: b.y, w: b.w, h: b.h })
    }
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
    // S3s: Flip = left/right, Flip up/down = up/down, whichever way the gauge lies (an upright bar keeps its
    // "fills from the top" in inv, so old themes look the same)
    function flipKey(vertical) { return (vertical !== M.barUp(item)) ? "inv2" : "inv" }
    function flipped(vertical) {
        if (item === null) return false
        var what = M.flipWhat(item, vertical)
        if (what === "gauge") return item.lim !== undefined && item.lim[flipKey(vertical)] === true
        if (what === "content") return ("" + (cl().mirror || "")).indexOf(vertical ? "y" : "x") >= 0
        return what === "card" && fxOf(item)[vertical ? "flipy" : "flipx"] === true
    }
    function keepFlips(l) { var o = {}; for (var k in l) if (l[k] !== "") o[k] = l[k]; if (item && item.lim) { if (item.lim.inv === true) o.inv = true; if (item.lim.inv2 === true) o.inv2 = true } return o }
    function flipItem(vertical) {
        vertical = vertical === true
        var what = M.flipWhat(item, vertical), c = cl(), k = flipKey(vertical), i
        if (what === "gauge") put({ lim: M.with1(item.lim || ({}), k, item.lim && item.lim[k] === true ? "" : true) })
        else if (what === "content") { var m = "" + (c.mirror || ""), x = m.indexOf("x") >= 0, y = m.indexOf("y") >= 0; if (vertical) y = !y; else x = !x; setCl("mirror", (x ? "x" : "") + (y ? "y" : "")) }
        else if (what === "line") {                 // its two ends change places
            var n = M.copy(c), a = vertical ? "y0" : "x0", b = vertical ? "y1" : "x1", da = vertical ? 0.5 : 0, db = vertical ? 0.5 : 1
            n[a] = 1 - Number(c[a] !== undefined ? c[a] : da); n[b] = 1 - Number(c[b] !== undefined ? c[b] : db); put({ cluster: n })
        } else if (what === "points") {
            var p = item.shapeadj.pts.slice(); for (i = vertical ? 1 : 0; i < p.length; i += 2) p[i] = 1 - p[i]
            put({ shapeadj: M.with1(item.shapeadj, "pts", p) })
        } else if (what === "card") setFx(vertical ? "flipy" : "flipx", flipped(vertical) ? "" : true)
    }
    function flipTip(vertical) {
        var what = M.flipWhat(item, vertical), way = vertical ? "upside down" : "left to right", key = " Key: " + (vertical ? "Shift+F" : "F")
        return what === "" ? "It would look the same flipped." : what === "gauge" ? "Flip it " + way + " (the numbers stay readable)." + key
             : what === "card" || what === "points" ? "Flip its shape " + way + "." + (type === "shape" ? "" : " What is on it stays the right way round.") + key : "Flip it " + way + "." + key
    }
    function removeItem() { if (!item) return; var id = itemId; removed(); Layouts.removePlaced(id) }

    // ---- tabs: only the ones the selected item (or the theme) has ----
    property string tab: "layout"
    property string themeTab: "colours"
    property string openPart: ""                // Style tab: the design part whose styles are open ("" = the list)
    readonly property bool hasStyle: gauge || type === "gforce" || type === "lamps" || type === "controls" || type === "zcar" || type === "visual" || type === "volume" || type === "music" || type === "carplay" || type === "custom" || type === "scene" || type === "cog" || type === "menu" || type === "label" || M.isInfoType(type) || type === "picture" || type === "line" || Kit.has(type)   // S3g
    readonly property var itemTabs: {
        if (!item) return []
        // S3v: Style first, then Move and size (every position, size, turn and tilt of the item and its parts)
        var t = []
        if (hasStyle) t.push({ k: "style", n: "Style", tip: H.tip("tab_style") })
        t.push({ k: "layout", n: "Move and size", tip: H.tip("tab_layout") })
        t.push({ k: "shape", n: "Card", tip: H.tip("tab_shape") })
        // S3v: every colour lives in the Colours tab, so it shows whenever the item has any colour at all
        if (M.colourRoles(item).length > 0 || item.bare !== true || type === "line" || gauge || type === "zcar" || M.edgeIndex(item) >= 2)
            t.push({ k: "colours", n: "Colours", tip: H.tip("tab_colours") })
        if (gauge || readStd !== "") t.push({ k: "data", n: "Data", tip: H.tip("tab_data") })
        return t
    }
    // how quickly the item reads the car: its standard, and what it is set to ("" = it needs no reading)
    readonly property var codeReads: type === "custom" && CodeWidgets.stamp >= 0 ? (CodeWidgets.info(cl().wid || "").reads || []) : []
    readonly property string readStd: item ? Speeds.standard(item, Vehicle, codeReads) : ""
    readonly property string readNow: item ? Speeds.speed(item, Vehicle, codeReads) : ""
    readonly property string curTab: {
        if (panelTab !== "design") return ""
        for (var i = 0; i < itemTabs.length; ++i) if (itemTabs[i].k === tab) return tab
        return itemTabs.length > 0 ? itemTabs[0].k : ""
    }
    // S3e: no Look tab: clock and trip styles moved to those items, corner rounding to each item's Shape tab,
    // and Outlines to the top of Colours
    readonly property var themeTabs: [ { k: "colours", n: "Colours", tip: H.tip("theme_colours") } ]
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
            if (o.type === "carplay") u.viewport = true
            if (o.type === "roof") u.roof_panel = true
            if (M.isGauge(o.type)) { u.needle = true; u.track = true }
        }
        return u
    }
    readonly property var themeRowsShown: Theme.editRows().filter(function (row) { return usedThemeRoles[row.key] === true })
    function isTab(k) { return item !== null && curTab === k }
    function isThemeTab(k) { return panelTab === "theme" && Studio.hasDoc && themeTab === k }

    // ---- S3l: one click uses a look straight away (Undo, top bar, takes it back); tryProps stays for live drags ----
    property string tryTag: ""
    property var tryProps: null
    onItemIdChanged: { matShow = ""; if (itemId === "") { if (panelTab === "design") panelTab = "theme" } else if (!keepTab) panelTab = "design"; Qt.callLater(flBar.settle); tryTag = ""; tryProps = null; openRole = ""; themeRole = ""; openPart = ""; ptsOnScreen = false; tiltOnScreen = false; partsOnScreen = false; pathOnScreen = false; pathSel = -1; partSel = ""; Music.pretendNone = false; Trip.showEmpty = false }
    function clearTry() { tryTag = ""; tryProps = null }
    function put(p) {                            // change the item on the canvas
        if (itemId === "") return
        Layouts.setSnap(false)
        var tw = p.cluster ? shapeTwin() : null, mark = tw ? Studio.undoMark() : -1
        Layouts.updateWidget(itemId, p)
        if (tw) { Layouts.updateWidget(tw.id, { cluster: twinWith(tw, p.cluster) }); if (mark >= 0) Studio.undoJoin(mark) }
        Layouts.setSnap(true)
    }
    // ---- a gauge's own shape (Style tab > Gauge shape, PathShape.js) ----
    readonly property bool isPath: gauge && M.isPath(item)
    readonly property var gpNow: pathDrag ? pathDrag : PS.has(cl().gp) ? cl().gp : PS.starts[0].gp
    property bool pathOnScreen: false           // the points are on the canvas (PathLayer draws them there)
    property var pathDraft: null                // drawing a new line: the points so far
    property int pathSel: -1                    // the point that is picked, here and on the canvas
    property var pathDrag: null                 // the shape while a point is being dragged
    onPathOnScreenChanged: { if (pathOnScreen) { ptsOnScreen = false; tiltOnScreen = false; partsOnScreen = false } else { pathDraft = null; pathDrag = null; pathSel = -1 } }
    onIsPathChanged: if (!isPath) pathOnScreen = false
    function pathMove(gp) { pathDrag = gp; if (!pathPush.running) pathPush.start() }
    Timer { id: pathPush; interval: 40; onTriggered: if (ins.pathDrag) ins.tryProps = { cluster: M.with1(ins.item.cluster || ({}), "gp", ins.pathDrag) } }
    function pathPut(gp) { pathPush.stop(); clearTry(); pathDrag = null; put({ cluster: M.with1((item && item.cluster) || ({}), "gp", gp) }) }
    // today's dial, wing, arc, twin arcs, angled path or bar becomes a line of points that looks the same
    function shapeFrom() {
        if (!M.canShape(item)) return
        var lb = liveBox || [0, 0, 1, 1], r = PS.convert(item, item.w * stageRatio * 1000 * lb[2], item.h * 1000 * lb[3])
        if (!r) return
        var c = M.copy(item.cluster || ({})), was = { style: item.style || "dial", cluster: M.copy(item.cluster || ({})) }
        delete was.cluster.was; delete c.barup; delete c.art
        Object.keys(c).forEach(function (k) { if (k.indexOf("gp_") === 0) delete c[k] })
        for (var k in r.set) c[k] = r.set[k]
        c.dialv = "path"; c.gp = r.gp; c.was = was
        clearTry(); put({ style: "dial", cluster: c })
    }
    function shapeBack() { var w = cl().was; if (!w) return
                           var c = M.copy(w.cluster), now = cl()          // the colours and effects set since then stay
                           Object.keys(c).concat(Object.keys(now)).forEach(function (k) { if (k.indexOf("csw") === 0 || k.indexOf("rl_") === 0) { if (now[k] === undefined) delete c[k]; else c[k] = now[k] } })
                           pathOnScreen = false; clearTry(); put({ style: w.style, cluster: c }) }
    // a second gauge with this shape mirrored, for another reading; linked: a change to one shape changes the other
    function shapeCopy(axis, reading, linked) {
        if (!isPath) return ""
        var o = M.copy(item), mark = Studio.undoMark(), pr = gpNow.pair
        var gap = 0.02, x = axis === "x" ? (o.x + o.w * 1.5 + gap <= 1 || o.x + o.w / 2 < 0.5 ? Math.min(1 - o.w, 1 - o.x - o.w) : Math.max(0, 1 - o.x - o.w)) : o.x, y = axis === "y" ? Math.max(0, Math.min(1 - o.h, 1 - o.y - o.h)) : o.y
        if (axis === "x" && Math.abs(x - o.x) < o.w * 0.6) x = o.x + o.w / 2 < 0.5 ? Math.min(1 - o.w, o.x + o.w + gap) : Math.max(0, o.x - o.w - gap)
        if (axis === "y" && Math.abs(y - o.y) < o.h * 0.6) y = o.y + o.h / 2 < 0.5 ? Math.min(1 - o.h, o.y + o.h + gap) : Math.max(0, o.y - o.h - gap)
        o.type = reading; if (reading !== item.type) o.lim = ({})
        o.cluster = M.copy(item.cluster || ({})); delete o.cluster.was; delete o.cluster.gplink
        if (item.lim && item.lim.inv === true) o.lim = M.with1(o.lim, "inv", true)
        if (item.lim && item.lim.inv2 === true) o.lim = M.with1(o.lim, "inv2", true)
        o.cluster.gp = PS.mirrored(gpNow, axis); if (pr) o.cluster.gp.pair = pr
        if (o.cluster.gp_hub) o.cluster.gp_hub = axis === "y" ? [o.cluster.gp_hub[0], 1 - o.cluster.gp_hub[1]] : [1 - o.cluster.gp_hub[0], o.cluster.gp_hub[1]]
        if (reading !== "rpm") delete o.cluster.shift
        var fx = o.fx || ({}); if (fx.rot) o.fx = M.with1(fx, "rot", -Number(fx.rot))
        var qd = Tilt.quad(o)
        if (qd) o.fx = M.with1(o.fx, "quad", axis === "y" ? [qd[6], 1 - qd[7], qd[4], 1 - qd[5], qd[2], 1 - qd[3], qd[0], 1 - qd[1]] : [1 - qd[2], qd[3], 1 - qd[0], qd[1], 1 - qd[6], qd[7], 1 - qd[4], qd[5]])
        else if (fx.tiltlr || fx.tiltud) o.fx = M.with1(o.fx, axis === "y" ? "tiltud" : "tiltlr", -Number(fx[axis === "y" ? "tiltud" : "tiltlr"] || 0) || "")
        var mine = itemId, nid = placeCopy(o, x - o.x, y - o.y)
        if (nid !== "" && linked) {
            Layouts.updateWidget(nid, { cluster: M.with1(o.cluster, "gplink", { id: mine, axis: axis }) })
            Layouts.updateWidget(mine, { cluster: M.with1(item.cluster || ({}), "gplink", { id: nid, axis: axis }) })
        }
        Studio.undoJoin(mark)
        return nid
    }
    function shapeTwin() {                       // the gauge this one is linked to, while both still say so
        var l = item && item.cluster ? item.cluster.gplink : null
        if (!l || !isPath) return null
        var o = Layouts.currentShapes().find(function (x) { return x.id === l.id }), m = o && o.cluster ? o.cluster.gplink : null
        return m && m.id === itemId && M.isPath(o) ? o : null
    }
    function twinWith(tw, c) {                   // the linked gauge's settings after a change here: its shape, line and scale follow
        var o = M.copy(tw.cluster), axis = o.gplink.axis
        if (!c.gplink || c.dialv !== "path") { delete o.gplink; return o }
        Object.keys(o).forEach(function (k) { if (k.indexOf("gp_") === 0) delete o[k] }); delete o.pathv
        for (var k in c) if (k.indexOf("gp_") === 0 || k === "pathv") o[k] = c[k]
        if (c.gp) { o.gp = PS.mirrored(c.gp, axis); if (c.gp.pair) o.gp.pair = c.gp.pair }
        if (c.gp_hub) o.gp_hub = axis === "y" ? [c.gp_hub[0], 1 - c.gp_hub[1]] : [1 - c.gp_hub[0], c.gp_hub[1]]
        return o
    }
    signal shapeMade(string id)
    function tryOrUse(tag, p) { clearTry(); put(p) }
    // ---- S3k: the layers inside a gauge (GaugeLayers.js). Bring forward / Send back move a part one step past the
    // next part that is switched on; pressing again keeps going.
    function layerActive() {
        if (!item || !gauge) return []
        var it = item
        return GL.active(cl(), it.type === "rpm", GL.parts.filter(function (p) {
            return p === "gauge" || p === "text" || M.relevant(it, p === "pattern" ? "bg" : p) }))
    }
    function layerMove(p, dir) {
        var c = GL.move(cl(), txt(), p, dir, layerActive())
        if (!c) return
        clearTry()
        var t = M.copy(txt()); delete t.layer
        put({ cluster: c, txt: t })
    }
    function layerNote(p) { var a = layerActive(), pl = GL.place(cl(), txt(), p, a)
                            return pl.at <= 0 ? "" : (pl.at === pl.of ? "On top" : (pl.at === 1 ? "At the back" : "Layer " + pl.at + " of " + pl.of)) }
    // the same for the layers of the item's card (CardLayers.js)
    function cardLayerActive() { return item && item.bare !== true ? CL.active(fxOf(item), type === "shape") : [] }
    function cardLayerMove(p, dir) { var o = CL.move(fxOf(item), p, dir, cardLayerActive()); if (o === null) return; clearTry(); setFx("corder", o.length ? o : "") }
    function cardLayerNote(p) { var a = cardLayerActive(), i = a.indexOf(p); return i < 0 ? "" : i === a.length - 1 ? "On top" : i === 1 ? "At the back" : "Layer " + (i + 1) + " of " + a.length }
    // the item as the preview shows it (with an option being previewed on top)
    readonly property var shownItem: {
        if (!item) return null
        var o = M.copy(item)
        if (tryProps) for (var k in tryProps) o[k] = tryProps[k]
        return o
    }
    // S3g: artId lets the preview show the item's own pictures
    // with the car still a gauge would sit at its bottom end, where glow, finish, peak and the rest have nothing lit to change
    // Near the red line open: the preview runs up to the red line and back, so what it does there can be seen
    property real nearRun: 0.62
    SequentialAnimation on nearRun {
        running: ins.showPart_ && limitPanel.open && limitPanel.any; loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 700 }
        NumberAnimation { to: 0.5; duration: 1300; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 500 }
    }
    // a picture being pointed at (UiTiles): { n: its name, cfg }: the big preview shows it until the mouse moves on
    property var peek: null
    onPreviewKeyChanged: peek = null
    readonly property string previewKey: itemId + curTab
    readonly property var bigCfg: {
        if (!peek || !shownItem || peek.cfg.type !== shownItem.type) return previewCfg
        var c = {}, p = peek.cfg, b = baseCfg; for (var k in previewCfg) c[k] = previewCfg[k]
        function same(x, y) { return JSON.stringify(x || ({})) === JSON.stringify(y || ({})) }
        c.style = p.style; c.cluster = p.cluster || ({}); c.bare = p.bare; c.shape = p.shape || ""; if (p.align !== undefined) c.align = p.align
        if (!same(p.txt, b.txt) && !same(p.txt, {})) c.txt = p.txt
        if (!same(p.fx, b.fx) && p.fx) { var f0 = previewCfg.fx || ({}); c.fx = Object.assign(M.with1(p.fx, "rot", ""), f0.quad ? { quad: f0.quad } : {}, f0.tiltlr ? { tiltlr: f0.tiltlr } : {}, f0.tiltud ? { tiltud: f0.tiltud } : {}) }
        if (p.lim && !same(p.lim, b.lim)) c.lim = p.lim
        if (p.cardloop) c.cardloop = true
        if (p.loopdemo) c.loopdemo = true
        return c
    }
    // how the item looks with one setting changed, for the options shown as pictures (UiChoice / UiDropdown cfgFor)
    function clPic(key, std, more) { return function (k) { var c = M.with1(bcl(), key, k === std ? "" : k); for (var m in (more || {})) c[m] = more[m]; return { cfg: cfgWith({ cluster: c }) } } }
    function kitPic(key) { return function (k) { var m = M.copy(bcl()), q = Kit.pre(type) + key; if (k === Kit.standard(type, m, key)) delete m[q]; else m[q] = k; return { cfg: cfgWith({ cluster: m }) } } }
    function sidePic(k) { return { pic: k === "" ? "best" : k } }
    readonly property bool showPart_: gauge && !testOn && (curTab === "style" || curTab === "colours") && Vehicle.rpm < 1 && Vehicle.speedMph < 1
    readonly property var previewCfg: shownItem ? ({ id: "inspector_preview", artId: ins.itemId, type: shownItem.type, style: shownItem.style || "", region: "free",
        bare: shownItem.bare === true, shape: shownItem.shape || "", shapeadj: shownItem.shapeadj || ({}), clip: shownItem.clip === true,
        fade: shownItem.fade || 0, align: shownItem.align || "", tfit: shownItem.tfit !== false, wrap: shownItem.wrap === true,
        palette: shownItem.palette || "", cols: shownItem.cols || ({}), lim: shownItem.lim || ({}), cluster: shownItem.cluster || ({}),
        txt: shownItem.txt || ({}), fx: M.with1(shownItem.fx || ({}), "rot", ""),
        testv: !gauge ? "" : testOn ? testV : showPart_ ? testRange()[0] + (testRange()[1] - testRange()[0]) * (limitPanel.open && limitPanel.any ? nearRun : 0.62) : "", testlit: shownItem.type === "lamps" && (!testOn || testLit),
        ztest: testOn && shownItem.type === "zcar" ? ({ speed: testSpeed, steer: testSteer, brake: testBrake }) : null,
        visView: shownItem.type === "visual" ? ins.saveVisView : undefined,          // S3v: dragging the preview sets the view
        demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }) : ({})
    function saveVisView(yaw, pitch, zoom) {
        var m = M.copy(cl())
        m.vz_yaw = Math.round(((yaw + 540) % 360 - 180) * 10) / 10
        m.vz_pitch = Math.round(pitch * 10) / 10
        m.vz_zoom = Math.round(zoom * 100) / 100
        put({ cluster: m })
    }
    readonly property real itemAspect: item ? Math.max(0.3, Math.min(6, item.w * screenAspect / Math.max(0.01, item.h))) : 1

    // ---- save the selected items as a widget (Parts > Widgets)
    property int selCount: 1
    property bool naming: false
    signal saveWidget(string name)
    signal editModel(string kind, string id)      // the Model editor, with this model open
    function saveNow() { var n = nameF.text.trim(); if (n === "") return; saveWidget(n); naming = false; nameF.text = "" }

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
    readonly property bool cardOn: item !== null && item.bare !== true     // S3g: the item has a card behind it
    // S3g: one of the card's own settings, written the way the Style tab writes a design part: the hint line,
    // an on/off switch for an effect (its styles show once it is on), then every style as a picture tile
    component CardPart: Column {
        id: cp
        property string key: ""
        property var opts: []
        property bool moves: false             // plays on a loop in its tiles while the section is open
        property bool open: false
        property string tip: ""
        width: parent ? parent.width : 300
        spacing: S.sp2
        readonly property string cur: "" + (ins.fxOf(ins.item)[key] || "")
        function fxFor(k) { return M.with1(ins.fxOf(ins.item), key, k) }
        UiTiles {
            tip: cp.tip; columns: cp.opts.length > 4 ? 3 : 2
            options: !(cp.open && ins.curTab === "shape") ? [] : cp.opts.map(function (o) {
                return { k: o.k, n: o.n, h: "Standard", cfg: ins.cfgWith({ fx: cp.fxFor(o.k) }, cp.moves ? { cardloop: true } : {}) } })
            current: cp.cur
            trying: { var t = ins.tryTag; return t.indexOf("card:" + cp.key + "|") === 0 ? t.split("|")[1] : "" }
            onPicked: (k) => { if (k === current) return; ins.tryOrUse("card:" + cp.key + "|" + k, { fx: cp.fxFor(k) }) }
        }
        readonly property string lay: ({ cpat: "pat", ctex: "tex", cfin: "fin", cvig: "vig", cglass: "glass", cglow: "glow", cshim: "shim" })[key] || ""
        LayerSteps { visible: cp.lay !== "" && cp.cur !== ""; insp: ins; card: true; part: cp.lay }
    }
    // S3g: a slider for one of the card's own settings: previews while dragging, saves on letting go
    // S3v: one part's colours in the Colours tab: a row each (swatch, name, code); click a row to open its picker
    component InkButton: UiButton {          // beside an effect without a layer of its own: straight to its colour
        property string role: ""
        visible: ins.allRoles.some(function (r) { return r.k === role })
        label: "Colour"; dot: visible ? "" + ins.roleColour(role) : ""; tip: H.tip("fxcolours"); onClicked: ins.showRole(role)
    }
    component RoleRows: Column {
        id: rrs
        property string group: ""
        width: parent ? parent.width : 280
        spacing: S.sp1
        Repeater {
            model: ins.rolesIn(rrs.group)
            Column {
                id: rr
                required property var modelData
                width: rrs.width; spacing: S.sp2
                Rectangle {
                    width: parent.width; height: 30; radius: S.radius; color: rm.containsMouse || ins.openRole === rr.modelData.k ? S.hover : "transparent"
                    Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 4
                                color: ins.roleColour(rr.modelData.k); border.color: S.line }
                    Text { x: 34; anchors.verticalCenter: parent.verticalCenter; text: rr.modelData.n; color: S.text; font.pixelSize: S.fs
                           width: parent.width - 120; elide: Text.ElideRight }
                    Text { anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
                           text: "" + ins.roleColour(rr.modelData.k); color: S.faint; font.pixelSize: S.fsSmall; font.family: "monospace" }
                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.openRole = ins.openRole === rr.modelData.k ? "" : rr.modelData.k }
                    UiKey { name: rr.modelData.n || rr.modelData.k; onPress: ins.openRole = ins.openRole === rr.modelData.k ? "" : rr.modelData.k }
                }
                ColourPicker {
                    visible: ins.openRole === rr.modelData.k
                    value: ins.roleColour(rr.modelData.k)
                    onChanging: (c) => ins.tryProps = ins.rolesWith(rr.modelData.k, c)
                    onPicked: (c) => { ins.tryProps = null; ins.setRole(rr.modelData.k, c) }
                }
                UiButton { tip: H.tip("tab_colours"); visible: ins.openRole === rr.modelData.k && ins.ownColours; label: M.followsOn(rr.modelData.k, ins.type) ? "Use the usual colour" : "Use the theme's colour"
                           onClicked: M.followsOn(rr.modelData.k, ins.type) ? ins.put({ cols: M.with1(ins.item.cols || ({}), rr.modelData.k, "") }) : ins.setRole(rr.modelData.k, ins.themeColour(rr.modelData.k)) }
            }
        }
    }
    // the Volume widget's number settings (VolDefaults.js)
    component VolSlider: VisSlider {
        panel: ins; width: parent.width; pre: "vl_"
        getv: function (c, k) { return VL.get(c, k) }
        stdv: function (c, k) { return VL.standard(c, k) }
    }
    component PlSlider: VisSlider {
        panel: ins; width: parent.width; pre: "pl_"
        getv: function (c, k) { return PL.get(c, k) }
        stdv: function (c, k) { return PL.standard(c, k) }
    }
    component KitSlider: VisSlider {
        panel: ins; width: parent ? parent.width : 280; pre: Kit.has(ins.type) ? Kit.pre(ins.type) : ""
        getv: function (c, k) { return Kit.get(ins.type, c, k) }
        stdv: function (c, k) { return Kit.standard(ins.type, c, k) }
    }
    // one side of the selected part's box, in percent of the item
    component PartSlider: UiSlider {
        property int side: 0                     // 0 x, 1 y, 2 width, 3 height; 4: the size of a gauge's piece
        readonly property var r: ins.partSel !== "" ? ins.partRect(ins.partSel) : [0, 0, 1, 1]
        readonly property real own: side === 4 && ins.pieceKeys[ins.partSel] ? Number(ins.txt()[ins.pieceKeys[ins.partSel][2]] || 1) : 1
        readonly property real now: side === 4 ? own : ins.textParts ? r[side] + r[side + 2] / 2 : r[side]        // a gauge's piece: its middle
        readonly property real lo: side === 4 ? 0.3 : side < 2 ? 0 : 0.02
        readonly property real hi: side === 4 ? 3 : side < 2 && !ins.textParts ? Math.max(0.01, 1 - r[side + 2]) : 1
        from: lo * 100; to: hi * 100; stepBy: side === 4 ? 1 : 0.5; tip: H.tip("parts_move")
        value: (now - lo) / (hi - lo); valueText: (now * 100).toFixed(side === 4 ? 0 : 1) + " %"
        function with_(x) {
            var a = r.slice(), v = Math.round((lo + x * (hi - lo)) * 1000) / 1000
            if (side === 4) { var k = v / own; a[0] -= a[2] * (k - 1) / 2; a[1] -= a[3] * (k - 1) / 2; a[2] *= k; a[3] *= k }
            else a[side] = ins.textParts ? v - a[side + 2] / 2 : v
            return a
        }
        onMoved: (x) => ins.tryProps = ins.partProps(ins.partSel, with_(x))
        onReleased: (x) => ins.partPut(ins.partSel, with_(x))
    }
    // a slider for one of the item's own numbers (cluster), like FxSlider for the card's
    component NumSlider: UiSlider {
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real d: 0
        property int dec: 2
        property real mul: 100
        property string suffix: " %"
        from: lo * mul; to: hi * mul; stepBy: Math.max(mul === 1 && dec > 0 ? 0.5 : 1, mul / Math.pow(10, dec)); std: d * mul; width: parent ? parent.width : 280
        readonly property real cur: { var v = ins.cl()[key]; return v !== undefined && v !== null && v !== "" ? Number(v) : d }
        function at(x) { var p = Math.pow(10, dec); return Math.round((lo + x * (hi - lo)) * p) / p }
        value: (cur - lo) / (hi - lo); valueText: (mul === 1 && dec > 0 ? (cur * mul).toFixed(1) : Math.round(cur * mul)) + suffix
        onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), key, at(x)) }
        onReleased: (x) => { ins.tryProps = null; var v = at(x); ins.setCl(key, Math.abs(v - d) < 0.0001 ? "" : v) }
    }
    component FxSlider: UiSlider {
        from: lo * mul; to: hi * mul; stepBy: Math.max(1, mul / Math.pow(10, dec)); std: d * mul
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real d: 0
        property int dec: 2
        property real mul: 100                // shown as a percentage unless told otherwise
        property string suffix: " %"
        readonly property real cur: { var v = ins.fxOf(ins.item)[key]; return v !== undefined && v !== null && v !== "" ? Number(v) : d }
        function at(x) { var p = Math.pow(10, dec); return Math.round((lo + x * (hi - lo)) * p) / p }
        value: (cur - lo) / (hi - lo); valueText: Math.round(cur * mul) + suffix
        onMoved: (x) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), key, at(x)) }
        onReleased: (x) => { ins.tryProps = null; var v = at(x); ins.setFx(key, Math.abs(v - d) < 0.0001 ? "" : v) }
    }
    function setFx(k, v) {
        var f = M.with1(fxOf(item), k, v), p = { fx: f }
        if (v && (k === "card" || k === "grad") && f.mat) { f = M.copy(f); delete f.mat; p.fx = f }       // a flat effect or a gradient takes the material's place
        put(p)
    }
    // ---- your own materials, scenes, cogs, lettering and icons (their folders), beside the built-in ones
    function ownOf(kind) { return (Studio.assets[kind] || []).filter(function (a) { return (a.problem || "") === "" }) }
    // a material of yours as settings. used: what Studio.useMade gave back; without it, for a picture tile (its picture straight from the folder)
    function matOfRec(r, used) {
        var d = r.data || {}, p = { mat: r.pic ? "own" : Mat.get(d.made_of || "") ? d.made_of : "paint", mat_name: r.name }
        ;[["mat_g", "pattern_size"], ["mat_b", "pattern_depth"], ["mat_s", "shine"], ["mat_edge", "rounded_edge"]].forEach(function (k) { p[k[0]] = isFinite(Number(d[k[1]])) && d[k[1]] !== "" && d[k[1]] !== undefined ? Number(d[k[1]]) : "" })
        p.mat_col = /^#[0-9A-Fa-f]{6}$/.test(d.colour || "") ? d.colour : ""
        p.mat_pic = used ? used.pic || "" : ""; if (!used && r.pic) p.mat_url = r.url
        return p
    }
    readonly property var noFace: Object.assign({ rim: "", rim_w: "", rim_m: "", fix: "" }, noMat)
    readonly property var noMat: ({ mat: "", mat_name: "", mat_g: "", mat_b: "", mat_s: "", mat_edge: "", mat_col: "", mat_pic: "" })
    // the material tiles: cfgOf(patch) makes one tile's item; none: what "no material" is called ("" = None)
    function matTiles(cfgOf, none) {
        var l = [{ k: "", n: none || "None", cfg: cfgOf(noMat) }]
        // yours come first
        ownOf("materials").forEach(function (r) { l.push({ k: "own:" + r.name, n: r.name, cfg: cfgOf(matOfRec(r)) }) })
        Mat.built().forEach(function (m) { l.push({ k: m.k, n: m.n, cfg: cfgOf(M.withAll(noMat, { mat: m.k })) }) })
        return l
    }
    function matPick(k) {                        // the settings for a tile that was clicked; null when it could not be used
        if (k.indexOf("own:") !== 0) { var n = M.copy(noMat); n.mat = k; return n }       // "" too: None has to say so
        var r = ownOf("materials").filter(function (a) { return "own:" + a.name === k })[0]; if (!r) return null
        var u = Studio.useMade("materials", r.file); return u.name === undefined ? null : matOfRec(r, u)
    }
    // ---- what the pieces inside the item are made of (cluster.mo, Made.js)
    property string madePiece: ""
    readonly property var madePieces: item ? M.pieces(item) : []
    readonly property string madeNow: madePieces.indexOf(madePiece) >= 0 ? madePiece : madePieces[0] || ""
    function moOf(c, k) { return (c && c.mo && c.mo[k]) || ({}) }
    function moWith(c, k, patch) {
        var o = M.withAll(moOf(c, k), patch), mo = M.copy((c && c.mo) || ({}))
        if (!o.mat && !o.rim) delete mo[k]; else mo[k] = o
        return M.with1(c, "mo", Object.keys(mo).length ? mo : "")
    }
    property var faceFrom: null
    function setMo(k, patch) {
        clearTry()
        if (k === "dface" && patch.mat) {                    // a face has a pattern or a material; the material goes behind the drawing
            var fc = M.copy((item && item.cluster) || ({})); delete fc.bg; if (fc.order) fc.order = ["pattern"].concat(fc.order.filter(function (p) { return p !== "pattern" }))
            faceFrom = fc
        } else faceFrom = null
        if (Made.hollow.indexOf(k) >= 0) { patch = M.copy(patch); if (patch.mat) patch.rim = ""; else if (patch.rim) for (var x in noMat) patch[x] = "" }      // a frame is either a ring of a material or a rim
        var p = { cluster: moWith(faceFrom || (item && item.cluster) || ({}), k, patch) }
        if (patch.mat !== undefined && ownColours) {        // it brings its own colour
            var c = M.copy(item.cols || ({})); delete c["mo_" + k]
            if (patch.mat !== "" && (Made.keeps.indexOf(k) < 0 || Made.isInk(type, k))) c["mo_" + k] = patch.mat_col || (Mat.get(patch.mat) || { col: "#FFFFFF" }).col
            p.cols = c
        }
        if (patch.rim_m !== undefined && ownColours) { var rc = M.copy(p.cols || item.cols || ({})); delete rc["mor_" + k]; if (patch.rim_m.mat) rc["mor_" + k] = Mat.rimCol(patch); p.cols = rc }
        if (ownColours && patch.rim !== undefined && Made.hollow.indexOf(k) >= 0) {        // a ring's one material goes between flat and a rim shape: its colour goes with it
            var was = item.cols || ({}), from = patch.rim_m && patch.rim_m.mat ? "mo_" : patch.mat ? "mor_" : ""
            if (from !== "" && was[from + k] !== undefined && p.cols) { p.cols[(from === "mo_" ? "mor_" : "mo_") + k] = was[from + k]; delete p.cols[from + k] }
        }
        put(p)
    }
    // the card made of a material: it takes the place of the flat effects, and brings its own colour
    function matWith(k) {
        var m = matPick(k); if (!m) return null
        var e = fxOf(item).mat_edge, f = M.withAll(fxOf(item), m); if (m.mat_edge === "" && e !== undefined && m.mat !== "") f.mat_edge = e       // the edge stays as it was set
        if (k !== "") { delete f.card; delete f.grad }
        var p = { fx: f }; if (k !== "" && ownColours) p.cols = M.with1((item && item.cols) || ({}), "card", m.mat_col || Mat.get(m.mat).col)
        return p
    }
    // ---- picture tiles: built from the item's LOOK only (not its place, a preview or a test value), so they are
    // made again only when the look really changes - never on a drag step or a tester tick
    readonly property string lookKey: item ? JSON.stringify([item.id, item.type, item.style || "", item.cluster || ({}), item.txt || ({}),
        item.lim || ({}), item.cols || ({}), item.palette || "", item.shape || "", item.shapeadj || ({}), item.bare === true,
        item.clip === true, item.fade || 0, M.matFx(item.fx), (item.fx || {}).card || "", (item.fx || {}).edge || ({}), item.align || ""]) : ""
    property var baseCfg: ({})
    onLookKeyChanged: {
        if (!item) { baseCfg = ({}); return }
        var o = item
        // S3g: artId lets the tiles show this item's own pictures
        var bc = { id: "tile", artId: ins.itemId, type: o.type, style: o.style || "", region: "free", bare: o.bare === true, shape: o.shape || "",
                    shapeadj: o.shapeadj || ({}), clip: o.clip === true, fade: o.fade || 0, align: o.align || "", tfit: o.tfit !== false,
                    wrap: o.wrap === true, palette: o.palette || "", cols: o.cols || ({}), lim: o.lim || ({}), cluster: o.cluster || ({}),
                    txt: o.txt || ({}), fx: (function () { var m = M.matFx(o.fx); m.card = (o.fx || {}).card || ""; m.edge = (o.fx || {}).edge || ({}); return m })(),
                    testlit: o.type === "lamps", demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }
        // tiles hold still (a fixed value, the Z4 parked) so a page of them stays quick
        if (M.isGauge(o.type)) bc.testv = M.limVal(o, "min", ins.limUnit) + (M.limVal(o, "max", ins.limUnit) - M.limVal(o, "min", ins.limUnit)) * 0.62
        if (o.type === "zcar") bc.still = true
        baseCfg = bc
    }
    function bcl() { return baseCfg.cluster || ({}) }
    function cfgWith(patch, extra) {           // a tile: the item's look with one choice on top
        var c = M.copy(baseCfg)
        for (var k in patch) c[k] = patch[k]
        // the picture shows the choice, square on: a leaning or matched item's options were drawn leaning too, hard to compare
        if (c.fx && (c.fx.quad || c.fx.tiltlr || c.fx.tiltud || c.fx.rot)) { c.fx = M.copy(c.fx); delete c.fx.quad; delete c.fx.tiltlr; delete c.fx.tiltud; delete c.fx.rot }
        for (var e in (extra || {})) c[e] = extra[e]
        // a 3D scene is drawn once, in the preview; the tiles show a photo of it. Opening Shape used to build the whole road, car and
        // props eighteen times over, and the Studio stood still for as long as that took
        if (c.type === "zcar" && c.menuPic !== true) c.still = modelStill
        return c
    }
    property string modelStill: ""
    property var stillGrab: null                      // holds the photo: it goes when this does
    readonly property string stillKey: type === "zcar" ? itemId + JSON.stringify(bcl()) : ""
    onStillKeyChanged: { if (stillKey === "") { modelStill = ""; stillGrab = null } else stillTimer.restart() }
    Timer {
        id: stillTimer
        interval: 700
        property int tries: 0
        function sceneIn(o) { if (!o) return null; if (o.driverUnits !== undefined && o.fixedView !== undefined) return o; var c = o.children || []; for (var i = 0; i < c.length; ++i) { var f = sceneIn(c[i]); if (f) return f } return null }
        onTriggered: {
            if (ins.type !== "zcar") return
            var z = sceneIn(bigShow), key = ins.stillKey
            if (!z || z.width < 8 || z.height < 8 || !z.visible || !z.grabToImage(function (r) { if (ins.stillKey !== key) return; ins.stillGrab = r; ins.modelStill = "" + r.url }, Qt.size(200, Math.round(200 * z.height / z.width))))
                if (++tries < 12) restart(); else tries = 0
        }
    }

    // the look as shown (with a slider being dragged on top), so values beside sliders follow the drag
    function cl() { return (shownItem && shownItem.cluster) ? shownItem.cluster : ({}) }
    function txt() { return (shownItem && shownItem.txt) ? shownItem.txt : ({}) }
    // writes always start from the saved look (a preview being shown is dropped first)
    function setCl(k, v) { clearTry(); put({ cluster: M.with1((item && item.cluster) || ({}), k, v) }) }
    // S3h: the model widget's scene (fdc2ui/ZcSlots.js): Model, Ground, Edging, Prop 1, Prop 2 and the effects
    function zcGet(k) { return Z.get(cl(), ({}), k) }
    function zcList(k) {
        var s = Z.slot(k), n = s ? s.list : ""
        if (n === "CarModels") return typeof CarModels !== "undefined" ? CarModels : []
        if (n === "SceneGrounds") return typeof SceneGrounds !== "undefined" ? SceneGrounds : []
        if (n === "SceneEdgings") return typeof SceneEdgings !== "undefined" ? SceneEdgings : []
        if (n === "SceneFx") return typeof SceneFx !== "undefined" ? SceneFx : []
        return typeof SceneProps !== "undefined" ? SceneProps : []
    }
    function zcOptions(k) { return zcList(k).map(function (m) { return { k: m.id, n: m.name } }).concat([{ k: "@add", n: "Upload from your computer…" }]) }
    function zcSet(o) {                          // several settings in one change (one Undo step)
        clearTry()
        var c = M.copy((item && item.cluster) || ({}))
        for (var k in o) { if (o[k] === "" || o[k] === undefined) delete c["zc_" + k]; else c["zc_" + k] = o[k] }
        put({ cluster: c })
    }
    function zcSet1(k, v) { var o = {}; o[k] = v; zcSet(o) }
    function zcPick(k, id) {
        var s = Z.slot(k)
        if (id === "@add") id = Studio.addSceneModel(s.kind)
        if (id === "") return
        var o = {}; o[k] = id
        if (Z.oldWire(cl(), ({}))) {             // an older theme: keep its wireframe look when the model changes
            Z.slots.forEach(function (q) { o[q.k + "_look"] = zcGet(q.k + "_look") })
            o[k + "_look"] = zcGet(k + "_look")
        }
        if (Z.baseOf(k) !== "model" && Z.depthOf(k) === 1) o[k + "_on"] = true
        zcSet(o)
    }
    function setTxt(k, v) { clearTry(); put({ txt: M.with1((item && item.txt) || ({}), k, v) }) }
    function r5(v) { return Math.round(v * 100000) / 100000 }


    // ---- own colours ----
    property string openRole: ""
    // a scale with numbers whose marks or band are made of a material
    readonly property bool numsOnMat: { if (!gauge || !item) return false
        var c = M.gaugeComp(item), k = c === "dial" ? "scale" : ["wing", "step", "path", "bar"].indexOf(c) >= 0 || c.indexOf("bar") === 0 ? "strip" : ""
        if (k === "" || !moOf(cl(), k).mat) return false
        var sc = M.partValue(item, "scale")
        return c === "dial" ? ["numbers", "wedge", "fine", "baton"].indexOf(sc) >= 0 : k === "strip" && (item.style === "bar" || item.style === "vbar" || item.style === "segments") ? M.partValue(item, "barmarks") === "numbers" : true }
    readonly property var stepPresetCols: ({ step_bmw: ["#2F7BFF", "#FF2A2A"], step_ice: ["#D6F6FF", "#3AA4FF"],
                                             step_fire: ["#FFC000", "#FF2400"], step_neon: ["#00F0FF", "#B04DFF"] })
    function themeColour(k) {
        if (k === "artFrom" || k === "artTo") { var sp = stepPresetCols[cl().art || ""]; return sp ? sp[k === "artFrom" ? 0 : 1] : (k === "artFrom" ? Theme.needle : Theme.redZone) }
        if (k === "pattern") return Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)
        if (k === "artNums") return M.artNumDefault(cl())
        if (k === "glow") return type === "label" ? Theme.accent : gauge ? Theme.needle : roleColour(Kit.styled(type, cl()) && type !== "music" ? "dialText" : "accent")
        if (k === "patSky" || k === "cPatSky") return Theme.secondary
        if (k === "patSun" || k === "cPatSun") return "#FFC74D"
        if (k === "cPat") return Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)
        if (k === "cGlow") return Theme.accent
        if (k === "cTex" || k === "cVig" || k === "gTex") return "#000000"
        if (["cFin", "cGlass", "cShim", "gGlass", "gShim", "btGlass"].indexOf(k) >= 0) return "#FFFFFF"
        if (k === "gTrail") return roleColour("needle")
        if (k === "gPeak") return roleColour("redZone")
        if (k === "gBezel") return (cl().depth || "flat") !== "flat" ? "#FFFFFF" : roleColour("track")
        if (k === "lnGlow") { var lc = "" + (cl().col || ""); return lc.charAt(0) === "#" ? lc : Theme[lc || "accent"] !== undefined ? Theme[lc || "accent"] : Theme.accent }
        if (k === "rlGlow") return roleColour("redZone")
        if (k === "shLow") return "#33DD66"
        if (k === "shMid") return "#FFB020"
        if (k === "shHigh") return "#FF3030"
        if (k === "shFlash") return Theme.redZone
        if (k === "trayBg" && type !== "controls") return Theme.card
        if (k === "trayBg") return Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.94)     // S3v: the apps tray's background
        if (k === "visLow") return "#00E5FF"                   // S3v: the visualiser's standard neon run
        if (k === "visMid") return "#7C4DFF"
        if (k === "visHigh") return "#FF2D95"
        if (k === "visFloor") return "#4800E5FF"
        if (k === "visFill") return "#E6000000"
        if (k.indexOf("mo") === 0 && k.indexOf("_") > 0) {
            var pk = k.slice(k.indexOf("_") + 1), mt = moOf(cl(), pk)
            if (k.indexOf("mor_") === 0) return Mat.rimCol(mt)
            if (k.indexOf("mof_") === 0) return "#B9BEC6"
            if (mt.mat_col) return mt.mat_col
            if (Made.keeps.indexOf(pk) < 0 || Made.isInk(type, pk)) return Mat.get(mt.mat || "") ? Mat.get(mt.mat).col : Theme.card
            return pk === "needle" ? roleColour("needle") : pk === "fill" ? roleColour("infill") : pk === "hands" ? roleColour("dialText") : pk === "line" ? Theme.accent : roleColour("text")
        }
        if (k === "card" && item && M.madeOf(item) && Mat.get(fxOf(item).mat || "")) return fxOf(item).mat_col || Mat.get(fxOf(item).mat).col      // a material's usual colour
        if (k === "matRim") return Mat.rimCol(fxOf(item))
        if (k === "matFix") return "#B9BEC6"
        if (k === "matThread") return Theme.accent
        if (k === "scSky") return Scenes.get(cl().sc || "city").a
        if (k === "scGlow") return Scenes.get(cl().sc || "city").b
        if (k === "scLight") return Scenes.get(cl().sc || "city").c
        if (k === "cogMetal") return cl().cg_col || Mat.get(cl().cg_mat || "spun").col
        if (k === "cogHub") return cl().cg_hub === "jewel" ? "#D3123A" : "#C9A25C"
        if (k === "mnBg") return Theme.panel
        if (k === "mnText") return Theme.text
        if (k === "mnDim") return Theme.dimText
        if (k === "mnAccent") return Theme.accent
        if (k === "mnBtn") return Theme.button
        if (k === "mnLine") return Theme.outline
        if (k === "text" && type === "label") return Theme.text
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
            for (var i = 0; i < rs.length; ++i) if (!M.followsOn(rs[i].k, type)) snap[rs[i].k] = "" + themeColour(rs[i].k)
            put({ palette: Config.theme, cols: snap })
        } else {
            put({ palette: "", cols: ({}) })
        }
        openRole = ""
    }
    function setRole(k, c) {
        // S3v: picking a colour while the item follows the theme gives it its own colours first (the rest from the
        // theme's, as on screen now), so nothing else changes
        if (!ownColours) { var snap = {}, rs = M.colourRoles(item, typeof CarModels !== "undefined" ? CarModels : [])
                           for (var i = 0; i < rs.length; ++i) if (!M.followsOn(rs[i].k, type)) snap[rs[i].k] = "" + themeColour(rs[i].k)
                           snap[k] = "" + c; put({ palette: Config.theme, cols: snap }); return }
        var m = M.copy((item && item.cols) || ({})); m[k] = "" + c; put({ cols: m })
    }
    function rolesWith(k, c) {                    // a colour being dragged (the preview), the same way
        var m = ownColours ? M.copy((item && item.cols) || ({})) : ({})
        if (!ownColours) { var rs = M.colourRoles(item, typeof CarModels !== "undefined" ? CarModels : [])
                           for (var i = 0; i < rs.length; ++i) if (!M.followsOn(rs[i].k, type)) m[rs[i].k] = "" + themeColour(rs[i].k) }
        m[k] = "" + c
        return { palette: ownColours ? item.palette : Config.theme, cols: m }
    }
    // S3v: the Colours tab's parts: the item's colours in one part ("card", "needle" ...; M.colourGroups)
    readonly property var allRoles: item ? M.colourRoles(item, typeof CarModels !== "undefined" ? CarModels : []) : []
    function rolesIn(g) { var t = type; return allRoles.filter(function (r) { return M.colourGroup(r.k, t) === g }) }
    // from an effect to its colour: the Colours tab with that colour open
    function inkFor(part, card) { var k = (card ? M.cardInk : M.gaugeInk)[part] || ""; return allRoles.some(function (r) { return r.k === k }) ? k : "" }
    function showRole(k) {
        var g = M.colourGroup(k, type), n = ""
        M.colourGroups.forEach(function (x) { if (x.g === g) n = x.n })
        tab = "colours"; openRole = k
        Qt.callLater(function () {
            for (var i = 0; i < col.children.length; ++i) { var c = col.children[i]
                if (c.title === undefined || c.shown !== true || c.note === undefined) continue
                if (c.title === n || (g === "fill" && c.title.indexOf("Fill") === 0)) { c.open = true; Qt.callLater(function () { fl.contentY = Math.max(0, Math.min(col.height - fl.height, c.y - S.sp2)) }); return } }
        })
    }
    function groupNote(g) { var n = rolesIn(g).length; return n === 0 ? "" : n + (n === 1 ? " colour" : " colours") }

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
    readonly property bool onTheme: panelTab === "theme"

    // S3b: the title, tools, preview, tester and tabs stay put at the top; only the settings under them scroll
    Column {
        id: pinned
        x: 0; y: 0; width: parent.width
        z: 2
        bottomPadding: 2
        // ================================================================ header + preview
        Item {                                   // the three tabs, and the arrow that folds the panel away (as on the left)
            width: parent.width; height: mainTabs.height
            UiTabs {
                id: mainTabs
                width: parent.width - 30
                tabs: [ { k: "theme", n: "Theme", tip: H.tip("tab_theme") }, { k: "design", n: "Design", tip: H.tip("tab_design") }, { k: "layers", n: "Layers", tip: H.tip("layers") } ]
                current: ins.panelTab
                onPicked: (k) => ins.panelTab = k
            }
            Rectangle {
                x: mainTabs.width; width: 30; height: mainTabs.height
                color: fm.containsMouse ? S.hover : S.panel
                Text { anchors.centerIn: parent; text: "\u00BB"; color: S.dim; font.pixelSize: S.fsLarge }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: S.line }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.collapse() }
                UiKey { name: "Fold the settings away"; onPress: ins.collapse() }
                UiTip { text: H.tip("panels"); hovered: fm.containsMouse }
            }
        }
        Item {                                   // Theme: what these settings change
            visible: ins.onTheme
            width: parent.width; height: Math.max(32, thCap.height + S.sp3)
            Text { id: thCap; x: 12; y: S.sp2; width: Math.min(implicitWidth, parent.width - 24 - 26); wrapMode: Text.WordWrap; color: ins.nightView ? S.warn : S.dim; font.pixelSize: S.fs
                   text: ins.nightView ? "Night colours: a colour you change here is the one used at night" : "These change the whole theme" }
            UiInfo { x: thCap.x + thCap.width + S.sp2; y: S.sp2; tip: H.tip("tab_theme") }
        }
        Column {                                 // Design with nothing selected
            visible: ins.panelTab === "design" && ins.item === null
            x: 12; width: parent.width - 24; spacing: S.sp3; topPadding: S.sp4
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.text; font.pixelSize: S.fs; font.bold: true; text: "Nothing is selected" }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs; text: "Click something on the screen, or pick it from Layers, and its settings show here." }
            Flow { width: parent.width; spacing: S.sp2
                   UiButton { label: "Add a part"; primary: true; tip: H.tip("parts"); onClicked: ins.partsAsked() }
                   UiButton { label: "Show the layers"; tip: H.tip("layers"); onClicked: ins.panelTab = "layers" } }
        }
        Item {                                   // Design: the item's name
            visible: ins.designing
            width: parent.width; height: visible ? 50 : 0
            Text { id: insTitle; x: 12; y: 8; width: Math.min(implicitWidth, parent.width - 118 - (srcTag.visible ? srcTag.width + 8 : 0)); elide: Text.ElideRight
                   text: ins.item ? M.itemName(ins.item) : ""; color: S.text; font.pixelSize: S.fsLarge; font.bold: true }
            Rectangle {                         // the arrow that hides or shows the buttons under the name
                x: parent.width - 72; y: 8; width: 28; height: 28; radius: S.radius
                color: fldM.containsMouse ? S.hover : "transparent"; border.color: fldM.containsMouse ? S.line : "transparent"
                Text { anchors.centerIn: parent; text: ins.toolsOpen ? "\u25B2" : "\u25BC"; color: S.dim; font.pixelSize: S.fsSmall }
                function flip() { ins.toolsOpen = !ins.toolsOpen; ins.naming = false }
                MouseArea { id: fldM; anchors.fill: parent; hoverEnabled: true; onClicked: parent.flip() }
                UiKey { name: ins.toolsOpen ? "Hide the buttons" : "Show the buttons"; onPress: parent.flip() }
                UiTip { text: H.tip("toolsfold"); hovered: fldM.containsMouse }
            }
            Rectangle {                         // X: close the item, back to the theme settings
                x: parent.width - 40; y: 8; width: 28; height: 28; radius: S.radius
                color: xm.containsMouse ? S.hover : "transparent"; border.color: xm.containsMouse ? S.line : "transparent"
                Text { anchors.centerIn: parent; text: "\u2715"; color: S.text; font.pixelSize: S.fs }
                MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: ins.closed() }
                UiKey { name: "Close"; onPress: ins.closed() }
                UiTip { text: H.tip("closeitem"); hovered: xm.containsMouse }
            }
            Rectangle {                         // S3n: which car data drives it: OBD, CAN BUS or OBD/CAN
                id: srcTag
                readonly property string t: ins.item ? M.sourceTag(ins.item) : ""
                visible: t !== ""
                x: insTitle.x + insTitle.width + 34; y: 10
                width: tagTxt.implicitWidth + 12; height: 18; radius: 9
                color: "transparent"
                border.width: 1
                border.color: t === "OBD" ? "#46C28A" : (t === "CAN BUS" ? "#4AA3FF" : "#B58CFF")
                Text { id: tagTxt; anchors.centerIn: parent; text: srcTag.t; font.pixelSize: S.fsSmall; font.bold: true; color: parent.border.color }
                MouseArea { id: tagMa; anchors.fill: parent; hoverEnabled: true }
                UiTip { text: ins.item ? M.sourceTip(ins.item) : ""; hovered: tagMa.containsMouse }
            }
            UiInfo { x: insTitle.x + insTitle.width + 8; y: 11; tip: H.tip("itemtools") + " Pick a tab below for the item's settings." }
            Text { x: 12; y: 28; width: parent.width - 24; elide: Text.ElideRight; color: S.faint; font.pixelSize: S.fsSmall
                   text: ins.item ? M.zoneOf(ins.item, ins.screenAspect) + ", layer " + (Layouts.currentShapes().filter(function (o) { return (o.z || 0) < (ins.item.z || 0) }).length + 1) : "" }
        }
        // item tools
        Flow {
            id: toolsFlow
            visible: ins.designing && ins.toolsOpen
            height: visible ? implicitHeight : 0
            x: 12; width: parent.width - 24; spacing: S.sp1; bottomPadding: S.sp2
            UiButton { enabled: M.flipWhat(ins.item, false) !== ""; icon: "\u21C4"; label: "Flip across"; active: ins.flipped(false); tip: ins.flipTip(false); onClicked: ins.flipItem(false) }
            UiButton { enabled: M.flipWhat(ins.item, true) !== ""; icon: "\u21C5"; label: "Flip over"; active: ins.flipped(true); tip: ins.flipTip(true); onClicked: ins.flipItem(true) }
            UiButton { label: "Duplicate"; visible: M.singleTypes.indexOf(ins.type) < 0; tip: H.tip("duplicate")
                       onClicked: { var nid = ins.duplicateItem(); if (nid !== "") ins.selectMade(nid) } }
            // S3k: Copy look works on every item and takes the whole look (type, design, card, text, colours) and its size;
            // Paste look gives the look only, Paste look and size the size too (the item keeps its middle where it is).
            // Gauges paste onto any gauge, other items onto the same kind of item.
            UiButton { label: "Copy look"; tip: H.tip("copylook")
                       onClicked: ins.lookClip = M.lookOf(ins.item) }
            UiButton { visible: ins.lookClip !== null; enabled: M.lookFits(ins.lookClip, ins.item); label: "Paste look"; tip: H.tip("copylook")
                       onClicked: { ins.put(M.lookPut(ins.lookClip, ins.item, false)); ins.bringFonts(ins.lookClip) } }
            UiButton { visible: ins.lookClip !== null; enabled: M.lookFits(ins.lookClip, ins.item); label: "Paste look and size"; tip: H.tip("copylook")
                       onClicked: { ins.put(M.lookPut(ins.lookClip, ins.item, true)); ins.bringFonts(ins.lookClip) } }
            UiButton { visible: ins.gauge; label: "To all gauges"; tip: H.tip("lookall")
                       onClicked: {
                           var all = Layouts.currentShapes(), lk = { cluster: ins.item.cluster || ({}), txt: ins.item.txt || ({}), palette: ins.item.palette || "", cols: ins.item.cols || ({}) }
                           Layouts.beginBatch()
                           for (var i = 0; i < all.length; ++i) if (all[i].id !== ins.itemId && M.isGauge(all[i].type))
                               Layouts.updateWidget(all[i].id, Object.assign({}, lk, { cluster: M.with1(lk.cluster, "read", (all[i].cluster || ({})).read || "") }))
                           Layouts.endBatch()
                       } }
            UiButton { label: "Reset look"; tip: H.tip("resetitem")
                       onClicked: { var n = M.newItemProps({ type: ins.type, cluster: null })
                                    var keep = (ins.type === "lamps" || ins.type === "controls") ? ins.cl() : (ins.type === "custom" ? { wid: ins.cl().wid } : ({}))
                                    ins.put({ style: n.style, bare: n.bare, shape: n.shape, shapeadj: ({}), clip: n.clip, fade: n.fade, palette: "", cols: ({}), lim: n.lim || ({}), txt: ({}), cluster: keep }) } }
            UiButton { label: "Save as widget"; active: ins.naming; tip: H.tip("mywidgets"); onClicked: { ins.naming = !ins.naming; if (ins.naming) nameF.inputItem.forceActiveFocus() } }
            UiButton { label: "Remove"; danger: true; tip: H.tip("remove")
                       onClicked: ins.removeItem() }
        }
        Row {                                    // Save as widget: its name
            id: nameRow
            height: visible ? implicitHeight : 0
            visible: ins.designing && ins.naming
            x: 12; width: parent.width - 24; spacing: S.sp2; bottomPadding: S.sp3
            UiField { id: nameF; width: parent.width - saveB.width - S.sp2; tip: H.tip("mywidgets")
                      placeholder: ins.selCount > 1 ? "Name these " + ins.selCount + " items" : "Name this widget"; onDone: if (inputItem.activeFocus) ins.saveNow() }
            UiButton { id: saveB; label: "Save"; primary: true; enabled: nameF.text.trim() !== ""; tip: H.tip("mywidgets"); onClicked: ins.saveNow() }
        }
        Rectangle {
            visible: ins.designing
            x: 12; width: parent.width - 24; height: ins.previewNow; radius: S.radius
            color: Theme.bg; border.color: ins.tryTag !== "" ? S.warn : (ins.testOn ? S.accent : S.line); border.width: ins.testOn ? 2 : 1; clip: true
            WidgetHost {
                id: bigShow
                anchors.centerIn: parent
                width: Math.min(parent.width - 16, (parent.height - 16) * ins.itemAspect)
                height: width / ins.itemAspect
                cfg: ins.bigCfg
                enabled: ins.type === "visual"           // S3v: drag the visualiser's preview to look round it
            }
        }
        // ---- S3: tester for the preview above ----
        Column {
            id: testCol
            height: visible ? implicitHeight : 0
            visible: ins.designing && (ins.gauge || ins.type === "lamps" || ins.type === "zcar")
            x: 12; width: parent.width - 24; spacing: S.sp2; topPadding: S.sp2
            Row {
                spacing: S.sp2
                UiButton { label: ins.testOn ? "Testing: preview only" : "Test it here"; active: ins.testOn; tip: H.tip("tester")
                           onClicked: { ins.testOn = !ins.testOn; if (ins.testOn && ins.gauge) ins.testV = ins.testRange()[0] + (ins.testRange()[1] - ins.testRange()[0]) * 0.6 } }
                UiInfo { anchors.verticalCenter: parent.verticalCenter; tip: H.tip("tester") }
                Text { visible: ins.showPart_ || ins.peek !== null; anchors.verticalCenter: parent.verticalCenter; width: ins.width - 24 - 150; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: ins.peek ? "Pointing at: " + ins.peek.n + ". Click to use it." : "Shown part-way up, so each setting can be seen" }
            }
            UiSlider { from: rg[0]; to: rg[1]; stepBy: rg[1] - rg[0] < 40 ? 0.1 : 1; tip: H.tip("tester");
                visible: ins.testOn && ins.gauge
                readonly property var rg: ins.testRange()
                label: "Value"; value: (ins.testV - rg[0]) / Math.max(0.001, rg[1] - rg[0])
                valueText: ins.testV.toFixed(ins.type === "volt" || ins.type === "boost" ? 1 : 0) + " " + M.limInfo(ins.type, ins.limUnit, ins.item).unit
                // S3g: the preview takes the value about 15 times a second while dragging (every mouse move made it lag)
                onMoved: (v) => { testThrottle.want = rg[0] + v * (rg[1] - rg[0]); if (!testThrottle.running) { ins.testV = testThrottle.want; testThrottle.start() } }
                onReleased: (v) => { testThrottle.stop(); ins.testV = rg[0] + v * (rg[1] - rg[0]) }
                Timer { id: testThrottle; interval: 66; property real want: 0; onTriggered: ins.testV = want }
            }
            Flow {
                visible: ins.testOn && ins.gauge
                width: parent.width; spacing: S.sp1
                UiButton { tip: H.tip("tester"); label: "Bottom"; onClicked: ins.testV = ins.testRange()[0] }
                UiButton { tip: H.tip("tester"); label: "Top"; onClicked: ins.testV = ins.testRange()[1] }
                UiButton { tip: H.tip("tester"); visible: ins.designing && M.limVal(ins.item, "red", ins.limUnit) >= 0; label: "Danger"
                           onClicked: ins.testV = Math.min(ins.testRange()[1], M.limVal(ins.item, "red", ins.limUnit) + (ins.testRange()[1] - ins.testRange()[0]) * 0.03) }
                UiButton { tip: H.tip("tester"); visible: ins.designing && M.limVal(ins.item, "low", ins.limUnit) >= 0; label: "Low warning"
                           onClicked: ins.testV = Math.max(ins.testRange()[0], M.limVal(ins.item, "low", ins.limUnit) - (ins.testRange()[1] - ins.testRange()[0]) * 0.03) }
                UiButton { tip: H.tip("tester"); visible: ins.designing && M.limVal(ins.item, "high", ins.limUnit) >= 0; label: "High warning"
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
            UiSlider { from: 0; to: 120; stepBy: 1; tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Road speed"; value: ins.testSpeed / 120; valueText: Math.round(ins.testSpeed) + " mph"
                       onMoved: (v) => ins.testSpeed = v * 120 }
            UiSlider { from: -360; to: 360; stepBy: 1; std: 0; tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Steering"; value: (ins.testSteer + 360) / 720; valueText: Math.round(ins.testSteer) + "°"
                       onMoved: (v) => ins.testSteer = v * 720 - 360 }
            UiSwitch { tip: H.tip("tester"); visible: ins.testOn && ins.type === "zcar"; label: "Brake"; checked: ins.testBrake; onToggled: (on) => ins.testBrake = on }
        }
        Item {                                   // the edge between the preview and the settings: drag it to share the room out
            id: prevSplit
            visible: ins.designing
            width: parent.width; height: 12
            Rectangle { anchors.centerIn: parent; width: psM.containsMouse || psM.pressed ? parent.width : 44; height: 3; radius: 1.5; color: psM.containsMouse || psM.pressed ? S.accent : S.line }
            MouseArea {
                id: psM
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.SizeVerCursor; preventStealing: true
                property real y0: 0
                property real h0: 0
                onPressed: (m) => { y0 = mapToItem(ins, 0, m.y).y; h0 = ins.previewNow }
                onPositionChanged: (m) => { if (pressed) ins.previewH = Math.max(90, Math.min(ins.previewMax, h0 + mapToItem(ins, 0, m.y).y - y0)) }
                onDoubleClicked: ins.previewH = 0
            }
            UiKey { name: "Preview size"; steps: true; onStep: (by, big) => ins.previewH = Math.max(90, Math.min(ins.previewMax, ins.previewNow - by * (big ? 60 : 12))); onEdge: (by) => ins.previewH = by < 0 ? 90 : ins.previewMax }
            UiTip { text: H.tip("previewsize"); hovered: psM.containsMouse && !psM.pressed }
        }
        UiTabs {
            visible: ins.designing
            tabs: ins.itemTabs; current: ins.curTab
            onPicked: (k) => { ins.tab = k; ins.openPart = ""; fl.contentY = 0 }
        }
        UiTabs {
            visible: ins.onTheme && Studio.hasDoc && ins.themeTabs.length > 1
            tabs: ins.themeTabs; current: ins.themeTab
            onPicked: (k) => { ins.themeTab = k; fl.contentY = 0 }
        }
    }
    Rectangle { visible: ins.designing || ins.onTheme; x: 0; y: pinned.height; width: parent.width; height: 1; color: S.line; z: 2 }

    Flickable {
        interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
        UiScrollBar { id: flBar; target: fl; natural: col.height + 24 }
        id: fl
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.top: pinned.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 0
            topPadding: S.sp2                  // clear of the line under the tabs


            // ================================================================ ITEM: position and size
            // S3e: one section (it used to be two: "Position and size" with the mm boxes, and "Move and size" with
            // the sliders - the same four values twice). Exact boxes first, then the sliders, rotation and nudges.
            UiSection {
                id: moveSec
                open: true; title: "Position and size"
                tip: H.tip("exactpos")
                shown: ins.isTab("layout")
                note: ins.item ? Math.round(ins.item.w * ins.stageMmW) + " x " + Math.round(ins.item.h * ins.stageMmH) + " mm" : ""
                // slider moves are gathered and sent about 12 times a second (each send redraws the whole screen)
                property var pending: null
                function geo(k, v) {
                    if (!ins.item) return
                    var base = pending !== null ? pending : { x: ins.item.x, y: ins.item.y, w: ins.item.w, h: ins.item.h }
                    var r = { x: base.x, y: base.y, w: base.w, h: base.h }
                    r[k] = ins.r5(v)
                    if (k === "w" && base.x >= 0 && base.x + base.w <= 1.001) r.x = Math.min(base.x, ins.r5(1 - r.w))       // growing: it stays on the screen
                    if (k === "h" && base.y >= 0 && base.y + base.h <= 1.001) r.y = Math.min(base.y, ins.r5(1 - r.h))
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
                UiSlider { from: 0; to: ins.item ? (1 - ins.item.w) * ins.stageMmW : 1; stepBy: 0.1; tip: H.tip("layout_sliders"); label: "Left / right"; value: ins.item ? ins.item.x / Math.max(0.001, 1 - ins.item.w) : 0
                           valueText: ins.item ? (ins.item.x * ins.stageMmW).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("x", v * (1 - ins.item.w)); onReleased: moveSec.flush() }
                UiSlider { from: 0; to: ins.item ? (1 - ins.item.h) * ins.stageMmH : 1; stepBy: 0.1; tip: H.tip("layout_sliders"); label: "Up / down"; value: ins.item ? ins.item.y / Math.max(0.001, 1 - ins.item.h) : 0
                           valueText: ins.item ? (ins.item.y * ins.stageMmH).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("y", v * (1 - ins.item.h)); onReleased: moveSec.flush() }
                UiSlider { from: 0.03 * ins.stageMmW; to: ins.stageMmW; stepBy: 0.1; tip: H.tip("layout_sliders"); label: "Width"; value: ins.item ? (ins.item.w - 0.03) / 0.97 : 0
                           valueText: ins.item ? (ins.item.w * ins.stageMmW).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("w", 0.03 + v * 0.97); onReleased: moveSec.flush() }
                UiSlider { from: 0.03 * ins.stageMmH; to: ins.stageMmH; stepBy: 0.1; tip: H.tip("layout_sliders"); label: "Height"; value: ins.item ? (ins.item.h - 0.03) / 0.97 : 0
                           valueText: ins.item ? (ins.item.h * ins.stageMmH).toFixed(1) + " mm" : ""
                           onMoved: (v) => moveSec.geo("h", 0.03 + v * 0.97); onReleased: moveSec.flush() }
            }
            // S3v: the Move and size tab (was Layout): every position, size, turn and tilt of the item and of what is inside it,
            // one drop-down each
            UiSection {
                title: "Rotation"
                tip: H.tip("rotate")
                shown: ins.isTab("layout")
                note: ins.item ? Number(ins.fxOf(ins.item).rot || 0).toFixed(1) + "°" : ""
                // S3v: fine rotation: 0.1 degree, the slider calmer (Shift: finer still), - and + for one tenth of a degree
                Row {
                    width: parent.width; spacing: S.sp1
                    readonly property real now: ins.item ? Number(ins.fxOf(ins.item).rot || 0) : 0
                    function setA(a) { a = Math.round((((a + 540) % 360) - 180) * 10) / 10; moveSec.rot(a === 0 ? "" : a); moveSec.flush() }
                    UiSlider { id: rotSl; from: -180; to: 180; stepBy: 0.1; std: 0; label: "Rotation"; tip: H.tip("rotate"); width: parent.width
                               value: (parent.now + 180) / 360
                               valueText: parent.now.toFixed(1) + "°"
                               onMoved: (v) => { var a = Math.round((v * 360 - 180) * 10) / 10; if (!rotSl.exact && Math.abs(a - Math.round(a / 45) * 45) < 0.6) a = Math.round(a / 45) * 45; moveSec.rot(a === 0 ? "" : a) }
                               onReleased: moveSec.flush() }
                }
            }
            UiSection {
                id: ctiltSec
                // S3v: 3D tilt for every item (not only the card), always around its centre: two sliders, up to
                // practically edge-on. The app window too: the apps in it lean with it.
                title: "3D tilt"
                tip: H.tip("cardtilt")
                shown: ins.isTab("layout")
                readonly property var ang: ins.item ? Tilt.angles(ins.item) : [0, 0]
                readonly property bool laid: ins.item !== null && Tilt.quad(ins.item) !== null
                note: laid ? "Matched" : ang[0] === 0 && ang[1] === 0 ? "Off" : Math.round(ang[0]) + "° / " + Math.round(ang[1]) + "°"
                Repeater {
                    model: [{ k: "tiltlr", i: 0, n: "Turn left / right" }, { k: "tiltud", i: 1, n: "Tilt up / down" }]
                    Row {
                        id: trow
                        required property var modelData
                        width: parent ? parent.width : 280
                        spacing: S.sp1
                        readonly property real now: ctiltSec.ang[modelData.i]
                        // the other angle as it is now, so an older theme's tilt is kept when this one changes
                        function both(v) { var o = {}; o.tiltlr = modelData.i === 0 ? v : ctiltSec.ang[0]; o.tiltud = modelData.i === 1 ? v : ctiltSec.ang[1]; return o }
                        function fxWith(v) {
                            var f = M.with1(M.with1(ins.fxOf(ins.item), "tiltlr", both(v).tiltlr), "tiltud", both(v).tiltud)
                            delete f.ctilt; delete f.ctiltdeg; delete f.quad
                            return f
                        }
                        function save(v) {
                            v = Math.round(Math.max(-Tilt.MAX, Math.min(Tilt.MAX, v)))
                            var o = both(v)
                            ins.tiltPut(o.tiltlr, o.tiltud, {}, {})
                        }
                        UiSlider { id: tiltSl; from: -Tilt.MAX; to: Tilt.MAX; stepBy: 1; std: 0;
                            width: parent.width
                            label: trow.modelData.n; tip: H.tip("cardtilt")
                            value: (trow.now + Tilt.MAX) / (2 * Tilt.MAX)
                            valueText: Math.round(trow.now) + "°"
                            function at(x) { var v = Math.round(-Tilt.MAX + x * 2 * Tilt.MAX); return !tiltSl.exact && Math.abs(v) <= 1 ? 0 : v }   // a little catch at straight
                            onMoved: (x) => ins.tryProps = { fx: trow.fxWith(at(x)) }
                            onReleased: (x) => { ins.tryProps = null; trow.save(at(x)) }
                        }
                    }
                }
                UiButton {
                    enabled: ctiltSec.laid || ctiltSec.ang[0] !== 0 || ctiltSec.ang[1] !== 0
                    label: "Straight again"; tip: H.tip("cardtilt")
                    onClicked: { ins.tiltOnScreen = false; ins.tiltPut(0, 0, {}, {}) }
                }
                UiButton {
                    icon: "✥"; label: ins.tiltOnScreen ? "Done matching" : "Match lines on screen"; active: ins.tiltOnScreen
                    tip: H.tip("tiltmatch")
                    onClicked: ins.tiltOnScreen = !ins.tiltOnScreen
                }
                Column {
                    visible: ins.tiltOnScreen
                    width: parent.width; spacing: S.sp2
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: "Drag each dot onto its corner in the picture. Drag inside the shape to move all of it." }
                    UiButton { visible: ins.tiltPins !== null && ins.tiltPins.d !== null; label: "Square up the last corner"; tip: H.tip("tiltmatch")
                               onClicked: { var q = ins.tiltPins; ins.tiltPins = { p: q.p, a: q.a, b: q.b, d: null }; ins.tiltApply() } }
                    Text { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: S.fsSmall; visible: ins.tiltFit === null; color: S.warn
                           text: "These corners cross over or lie in one line. Drag them so they go round a shape." }
                }
                Text { visible: ctiltSec.laid && !ins.tiltOnScreen; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Laid onto four corners. Moving a slider starts from straight again." }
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
                    onPicked: (z) => ins.put({ x: z.x, y: z.y, w: Math.max(0.03, z.w), h: Math.max(0.03, z.h) })
                }
                UiSwitch { label: "Show zones on the canvas while moving"; hint: "Handy with Snap on"
                           tip: H.tip("zonesdrag")
                           checked: ins.showZonesMoving; onToggled: (on) => ins.showZonesMoving = on }
            }
            UiSection {
                title: "Layer"
                tip: H.tip("layers")
                shown: ins.isTab("layout")
                // S3v: its place counted from the back (the stored z can have gaps after items were removed)
                note: { if (!ins.item) return ""; var a = Layouts.currentShapes(), z = ins.item.z || 0
                        return "layer " + Math.max(1, a.filter(function (o) { return (o.z || 0) < z }).length + 1) + " of " + a.length }
                Row {
                    spacing: S.sp2
                    UiButton { label: "Bring forward"; tip: H.tip("layerorder"); onClicked: Layouts.moveLayer(ins.itemId, 1) }
                    UiButton { label: "Send back"; tip: H.tip("layerorder"); onClicked: Layouts.moveLayer(ins.itemId, -1) }
                }
            }
            UiSection {
                id: csizeSec
                title: "Content size"
                tip: H.tip("contentsize")
                shown: ins.isTab("layout") && ins.item !== null && ins.type !== "shape"
                note: Math.round((ins.fxOf(ins.item).cscale !== undefined && ins.fxOf(ins.item).cscale !== "" ? Number(ins.fxOf(ins.item).cscale) : 1) * 100) + " %"
                // S3e: the drawing's size inside the card (the card stays; a hard edge cuts off what reaches past it)
                UiSlider { from: 50; to: 200; stepBy: 1; std: 100; label: "Content size"; tip: H.tip("contentsize")
                           readonly property real cs: { var v = ins.fxOf(ins.item).cscale; return v !== undefined && v !== null && v !== "" ? Number(v) : 1 }
                           value: (cs - 0.5) / 1.5; valueText: Math.round(cs * 100) + " %"
                           onMoved: (v) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "cscale", Math.round((0.5 + v * 1.5) * 100) / 100) }
                           onReleased: (v) => { ins.tryProps = null; var c = Math.round((0.5 + v * 1.5) * 100) / 100; ins.setFx("cscale", Math.abs(c - 1) < 0.005 ? "" : c) } }
            }
            UiSection {
                id: lineEnds
                title: "Line ends"
                tip: H.tip("lineitem")
                shown: ins.isTab("layout") && ins.type === "line"
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" ? Number(c[k]) : d }
                Repeater {
                    model: [{ k: "x0", n: "Start: across", d: 0 }, { k: "y0", n: "Start: down", d: 0.5 }, { k: "x1", n: "End: across", d: 1 }, { k: "y1", n: "End: down", d: 0.5 }]
                    UiSlider { from: 0; to: 100; stepBy: 1; std: modelData.d * 100; tip: H.tip("lineitem")
                        required property var modelData
                        width: lineEnds.width - 24; label: modelData.n
                        value: lineEnds.v(modelData.k, modelData.d); valueText: Math.round(lineEnds.v(modelData.k, modelData.d) * 100) + " %"
                        onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), modelData.k, Math.round(x * 1000) / 1000) }
                        onReleased: (x) => { ins.tryProps = null; ins.setCl(modelData.k, Math.round(x * 1000) / 1000) } }
                }
            }
            UiSection {
                id: picPos
                title: "Picture positions"
                tip: H.tip("picplace")
                readonly property string ak: { var k = ("" + (ins.item ? ins.item.id : "")).toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 40)
                                               return "item_" + (k === "" ? "theme" : k) }
                readonly property bool roundDial: ins.item !== null && M.gaugeComp(ins.item) === "dial"
                readonly property var list: [{ k: "face", n: "Face", inTheme: "dials", suf: "", round: true },
                                             { k: "needle", n: "Needle", inTheme: "needles", suf: "", round: true },
                                             { k: "ring", n: "Ring", inTheme: "dials", suf: "_ring", round: true },
                                             { k: "pattern", n: "Face pattern picture", inTheme: "dials", suf: "_pattern", round: false }]
                                            .filter(function (o) { return (!o.round || picPos.roundDial) && !!Theme[o.inTheme][picPos.ak + o.suf] })
                shown: ins.isTab("layout") && ins.gauge && ins.item !== null && list.length > 0
                note: list.map(function (o) { return o.n }).join(", ")
                Repeater {
                    model: picPos.list
                    Column {
                        id: picCol
                        required property var modelData
                        width: picPos.width - 24; spacing: S.sp1
                        readonly property bool has: true
                        function v(k, d) { var o = (ins.cl().pics || {})[modelData.k] || {}; var n = Number(o[k]); return o[k] !== undefined && o[k] !== "" && isFinite(n) ? n : d }
                        function setP(k, val, live) {
                            var all = JSON.parse(JSON.stringify(ins.cl().pics || {})), o = all[modelData.k] || {}
                            if (val === "" || val === null) delete o[k]; else o[k] = val
                            all[modelData.k] = o
                            if (live) ins.tryProps = { cluster: M.with1(ins.cl(), "pics", all) }
                            else { ins.tryProps = null; ins.setCl("pics", all) }
                        }
                        Text { text: picCol.modelData.n; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                        Repeater {
                            model: picCol.has ? [{ k: "s", n: "Size", lo: 0.2, hi: 3, d: 1, f: function (v) { return Math.round(v * 100) + " %" } },
                                                 { k: "x", n: "Left / right", lo: -0.5, hi: 0.5, d: 0, f: function (v) { return Math.round(v * 100) + " %" } },
                                                 { k: "y", n: "Up / down", lo: -0.5, hi: 0.5, d: 0, f: function (v) { return Math.round(v * 100) + " %" } },
                                                 { k: "r", n: picCol.modelData.k === "needle" ? "Rotation (start point)" : "Rotation", lo: -180, hi: 180, d: 0, f: function (v) { return Math.round(v) + "°" } }] : []
                            UiSlider { readonly property real mul: modelData.k === "r" ? 1 : 100; from: modelData.lo * mul; to: modelData.hi * mul; stepBy: 1; std: modelData.d * mul; tip: H.tip("picplace")
                                required property var modelData
                                width: picCol.width; label: modelData.n
                                readonly property real cur: picCol.v(modelData.k, modelData.d)
                                value: (cur - modelData.lo) / (modelData.hi - modelData.lo); valueText: modelData.f(cur)
                                function at(x) { var r = modelData.lo + x * (modelData.hi - modelData.lo); return modelData.k === "r" ? Math.round(r) : Math.round(r * 100) / 100 }
                                onMoved: (x) => picCol.setP(modelData.k, at(x), true)
                                onReleased: (x) => { var a = at(x); picCol.setP(modelData.k, Math.abs(a - modelData.d) < 0.005 ? "" : a, false) } }
                        }
                        UiButton { visible: picCol.has && Object.keys((ins.cl().pics || {})[picCol.modelData.k] || {}).filter(function (k) { return k !== "name" }).length > 0; label: "Put it back as it was"; tip: H.tip("picplace")
                                   onClicked: { var all = JSON.parse(JSON.stringify(ins.cl().pics || {})), nm = (all[picCol.modelData.k] || {}).name
                                                if (nm) all[picCol.modelData.k] = { name: nm }; else delete all[picCol.modelData.k]   // keeps the name
                                                ins.setCl("pics", Object.keys(all).length ? all : "") } }
                    }
                }
            }
            UiSection {
                id: cpPos
                title: "Card picture position"
                tip: H.tip("picplace")
                readonly property var cp: ins.item ? (ins.fxOf(ins.item).cardpic || null) : null
                shown: ins.isTab("layout") && ins.cardOn && cp !== null
                PicturePicker {
                    chooser: false; keys: ["s", "x", "y", "r"]
                    width: parent.width; label: "Card picture"
                    readonly property var cp: cpPos.cp
                    name: cp ? (cp.name || cp.pic || "") : ""
                    place: { var p = JSON.parse(JSON.stringify(cp || {})); delete p.pic; delete p.name; return p }
                    function full(p) { var o = JSON.parse(JSON.stringify(p || {})); o.pic = cp.pic; o.name = cp.name || cp.pic; return o }
                    onPlacing: (p) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "cardpic", full(p)) }
                    onPlaced: (p) => { ins.tryProps = null; ins.setFx("cardpic", full(p)) }
                }
            }
            UiSection {
                title: "Rim, screws and stitches"
                tip: H.tip("cardrim")
                readonly property var f: ins.fxOf(ins.item)
                shown: ins.isTab("layout") && M.madeOf(ins.item) && ((f.rim || "") !== "" || (f.fix || "") !== "" || f.seam === true)
                FxSlider { visible: (ins.fxOf(ins.item).rim || "") !== ""; label: "Rim width"; tip: H.tip("cardrim"); key: "rim_w"; lo: 0.01; hi: 0.4; d: 0.07; dec: 3 }
                FxSlider { visible: (ins.fxOf(ins.item).fix || "") !== ""; label: "Screw size"; tip: H.tip("cardfix"); key: "fix_s"; lo: 0.01; hi: 0.15; d: 0.025; dec: 3 }
                FxSlider { visible: (ins.fxOf(ins.item).fix || "") !== ""; label: "Screws in from the edge"; tip: H.tip("cardfix"); key: "fix_in"; lo: 0.01; hi: 0.4; d: 0.06; dec: 3 }
                FxSlider { visible: ins.fxOf(ins.item).seam === true; label: "Stitches in from the edge"; tip: H.tip("cardfix"); key: "seam_in"; lo: 0.02; hi: 0.3; d: 0.06; dec: 3 }
            }
            MadePanel { insp: ins; part: "size"; shown: ins.isTab("layout") && ins.madePieces.some(function (k) { var o = ins.moOf(ins.cl(), k); return (o.rim || "") !== "" || (o.fix || "") !== "" || (Made.hollow.indexOf(k) >= 0 && (o.mat || "") !== "") }) }
            UiSection {
                id: mvSec
                title: "Movement"
                tip: H.tip("movement"); canBeOn: true
                shown: ins.isTab("layout") && ins.item !== null && ins.type !== "carplay" && ins.type !== "scene"
                readonly property var mv: ins.fxOf(ins.item).mv || ({})
                readonly property string does: mv.does || ""
                note: does === "" ? "None" : Mv.get(Mv.does, does).n + ", " + Mv.get(Mv.by, mv.by || "revs").n.toLowerCase()
                function with_(k, v) { return M.with1(mv, k, v) }
                UiDropdown { label: "What it does"; tip: H.tip("movement"); options: Mv.does; current: mvSec.does
                             onPicked: (k) => { if (k === "") { ins.setFx("mv", ""); return } var m = mvSec.with_("does", k); if (m.by === "always" && Mv.ticks.indexOf(k) < 0) delete m.by; ins.setFx("mv", m) } }
                UiDropdown { visible: mvSec.does !== ""; label: "Moved by"; tip: H.tip("movement"); options: Mv.byFor(mvSec.does); current: mvSec.mv.by || "revs"
                             onPicked: (k) => ins.setFx("mv", mvSec.with_("by", k === "revs" ? "" : k)) }
                UiSlider { visible: mvSec.does !== ""; from: 10; to: mvSec.does === "fade" || mvSec.does === "dim" ? 100 : 300; stepBy: 5; std: 100; tip: H.tip("movement"); label: "How much"
                           readonly property real now: mvSec.mv.amt !== undefined && mvSec.mv.amt !== "" ? Number(mvSec.mv.amt) : 1
                           value: (now * 100 - from) / (to - from); valueText: Math.round(now * 100) + " %"
                           function amt(x) { return Math.round((from + x * (to - from)) / 5) * 5 / 100 }
                           onMoved: (x) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "mv", mvSec.with_("amt", amt(x))) }
                           onReleased: (x) => { ins.tryProps = null; ins.setFx("mv", mvSec.with_("amt", amt(x) === 1 ? "" : amt(x))) } }
                UiSwitch { visible: ["spin", "swing", "sway", "slide", "rise", "grow"].indexOf(mvSec.does) >= 0; label: "The other way"; tip: H.tip("movement"); checked: mvSec.mv.rev === true; onToggled: (on) => ins.setFx("mv", mvSec.with_("rev", on ? true : "")) }
                Text { visible: mvSec.does !== ""; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "See it with Test Drive. It holds still when Reduce motion is on." }
            }
            UiSection {
                id: scPlace
                title: "Scene view"
                tip: H.tip("scene")
                shown: ins.isTab("layout") && ins.type === "scene" && ins.cl().sc !== "own"
                NumSlider { key: "sc_y"; label: "Horizon, up and down"; lo: -0.4; hi: 0.4; d: 0; tip: H.tip("scene") }
                NumSlider { key: "sc_x"; label: "Straight ahead, across"; lo: -0.4; hi: 0.4; d: 0; tip: H.tip("scene") }
                NumSlider { key: "sc_zoom"; label: "Zoom"; lo: 0.5; hi: 2.5; d: 1; tip: H.tip("scene") }
            }
            UiSection {
                title: "Cog layout"
                tip: H.tip("cog")
                shown: ins.isTab("layout") && ins.type === "cog"
                NumSlider { key: "cg_phase"; label: "Turned by"; lo: 0; hi: 60; d: 0; mul: 1; dec: 1; suffix: "°"; tip: H.tip("cog") }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "To make two cogs run together, give them teeth of the same size, let one go the other way round, and turn one until its teeth fall in the other's gaps." }
            }
            UiSection {
                title: "Words layout"
                tip: H.tip("words")
                shown: ins.isTab("layout") && ins.type === "label"
                NumSlider { key: "lb_fill"; label: "Letter size"; lo: 0.2; hi: 1.2; d: 1; tip: H.tip("words") }
                NumSlider { key: "lb_gap"; label: "Letter spacing"; lo: -0.1; hi: 1; d: 0; tip: H.tip("words") }
                NumSlider { key: "lb_bend"; label: "Curve"; lo: -1; hi: 1; d: 0; tip: H.tip("words") }
            }
            // S3v: the sizes of the parts inside the item (each only for an item that has that part)
            UiSection {
                id: partSz
                title: "Part sizes"
                tip: H.tip("partsizes")
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" && !isNaN(Number(c[k])) ? Number(c[k]) : d }
                readonly property string comp: ins.item !== null && ins.gauge ? M.gaugeComp(ins.item) : ""
                readonly property bool needleOn: comp === "dial"
                readonly property bool numsOn: (comp === "artDial" || comp === "artShape") && (comp === "artDial" || ["wing", "arcbar", "vbar"].indexOf(("" + (ins.cl().art || "")).split("_")[0]) >= 0 ? (ins.cl().art_nums || "") !== "off" : ins.cl().art_nums === "on")
                // a printed scale of its own: a round dial's (when it has numbers), and the wing's, the angled path's and a drawn shape's
                readonly property bool scaleOn: ins.item !== null && ins.gauge && (comp === "dial" ? ["numbers", "wedge", "fine", "baton"].indexOf(M.partValue(ins.item, "scale")) >= 0 : ["wing", "step"].indexOf(comp) >= 0 || comp === "path" && (ins.cl().gp_num || "") !== "off")
                readonly property bool marksOn: comp === "dial" && M.partValue(ins.item, "scale") !== "none"
                readonly property bool strip: ins.item !== null && ins.item.style === "shift"
                readonly property bool shiftOn: ins.item !== null && ins.item.type === "rpm" && (strip || ((ins.cl().shift || "off") !== "off"))
                readonly property bool segOn: ins.item !== null && ins.gauge && M.inPieces(ins.item)
                readonly property bool lineOn: ins.type === "line"
                shown: ins.isTab("layout") && (needleOn || numsOn || scaleOn || marksOn || shiftOn || segOn || lineOn)
                Text { visible: partSz.needleOn; text: "Needle"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                Column { visible: partSz.needleOn; width: partSz.width - 24; spacing: S.sp1
                    UiSlider { from: 0; to: 90; stepBy: 2; std: 0; tip: H.tip("diallayout"); label: "Needle starts at"; width: partSz.width - 24
                           value: partSz.v("needle_in", 0) / 0.45; valueText: partSz.v("needle_in", 0) <= 0 ? "Centre" : Math.round(partSz.v("needle_in", 0) / 0.5 * 100) + " % out"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "needle_in", Math.round(x * 45) / 100) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("needle_in", x < 0.02 ? "" : Math.round(x * 45) / 100) } }
                    UiSlider { from: 10; to: 100; stepBy: 2; std: 72; tip: H.tip("diallayout"); label: "Needle ends at"; width: partSz.width - 24
                           value: (partSz.v("needle_out", 0.36) - 0.05) / 0.45; valueText: Math.round(partSz.v("needle_out", 0.36) / 0.5 * 100) + " % out"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "needle_out", Math.round((0.05 + x * 0.45) * 100) / 100) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("needle_out", Math.round((0.05 + x * 0.45) * 100) / 100) } }
                    Text { width: partSz.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "A needle that starts away from the centre sits only on the outer edge, like a pointer on the rim." }
                }
                Text { visible: partSz.numsOn || partSz.scaleOn; text: "Scale numbers"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                Column { visible: partSz.numsOn || partSz.scaleOn; width: partSz.width - 24; spacing: S.sp1
                    UiSlider { visible: partSz.comp !== "path"; from: 40; to: 250; stepBy: 1; std: 100; tip: H.tip("scalemove"); label: "Number size"; width: parent.width
                               value: (partSz.v("art_numsz", 1) - 0.4) / 2.1; valueText: Math.round(partSz.v("art_numsz", 1) * 100) + " %"
                               onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "art_numsz", Math.round((0.4 + x * 2.1) * 100) / 100) }
                               onReleased: (x) => { ins.tryProps = null; var n = Math.round((0.4 + x * 2.1) * 100) / 100; ins.setCl("art_numsz", Math.abs(n - 1) < 0.005 ? "" : n) } }
                    UiSlider { from: -100; to: 100; stepBy: 1; std: 0; tip: H.tip("scalemove"); label: "Number distance (in / out)"; width: parent.width
                               value: (partSz.v("art_numr", 0) + 1) / 2; valueText: Math.round(partSz.v("art_numr", 0) * 100) + " %"
                               onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "art_numr", Math.round((x * 2 - 1) * 100) / 100) }
                               onReleased: (x) => { ins.tryProps = null; var n = Math.round((x * 2 - 1) * 100) / 100; ins.setCl("art_numr", Math.abs(n) < 0.005 ? "" : n) } }
                    Repeater {
                        model: partSz.scaleOn ? [{ k: "num_dx", n: "Numbers left / right" }, { k: "num_dy", n: "Numbers up / down" }] : []
                        UiSlider { required property var modelData
                                   from: -50; to: 50; stepBy: 0.5; std: 0; tip: H.tip("scalemove"); label: modelData.n; width: parent ? parent.width : 280
                                   function at(x) { return Math.round((x - 0.5) * 200) / 200 }
                                   value: partSz.v(modelData.k, 0) + 0.5; valueText: Math.round(partSz.v(modelData.k, 0) * 1000) / 10 + " %"
                                   onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), modelData.k, at(x)) }
                                   onReleased: (x) => { ins.tryProps = null; ins.setCl(modelData.k, at(x) === 0 ? "" : at(x)) } }
                    }
                }
                Text { visible: partSz.marksOn; text: "Scale marks"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                UiSlider { visible: partSz.marksOn; from: -100; to: 100; stepBy: 1; std: 0; tip: H.tip("scalemove"); label: "Marks in / out"; width: partSz.width - 24
                           function at(x) { return Math.round((x * 2 - 1) * 100) / 100 }
                           value: (partSz.v("mark_r", 0) + 1) / 2; valueText: Math.round(partSz.v("mark_r", 0) * 100) + " %"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "mark_r", at(x)) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("mark_r", Math.abs(at(x)) < 0.005 ? "" : at(x)) } }
                Text { visible: partSz.shiftOn; text: "Shift lights"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                Column { visible: partSz.shiftOn; width: partSz.width - 24; spacing: S.sp1
                    UiSlider { from: 30; to: 300; stepBy: 1; std: 100; tip: H.tip("shiftlights"); label: "Light size"; width: parent.width
                               value: (partSz.v("sh_size", 1) - 0.3) / 2.7; valueText: Math.round(partSz.v("sh_size", 1) * 100) + " %"
                               onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_size", Math.round((0.3 + x * 2.7) * 100) / 100) }
                               onReleased: (x) => { ins.tryProps = null; var n = Math.round((0.3 + x * 2.7) * 100) / 100; ins.setCl("sh_size", Math.abs(n - 1) < 0.005 ? "" : n) } }
                    UiSlider { from: -100; to: 100; stepBy: 1; std: 0; tip: H.tip("shiftlights"); label: partSz.strip ? "Position across" : "Distance from the edge (in / out)"; width: parent.width
                               value: (partSz.v("sh_dist", 0) + 1) / 2; valueText: Math.round(partSz.v("sh_dist", 0) * 100) + " %"
                               onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_dist", Math.round((x * 2 - 1) * 100) / 100) }
                               onReleased: (x) => { ins.tryProps = null; var n = Math.round((x * 2 - 1) * 100) / 100; ins.setCl("sh_dist", Math.abs(n) < 0.005 ? "" : n) } }
                }
                Text { visible: partSz.segOn; text: "Segments"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                Column { visible: partSz.segOn; width: partSz.width - 24; spacing: S.sp1
                UiSlider { from: 0; to: 80; stepBy: 1; std: 25; tip: H.tip("segments"); label: "Segment gap"; width: partSz.width - 24
                           value: partSz.v("seg_gap", 0.25) / 0.8; valueText: Math.round(partSz.v("seg_gap", 0.25) * 100) + " %"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "seg_gap", Math.round(x * 80) / 100) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("seg_gap", Math.round(x * 80) / 100) } }
                UiSlider { from: 30; to: 300; stepBy: 1; std: 100; tip: H.tip("segments"); label: "Segment thickness"; width: partSz.width - 24
                           value: (partSz.v("seg_w", 1) - 0.3) / 2.7; valueText: Math.round(partSz.v("seg_w", 1) * 100) + " %"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "seg_w", Math.round((0.3 + x * 2.7) * 100) / 100) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("seg_w", Math.round((0.3 + x * 2.7) * 100) / 100) } }
                }
                Column { visible: partSz.lineOn; width: partSz.width - 24; spacing: S.sp1
                UiSlider { from: 1; to: 40; stepBy: 1; std: 4; tip: H.tip("lineitem"); label: "Line thickness"; width: partSz.width - 24
                           value: (partSz.v("lw", 4) - 1) / 39; valueText: Math.round(partSz.v("lw", 4)) + " px"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "lw", Math.round(1 + x * 39)) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("lw", Math.round(1 + x * 39)) } }
                }
            }
            // S3v: a Buttons item's sub menu: where it opens and how big its buttons are. The canvas shows it open
            // while this (or the Style tab's Sub menu) is open.
            UiSection {
                id: traySizeSec
                title: "Apps tray layout"
                tip: H.tip("apptraylayout")
                shown: ins.isTab("layout") && ins.type === "controls" && ins.cl().tray === true
                readonly property bool popOut: (ins.cl().at_mode || "grid") === "button"
                function v(k, d) { var x = ins.cl()["at_" + k]; return x !== undefined && x !== "" && !isNaN(Number(x)) ? Number(x) : d }
                note: popOut ? Math.round(v("pw", 0.5) * 100) + " x " + Math.round(v("ph", 0.62) * 100) + " %" : (v("cols", 0) > 0 ? v("cols", 0) + " across" : "")
                UiChoice { tip: H.tip("apptraylayout"); label: "Opens to"; cfgFor: ins.sidePic; width: parent.width; visible: traySizeSec.popOut
                           options: [{ k: "", n: "Most room" }, { k: "r", n: "Right" }, { k: "l", n: "Left" }, { k: "u", n: "Up" }, { k: "d", n: "Down" }]
                           current: "" + (ins.cl().at_side || ""); onPicked: (k) => ins.setCl("at_side", k) }
                Repeater {
                    model: [{ k: "at_tile", n: "App size", lo: 0.08, hi: 0.8, d: 0.26, st: 0.01, pop: false, f: function (v) { return Math.round(v * 100) + " % of the tray" } },
                            { k: "at_cols", n: "Apps across", lo: 0, hi: 12, d: 0, st: 1, pop: false, f: function (v) { return v === 0 ? "As many as fit" : "" + Math.round(v) } },
                            { k: "at_gap", n: "Gap between apps", lo: 0, hi: 0.6, d: 0.12, st: 0.01, pop: false, f: function (v) { return Math.round(v * 100) + " % of an app" } },
                            { k: "at_head", n: "Letters and search size", lo: 0.05, hi: 0.25, d: 0.1, st: 0.005, pop: false, f: function (v) { return Math.round(v * 100) + " % of the tray" } },
                            { k: "at_pw", n: "Pop-out width", lo: 0.15, hi: 1, d: 0.5, st: 0.01, pop: true, f: function (v) { return Math.round(v * 100) + " % of the screen" } },
                            { k: "at_ph", n: "Pop-out height", lo: 0.15, hi: 1, d: 0.62, st: 0.01, pop: true, f: function (v) { return Math.round(v * 100) + " % of the screen" } },
                            { k: "at_dist", n: "Distance from the button", lo: -6, hi: 10, d: 0, st: 0.05, pop: true, f: function (v) { return (v >= 0 ? "+" : "") + v.toFixed(2) + " buttons" } },
                            { k: "at_shift", n: "Slide along", lo: -10, hi: 10, d: 0, st: 0.05, pop: true, f: function (v) { return (v >= 0 ? "+" : "") + v.toFixed(2) + " buttons" } },
                            { k: "at_recentn", n: "Recent apps shown first", lo: 0, hi: 12, d: 4, st: 1, pop: false, f: function (v) { return "" + Math.round(v) } }]
                    Row {
                        id: tsRow
                        required property var modelData
                        visible: !modelData.pop || traySizeSec.popOut
                        width: traySizeSec.width - 24; spacing: S.sp1
                        readonly property real now: traySizeSec.v(modelData.k.slice(3), modelData.d)
                        function save(x) { var m = modelData; x = Math.round(Math.max(m.lo, Math.min(m.hi, x)) / m.st) * m.st; x = Math.round(x * 1000) / 1000
                                           ins.setCl(m.k, Math.abs(x - m.d) < m.st / 2 ? "" : x) }
                        UiSlider { readonly property real mul: M.shownMul(tsRow.modelData.f); from: tsRow.modelData.lo * mul; to: tsRow.modelData.hi * mul; stepBy: tsRow.modelData.st * mul; std: tsRow.modelData.d * mul;
                            width: parent.width
                            label: tsRow.modelData.n; tip: H.tip("apptraylayout")
                            value: (tsRow.now - tsRow.modelData.lo) / (tsRow.modelData.hi - tsRow.modelData.lo)
                            valueText: tsRow.modelData.f(tsRow.now)
                            function at(x) { var m = tsRow.modelData; return Math.round((m.lo + x * (m.hi - m.lo)) / m.st) * m.st }
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), tsRow.modelData.k, at(x)) }
                            onReleased: (x) => { ins.tryProps = null; tsRow.save(at(x)) }
                        }
                    }
                }
                UiButton { label: "Back to the standard layout"; tip: H.tip("apptraylayout")
                           readonly property var ks: ["at_side", "at_tile", "at_cols", "at_gap", "at_head", "at_pw", "at_ph", "at_dist", "at_shift", "at_recentn"]
                           visible: ks.some(function (k) { return ins.cl()[k] !== undefined && ins.cl()[k] !== "" })
                           onClicked: { var c = M.copy(ins.cl()); ks.forEach(function (k) { delete c[k] }); ins.put({ cluster: c }) } }
                Text { width: traySizeSec.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; visible: traySizeSec.popOut
                       text: "The canvas shows the tray open while this is open." }
            }
            UiSection {
                id: subMenuSec
                title: "Sub menu"
                tip: H.tip("submenupos")
                shown: ins.isTab("layout") && ins.type === "controls" && (ins.cl().variant || "full") === "menu"
                readonly property bool round: ["ring", "arc"].indexOf(ins.cl().menuLayout || "line") >= 0
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" && !isNaN(Number(c[k])) ? Number(c[k]) : d }
                note: ({ "": "Most room", r: "Right", l: "Left", u: "Up", d: "Down" })["" + (ins.cl().msub_side || "")]
                      + ", " + Math.round(v("msub_size", 1) * 100) + " %"
                UiChoice { tip: H.tip("submenupos"); label: "Opens to"; cfgFor: ins.sidePic; width: parent.width
                           visible: (ins.cl().menuLayout || "line") !== "ring"
                           options: [{ k: "", n: "Most room" }, { k: "r", n: "Right" }, { k: "l", n: "Left" }, { k: "u", n: "Up" }, { k: "d", n: "Down" }]
                           current: "" + (ins.cl().msub_side || ""); onPicked: (k) => ins.setCl("msub_side", k) }
                Repeater {
                    model: [{ k: "msub_size", n: "Button size", lo: 0.4, hi: 2.5, d: 1, st: 0.05, f: function (v) { return Math.round(v * 100) + " % of the menu button" } },
                            { k: "msub_gap", n: "Gap between buttons", lo: 0, hi: 1, d: 0.12, st: 0.01, f: function (v) { return Math.round(v * 100) + " % of a button" } },
                            { k: "msub_dist", n: subMenuSec.round ? "Ring size (in / out)" : "Distance from the menu button", lo: -1, hi: 6, d: 0, st: 0.05, f: function (v) { return (v >= 0 ? "+" : "") + v.toFixed(2) + " buttons" } },
                            { k: "msub_shift", n: "Slide along", lo: -6, hi: 6, d: 0, st: 0.05, f: function (v) { return (v >= 0 ? "+" : "") + v.toFixed(2) + " buttons" } }]
                    Row {
                        id: smRow
                        required property var modelData
                        width: subMenuSec.width - 24; spacing: S.sp1
                        readonly property real now: subMenuSec.v(modelData.k, modelData.d)
                        function save(x) { var m = modelData; x = Math.round(Math.max(m.lo, Math.min(m.hi, x)) / m.st) * m.st; x = Math.round(x * 1000) / 1000
                                           ins.setCl(m.k, Math.abs(x - m.d) < m.st / 2 ? "" : x) }
                        UiSlider { readonly property real mul: M.shownMul(smRow.modelData.f); from: smRow.modelData.lo * mul; to: smRow.modelData.hi * mul; stepBy: smRow.modelData.st * mul; std: smRow.modelData.d * mul;
                            width: parent.width
                            label: smRow.modelData.n; tip: H.tip("submenupos")
                            value: (smRow.now - smRow.modelData.lo) / (smRow.modelData.hi - smRow.modelData.lo)
                            valueText: smRow.modelData.f(smRow.now)
                            function at(x) { var m = smRow.modelData; return Math.round((m.lo + x * (m.hi - m.lo)) / m.st) * m.st }
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), smRow.modelData.k, at(x)) }
                            onReleased: (x) => { ins.tryProps = null; smRow.save(at(x)) }
                        }
                    }
                }
                UiButton { label: "Back to the standard place"; tip: H.tip("submenupos")
                           visible: ["msub_side", "msub_size", "msub_gap", "msub_dist", "msub_shift"].some(function (k) { return ins.cl()[k] !== undefined && ins.cl()[k] !== "" })
                           onClicked: { var c = M.copy(ins.cl()); ["msub_side", "msub_size", "msub_gap", "msub_dist", "msub_shift"].forEach(function (k) { delete c[k] }); ins.put({ cluster: c }) } }
                Text { width: subMenuSec.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "The canvas shows the sub menu open while this is open. How it is laid out and how it opens: Style tab > Sub menu." }
            }
            // ---- the Music player (fdc2ui/MusicWidget.qml, settings in PlayerDefaults.js) ----
            UiSection {
                id: plSec
                title: "Player style"
                tip: H.tip("music_style")
                shown: ins.isTab("style") && ins.type === "music" && one === ""
                open: true
                readonly property var c: ins.type === "music" ? ins.cl() : ({})
                readonly property string one: PL.only(c)                      // one part on its own
                readonly property var st: PL.preset(c)
                function g(k) { return PL.get(c, k) }
                function has(p) { return PL.shows(c, p) }
                note: PL.labelOf(PL.styles, g("style"))
                UiTiles {
                    tip: H.tip("music_style"); columns: 3
                    options: !(plSec.shown && ins.baseCfg.type === "music") ? [] : PL.styles.map(function (o) {
                        return { k: o.key, n: o.label, aspect: o.aspect, cfg: ins.cfgWith({ cluster: PL.withStyle(ins.bcl(), o.key), bare: true }) } })
                    current: plSec.g("style")
                    onPicked: (k) => {
                        if (k === current && !PL.moved(plSec.c)) return
                        var to = PL.styles.filter(function (o) { return o.key === k })[0], p = { cluster: PL.withStyle(ins.cl(), k) }
                        if (ins.boxFits(plSec.st)) { var b = ins.boxFor(to); for (var x in b) p[x] = b[x] }       // still the old style's shape: takes the new one's
                        ins.put(p)
                    }
                }
                UiButton { visible: ins.item !== null && ins.type === "music" && !ins.boxFits(plSec.st); label: "Shape the box to fit this style"; tip: H.tip("music_style"); onClicked: ins.put(ins.boxFor(plSec.st)) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "A style is a starting point. Move or resize any part in Move and size." }
            }
            UiSection {
                title: "What it shows"
                tip: H.tip("parts_show")
                shown: ins.isTab("style") && ins.type === "music" && plSec.one === ""
                Repeater {
                    model: plSec.shown ? PL.parts.filter(function (o) { return o.key !== "app" }) : []        // the app is an extra
                    UiSwitch { required property var modelData; tip: H.tip("parts_show"); label: modelData.label; checked: plSec.has(modelData.key); onToggled: (on) => ins.showPart(modelData.key, on) }
                }
            }
            UiSection {
                title: "Cover and background"
                tip: H.tip("music_look")
                shown: ins.isTab("style") && ins.type === "music" && (plSec.one === "" || plSec.one === "cover" || plSec.one === "back")
                UiDropdown { tip: H.tip("music_look"); label: "Cover drawn as"; cfgFor: ins.kitPic("cover"); width: parent.width; visible: plSec.has("cover"); options: PL.covers.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("cover"); onPicked: (k) => ins.setPl("cover", k) }
                UiDropdown { tip: H.tip("music_look"); label: "Behind the player"; cfgFor: ins.kitPic("back"); width: parent.width; visible: plSec.one !== "cover"; options: PL.backs.filter(function (o) { return plSec.one !== "back" || o.key !== "none" }).map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("back"); onPicked: (k) => ins.setPl("back", k) }
                PlSlider { key: "corner"; label: "Round corners"; lo: 0; hi: 1; st: 0.05; tip: H.tip("music_look"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                PlSlider { key: "shade"; label: "Darken the cover"; lo: 0; hi: 1; st: 0.05; tip: H.tip("music_look"); visible: plSec.has("cover") && (plSec.g("cover") === "square" || plSec.g("cover") === "circle"); fmt: function (v) { return v < 0.01 ? "Off" : Math.round(v * 100) + " %" } }
                UiSwitch { tip: H.tip("music_look"); label: "Turns while it plays"; visible: plSec.has("cover") && (plSec.g("cover") === "vinyl" || plSec.g("cover") === "tape"); checked: plSec.g("spin"); onToggled: (on) => ins.setPl("spin", on) }
            }
            UiSection {
                title: "Scrub bar"
                tip: H.tip("music_bar")
                shown: ins.isTab("style") && ins.type === "music" && plSec.has("bar")
                note: PL.labelOf(PL.bars, plSec.g("bar"))
                UiDropdown { tip: H.tip("music_bar"); label: "Design"; cfgFor: ins.kitPic("bar"); width: parent.width; options: PL.bars.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("bar"); onPicked: (k) => ins.setPl("bar", k) }
                PlSlider { key: "thick"; label: "Thickness"; lo: 0.2; hi: 1; st: 0.05; tip: H.tip("music_bar"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                PlSlider { key: "segs"; label: "How many pieces"; lo: 8; hi: 80; st: 1; tip: H.tip("music_bar"); visible: PL.barUses(plSec.c, "segs"); fmt: function (v) { return "" + Math.round(v) } }
                PlSlider { key: "gap"; label: "Gap between them"; lo: 0; hi: 0.8; st: 0.05; tip: H.tip("music_bar"); visible: PL.barUses(plSec.c, "gap"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                UiDropdown { tip: H.tip("music_bar"); label: "Handle"; cfgFor: ins.kitPic("handle"); width: parent.width; visible: PL.barUses(plSec.c, "handle"); options: VL.handles.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("handle"); onPicked: (k) => ins.setPl("handle", k) }
                PlSlider { key: "glow"; label: "Glow"; lo: 0; hi: 1; st: 0.05; tip: H.tip("music_bar"); fmt: function (v) { return v < 0.01 ? "Off" : Math.round(v * 100) + " %" } }
            }
            UiSection {
                title: "Words and buttons"
                tip: H.tip("music_words")
                shown: ins.isTab("style") && ins.type === "music" && ["cover", "bar", "back"].indexOf(plSec.one) < 0
                UiChoice { tip: H.tip("music_words"); label: "Words line up"; cfgFor: ins.kitPic("align"); visible: plSec.one === "" || !PL.hasButtons(plSec.c); options: PL.aligns.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("align"); onPicked: (k) => ins.setPl("align", k) }
                UiDropdown { tip: H.tip("music_words"); label: "Second line"; cfgFor: ins.kitPic("line2"); width: parent.width; visible: plSec.has("artist"); options: PL.lines.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("line2"); onPicked: (k) => ins.setPl("line2", k) }
                UiSwitch { tip: H.tip("music_words"); label: "Scroll long names"; hint: "Once for each new song. Off cuts them short."; visible: plSec.has("title") || plSec.has("artist"); checked: plSec.g("scroll"); onToggled: (on) => ins.setPl("scroll", on) }
                UiSwitch { tip: H.tip("music_words"); label: "Count down what is left"; hint: "In place of the song's length"; visible: plSec.has("total"); checked: plSec.g("remain"); onToggled: (on) => ins.setPl("remain", on) }
                UiChoice { tip: H.tip("music_words"); label: "Play button"; cfgFor: ins.kitPic("play"); visible: plSec.has("play"); options: PL.plays.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("play"); onPicked: (k) => ins.setPl("play", k) }
                UiChoice { tip: H.tip("music_words"); label: "Skip buttons"; cfgFor: ins.kitPic("look"); visible: plSec.has("prev") || plSec.has("next"); options: VL.looks.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("look"); onPicked: (k) => ins.setPl("look", k) }
            }
            UiSection {
                title: "Extras"
                tip: H.tip("music_extras")
                shown: ins.isTab("style") && ins.type === "music"
                UiSwitch { tip: H.tip("music_extras"); label: "Colours from the cover"; hint: "The bar and buttons change with every song"; visible: plSec.has("bar") || PL.hasButtons(plSec.c) || plSec.has("cover"); checked: plSec.g("covercol"); onToggled: (on) => ins.setPl("covercol", on) }
                UiSwitch { tip: H.tip("music_extras"); label: "Tap the cover to open the app"; visible: plSec.has("cover"); checked: plSec.g("tapopen"); onToggled: (on) => ins.setPl("tapopen", on) }
                UiSwitch { tip: H.tip("music_extras"); label: "Swipe the cover: sideways skips, down likes"; visible: plSec.has("cover"); checked: plSec.g("swipe"); onToggled: (on) => ins.setPl("swipe", on) }
                UiSwitch { tip: H.tip("music_extras"); label: "Music app's icon and name"; visible: plSec.one === ""; checked: plSec.has("app"); onToggled: (on) => ins.showPart("app", on) }
                UiChoice { tip: H.tip("music_extras"); label: "When nothing is playing"; options: PL.idles.map(function (o) { return { k: o.key, n: o.label } }); current: plSec.g("idle"); onPicked: (k) => ins.setPl("idle", k) }
                UiSwitch { tip: H.tip("music_extras"); label: "See it with nothing playing"; hint: "Only here, until you pick something else"; checked: Music.pretendNone; onToggled: (on) => Music.pretendNone = on }
            }
            // ================================================================ any item with pieces
            UiSection {
                title: "Move the parts"
                tip: H.tip("parts_move")
                shown: ins.isTab("layout") && ins.hasParts
                open: true
                note: ins.partKeys.length + (ins.partKeys.length === 1 ? " part" : " parts")
                UiButton { icon: "✥"; label: ins.partsOnScreen ? "Done moving parts" : "Move parts on screen"; active: ins.partsOnScreen; tip: H.tip("parts_move"); onClicked: ins.partsOnScreen = !ins.partsOnScreen }
                Text { visible: ins.partsOnScreen; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Drag a part to move it, or a corner to resize it. Arrow keys nudge it." }
                UiDropdown { tip: H.tip("parts_move"); label: "Part"; width: parent.width; options: ins.partKeys.map(function (p) { return { k: p, n: ins.partName(p) } }); current: ins.partSel; onPicked: (k) => ins.partSel = k }
                PartSlider { side: 0; label: "Left / right"; visible: ins.partSel !== "" }
                PartSlider { side: 1; label: "Up / down"; visible: ins.partSel !== "" }
                PartSlider { side: 2; label: "Width"; visible: ins.partSel !== "" && !ins.textParts }
                PartSlider { side: 3; label: "Height"; visible: ins.partSel !== "" && !ins.textParts }
                PartSlider { side: 4; label: "Size"; visible: ins.partSel !== "" && ins.textParts }
                Flow {
                    width: parent.width; spacing: S.sp1
                    UiButton { visible: ins.partSel !== "" && ins.partMoved(ins.partSel); label: "Put this part back"; tip: H.tip("parts_move"); onClicked: ins.partBack(ins.partSel) }
                    UiButton { visible: ins.anyMoved; label: "Put all parts back"; tip: H.tip("parts_move"); onClicked: ins.partBack("") }
                }
                UiButton { visible: ins.partKeys.length > 1; label: "Split into separate items"; tip: H.tip("parts_split"); onClicked: ins.splitItem() }
                Text { visible: ins.partKeys.length > 1; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Splitting makes every part an item of its own, with its own tilt, layer and settings. Undo puts it back together." }
            }
            // ================================================================ items made of parts: style, what it shows, its settings (all from PartKit.js)
            UiSection {
                id: kitSec
                readonly property bool mine: Kit.has(ins.type) && ins.type !== "music"
                readonly property var d: mine ? Kit.def(ins.type) : ({ name: "", tip: "", parts: [], sections: [] })
                readonly property var c: mine ? ins.cl() : ({})
                readonly property string one: mine ? Kit.only(ins.type, c) : ""
                readonly property string now: ins.kit ? Kit.get(ins.type, c, "style") : ""
                title: d.name + " style"
                tip: H.tip(d.tip)
                shown: ins.isTab("style") && mine && one === ""
                open: true
                note: !mine ? "" : ins.kit ? Kit.label(Kit.styles(ins.type), now) : "Original"
                UiTiles {
                    tip: H.tip(kitSec.d.tip); columns: 3
                    options: !(kitSec.shown && ins.baseCfg.type === ins.type) ? [] : Kit.styles(ins.type).map(function (o) {
                        return { k: o.key, n: o.label, aspect: o.aspect, cfg: ins.cfgWith({ cluster: Kit.withStyle(ins.type, ins.bcl(), o.key), bare: true }) } })
                        .concat([{ k: "", n: "Original", cfg: ins.cfgWith({ cluster: Kit.withStyle(ins.type, ins.bcl(), ""), bare: true }) }])
                    current: kitSec.now
                    onPicked: (k) => {
                        if (k === current && !ins.anyMoved) return
                        var to = Kit.styles(ins.type).filter(function (o) { return o.key === k })[0], p = { cluster: Kit.withStyle(ins.type, ins.cl(), k) }
                        if (to && (!ins.kit || ins.boxFits(Kit.preset(ins.type, kitSec.c)))) { var b = ins.boxFor(to); for (var x in b) p[x] = b[x] }       // still the old style's shape: takes the new one's
                        ins.put(p)
                    }
                }
                UiButton { visible: ins.item !== null && ins.kit && ins.type !== "music" && !ins.boxFits(Kit.preset(ins.type, kitSec.c)); label: "Shape the box to fit this style"; tip: H.tip(kitSec.d.tip); onClicked: ins.put(ins.boxFor(Kit.preset(ins.type, kitSec.c))) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: ins.kit ? "A style is a starting point. Move or resize any part in Move and size." : "This is the look from before December 2026. Pick a style to get its parts and settings." }
            }
            UiSection {
                title: "What it shows"
                tip: H.tip("parts_show")
                shown: ins.isTab("style") && kitSec.mine && ins.kit && kitSec.one === ""
                Repeater {
                    model: parent && kitSec.mine ? kitSec.d.parts : []
                    UiSwitch { required property var modelData; tip: H.tip("parts_show"); label: modelData.label; checked: ins.kit && Kit.shows(ins.type, kitSec.c, modelData.key); onToggled: (on) => ins.showPart(modelData.key, on) }
                }
            }
            Repeater {
                model: kitSec.mine && ins.kit && ins.isTab("style") ? kitSec.d.sections.length : 0
                UiSection {
                    id: ks
                    required property int index
                    readonly property var d: kitSec.d.sections[index] || ({ title: "", rows: [] })
                    title: d.title
                    tip: H.tip(kitSec.d.tip)
                    shown: Kit.anyOf(ins.type, kitSec.c, d.parts) && (kitSec.one !== "back" || d.title === "Background") && (kitSec.one === "" || kitSec.one === "back" || d.title !== "Background")
                           && (d.rows || []).some(function (x) { return x.t === "empty" || Kit.rowOn(ins.type, kitSec.c, x) })
                    Repeater {
                        model: ks.d.rows
                        Loader {
                            id: kr
                            required property var modelData
                            width: parent ? parent.width : 280
                            visible: modelData.t === "empty" ? kitSec.one === "" : Kit.rowOn(ins.type, kitSec.c, modelData)
                            sourceComponent: modelData.t === "slider" ? rowSlider : modelData.t === "switch" ? rowSwitch : modelData.t === "choice" ? rowChoice : modelData.t === "empty" ? rowEmpty : rowDrop
                            readonly property string tip: H.tip(kitSec.d.tip)
                            readonly property var now: modelData.k && kitSec.mine ? Kit.get(ins.type, kitSec.c, modelData.k) : ""
                            readonly property var opts: (modelData.opts || []).map(function (o) { return { k: o.key, n: o.label } })
                            // the ones a still picture cannot show stay words
                            readonly property var pics: ["from", "against", "neutral", "second", "touch"].indexOf(modelData.k) >= 0 ? null : ins.kitPic(modelData.k)
                            Component { id: rowSlider; KitSlider { key: kr.modelData.k; label: kr.modelData.label; lo: kr.modelData.lo; hi: kr.modelData.hi; st: kr.modelData.st; fmt: kr.modelData.fmt; tip: kr.tip } }
                            Component { id: rowSwitch; UiSwitch { label: kr.modelData.label; hint: kr.modelData.hint || ""; tip: kr.tip; checked: kr.now === true; onToggled: (on) => ins.setKit(kr.modelData.k, on) } }
                            Component { id: rowChoice; UiChoice { cfgFor: kr.pics; label: kr.modelData.label; tip: kr.tip; options: kr.opts; current: "" + kr.now; onPicked: (k) => ins.setKit(kr.modelData.k, k) } }
                            Component { id: rowDrop; UiDropdown { cfgFor: kr.pics; label: kr.modelData.label; tip: kr.tip; options: kr.opts; current: "" + kr.now; onPicked: (k) => ins.setKit(kr.modelData.k, k) } }
                            Component { id: rowEmpty; UiSwitch { label: kr.modelData.label; hint: "Only here, until you pick something else"; tip: kr.tip; checked: Trip.showEmpty; onToggled: (on) => Trip.showEmpty = on } }
                        }
                    }
                }
            }
            // ---- the Volume widget (fdc2ui/VolumeWidget.qml, settings in VolDefaults.js) ----
            UiSection {
                id: volSec
                title: "Volume style"
                tip: H.tip("vol_style")
                shown: ins.isTab("style") && ins.type === "volume"
                open: true
                readonly property var c: ins.type === "volume" ? ins.cl() : ({})
                function g(k) { return VL.get(c, k) }
                function has(k) { return VL.uses(c, k) }
                function set(k, v) { var m = M.copy(ins.cl()); if (v === VL.standard(m, k)) delete m["vl_" + k]; else m["vl_" + k] = v; ins.put({ cluster: m }) }
                function withStyle(cl, k) { var m = M.copy(cl); VL.ofStyle.forEach(function (x) { delete m["vl_" + x] }); m.vl_style = k; return m }
                note: VL.labelOf(VL.styles, g("style"))
                UiTiles {
                    tip: H.tip("vol_style"); columns: 3
                    options: !(volSec.shown && ins.baseCfg.type === "volume") ? [] : VL.styles.map(function (o) {
                        return { k: o.key, n: o.label, cfg: ins.cfgWith({ cluster: volSec.withStyle(ins.bcl(), o.key), bare: true }) } })
                    current: volSec.g("style")
                    onPicked: (k) => { if (k !== current) ins.put({ cluster: volSec.withStyle(ins.cl(), k) }) }
                }
                UiDropdown { tip: H.tip("vol_style"); label: "Direction"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vl_dir", k) }) } }); width: parent.width; visible: volSec.has("dir")
                             options: VL.dirs.map(function (o) { return { k: o.key, n: o.label } }); current: volSec.g("dir"); onPicked: (k) => volSec.set("dir", k) }
            }
            UiSection {
                title: "Bar and glow"
                tip: H.tip("vol_look")
                shown: ins.isTab("style") && ins.type === "volume" && volSec.g("style") !== "buttons"
                VolSlider { key: "thick"; label: "Thickness"; lo: 0.4; hi: 1.6; st: 0.05; tip: H.tip("vol_look"); visible: volSec.has("thick"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                VolSlider { key: "segs"; label: volSec.g("style") === "knob" ? "Lights round it" : "How many pieces"; lo: 5; hi: 50; st: 1; tip: H.tip("vol_look"); visible: volSec.has("segs"); fmt: function (v) { return "" + Math.round(v) } }
                VolSlider { key: "gap"; label: "Gap between them"; lo: 0; hi: 0.8; st: 0.05; tip: H.tip("vol_look"); visible: volSec.has("gap"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                VolSlider { key: "round"; label: "Round corners"; lo: 0; hi: 1; st: 0.05; tip: H.tip("vol_look"); visible: volSec.has("round"); fmt: function (v) { return Math.round(v * 100) + " %" } }
                VolSlider { key: "glow"; label: "Glow"; lo: 0; hi: 1; st: 0.05; tip: H.tip("vol_look"); fmt: function (v) { return v < 0.01 ? "Off" : Math.round(v * 100) + " %" } }
                UiDropdown { tip: H.tip("vol_look"); label: "Handle"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vl_handle", k) }) } }); width: parent.width; visible: volSec.has("handle")
                             options: VL.handles.map(function (o) { return { k: o.key, n: o.label } }); current: volSec.g("handle"); onPicked: (k) => volSec.set("handle", k) }
                UiSwitch { tip: H.tip("vol_look"); label: "Scale marks"; checked: volSec.g("marks"); visible: volSec.has("marks"); onToggled: (on) => volSec.set("marks", on) }
                UiSwitch { tip: H.tip("vol_look"); label: "Blend into the loud colour"; hint: checked ? "Colours tab > Warnings > Loud colour" : ""; checked: volSec.g("blend"); onToggled: (on) => volSec.set("blend", on) }
                UiSwitch { tip: H.tip("vol_look"); label: "Change colour when loud"; hint: checked ? "Colours tab > Warnings > Loud colour" : ""; checked: volSec.g("loud"); onToggled: (on) => volSec.set("loud", on) }
                VolSlider { key: "loudat"; label: "Loud starts at"; lo: 30; hi: 95; st: 5; tip: H.tip("vol_look"); visible: volSec.g("loud"); fmt: function (v) { return Math.round(v) + " %" } }
            }
            UiSection {
                title: "What it shows"
                tip: H.tip("vol_parts")
                shown: ins.isTab("style") && ins.type === "volume"
                UiChoice { tip: H.tip("vol_parts"); label: "Number"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vl_num", k) }) } }); options: VL.numbers.filter(function (o) { return o.key !== "off" || volSec.g("style") !== "buttons" }).map(function (o) { return { k: o.key, n: o.label } })
                           current: volSec.g("num"); onPicked: (k) => volSec.set("num", k) }
                UiSwitch { tip: H.tip("vol_parts"); label: "Mute"; hint: volSec.g("style") === "bar" ? "Tap the speaker in the bar" : ""; checked: volSec.g("mute"); onToggled: (on) => volSec.set("mute", on) }
                UiSwitch { tip: H.tip("vol_parts"); label: "- and + buttons"; visible: volSec.g("style") !== "buttons"; checked: volSec.g("pm"); onToggled: (on) => volSec.set("pm", on) }
                UiSwitch { tip: H.tip("vol_parts"); label: "Source button"; hint: "FDC2 OS only. The Android app leaves it out."; checked: volSec.g("src"); onToggled: (on) => volSec.set("src", on) }
                UiChoice { tip: H.tip("vol_parts"); label: "Button look"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vl_look", k) }) } }); visible: volSec.g("pm") || volSec.g("src") || (volSec.g("mute") && volSec.g("style") !== "bar")
                           options: VL.looks.map(function (o) { return { k: o.key, n: o.label } }); current: volSec.g("look"); onPicked: (k) => volSec.set("look", k) }
            }
            UiSection {
                title: "How it works"
                tip: H.tip("vol_use")
                shown: ins.isTab("style") && ins.type === "volume"
                UiDropdown { tip: H.tip("vol_use"); label: "Touch"; width: parent.width; visible: volSec.has("touch")
                             options: VL.touches.map(function (o) { return { k: o.key, n: volSec.g("style") === "knob" && o.key === "drag" ? "Turn it" : o.label } }); current: volSec.g("touch"); onPicked: (k) => volSec.set("touch", k) }
                VolSlider { key: "step"; label: "One press of - or +"; lo: 1; hi: 20; st: 1; tip: H.tip("vol_use"); visible: volSec.g("pm"); fmt: function (v) { return Math.round(v) + " %" } }
                VolSlider { key: "max"; label: "Loudest it goes"; lo: 20; hi: 100; st: 5; tip: H.tip("vol_use"); fmt: function (v) { return Math.round(v) + " %" } }
            }
            // ---- S3v: the music visualiser (fdc2ui/Visualiser.qml, settings in VisDefaults.js) ----
            UiSection {
                id: visStyle
                title: "Visualiser style"
                tip: H.tip("vis_style")
                shown: ins.isTab("style") && ins.type === "visual"
                open: true
                readonly property var c: ins.type === "visual" ? ins.cl() : ({})
                function g(k) { return VD.get(c, k) }
                function set(k, v) { var m = M.copy(ins.cl()); if (v === VD.standard(m, k)) delete m["vz_" + k]; else m["vz_" + k] = v; ins.put({ cluster: m }) }
                note: VD.labelOf(VD.styles, g("style")) + ", " + (g("3d") ? "3D" : "2D")
                UiTiles { tip: H.tip("vis_style"); columns: 3
                          options: { if (!visStyle.shown || !visStyle.open) return []
                                     var out = [], base = ins.bcl()
                                     VD.styles.forEach(function (st) { VD.variants[st.key].forEach(function (v) {
                                         var m = M.copy(base); m.vz_style = st.key; m.vz_var = v.key
                                         out.push({ k: st.key + ":" + v.key, n: v.label, cfg: ins.cfgWith({ cluster: m }) }) }) })
                                     return out }
                          current: visStyle.g("style") + ":" + visStyle.g("var")
                          onPicked: (k) => { var p = k.split(":"), m = M.copy(ins.cl()); m.vz_style = p[0]; delete m.vz_var
                                             if (p[1] !== VD.standard(m, "var")) m.vz_var = p[1]; ins.put({ cluster: m }) } }
                UiChoice { tip: H.tip("vis_2d3d"); label: "Flat or deep"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vz_3d", k === "3d") }) } }); options: [{ k: "2d", n: "2D (flat, facing you)" }, { k: "3d", n: "3D (with depth)" }]
                            current: visStyle.g("3d") ? "3d" : "2d"; onPicked: (k) => visStyle.set("3d", k === "3d") }
            }
            UiSection {
                shown: ins.isTab("style") && ins.type === "visual"
                title: "Effect"; tip: H.tip("vis_effect")
                note: Math.round(visStyle.g("size") * 100) + " %"
                VisSlider { panel: ins; width: parent.width; key: "size"; label: "Effect size"; lo: 0.2; hi: 2.5; st: 0.05; tip: H.tip("vis_effect")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "depth"; label: "Depth"; lo: 0.1; hi: 3; st: 0.05; tip: H.tip("vis_effect")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "int"; label: "Intensity"; lo: 0.2; hi: 4; st: 0.05; tip: H.tip("vis_effect")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "smooth"; label: "Smoothing"; lo: 0; hi: 0.95; st: 0.05; tip: H.tip("vis_effect")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "count"; label: visStyle.g("style") === "sphere" ? "Lines round the ball" : "Bars across"; lo: 8; hi: 96; st: 1; tip: H.tip("vis_effect")
                            fmt: function (v) { return "" + Math.round(v) } }
                VisSlider { panel: ins; width: parent.width; key: "rows"; tip: H.tip("vis_rows")
                            readonly property bool histOnly: visStyle.g("style") === "terrain" || visStyle.g("style") === "lines"
                            label: histOnly ? "Lines back in time" : (visStyle.g("style") === "sphere" ? "Balls inside the ball" : (visStyle.g("var") === "ring" ? "Rings" : "Rows in depth"))
                            lo: histOnly ? 4 : 1; hi: 64; st: 1
                            visible: histOnly || ((visStyle.g("style") === "bars" || visStyle.g("style") === "sphere") && visStyle.g("3d"))
                            fmt: function (v) { var n = Math.round(v); return histOnly || visStyle.g("style") === "sphere" || visStyle.g("var") === "ring" ? "" + n : n + " x " + Math.round(visStyle.g("count")) } }
                UiDropdown { tip: H.tip("vis_rows"); label: "The rows behind show"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vz_rowmode", k) }) } }); width: parent.width
                             visible: (visStyle.g("style") === "bars" || visStyle.g("style") === "sphere") && visStyle.g("3d") && visStyle.g("rows") > 1
                             options: VD.rowModes.map(function (o) { return { k: o.key, n: o.label } }); current: visStyle.g("rowmode")
                             onPicked: (k) => visStyle.set("rowmode", k) }
                VisSlider { panel: ins; width: parent.width; key: "speed"; label: "Roll speed"; lo: 0.1; hi: 3; st: 0.05; tip: H.tip("vis_effect")
                            visible: visStyle.g("style") === "terrain" || visStyle.g("style") === "lines" || visStyle.g("rowmode") === "time"
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
            }
            UiSection {
                shown: ins.isTab("style") && ins.type === "visual"
                title: "Lines and glow"; tip: H.tip("vis_look")
                note: visStyle.g("lw") + " px"
                VisSlider { panel: ins; width: parent.width; key: "lw"; label: "Line thickness"; lo: 0.5; hi: 8; st: 0.25; tip: H.tip("vis_look")
                            fmt: function (v) { return v.toFixed(2) + " px" } }
                VisSlider { panel: ins; width: parent.width; key: "gap"; label: "Gap between bars"; lo: 0; hi: 0.9; st: 0.05; tip: H.tip("vis_look")
                            visible: visStyle.g("style") === "bars"; fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "glow"; label: "Glow"; lo: 0; hi: 1; st: 0.05; tip: H.tip("vis_look")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                VisSlider { panel: ins; width: parent.width; key: "fog"; label: "Far parts fade"; lo: 0; hi: 1; st: 0.05; tip: H.tip("vis_look")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                UiDropdown { tip: H.tip("vis_look"); label: "Colour by"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "vz_colby", k) }) } }); width: parent.width
                             options: VD.colourBy.map(function (o) { return { k: o.key, n: o.label } }); current: visStyle.g("colby")
                             onPicked: (k) => visStyle.set("colby", k) }
                UiSwitch { tip: H.tip("vis_look"); label: "Grows both ways from the middle"; checked: visStyle.g("mirror")
                           visible: visStyle.g("style") === "bars" || visStyle.g("style") === "lines"; onToggled: (on) => visStyle.set("mirror", on) }
                UiSwitch { tip: H.tip("vis_look"); label: "Front lines hide the ones behind"; checked: visStyle.g("hide")
                           visible: visStyle.g("style") !== "bars"; onToggled: (on) => visStyle.set("hide", on) }
                UiSwitch { tip: H.tip("vis_look"); label: "Floor grid (3D)"; checked: visStyle.g("floor"); visible: visStyle.g("3d")
                           onToggled: (on) => visStyle.set("floor", on) }
                UiSwitch { tip: H.tip("vis_look"); label: "Smooth edges"; checked: visStyle.g("aa"); onToggled: (on) => visStyle.set("aa", on) }
            }
            UiSection {
                shown: ins.isTab("style") && ins.type === "visual"
                title: "Sound"; tip: H.tip("vis_source")
                note: VD.labelOf(VD.sources, visStyle.g("src"))
                UiSwitch { tip: H.tip("vis_idle"); label: "Gentle motion when silent"; checked: visStyle.g("idle"); onToggled: (on) => visStyle.set("idle", on) }
                UiSwitch { tip: H.tip("vis_bands"); label: "Custom Hz bands"; hint: visStyle.g("bands") ? "Each band moves its own part" : "Off: the whole sound moves it"
                           checked: visStyle.g("bands"); onToggled: (on) => visStyle.set("bands", on) }
                Column {
                    width: parent.width; spacing: S.sp2; visible: visStyle.g("bands")
                    Repeater {
                        model: visStyle.g("bands") ? [1, 2, 3] : []
                        Column {
                            id: bandCol
                            required property int modelData
                            readonly property string p: "b" + modelData
                            width: visStyle.width - 24; spacing: S.sp1
                            UiSwitch { tip: H.tip("vis_bands"); label: "Band " + bandCol.modelData; checked: visStyle.g(bandCol.p + "on")
                                       hint: Math.round(visStyle.g(bandCol.p + "from")) + " to " + Math.round(visStyle.g(bandCol.p + "to")) + " Hz moves "
                                             + VD.labelOf(VD.actions, visStyle.g(bandCol.p + "act")).toLowerCase()
                                       onToggled: (on) => visStyle.set(bandCol.p + "on", on) }
                            UiDropdown { tip: H.tip("vis_bands"); label: "What it moves"; width: parent.width; visible: visStyle.g(bandCol.p + "on")
                                         options: VD.actions.map(function (o) { return { k: o.key, n: o.label } }); current: visStyle.g(bandCol.p + "act")
                                         onPicked: (k) => visStyle.set(bandCol.p + "act", k) }
                            VisSlider { panel: ins; width: parent.width; key: bandCol.p + "from"; label: "From"; lo: 20; hi: 16000; st: 10; tip: H.tip("vis_bands")
                                        visible: visStyle.g(bandCol.p + "on"); fmt: function (v) { return Math.round(v) + " Hz" } }
                            VisSlider { panel: ins; width: parent.width; key: bandCol.p + "to"; label: "To"; lo: 20; hi: 16000; st: 10; tip: H.tip("vis_bands")
                                        visible: visStyle.g(bandCol.p + "on"); fmt: function (v) { return Math.round(v) + " Hz" } }
                        }
                    }
                    Text { width: visStyle.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; visible: visStyle.g("bands")
                           text: "20-150 Hz is the bass drum and bass, 150-2000 Hz voices and most instruments, 4000-16000 Hz hi-hats and cymbals." }
                }
                Column {
                    width: parent.width; spacing: S.sp1
                    Text { text: "Listens to"; color: S.text; font.pixelSize: S.fs }
                    UiSegment { tip: H.tip("vis_source"); width: parent.width; options: VD.sources.map(function (o) { return { k: o.key, n: o.label } })
                                current: visStyle.g("src"); onPicked: (k) => visStyle.set("src", k) }
                    Text { width: visStyle.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: "The Studio plays made-up demo music so you can see it move. The car hears what is playing (or the microphone); it can be changed there too, in the widget's settings." }
                }
            }
            UiSection {
                id: visView
                title: "3D view"
                tip: H.tip("vis_view")
                shown: ins.isTab("layout") && ins.type === "visual"
                readonly property var c: ins.type === "visual" ? ins.cl() : ({})
                note: VD.get(c, "3d") ? "turn " + Math.round(VD.get(c, "yaw")) + "°, tilt " + Math.round(VD.get(c, "pitch")) + "°" : "zoom " + Math.round(VD.get(c, "zoom") * 100) + " %"
                VisSlider { panel: ins; width: parent.width; key: "yaw"; label: "Turn"; lo: -180; hi: 180; st: 0.5; tip: H.tip("vis_view"); visible: VD.get(visView.c, "3d")
                            fmt: function (v) { return v.toFixed(1) + "°" } }
                VisSlider { panel: ins; width: parent.width; key: "pitch"; label: "Tilt"; lo: -30; hi: 85; st: 0.5; tip: H.tip("vis_view"); visible: VD.get(visView.c, "3d")
                            fmt: function (v) { return v.toFixed(1) + "°" } }
                VisSlider { panel: ins; width: parent.width; key: "spin"; label: "Turns by itself"; lo: -90; hi: 90; st: 1; tip: H.tip("vis_view")
                            visible: VD.get(visView.c, "3d") || VD.get(visView.c, "style") === "sphere"
                            fmt: function (v) { return v === 0 ? "Off" : Math.round(v) + "° a second" } }
                VisSlider { panel: ins; width: parent.width; key: "zoom"; label: "Zoom"; lo: 0.3; hi: 3; st: 0.02; tip: H.tip("vis_view")
                            fmt: function (v) { return Math.round(v * 100) + " %" } }
                UiButton { label: "Back to the standard view"; tip: H.tip("vis_view")
                           visible: ["vz_yaw", "vz_pitch", "vz_spin", "vz_zoom"].some(function (k) { return visView.c[k] !== undefined })
                           onClicked: { var m = M.copy(ins.cl()); ["vz_yaw", "vz_pitch", "vz_spin", "vz_zoom"].forEach(function (k) { delete m[k] }); ins.put({ cluster: m }) } }
                Text { width: visView.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Or drag the preview at the top of this panel to look round it (the wheel zooms); it keeps the view you leave it at. In the car you can drag it too. The widget itself moves, resizes and tilts like any item, above. These turn the camera inside it." }
            }
            UiSection {
                id: zScene
                title: "Model scene"
                tip: H.tip("zcplace")
                shown: ins.isTab("layout") && ins.type === "zcar"
                // everything at once (each part keeps its own place inside it), then each part that is on
                readonly property var places: {
                    if (ins.type !== "zcar") return []
                    var out = [], c = ins.cl()
                    Z.shownSlots(c, ({})).forEach(function (sl) {
                        Z.stackKeys(c, ({}), sl.k).forEach(function (k) {
                            var s = Z.slot(k), d = Z.depthOf(k), base = Z.baseOf(k)
                            var on = base === "model" ? ins.zcGet("model_on") === true : (d > 1 || ins.zcGet(k + "_on") === true)
                            if (!on) return
                            var nm = Z.slotName(sl) + (d > 1 ? " (" + d + ")" : "")
                            if (s && s.sides === true) {
                                if (ins.zcGet(k + "_left") === true) out.push({ slot: k + "_left", item: k, n: nm + ": left side" })
                                if (ins.zcGet(k + "_right") === true) out.push({ slot: k + "_right", item: k, n: nm + ": right side" })
                            } else out.push({ slot: k, item: k, n: nm })
                        })
                    })
                    return out
                }
                note: places.length + 1 + " parts"
                PlaceSliders { insp: ins; slotKey: "scene"; title: "Everything at once" }
                Repeater {
                    model: zScene.places
                    PlaceSliders {
                        required property var modelData
                        insp: ins; slotKey: modelData.slot; itemKey: modelData.item; title: modelData.n
                    }
                }
            }

            // ================================================================ ITEM: a code widget: its own settings, from its widget.json
            UiSection {
                id: cwSec
                title: "Widget settings"; open: true
                tip: H.tip("mywidgets")
                shown: ins.isTab("style") && ins.type === "custom"
                readonly property var info: { var st = CodeWidgets.stamp; return ins.type === "custom" ? CodeWidgets.info(ins.cl().wid || "") : ({}) }
                note: info.name || ins.cl().wid || ""
                readonly property bool ok: info.allowed === true && info.problem === ""
                Text { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs
                       text: cwSec.info.id === undefined ? "This widget is not in your widgets folder." : (cwSec.info.problem !== "" ? cwSec.info.problem : (cwSec.info.about || "")) }
                UiSwitch { visible: cwSec.info.id !== undefined && cwSec.info.problem === ""; label: "Theme widgets"; hint: "Runs code that comes in a theme or widget. It gets no network and no files of yours"
                           tip: H.tip("mywidgets"); checked: CodeWidgets.all || cwSec.ok; onToggled: (on) => CodeWidgets.all = on }
                Repeater {
                    model: cwSec.ok && cwSec.shown ? (cwSec.info.settings || []) : []
                    Column {
                        id: cws
                        required property var modelData
                        readonly property string key: "cw_" + modelData.k
                        readonly property var now: ins.cl()[key] !== undefined && ins.cl()[key] !== "" ? ins.cl()[key] : modelData.std
                        function use(v) { ins.setCl(key, v === modelData.std ? "" : v) }
                        width: cwSec.width - 24; spacing: S.sp1
                        Loader {
                            width: parent.width
                            sourceComponent: ({ number: numC, "switch": swC, choice: chC, colour: coC })[cws.modelData.kind] || null
                        }
                        Component { id: swC; UiSwitch { label: cws.modelData.n; tip: H.tip("mywidgets"); checked: cws.now === true; onToggled: (on) => { if (on === (cws.modelData.std === true)) ins.setCl(cws.key, ""); else ins.setCl(cws.key, on) } } }
                        Component { id: chC; UiChoice { label: cws.modelData.n; tip: H.tip("mywidgets"); options: cws.modelData.options || []; current: "" + cws.now; onPicked: (k) => cws.use(k) } }
                        Component { id: numC; UiSlider {
                            readonly property real lo: Number(cws.modelData.from) || 0
                            readonly property real hi: Math.max(lo + 1e-6, Number(cws.modelData.to) || 100)
                            readonly property real st: Number(cws.modelData.step) > 0 ? Number(cws.modelData.step) : 1
                            from: lo; to: hi; stepBy: st; std: Number(cws.modelData.std) || 0
                            label: cws.modelData.n; tip: H.tip("mywidgets")
                            value: (Number(cws.now) - lo) / (hi - lo); valueText: Number(cws.now) + (cws.modelData.unit ? " " + cws.modelData.unit : "")
                            function at(x) { return Math.round(Math.max(lo, Math.min(hi, lo + Math.round(x * (hi - lo) / st) * st)) * 1000) / 1000 }
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), cws.key, at(x)) }
                            onReleased: (x) => { ins.tryProps = null; cws.use(at(x)) } } }
                        Component { id: coC; Column {
                            id: coCol
                            property bool open: false
                            width: cws.width; spacing: S.sp1
                            UiButton { label: cws.modelData.n; icon: "\u25A0"; tip: H.tip("mywidgets"); active: coCol.open; onClicked: coCol.open = !coCol.open }
                            ColourPicker { visible: coCol.open; value: "" + cws.now; onChanging: (c) => ins.tryProps = { cluster: M.with1(ins.cl(), cws.key, "" + c) }; onPicked: (c) => { ins.tryProps = null; cws.use("" + c) } } } }
                    }
                }
            }
            // ================================================================ ITEM: the app window
            UiSection {
                id: awSec
                title: "Before an app is open"; open: true
                tip: H.tip("appwindow")
                shown: ins.isTab("style") && ins.type === "carplay"
                note: ({ icon: "Icon", none: "Nothing" })[ins.cl().aw_show || ""] || "List of apps"
                UiChoice { tip: H.tip("appwindow"); label: "Show"; cfgFor: ins.clPic("aw_show", "apps"); width: parent.width
                           options: [{ k: "apps", n: "List of apps" }, { k: "icon", n: "One icon" }, { k: "none", n: "Nothing" }]
                           current: ins.cl().aw_show || "apps"; onPicked: (k) => ins.setCl("aw_show", k) }
                UiSwitch { tip: H.tip("appwindow"); label: "Heading"; checked: ins.cl().aw_head !== false; onToggled: (on) => ins.setCl("aw_head", on ? "" : false) }
                UiSwitch { tip: H.tip("appwindow"); label: "App names"; checked: ins.cl().aw_names !== false; onToggled: (on) => ins.setCl("aw_names", on ? "" : false) }
                UiSlider { from: 50; to: 200; stepBy: 5; std: 100; tip: H.tip("appwindow"); label: "Icon size"; width: parent.width
                           readonly property real now: ins.cl().aw_size !== undefined ? Number(ins.cl().aw_size) : 1
                           value: (now - 0.5) / 1.5; valueText: Math.round(now * 100) + " %"
                           function at(x) { return Math.round((0.5 + x * 1.5) * 20) / 20 }
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "aw_size", at(x)) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("aw_size", at(x) === 1 ? "" : at(x)) } }
                UiSlider { from: 0; to: 20; stepBy: 1; std: 5; tip: H.tip("appwindow"); label: "Room inside the edge"; width: parent.width
                           readonly property real now: ins.cl().aw_pad !== undefined ? Number(ins.cl().aw_pad) : 0.05
                           value: now / 0.2; valueText: Math.round(now * 100) + " %"
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "aw_pad", Math.round(x * 20) / 100) }
                           onReleased: (x) => { ins.tryProps = null; var n = Math.round(x * 20) / 100; ins.setCl("aw_pad", n === 0.05 ? "" : n) } }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Its shape, corners and edge: Card tab. Its background, outline and text colours: Colours tab. An open app fills that shape." }
            }
            UiHead { text: "Shape"; shown: ins.isTab("style") && ins.gauge }
            // ================================================================ ITEM: gauge type
            UiSection {
                id: typeSec
                title: "Gauge type"; open: true
                tip: H.tip("type")
                shown: ins.isTab("style") && ins.gauge
                note: ins.item && ins.gauge ? M.typeList[M.typeIndex(ins.item)].n : ""
                UiTiles {
                    columns: 3; tip: H.tip("type")
                    options: !(ins.gauge && ins.curTab === "style" && typeSec.open) ? [] : M.typeList.map(function (t, i) { return { t: t, i: i } })
                             .filter(function (o) { return !o.t.rpm || ins.type === "rpm" })          // S3k: Shift lights is for the RPM gauge only
                             .map(function (o) {
                                 var b = ins.baseCfg, w = M.withType(b.type !== undefined ? b : ({ type: "rpm" }), o.i)
                                 return { k: "" + o.i, n: o.t.n, cfg: { id: "type_pv_" + o.i, type: ins.type, style: w.style, region: "free", bare: true, shape: "",
                                          cluster: w.cluster, palette: b.palette || "", cols: b.cols || ({}), lim: b.lim || ({}), txt: ({}),
                                          testv: b.testv !== undefined ? b.testv : "", x: 0, y: 0, w: 1, h: 1, z: 0 } } })
                    current: ins.item && ins.gauge ? "" + M.typeIndex(ins.item) : ""
                    onPicked: (k) => ins.tryOrUse("type:" + k, M.withType(ins.item, parseInt(k)))
                }
                // S3k: the Bar lies down or stands upright (every bar shape turns with it)
                UiSwitch {
                    visible: ins.item !== null && M.isBarStyle(ins.item)
                    width: parent.width
                    label: "Upright"; hint: checked ? "Stands on its end, fills bottom to top" : "Lies down, fills left to right"
                    tip: H.tip("barup")
                    checked: ins.item !== null && M.barUp(ins.item)
                    onToggled: (on) => { ins.clearTry(); ins.put(M.withBarUp(ins.item, on)) }
                }
            }
            ShapePanel { insp: ins; shown: ins.isTab("style") && ins.gauge && (ins.isPath || M.canShape(ins.item)) }
            // the G-meter's own style comes first, as every part's does
            component PartSection: UiSection {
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
            Repeater {
                model: designSec.shownHere && !ins.gauge && designSec.firstKeys !== "" ? designSec.firstKeys.split(",") : []
                PartSection { open: true }
            }
            LinePanel { insp: ins; part: "line"; shown: ins.isTab("style") && ins.isPath }
            LinePanel { insp: ins; part: "scale"; shown: ins.isTab("style") && ins.isPath }
            UiHead { text: "Design"; shown: ins.isTab("style") && ins.gauge }
            // ================================================================ gauges and G-force: what it shows
            UiSection {
                title: "What it shows"
                tip: H.tip("tab_text")
                shown: ins.isTab("style") && ins.textParts && (ins.cl().only || "") === ""
                note: (ins.txt().val !== false ? "Number" : "") + (ins.txt().val !== false && M.labelMode(ins.item || ({})) !== "off" ? " and label" : M.labelMode(ins.item || ({})) !== "off" ? "Label" : "")
                UiSwitch { tip: H.tip("tab_text"); label: "Number"; checked: ins.txt().val !== false; onToggled: (on) => ins.setTxt("val", on ? "" : false) }
                UiChoice { tip: H.tip("tab_text");
                    label: "Label"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ txt: M.with1(ins.baseCfg.txt || ({}), "lab", k === "off" ? false : k === "icon" ? "icon" : "") }) } })
                    options: M.labelIconOk(ins.type) ? [{ k: "text", n: "Text" }, { k: "icon", n: "Icon" }, { k: "off", n: "Off" }] : [{ k: "text", n: "Text" }, { k: "off", n: "Off" }]
                    current: ins.item ? M.labelMode(ins.item) : "text"
                    onPicked: (k) => ins.setTxt("lab", k === "off" ? false : (k === "icon" ? "icon" : ""))
                }
                UiChoice { tip: H.tip("gfpart"); visible: ins.type === "gforce" && ins.txt().val !== false; label: "The number is"; cfgFor: ins.clPic("gf_num", ""); options: [{ k: "", n: "G now" }, { k: "both", n: "Side and forward" }, { k: "peak", n: "The most" }]
                           current: ins.cl().gf_num || ""; onPicked: (k) => ins.setCl("gf_num", k) }
                LayerSteps { insp: ins; part: "text"; label: "Text layer"; visible: ins.gauge }      // S3k
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Where they sit and how big they are: Move and size tab > Move the parts." }
                UiButton { tip: H.tip("resetdesign"); visible: ins.gauge; label: "Reset design"; onClicked: { ins.clearTry(); ins.put({ cluster: ({}) }) } }
            }
            UiSection {
                id: gfSec
                title: "Scale and dot"
                tip: H.tip("gfpart")
                shown: ins.isTab("style") && ins.type === "gforce" && ["", "body"].indexOf(ins.cl().only || "") >= 0
                component GfSlider: VisSlider { panel: ins; width: parent.width; pre: "gf_"; tip: H.tip("gfpart")
                    readonly property var std_: ({ max: 1, dot: 1, tail: 17 })
                    getv: function (c, k) { var v = c["gf_" + k]; return v === undefined || v === "" ? std_[k] : v }
                    stdv: function (c, k) { return std_[k] } }
                GfSlider { key: "max"; label: "The edge is"; lo: 0.4; hi: 2; st: 0.1; fmt: function (v) { return v.toFixed(1) + " G" } }
                GfSlider { key: "dot"; label: "Dot size"; lo: 0.5; hi: 2; st: 0.05; fmt: function (v) { return Math.round(v * 100) + " %" } }
                GfSlider { key: "tail"; label: "Trail behind it"; lo: 0; hi: 40; st: 1; fmt: function (v) { return v < 0.5 ? "Off" : "" + Math.round(v) } }
                UiSwitch { tip: H.tip("gfpart"); label: "Mark the most so far"; checked: ins.cl().gf_peak === true; onToggled: (on) => ins.setCl("gf_peak", on ? true : "") }
            }
            // ================================================================ ITEM: design (one part open at a time)
            // ---- S3v: what each face effect follows: the gauge's shape (standard), only its band, or the whole box ----
            // ================================================================ ITEM: design parts
            // S3e: each design part is its own drop-down, on the same level as Gauge type (they used to be a list
            // inside one "Design" section that swapped to the part's page). Each opens to its styles as pictures.
            Item {
                id: designSec
                visible: false
                readonly property bool shownHere: ins.isTab("style") && (ins.gauge || ins.type === "gforce")
                readonly property var catalogue: Theme.clusterParts()
                readonly property var groups: ins.baseCfg.type !== undefined && ins.curTab === "style" && (ins.gauge || ins.type === "gforce") ? M.partGroups(ins.baseCfg, catalogue, Theme.clusterGroups()) : []
                // every part this gauge shape uses, in the order you build it: how it is made, its scale, needle and face,
                // then (after your pictures and the layout) the finish and the effects.
                // S3e: the angled path's style is how its bar is built (slits, blocks ...), not a colour run
                readonly property bool isStep: ins.item !== null && ins.gauge && M.gaugeComp(ins.item) === "step"
                // S3g: settings that belong to another part sit inside that part's section (the pattern's layer inside
                // Face pattern, the shift lights' side and number inside Shift lights), not as sections of their own
                readonly property var subOf: ({})      // S3k: the shift lights have their own settings block (shiftBox)
                function subRows(k) { var a = subOf[k] || [], out = []
                                      for (var i = 0; i < groups.length; ++i) if (a.indexOf(groups[i].key) >= 0) out.push(groups[i])
                                      return out }
                readonly property var rows: (isStep ? [{ key: "stepbar", label: "Path style", options: M.stepBars }] : [])
                                            .concat(groups.filter(function (g) { return ["bglayer", "shiftside", "shiftqty"].indexOf(g.key) < 0 }))
                readonly property var firstOrder: ["dialf", "wingv", "arcv", "twinv", "stepbar", "pathv", "barv", "graphv", "minv", "digv", "textv", "bartrack", "barmarks", "gdesign", "scale", "needle", "bg"]
                readonly property var lastOrder: ["bezel", "depth", "glass", "vignette", "glow", "texture", "shimmer", "trail", "peak", "shift", "startup"]
                function run(order, rest) { var ks = rows.map(function (r) { return r.key }), out = order.filter(function (k) { return ks.indexOf(k) >= 0 })
                                            if (rest) out = out.concat(ks.filter(function (k) { return firstOrder.indexOf(k) < 0 && lastOrder.indexOf(k) < 0 }))
                                            return out.join(",") }
                readonly property string firstKeys: run(ins.item && ins.item.style === "shift" ? ["shift"] : firstOrder, false)
                readonly property string lastKeys: run(ins.item && ins.item.style === "shift" ? lastOrder.filter(function (k) { return k !== "shift" }) : lastOrder, true)
                // the two Repeaters below follow only which parts there are, so using a style does not close the open one
                function rowFor(k) { for (var i = 0; i < rows.length; ++i) if (rows[i].key === k) return rows[i]; return { key: k, label: "", options: [] } }
                function currentLabel(r) {
                    var v = M.partValue(ins.item, r.key)
                    if (r.key === "bg" && GL.faced(ins.cl())) return ins.cl().mo.dface.mat_name || (Mat.get(ins.cl().mo.dface.mat || "") || { n: "Rim" }).n
                    if (r.key === "bg" && v === "picture") return "Picture"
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
                        // the face: a pattern, or a texture or material
                        readonly property bool matOk: row.key === "bg" && ins.gauge && (ins.madePieces.indexOf("dface") >= 0 || ins.madePieces.indexOf("strip") >= 0)
                        readonly property bool matNow: matOk && Object.keys(ins.moOf(ins.cl(), ins.madePieces.indexOf("dface") >= 0 ? "dface" : "strip")).length > 0
                        property string pickShow: ""
                        readonly property string show: !matOk ? "pat" : pickShow !== "" ? pickShow : matNow ? "mat" : "pat"
                        UiSegment { visible: ed.matOk; width: ed.width; options: [{ k: "mat", n: "Material" }, { k: "pat", n: "Pattern" }]; current: ed.show; tip: H.tip("facematerial"); onPicked: (k) => ed.pickShow = k }
                        MatFold {                // your textures, and the materials, as the face
                            visible: ed.row.key === "bg" && ins.gauge && ed.show === "mat" && (ins.madePieces.indexOf("dface") >= 0 || ins.madePieces.indexOf("strip") >= 0); open: true; plain: true; insp: ins; ready: visible; tip: H.tip("facematerial")
                            label: "Materials and textures"; none: "None"; now: ins.moOf(ins.cl(), pc)
                            readonly property string pc: ins.madePieces.indexOf("dface") >= 0 ? "dface" : "strip"      // a bar gauge: the bar itself
                            cfgOf: function (o) { var c = M.copy(ins.bcl()); if (pc === "dface") delete c.bg; return ins.cfgWith({ cluster: ins.moWith(c, pc, M.withAll(ins.noMat, o)) }) }
                            put: function (o, live) { var p = M.withAll({}, o); for (var x in ins.noMat) if (p[x] === undefined) p[x] = ""
                                if (live) ins.tryProps = { cluster: ins.moWith(ins.cl(), pc, p) }; else { ins.tryProps = null; ins.setMo(pc, p) } }
                        }
                        // S3: every style as a picture in one grid (the family shows when you point at a tile)
                        UiTiles { tip: H.tip("design");
                            id: partTiles
                            visible: ed.show === "pat"
                            readonly property string part: ed.row.key
                            function clFor(k) {
                                var def = M.partDefault[part] || ""
                                var c = M.with1(ins.bcl(), part, k === def ? "" : k)
                                return part === "bg" && c.mo && c.mo.dface ? ins.moWith(c, "dface", ins.noFace) : c          // a pattern takes the place of a material
                            }
                            columns: ["vignette", "glow", "glass", "shimmer", "depth", "texture", "trail", "peak", "startup"].indexOf(part) >= 0 ? 2 : 3       // effects are easier to see bigger
                            options: ed.show !== "pat" ? [] : ed.row.options.filter(function (op) { return !(part === "shift" && op.key === "off" && ins.item && ins.item.style === "shift") }).map(function (op) {
                                return { k: op.key, n: op.label, h: op.family !== "" ? op.family : "Standard",
                                         cfg: ins.cfgWith({ cluster: partTiles.clFor(op.key) }, partTiles.moves ? { loopdemo: true } : {}) } })
                            // S3g: parts that move play on a loop in their thumbnails while this section is open
                            readonly property bool moves: ["startup", "shimmer", "shift", "trail", "peak", "stepbar", "warn", "flash", "graphv"].indexOf(part) >= 0
                            current: part === "bg" && GL.faced(ins.cl()) ? "-" : M.partValue(ins.item, part)
                            trying: { var t = ins.tryTag; return t.indexOf("part:" + part + "|") === 0 ? t.split("|")[1] : "" }
                            onPicked: (k) => { if (k === current) return; ins.tryOrUse("part:" + part + "|" + k, { cluster: clFor(k) }) }
                        }
                        // S3g: the part's own extra settings (e.g. the pattern's layer) and, for every effect, its layer
                        readonly property bool faced: ed.row.key === "bg" && GL.faced(ins.cl())
                        readonly property bool partOn: faced || ins.item !== null && ["off", "none", "plain", ""].indexOf(M.partValue(ins.item, ed.row.key)) < 0
                        Repeater {
                            model: ed.partOn ? designSec.subRows(ed.row.key) : []
                            UiChoice {
                                required property var modelData
                                width: ed.width
                                label: modelData.label; tip: H.tip("design"); cfgFor: ins.clPic(modelData.key, M.partDefault[modelData.key] || "")
                                options: modelData.options.map(function (op) { return { k: op.key, n: op.label } })
                                current: M.partValue(ins.item, modelData.key)
                                onPicked: (k) => { var d = M.partDefault[modelData.key] || ""; ins.setCl(modelData.key, k === d ? "" : k) }
                            }
                        }
                        // S3k: the shift lights' own settings (only once they are on)
                        Column {
                            id: shiftBox
                            visible: ed.row.key === "shift" && ed.partOn
                            width: ed.width; spacing: S.sp1
                            readonly property bool strip: ins.item !== null && ins.item.style === "shift"
                            function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" ? Number(c[k]) : d }
                            readonly property string fill: ins.cl().sh_fill || ({ travel: "travel", solo: "solo" })[ins.cl().shiftqty || ""] || "up"
                            readonly property real lo: ins.item ? M.limVal(ins.item, "min", ins.limUnit) : 0
                            readonly property real sp: { if (!ins.item) return 6500; var a = M.limVal(ins.item, "shift", ins.limUnit)
                                                         return a > 0 ? a : Math.max(lo + 100, M.limVal(ins.item, "red", ins.limUnit)) }
                            readonly property int stdN: ({ leds: 12, bar: 24, ribbon: 60, ticks: 20, beacon: 40, hex: 14, chev: 16 })[ins.cl().shift || "leds"] || 12
                            UiChoice { tip: H.tip("shiftlights"); visible: shiftBox.strip; label: "Laid out in"; cfgFor: ins.clPic("sh_form", ""); width: parent.width
                                       options: [{ k: "", n: "A straight line" }, { k: "arc", n: "An arc" }]
                                       current: ins.cl().sh_form || ""; onPicked: (k) => ins.setCl("sh_form", k) }
                            UiChoice { tip: H.tip("shiftfill"); label: "How they come on"; cfgFor: ins.clPic("sh_fill", "up"); width: parent.width
                                       options: [{ k: "up", n: "One after another" }, { k: "ends", n: "From both ends" }, { k: "centre", n: "From the middle" },
                                                 { k: "travel", n: "One light travels" }, { k: "solo", n: "One light, changing colour" }]
                                       current: shiftBox.fill
                                       onPicked: (k) => { var c = M.with1(ins.cl(), "sh_fill", k === "up" ? "" : k); delete c.shiftqty; ins.clearTry(); ins.put({ cluster: c }) } }
                            UiSlider { from: 2; to: 60; stepBy: 1; std: shiftBox.stdN; tip: H.tip("shiftlights"); visible: shiftBox.fill !== "solo"; label: "How many lights"; width: parent.width
                                       readonly property int n: Math.round(shiftBox.v("sh_n", shiftBox.stdN))
                                       value: (n - 2) / 58; valueText: "" + n
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_n", Math.round(2 + x * 58)) }
                                       onReleased: (x) => { ins.tryProps = null; var c = M.with1(ins.cl(), "sh_n", Math.round(2 + x * 58)); delete c.shiftqty; ins.put({ cluster: c }) } }
                            UiSlider { from: shiftBox.lo; to: shiftBox.lo + (shiftBox.sp - shiftBox.lo) * 0.98; stepBy: 50; std: shiftBox.lo + (shiftBox.sp - shiftBox.lo) * t0; tip: H.tip("shiftlights"); label: "First light comes on at"; width: parent.width
                                       readonly property real t0: ({ leds: 0.55, ticks: 0.5, beacon: 0.7 })[ins.cl().shift || "leds"] || 0.45
                                       readonly property real now: shiftBox.v("sh_from", shiftBox.lo + (shiftBox.sp - shiftBox.lo) * t0)
                                       value: (now - shiftBox.lo) / Math.max(1, (shiftBox.sp - shiftBox.lo) * 0.98); valueText: Math.round(now) + " rpm"
                                       function at(x) { return Math.round((shiftBox.lo + x * (shiftBox.sp - shiftBox.lo) * 0.98) / 50) * 50 }
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_from", at(x)) }
                                       onReleased: (x) => { ins.tryProps = null; ins.setCl("sh_from", at(x)) } }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                                   text: "They all reach the end at the shift point: " + Math.round(shiftBox.sp) + " rpm (Data tab, \"Shift lights flash at\")." }
                            UiChoice { tip: H.tip("shiftlights"); visible: !shiftBox.strip; label: "Where they sit"; cfgFor: ins.clPic("sh_place", ""); width: parent.width
                                       options: [{ k: "", n: "Each at its own rpm" }, { k: "even", n: "Spread over the whole scale" }]
                                       current: ins.cl().sh_place || ""; onPicked: (k) => ins.setCl("sh_place", k) }
                            UiChoice { tip: H.tip("shiftlights"); visible: !shiftBox.strip; label: "Edge"; cfgFor: ins.clPic("shiftside", "outer"); width: parent.width
                                       options: [{ k: "outer", n: "Outer edge" }, { k: "inner", n: "Inner edge" }]
                                       current: ins.cl().shiftside || "outer"; onPicked: (k) => ins.setCl("shiftside", k === "outer" ? "" : k) }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                                   text: "Their size and distance: Move and size tab > Part sizes." }       // S3v
                            UiSlider { from: 0; to: 100; stepBy: 1; std: 70; tip: H.tip("shiftcolours"); label: "Middle colour from"; width: parent.width
                                       value: shiftBox.v("sh_mid", 0.7); valueText: Math.round(shiftBox.v("sh_mid", 0.7) * 100) + " % of the way"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_mid", Math.round(x * 100) / 100) }
                                       onReleased: (x) => { ins.tryProps = null; ins.setCl("sh_mid", Math.round(x * 100) / 100) } }
                            UiSlider { from: 0; to: 100; stepBy: 1; std: 85; tip: H.tip("shiftcolours"); label: "Last colour from"; width: parent.width
                                       value: shiftBox.v("sh_high", 0.85); valueText: Math.round(shiftBox.v("sh_high", 0.85) * 100) + " % of the way"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_high", Math.round(x * 100) / 100) }
                                       onReleased: (x) => { ins.tryProps = null; ins.setCl("sh_high", Math.round(x * 100) / 100) } }
                            UiChoice { tip: H.tip("shiftflash"); label: "At the shift point"; width: parent.width
                                       options: [{ k: "", n: "All flash" }, { k: "off", n: "Stay lit" }]
                                       current: ins.cl().sh_flash || ""; onPicked: (k) => ins.setCl("sh_flash", k) }
                            UiSlider { from: 1; to: 15; stepBy: 0.5; std: 4.5; tip: H.tip("shiftflash"); visible: (ins.cl().sh_flash || "") !== "off"; label: "Flash speed"; width: parent.width
                                       value: (shiftBox.v("sh_rate", 4.5) - 1) / 14; valueText: shiftBox.v("sh_rate", 4.5).toFixed(1) + " a second"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "sh_rate", Math.round((1 + x * 14) * 2) / 2) }
                                       onReleased: (x) => { ins.tryProps = null; var n = Math.round((1 + x * 14) * 2) / 2; ins.setCl("sh_rate", Math.abs(n - 4.5) < 0.1 ? "" : n) } }
                            UiChoice { tip: H.tip("shiftlights"); label: "Unlit lights"; cfgFor: ins.clPic("sh_unlit", ""); width: parent.width
                                       options: [{ k: "", n: "Dim" }, { k: "outline", n: "Outline" }, { k: "hide", n: "Hidden" }]
                                       current: ins.cl().sh_unlit || ""; onPicked: (k) => ins.setCl("sh_unlit", k) }
                            UiSwitch { tip: H.tip("shiftlights"); label: "Glow round lit lights"; width: parent.width
                                       checked: ins.cl().sh_glow === true; onToggled: (on) => ins.setCl("sh_glow", on ? true : "") }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                                   text: "Their four colours (first, middle, last, flash) are in the Colours tab." }
                        }
                        // S3k: its layer inside the gauge: one step forward or back each press
                        LayerSteps { insp: ins; part: ed.row.key === "bg" ? "pattern" : ed.row.key; width: ed.width
                                     visible: ed.partOn && ["bg", "glow", "texture", "glass", "vignette", "shimmer", "trail", "peak", "shift"].indexOf(ed.row.key) >= 0 }
                        // S3g: Pattern size (how many lines or cells fit across the face)
                        UiSlider { from: 30; to: 300; stepBy: 1; std: 100;
                            visible: ed.row.key === "bg" && !ed.faced && ed.partOn && (ins.cl().bg || "") !== "picture"
                            width: ed.width; label: "Pattern size"; tip: H.tip("patsize")
                            readonly property real sv: ins.cl().bg_scale !== undefined && ins.cl().bg_scale !== "" ? Number(ins.cl().bg_scale) : 1
                            value: (sv - 0.3) / 2.7; valueText: Math.round(sv * 100) + " %"
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "bg_scale", Math.round((0.3 + x * 2.7) * 100) / 100) }
                            onReleased: (x) => { ins.tryProps = null; var v = Math.round((0.3 + x * 2.7) * 100) / 100; ins.setCl("bg_scale", Math.abs(v - 1) < 0.005 ? "" : v) }
                        }
                        // S3g: perspective grid and sunset: where the horizon sits, and the sky colour
                        Column {
                            visible: ed.row.key === "bg" && ins.item !== null && ["persp", "sunset"].indexOf(ins.cl().bg || "") >= 0
                            width: ed.width; spacing: S.sp1
                            readonly property real hz: ins.cl().horizon !== undefined && ins.cl().horizon !== "" ? Number(ins.cl().horizon) : 0.55
                            UiSlider { from: 0; to: 100; stepBy: 1; std: 45; tip: H.tip("horizon"); label: "Horizon height"; width: parent.width
                                       value: 1 - parent.hz; valueText: Math.round((1 - parent.hz) * 100) + " % up"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "horizon", Math.round((1 - x) * 100) / 100) }
                                       onReleased: (x) => { ins.tryProps = null; ins.setCl("horizon", Math.round((1 - x) * 100) / 100) } }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                                   text: "Its sky" + ((ins.cl().bg || "") === "sunset" ? " and sun" : "") + " colours are in the Colours tab." }
                        }
                        // S3b: edge shading gets sliders: how dark, how far in (or each side on its own)
                        Column {
                            id: vigCol
                            visible: partTiles.part === "vignette" && ins.item !== null && (ins.cl().vignette || "off") !== "off"
                            width: parent.width; spacing: S.sp1
                            function v(k) { var c = ins.cl(); return c[k] !== undefined && c[k] !== null ? Number(c[k]) : 1 }
                            function setV(k, x) { ins.setCl(k, Math.abs(x - 1) < 0.01 ? "" : Math.round(x * 100) / 100) }
                            Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                                   text: "What the edges fade into: Colours tab > Face and pattern." }       // S3v
                            UiSlider { from: 0; to: 200; stepBy: 1; std: 100; tip: H.tip("design"); label: "Strength"; value: vigCol.v("vig_amt") / 2; valueText: Math.round(vigCol.v("vig_amt") * 100) + " %"
                                       onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "vig_amt", Math.round(x * 200) / 100) }
                                       onReleased: (x) => { ins.tryProps = null; vigCol.setV("vig_amt", x * 2) } }
                            UiSwitch { tip: H.tip("design"); label: "Each side on its own"; checked: ins.cl().vig_split === true
                                       onToggled: (on) => ins.setCl("vig_split", on ? true : "") }
                            Repeater {
                                model: ins.cl().vig_split === true
                                       ? [{ k: "vig_l", t: "Left reach" }, { k: "vig_r", t: "Right reach" }, { k: "vig_t", t: "Top reach" }, { k: "vig_b", t: "Bottom reach" }]
                                       : ((ins.cl().vignette || "") === "curved" ? [{ k: "vig_h", t: "Left and right reach" }]
                                                                                : [{ k: "vig_h", t: "Left and right reach" }, { k: "vig_v", t: "Top and bottom reach" }])
                                UiSlider { from: 0; to: 300; stepBy: 1; std: 100; tip: H.tip("design");
                                    required property var modelData
                                    label: modelData.t
                                    value: vigCol.v(modelData.k) / 3; valueText: Math.round(vigCol.v(modelData.k) * 100) + " %"
                                    onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), modelData.k, Math.round(x * 300) / 100) }
                                    onReleased: (x) => { ins.tryProps = null; vigCol.setV(modelData.k, x * 3) }
                                }
                            }
                            UiButton { label: "Standard shading"; tip: "Every shading setting back to standard"; onClicked: { var c = M.copy(ins.cl()); ["vig_amt", "vig_h", "vig_v", "vig_split", "vig_l", "vig_r", "vig_t", "vig_b", "vig_tone", "vig_col"].forEach(function (k) { delete c[k] }); ins.put({ cluster: c }) } }
                        }
                        // S3: glow direction (the Glow part and the warning glow)
                        UiChoice {
                            visible: partTiles.part === "glow" && ins.item !== null && (ins.cl().glow || "off") !== "off"
                            label: "Glow direction"; cfgFor: ins.clPic("glowdir", ""); tip: H.tip("glowdir")
                            options: M.glowDirs
                            current: ins.cl().glowdir || ""
                            onPicked: (k) => ins.setCl("glowdir", k)
                        }
                        // the pattern always stays inside the face (outside it is the card's job), so no edge choice;
                        // instead, how strong it is: 0 % gone, 100 % full (the standard)
                        UiSlider { from: 0; to: 100; stepBy: 1; std: 100;
                            readonly property real amt: { var a = ins.cl().bg_amt; return a !== undefined && a !== null && a !== "" ? Number(a) : 1 }
                            visible: ed.row.key === "bg" && ins.item !== null && (ed.faced || !!ins.cl().bg && ins.cl().bg !== "plain")
                            label: "Pattern strength"; tip: H.tip("patternamt")
                            value: amt; valueText: Math.round(amt * 100) + " %"
                            onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "bg_amt", Math.round(x * 100) / 100) }
                            onReleased: (x) => { ins.tryProps = null; ins.setCl("bg_amt", x >= 0.995 ? "" : Math.round(x * 100) / 100) }
                        }

                }
            }
            Repeater {
                model: designSec.shownHere && ins.gauge && designSec.firstKeys !== "" ? designSec.firstKeys.split(",") : []
                PartSection { }
            }
            // your own face, needle, ring and pattern pictures, then where things sit
            UiHead { text: "Pictures and layout"; shown: ins.isTab("style") && ins.gauge }
            UiSection {
                id: picSec
                title: "Your own pictures"
                tip: H.tip("gaugepics")
                shown: ins.isTab("style") && ins.gauge && ins.item !== null
                readonly property string ak: { var k = ("" + (ins.item ? ins.item.id : "")).toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 40)
                                               return "item_" + (k === "" ? "theme" : k) }
                readonly property bool roundDial: ins.item !== null && M.gaugeComp(ins.item) === "dial"
                note: (Theme.dials[ak] ? "Face " : "") + (Theme.needles[ak] ? "Needle " : "") + (Theme.dials[ak + "_ring"] ? "Ring " : "") + (Theme.dials[ak + "_pattern"] ? "Pattern" : "")
                Repeater {
                    model: [{ k: "face", f: "faces", n: "Face", inTheme: "dials", suf: "", round: true },
                            { k: "needle", f: "needles", n: "Needle", inTheme: "needles", suf: "", round: true },
                            { k: "ring", f: "rings", n: "Ring", inTheme: "dials", suf: "_ring", round: true },
                            { k: "pattern", f: "patterns", n: "Face pattern picture", inTheme: "dials", suf: "_pattern", round: false }]
                    Column {                                  // S3g: a picture, then how it sits (size, across, down, turn)
                        id: picCol
                        required property var modelData
                        visible: !modelData.round || picSec.roundDial
                        width: picSec.width - 24; spacing: S.sp1
                        readonly property bool has: !!Theme[modelData.inTheme][picSec.ak + modelData.suf]
                        function v(k, d) { var o = (ins.cl().pics || {})[modelData.k] || {}; var n = Number(o[k]); return o[k] !== undefined && o[k] !== "" && isFinite(n) ? n : d }
                        function setP(k, val, live) {
                            var all = JSON.parse(JSON.stringify(ins.cl().pics || {})), o = all[modelData.k] || {}
                            if (val === "" || val === null) delete o[k]; else o[k] = val
                            all[modelData.k] = o
                            if (live) ins.tryProps = { cluster: M.with1(ins.cl(), "pics", all) }
                            else { ins.tryProps = null; ins.setCl("pics", all) }
                        }
                            UiDropdown { tip: H.tip("gaugepics")
                            width: picCol.width; label: picCol.modelData.n
                            readonly property bool has: picCol.has
                            readonly property string usedName: ((ins.cl().pics || {})[picCol.modelData.k] || {}).name || ""
                            options: [{ k: "", n: has ? (usedName !== "" ? "In use: " + usedName : "In use (from the theme)") : "None" }, { k: "@add", n: "Add from your computer…" }].concat(has ? [{ k: "@clear", n: "Remove it" }] : [],
                                     (Studio.assets[picCol.modelData.f] || []).map(function (p) { return { k: p.file, n: p.name } }))
                            current: ""
                            onPicked: (k) => {
                                if (k === "@add") k = Studio.addFromComputer(picCol.modelData.f)       // S3g: copied into its folder, then used
                                if (k === "") return
                                var id = ins.item.id, kind = picCol.modelData.k
                                if (k === "@clear") {
                                    Studio.clearAsset(kind, id)
                                    if (kind === "pattern") Qt.callLater(function () { Layouts.updateWidget(id, { cluster: M.with1(ins.cl(), "bg", "") }) })
                                    return
                                }
                                // S3g: remember the picture's name (shown in this list); a pattern also switches the face to it
                                if (Studio.useAsset(kind, k, id) !== "") {
                                    var nm = ("" + k).split("/").pop().replace(/\.[^.]+$/, "")
                                    Qt.callLater(function () {
                                        var c2 = M.copy(ins.cl()), all = JSON.parse(JSON.stringify(c2.pics || {})), o = all[kind] || {}
                                        o.name = nm; all[kind] = o; c2.pics = all
                                        if (kind === "pattern") c2.bg = "picture"
                                        Layouts.updateWidget(id, { cluster: c2 })
                                    })
                                }
                            }
                        }
                        UiChoice { tip: H.tip("picplace"); visible: picCol.has && picCol.modelData.k === "ring"; label: "Ring layer"; width: picCol.width
                                   options: [{ k: "", n: "Over the needle" }, { k: "under", n: "Under the needle" }]
                                   current: picCol.v("under", 0) ? "under" : ""; onPicked: (k) => picCol.setP("under", k === "under" ? true : "", false) }
                    }
                }
                Text { visible: !picSec.roundDial; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "Face, needle and ring pictures are for the round dial (Gauge type: Round). The pattern picture works on any face." }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "Each picture's size, place and turn: Move and size tab > Picture positions." }       // S3v
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall
                       text: "Drop your own files into these folders and they join the lists above. Each has a README on how to make one." }
                Flow { width: parent.width; spacing: S.sp1
                       Repeater { model: [["Faces", "faces"], ["Needles", "needles"], ["Rings", "rings"], ["Patterns", "patterns"]]
                                  UiButton { required property var modelData; label: modelData[0]; icon: "\uD83D\uDCC2"; tip: "Open this folder in your files"; onClicked: Studio.openFolder(modelData[1]) } } }
            }
            UiSection {
                id: dialLay
                title: "Dial layout"
                tip: H.tip("diallayout")
                shown: ins.isTab("style") && ins.gauge && ins.item !== null && M.gaugeComp(ins.item) === "dial"
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" ? Number(c[k]) : d }
                UiChoice { tip: H.tip("diallayout"); label: "Numbers"; cfgFor: ins.clPic("numpos", ""); width: dialLay.width - 24
                           options: [{ k: "", n: "Inside the ticks" }, { k: "outside", n: "Outside the ticks" }]
                           current: ins.cl().numpos || ""; onPicked: (k) => ins.setCl("numpos", k) }
                Text { width: dialLay.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Where the needle starts and ends: Move and size tab > Part sizes." }       // S3v
                Text { width: dialLay.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "The dial centre's colours: Colours tab > Face and pattern." }       // S3v
            }
            UiSection {
                id: segSec
                title: "Segments"
                tip: H.tip("segments")
                shown: ins.isTab("style") && ins.gauge && ins.item !== null && M.inPieces(ins.item)
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" ? Number(c[k]) : d }
                readonly property bool ring: ins.item !== null && !(M.gaugeComp(ins.item) === "seg" && M.barShapeOf(ins.item) === "blocks")
                readonly property bool band: ins.item !== null && M.gaugeComp(ins.item) === "arc" && (ins.cl().arcv || "solid") === "solid"
                readonly property string noneText: band ? "One band" : "To fit"
                note: segSec.v("seg_n", 0) > 0 ? segSec.v("seg_n", 0) + " segments" : noneText
                UiSlider { from: 0; to: 60; stepBy: 1; std: segSec.ring ? 0 : 24; tip: H.tip("segments"); label: "How many"; width: segSec.width - 24
                           value: segSec.v("seg_n", segSec.ring ? 0 : 24) / 60
                           valueText: segSec.v("seg_n", segSec.ring ? 0 : 24) > 0 ? "" + segSec.v("seg_n", segSec.ring ? 0 : 24) : segSec.noneText
                           onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "seg_n", Math.round(x * 60)) }
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("seg_n", Math.round(x * 60) === 0 ? "" : Math.round(x * 60)) } }
                Text { width: segSec.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Their thickness and gap: Move and size tab > Part sizes." }       // S3v
                Text { width: segSec.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "The red zone segments' colour: Colours tab > Warnings." }       // S3v
            }
            UiHead { text: "Effects"; shown: ins.isTab("style") && ins.gauge }
            LimitPanel { id: limitPanel; insp: ins; shown: ins.isTab("style") && ins.gauge }
            // finish and effects
            Repeater {
                model: designSec.shownHere && designSec.lastKeys !== "" ? designSec.lastKeys.split(",") : []
                UiSection {
                    id: partSec
                    required property string modelData
                    readonly property var row: designSec.rowFor(modelData)
                    title: row.label; canBeOn: true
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
            UiSection {
                id: fitSec
                title: "Effects follow"
                tip: H.tip("effectfit")
                readonly property var cc: ins.gauge ? ins.cl() : ({})
                readonly property var on: [
                    { k: "bg", n: "Face pattern", v: (cc.bg || "plain") !== "plain" },
                    { k: "texture", n: "Screen effect", v: (cc.texture || "none") !== "none" },
                    { k: "glass", n: "Glass reflection", v: (cc.glass || "off") !== "off" || (cc.depth || "flat") !== "flat" },
                    { k: "vignette", n: "Edge shading", v: (cc.vignette || "off") !== "off" },
                    { k: "shimmer", n: "Moving light sweep", v: (cc.shimmer || "off") !== "off" },
                    { k: "glow", n: "Glow", v: (cc.glow || "off") !== "off" } ].filter(function (e) { return e.v })
                shown: ins.isTab("style") && ins.gauge && on.length > 0
                note: on.length + (on.length === 1 ? " effect" : " effects")
                Repeater {
                    model: fitSec.on
                    UiDropdown {
                        required property var modelData
                        tip: H.tip("effectfit"); cfgFor: ins.clPic("fit_" + modelData.k, "shape"); label: modelData.n; width: fitSec.width - 24
                        options: [{ k: "shape", n: "The gauge's shape" }, { k: "band", n: "Only its band" }, { k: "box", n: "The whole box" }]
                        current: fitSec.cc["fit_" + modelData.k] || "shape"
                        onPicked: (k) => ins.setCl("fit_" + modelData.k, k === "shape" ? "" : k)
                    }
                }
            }
            UiSection {
                id: layersSec
                title: "Layers in this gauge"
                tip: H.tip("partlayer")
                shown: designSec.shownHere && ins.gauge
                readonly property var act: shown ? ins.layerActive() : []
                note: shown ? act.length + " layers" : ""
                Repeater {
                    model: layersSec.act.slice().reverse()
                    Row {
                        required property string modelData
                        width: parent ? parent.width : 280; spacing: S.sp2
                        Text { width: parent.width - upB.width - dnB.width - 2 * S.sp2; anchors.verticalCenter: parent.verticalCenter
                               text: GL.names[parent.modelData] || parent.modelData; color: S.text; font.pixelSize: S.fs; elide: Text.ElideRight }
                        UiButton { id: upB; icon: "\u25B2"; tip: H.tip("partlayer"); enabled: parent.modelData !== layersSec.act[layersSec.act.length - 1]
                                   onClicked: ins.layerMove(parent.modelData, 1) }
                        UiButton { id: dnB; icon: "\u25BC"; tip: H.tip("partlayer"); enabled: parent.modelData !== layersSec.act[0]
                                   onClicked: ins.layerMove(parent.modelData, -1) }
                    }
                }
                UiButton { visible: ins.cl().order !== undefined; label: "Standard order"; tip: H.tip("partlayer")
                           onClicked: { var c = M.copy(ins.cl()); delete c.order; ins.put({ cluster: c }) } }
            }
            // S3k: every layer inside the gauge, front first, each with its own forward / back step
            // ================================================================ ITEM: limits
            Column {
                visible: ins.isTab("data") && ins.readStd !== ""
                x: 8; width: parent.width - 16; spacing: S.sp1; bottomPadding: S.sp3
                UiDropdown {
                    label: "Read speed"; tip: H.tip("readspeed")
                    options: Speeds.SPEEDS.map(function (k) { return { k: k, n: Speeds.NAMES[k] + (k === ins.readStd ? " (standard)" : "") } })
                    current: ins.readNow
                    onPicked: (k) => ins.setCl("read", k === ins.readStd ? "" : k)
                }
                Text { x: S.sp1; width: parent.width - 2 * x; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: ins.readNow === "fast" ? "Follows every movement. It uses the most of the theme limit."
                             : ins.readNow === "medium" ? "Smooth enough for most things, and uses far less of the theme limit."
                             : "For things that change slowly, such as temperatures and fuel. Uses almost none of the theme limit." }
            }
            UiSection {
                title: "Limits and marker"
                tip: H.tip("tab_data")
                shown: ins.isTab("data") && ins.gauge
                open: true
                note: ins.item && ins.item.lim && Object.keys(ins.item.lim).length > 0 ? "Customised" : "Standard"
                UiChoice {
                    visible: ins.type === "boost"
                    label: "Boost shown in"; tip: H.tip("boost")
                    options: M.boostUnits
                    current: ins.item && ins.item.lim && ins.item.lim.unit === "psi" ? "psi" : "bar"
                    // the scale numbers belong to one unit, so a unit change starts the limits again
                    onPicked: (k) => ins.put({ lim: ins.keepFlips({ unit: k === "psi" ? "psi" : "" }) })
                }
                Repeater {
                    model: ins.gauge ? M.limRows(ins.type) : []
                    Column {
                        id: limRow
                        required property var modelData
                        visible: M.limUsed(ins.shownItem, modelData.k)
                        width: parent.width; spacing: S.sp1
                        readonly property bool fxShown: modelData.fx !== undefined && ins.item !== null && M.limVal(ins.item, modelData.k, ins.limUnit) >= 0
                        readonly property string fxNow: (ins.item && ins.item.lim ? ins.item.lim[modelData.fx] : "") || ""
                        Item {
                            width: parent.width; height: limSl.height
                            UiSlider { readonly property bool down: M.limTop(limRow.modelData.k); readonly property bool endOf: limRow.modelData.k === "min" || limRow.modelData.k === "max"; readonly property bool divs: limRow.modelData.k === "divs"
                                readonly property var rng: ins.item ? M.limInfo(ins.item.type, ins.limUnit, ins.item) : ({ lo: 0, hi: 1, st: 1 })
                                from: divs ? 2 : endOf ? rng.lo : limRow.scLo; to: divs ? 12 : endOf ? rng.hi : limRow.scHi
                                stepBy: divs ? 1 : rng.st; std: rng[limRow.modelData.k] !== undefined ? rng[limRow.modelData.k] : (divs ? 0 : -1)
                                place: (x) => divs ? (x < 2 ? 0 : Math.max(0.005, (x - 2) / 10)) : (!endOf && x === -1 ? (down ? 1 : 0) : (x - from) / (to - from)); tip: H.tip("tab_data");
                                id: limSl
                                width: parent.width
                                label: limRow.modelData.t
                                value: ins.shownItem ? M.limPos(ins.shownItem, limRow.modelData.k, ins.limUnit) : 0
                                valueText: ins.shownItem ? M.limText(ins.shownItem, limRow.modelData.k, ins.limUnit) : ""
                                onMoved: (v) => ins.tryProps = { lim: M.with1(ins.item.lim || ({}), limRow.modelData.k, M.limFromPos(ins.item, limRow.modelData.k, v, ins.limUnit, limSl.exact)) }
                                onReleased: (v) => { var l = M.with1(ins.item.lim || ({}), limRow.modelData.k, M.limFromPos(ins.item, limRow.modelData.k, v, ins.limUnit, limSl.exact)); ins.tryProps = null; ins.put({ lim: l }) }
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
                            label: "Glow direction"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ cluster: M.with1(M.with1(ins.bcl(), "glowdir", k), "glow", "strong") }) } }); tip: H.tip("glowdir")
                            options: M.glowDirs
                            current: ins.cl().glowdir || ""
                            onPicked: (k) => ins.setCl("glowdir", k)
                        }
                        Text {
                            visible: limRow.fxShown && limRow.fxNow === "glow" && (ins.cl().glow || "off") !== "off"
                            width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                            text: "The glow goes the way set under Design > Glow > Glow direction."
                        }
                        // S3t: how fast and how strong this warning's effect is (1 = standard)
                        readonly property real fxSp: ins.item && ins.item.lim && Number(ins.item.lim[modelData.fx + "Sp"]) > 0 ? Number(ins.item.lim[modelData.fx + "Sp"]) : 1
                        readonly property real fxIn: ins.item && ins.item.lim && Number(ins.item.lim[modelData.fx + "In"]) > 0 ? Number(ins.item.lim[modelData.fx + "In"]) : 1
                        function setFx(suffix, v) { var k = modelData.fx + suffix, l = M.with1(ins.item.lim || ({}), k, Math.abs(v - 1) < 0.04 ? "" : v); ins.tryProps = null; ins.put({ lim: l }) }
                        function tryFx(suffix, v) { ins.tryProps = { lim: M.with1(ins.item.lim || ({}), modelData.fx + suffix, v) } }
                        UiSlider { from: 0.25; to: 3; stepBy: 0.05; std: 1; tip: H.tip("warnfxtune")
                            visible: limRow.fxShown && limRow.fxNow !== ""
                            width: parent.width; label: "Effect speed"
                            value: (limRow.fxSp - 0.25) / 2.75; valueText: limRow.fxSp.toFixed(2) + " x"
                            onMoved: (v) => limRow.tryFx("Sp", Math.round((0.25 + v * 2.75) * 20) / 20)
                            onReleased: (v) => limRow.setFx("Sp", Math.round((0.25 + v * 2.75) * 20) / 20) }
                        UiSlider { from: 20; to: 200; stepBy: 5; std: 100; tip: H.tip("warnfxtune")
                            visible: limRow.fxShown && limRow.fxNow !== ""
                            width: parent.width; label: "Effect strength"
                            value: (limRow.fxIn - 0.2) / 1.8; valueText: Math.round(limRow.fxIn * 100) + " %"
                            onMoved: (v) => limRow.tryFx("In", Math.round((0.2 + v * 1.8) * 20) / 20)
                            onReleased: (v) => limRow.setFx("In", Math.round((0.2 + v * 1.8) * 20) / 20) }
                        // S3t: fading into the warning colour, from its own starting point
                        readonly property bool below: modelData.k === "low"
                        readonly property real warnV: ins.item ? Number(M.limVal(ins.item, modelData.k, ins.limUnit)) : -1
                        readonly property real scLo: ins.item ? Number(M.limVal(ins.item, "min", ins.limUnit)) : 0
                        readonly property real scHi: ins.item ? Math.max(scLo + 1, Number(M.limVal(ins.item, "max", ins.limUnit))) : 1
                        readonly property var fInfo: ins.item ? M.limInfo(ins.item.type, ins.limUnit, ins.item) : ({ unit: "", st: 1 })
                        readonly property real fadeV: ins.shownItem && ins.shownItem.lim && ins.shownItem.lim[modelData.k + "Fade"] !== undefined ? Number(ins.shownItem.lim[modelData.k + "Fade"]) : -1
                        function fadeClamp(v) {
                            var st = fInfo.st || 1
                            v = Math.round(v / st) * st
                            return below ? Math.min(scHi, Math.max(warnV + st, v)) : Math.max(scLo, Math.min(warnV - st, v))
                        }
                        UiSwitch { tip: H.tip("warnfade")
                            visible: limRow.fxShown
                            label: "Fade into the warning colour"
                            hint: limRow.fadeV >= 0 ? "Starts changing at " + (limRow.fInfo.st < 1 ? limRow.fadeV.toFixed(1) : Math.round(limRow.fadeV)) + " " + limRow.fInfo.unit : "Off: the colour changes all at once"
                            checked: limRow.fadeV >= 0
                            onToggled: (on) => ins.put({ lim: M.with1(ins.item.lim || ({}), limRow.modelData.k + "Fade",
                                                       on ? limRow.fadeClamp(limRow.warnV + (limRow.below ? 1 : -1) * (limRow.scHi - limRow.scLo) * 0.15) : "") })
                        }
                        UiSlider { from: limRow.scLo; to: limRow.scHi; stepBy: limRow.fInfo.st || 1; tip: H.tip("warnfade")
                            visible: limRow.fxShown && limRow.fadeV >= 0
                            width: parent.width; label: "Start fading at"
                            value: (limRow.fadeV - limRow.scLo) / (limRow.scHi - limRow.scLo)
                            valueText: (limRow.fInfo.st < 1 ? limRow.fadeV.toFixed(1) : Math.round(limRow.fadeV)) + " " + limRow.fInfo.unit
                            onMoved: (v) => ins.tryProps = { lim: M.with1(ins.item.lim || ({}), limRow.modelData.k + "Fade", limRow.fadeClamp(limRow.scLo + v * (limRow.scHi - limRow.scLo))) }
                            onReleased: (v) => { var l = M.with1(ins.item.lim || ({}), limRow.modelData.k + "Fade", limRow.fadeClamp(limRow.scLo + v * (limRow.scHi - limRow.scLo))); ins.tryProps = null; ins.put({ lim: l }) } }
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
                            MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: ins.put({ lim: M.with1(ins.item.lim || ({}), "markCol", parent.modelData) }) }
                            UiKey { radius: 11; name: "Marker colour " + parent.modelData; onPress: ins.put({ lim: M.with1(ins.item.lim || ({}), "markCol", parent.modelData) }) }
                        }
                    }
                }
                UiButton { label: "Back to normal limits"; tip: H.tip("normallimits")
                           onClicked: ins.put({ lim: ins.keepFlips({}) }) }
            }

            UiSection {
                open: true; title: "Lamps style"
                tip: H.tip("lampsitem")
                shown: ins.isTab("style") && ins.type === "lamps"
                note: "Colours are fixed (ISO 2575)"
                UiTiles { tip: H.tip("lampsitem"); label: "Which lamps"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpGroups.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "group", g.k), bare: true, shape: "" }, { testlit: true }) } })
                          current: ins.cl().group || "all"; onPicked: (k) => ins.setCl("group", k) }
                // S3g: which lamp a Single lamp shows, as a drop-down
                // S3g: pick the list first (indicators, lights, warnings, status), then the lamp from that list
                UiChoice { tip: H.tip("lampsitem"); visible: (ins.cl().group || "all") === "one"; label: "Lamp list"; width: parent.width
                           options: M.lmpLists.map(function (l) { return { k: l.k, n: l.n } })
                           current: M.lampListOf(ins.cl().lamp || "left")
                           onPicked: (k) => { var l = M.lmpLists.filter(function (x) { return x.k === k })[0]; if (l) ins.setCl("lamp", l.lamps[0]) } }
                UiDropdown { tip: H.tip("lampsitem"); visible: (ins.cl().group || "all") === "one"; label: "Lamp shown"; width: parent.width
                          readonly property var list: M.lmpLists.filter(function (x) { return x.k === M.lampListOf(ins.cl().lamp || "left") })[0]
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpLamps.filter(function (g) { return list.lamps.indexOf(g.k) >= 0 }).map(function (g) { return { k: g.k, n: g.n } })
                          current: ins.cl().lamp || "left"; onPicked: (k) => ins.setCl("lamp", k) }
                UiTiles { tip: H.tip("lampsitem"); label: "Style"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpLooks.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "look", g.k), bare: true, shape: "" }, { testlit: true }) } })
                          current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
                UiTiles { tip: H.tip("lampsitem"); label: "When to show"; columns: 2; tileAspect: 0.4
                          options: !(ins.curTab === "style" && ins.type === "lamps") ? [] : M.lmpShows.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "show", g.k), bare: true, shape: "" }, { testlit: false }) } })
                          current: ins.cl().show || "always"; onPicked: (k) => ins.setCl("show", k) }
            }
            UiSection {
                id: lmSec
                title: "What it shows"
                tip: H.tip("lampsitem")
                shown: ins.isTab("style") && ins.type === "lamps" && (ins.cl().group || "all") !== "one"
                readonly property var c: ins.type === "lamps" ? ins.cl() : ({})
                readonly property var keys: { var g = c.group || "all", out = []; M.lmpLists.forEach(function (l) { if (g === "all" || g === l.k) out = out.concat(l.lamps) }); return out }
                Repeater {
                    model: lmSec.shown ? lmSec.keys : []
                    UiSwitch { required property string modelData; tip: H.tip("lampsitem"); label: M.nameIn(M.lmpLamps, modelData, modelData); checked: (lmSec.c.lm_off || ({}))[modelData] !== true
                               onToggled: (on) => { var o = M.with1(lmSec.c.lm_off || ({}), modelData, on ? "" : true); ins.setCl("lm_off", Object.keys(o).length ? o : "") } }
                }
            }
            UiSection {
                title: "Size and spacing"
                tip: H.tip("lampsitem")
                shown: ins.isTab("style") && ins.type === "lamps"
                component LmSlider: VisSlider { panel: ins; width: parent.width; pre: "lm_"; tip: H.tip("lampsitem"); property real std_: 1
                    getv: function (c, k) { var v = c["lm_" + k]; return v === undefined || v === "" ? std_ : v }
                    stdv: function (c, k) { return std_ } }
                UiChoice { tip: H.tip("lampsitem"); visible: (ins.cl().group || "all") !== "one"; label: "In rows"; cfgFor: ins.clPic("lm_line", ""); options: [{ k: "", n: "Best fit" }, { k: "row", n: "Across" }, { k: "column", n: "Down" }]; current: ins.cl().lm_line || ""; onPicked: (k) => ins.setCl("lm_line", k) }
                LmSlider { key: "size"; label: "Lamp size"; lo: 0.4; hi: 1; st: 0.05; fmt: function (v) { return Math.round(v * 100) + " %" } }
                LmSlider { key: "gap"; visible: (ins.cl().group || "all") !== "one"; std_: (ins.cl().look || "oem") === "glow" ? 0.05 : 0.25; label: "Gap between them"; lo: 0; hi: 1.5; st: 0.05; fmt: function (v) { return Math.round(v * 100) + " %" } }
                LmSlider { key: "unlit"; visible: ins.cl().show !== "lit" && ["chip", "flat", "lens", "ring"].indexOf(ins.cl().look || "oem") < 0; std_: 0.09; label: "Unlit lamps show"; lo: 0; hi: 0.4; st: 0.01; fmt: function (v) { return v < 0.005 ? "Not at all" : Math.round(v * 100) + " %" } }
            }
            UiSection {
                title: "Extras"
                tip: H.tip("lampsitem")
                shown: ins.isTab("style") && ins.type === "lamps"
                UiSwitch { tip: H.tip("lampsitem"); label: "Jump a little as they come on"; checked: ins.cl().lm_pop === true; onToggled: (on) => ins.setCl("lm_pop", on ? true : "") }
            }
            // ================================================================ S3g: ITEM: picture
            UiSection {
                open: true; title: "Picture"
                tip: H.tip("pictureitem")
                shown: ins.isTab("style") && ins.type === "picture"
                note: ins.cl().pic || "None"
                UiDropdown { tip: H.tip("pictureitem"); label: "Picture"; width: parent.width
                    readonly property var pics: Studio.assets.pictures || []
                    options: [{ k: "", n: "Choose a picture…" }, { k: "@add", n: "Add from your computer…" }].concat(
                             (ins.cl().pic && pics.filter(function (p) { return p.name === ins.cl().pic }).length === 0) ? [{ k: "@" + ins.cl().pic, n: ins.cl().pic + " (in the theme)" }] : [],
                             pics.map(function (p) { return { k: p.file, n: p.name } }))
                    current: ""
                    onPicked: (k) => { if (k === "@add") k = Studio.addFromComputer("pictures")      // S3g
                                       if (k === "" || k.charAt(0) === "@") return
                                       var id = ins.item.id, b = Studio.useAsset("picture", k, "")
                                       if (b !== "") Qt.callLater(function () { Layouts.updateWidget(id, { cluster: M.with1(ins.cl(), "pic", b) }) }) } }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "Pictures come from " + Studio.libraryRoot + "/pictures (SVG, PNG or JPG). Add files there, then File > Themes and parts folder > Look again." }
                UiChoice { tip: H.tip("pictureitem"); label: "Fit"; cfgFor: ins.clPic("fit", ""); width: parent.width
                           options: [{ k: "", n: "Whole picture" }, { k: "fill", n: "Fill and crop" }, { k: "stretch", n: "Stretch" }]
                           current: ins.cl().fit || ""; onPicked: (k) => ins.setCl("fit", k) }
                UiSlider { from: 0; to: 100; stepBy: 1; std: 0; onMoved: (x) => ins.tryProps = { cluster: M.with1(ins.cl(), "alpha", Math.round((1 - x) * 100) / 100) }; tip: H.tip("pictureitem"); label: "See-through"; width: parent.width
                           readonly property real av: ins.cl().alpha !== undefined && ins.cl().alpha !== "" ? Number(ins.cl().alpha) : 1
                           value: 1 - av; valueText: Math.round((1 - av) * 100) + " %"
                           onReleased: (x) => { ins.tryProps = null; ins.setCl("alpha", x < 0.005 ? "" : Math.round((1 - x) * 100) / 100) } }
            }
            // ================================================================ ITEM: moving scene
            UiSection {
                id: scSec
                open: true; title: "Scene"
                tip: H.tip("scene")
                readonly property bool own: ins.cl().sc === "own"
                note: own ? (ins.cl().sc_own || {}).name || "Your own" : Scenes.get(ins.cl().sc || "city").n
                shown: ins.isTab("style") && ins.type === "scene"
                UiTiles { tip: H.tip("scene"); columns: 2
                          options: !scSec.shown || !scSec.open ? [] : Scenes.list.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(M.with1(ins.bcl(), "sc", g.k), "sc_own", ""), palette: "", cols: ({}) }) } }).concat(ins.ownOf("scenes").map(function (r) {
                              return { k: "own:" + r.name, n: r.name, cfg: ins.cfgWith({ cluster: M.with1(M.with1(ins.bcl(), "sc", "own"), "sc_own", r.scene) }) } }))
                          current: scSec.own ? "own:" + (ins.cl().sc_own || {}).name : ins.cl().sc || "city"
                          onPicked: (k) => { if (k.indexOf("own:") === 0) { var r = ins.ownOf("scenes").filter(function (a) { return "own:" + a.name === k })[0], u = r ? Studio.useMade("scenes", r.file) : ({})
                                                                           if (u.scene) ins.put({ cluster: M.with1(M.with1((ins.item && ins.item.cluster) || ({}), "sc", "own"), "sc_own", u.scene) }); return }
                                             var p = { cluster: M.with1((ins.item && ins.item.cluster) || ({}), "sc", k) }        // each scene brings its own colours
                                             p.cluster = M.with1(p.cluster, "sc_own", "")
                                             if (ins.ownColours) { p.palette = ""; p.cols = ({}) } ins.put(p) } }
                OwnParts { kind: "scenes"; what: "scene" }
                Text { visible: !Config.materials; width: parent.width; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall; text: "This computer cannot draw moving scenes. The car or your device still can." }
            }
            UiSection {
                id: scMove
                title: "Movement and weather"
                tip: H.tip("scene")
                note: ({ speed: "With the speed", revs: "With the revs", steady: "Steady" })[ins.cl().sc_by || "speed"] + (Number(ins.cl().sc_rain) > 0 ? ", rain" : "")
                shown: ins.isTab("style") && ins.type === "scene"
                UiChoice { label: "Moves with"; tip: H.tip("scene"); width: scMove.width - 24; options: [{ k: "speed", n: "Speed" }, { k: "revs", n: "Revs" }, { k: "steady", n: "Steady" }]
                           current: ins.cl().sc_by || "speed"; onPicked: (k) => ins.setCl("sc_by", k === "speed" ? "" : k) }
                NumSlider { key: "sc_rate"; label: "How fast"; lo: 0.1; hi: 4; d: 1; tip: H.tip("scene") }
                NumSlider { visible: !scSec.own; key: "sc_rain"; label: "Rain on the glass"; lo: 0; hi: 1; d: 0; tip: H.tip("scene") }
                UiSwitch { label: "Leans in corners"; hint: "The view turns with the car"; tip: H.tip("scene"); checked: ins.cl().sc_turn !== false; onToggled: (on) => ins.setCl("sc_turn", on ? "" : false) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; visible: !scSec.own; text: "Its three colours: Colours tab > Scene. Where the horizon sits: Move and size tab > Scene view." }
            }
            // ================================================================ ITEM: cog wheel
            UiSection {
                id: cgSec
                open: true; title: "Cog style"
                tip: H.tip("cog")
                readonly property bool own: ins.cl().cg_style === "own"
                note: own ? "Your own" : Cogs.get(ins.cl().cg_style || "spoke").n
                shown: ins.isTab("style") && ins.type === "cog"
                readonly property var d: Cogs.get(ins.cl().cg_style || "spoke")
                UiTiles { tip: H.tip("cog"); columns: 3; lift: true; tileAspect: 0.9
                          options: !cgSec.shown || !cgSec.open ? [] : Cogs.list.map(function (g) { var c = M.with1(M.with1(M.with1(ins.bcl(), "cg_style", g.k), "cg_teeth", ""), "cg_arms", ""); return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: c }) } }).concat(ins.ownOf("cogs").map(function (r) {
                              return { k: "own:" + r.file, n: r.name, cfg: ins.cfgWith({ cluster: M.withAll(ins.bcl(), { cg_style: "own", cg_url: r.url, cg_pic: "", cg_teeth: "", cg_arms: "" }) }) } }))
                          current: cgSec.own ? "own:" + (ins.ownOf("cogs").filter(function (r) { return "cog_" + Studio.slugOf(r.name) === ins.cl().cg_pic })[0] || {}).file : ins.cl().cg_style || "spoke"
                          onPicked: (k) => { if (k.indexOf("own:") !== 0) { ins.put({ cluster: M.withAll((ins.item && ins.item.cluster) || ({}), { cg_style: k, cg_teeth: "", cg_arms: "", cg_pic: "" }) }); return }
                                             var u = Studio.useMade("cogs", k.slice(4)); if (u.pic) ins.put({ cluster: M.withAll((ins.item && ins.item.cluster) || ({}), { cg_style: "own", cg_pic: u.pic, cg_teeth: "", cg_arms: "" }) }) } }
                OwnParts { kind: "cogs"; what: "cog" }
                NumSlider { visible: !cgSec.own && cgSec.d.teeth > 0; key: "cg_teeth"; label: "Teeth"; lo: 8; hi: 90; d: cgSec.d.teeth; mul: 1; dec: 0; suffix: ""; tip: H.tip("cog") }
                NumSlider { visible: !cgSec.own && cgSec.d.arms > 0; key: "cg_arms"; label: ({ holes: "Holes", turbine: "Blades", disc: "Drill rows" })[cgSec.d.k] || "Spokes"; lo: 2; hi: 24; d: cgSec.d.arms; mul: 1; dec: 0; suffix: ""; tip: H.tip("cog") }
                UiChoice { label: "Middle"; tip: H.tip("cog"); width: cgSec.width - 24; cfgFor: ins.clPic("cg_hub", ""); options: [{ k: "", n: "Plain" }, { k: "cap", n: "Cap" }, { k: "jewel", n: "Jewel" }]
                           current: ins.cl().cg_hub || ""; onPicked: (k) => ins.setCl("cg_hub", k) }
                UiSwitch { visible: !cgSec.own && cgSec.d.swing === true; label: "Hairspring"; tip: H.tip("cog"); checked: ins.cl().cg_spring !== false; onToggled: (on) => ins.setCl("cg_spring", on ? "" : false) }
            }
            UiSection {
                id: cgMove
                title: "Turning"
                tip: H.tip("cog")
                note: ({ revs: "With the revs", speed: "With the speed", steady: "Steady", still: "Still" })[ins.cl().cg_by || "revs"]
                shown: ins.isTab("style") && ins.type === "cog"
                UiChoice { label: "Turns with"; tip: H.tip("cog"); width: cgMove.width - 24; options: [{ k: "revs", n: "Revs" }, { k: "speed", n: "Speed" }, { k: "steady", n: "Steady" }, { k: "still", n: "Still" }]
                           current: ins.cl().cg_by || "revs"; onPicked: (k) => ins.setCl("cg_by", k === "revs" ? "" : k) }
                NumSlider { visible: (ins.cl().cg_by || "revs") !== "still"; key: "cg_rate"; label: "How fast"; lo: 0.1; hi: 5; d: 1; tip: H.tip("cog") }
                UiSwitch { visible: (ins.cl().cg_by || "revs") !== "still" && cgSec.d.swing !== true; label: "The other way round"; tip: H.tip("cog"); checked: ins.cl().cg_ccw === true; onToggled: (on) => ins.setCl("cg_ccw", on ? true : "") }
            }
            UiSection {
                id: cgMat
                title: "Made of"
                tip: H.tip("cog")
                note: ins.cl().cg_mname || Mat.get(ins.cl().cg_mat || "spun").n
                shown: ins.isTab("style") && ins.type === "cog"
                UiTiles { tip: H.tip("cog"); columns: 3; lift: true; tileAspect: 0.9
                          options: !cgMat.shown || !cgMat.open ? [] : Mat.list.filter(function (m) { return ["spun", "brushed", "polished", "hammered", "carbon", "paint", "sunray", "plating"].indexOf(m.k) >= 0 }).map(function (m) { return { k: m.k, n: m.n, cfg: ins.cfgWith({ cluster: M.withAll(ins.bcl(), cgMat.as_({ mat: m.k })), palette: "", cols: ({}) }) } }).concat(ins.ownOf("materials").map(function (r) {
                              return { k: "own:" + r.name, n: r.name, cfg: ins.cfgWith({ cluster: M.withAll(ins.bcl(), cgMat.as_(ins.matOfRec(r))), palette: "", cols: ({}) }) } }))
                          current: ins.cl().cg_mname ? "own:" + ins.cl().cg_mname : ins.cl().cg_mat || "spun"
                          onPicked: (k) => { var m = ins.matPick(k); if (!m) return; var p = { cluster: M.withAll((ins.item && ins.item.cluster) || ({}), cgMat.as_(m)) }; if (p.cluster.cg_mat === "spun") delete p.cluster.cg_mat
                                             if (ins.ownColours) p.cols = M.with1(ins.item.cols || ({}), "cogMetal", m.mat_col || Mat.get(m.mat).col); ins.put(p) } }
                // a material's settings as the cog keeps them
                function as_(m) { return { cg_mat: m.mat, cg_mname: m.mat_name || "", cg_mpic: m.mat_pic || "", cg_murl: m.mat_url || "", cg_col: m.mat_col || "", cg_g: m.mat_g || "", cg_b: m.mat_b === undefined ? "" : m.mat_b, cg_s: m.mat_s === undefined ? "" : m.mat_s, cg_edge: "" } }
                OwnParts { kind: "materials"; what: "material" }
                NumSlider { key: "cg_s"; label: "Shine"; lo: 0; hi: 2; d: 1; tip: H.tip("cog") }
                NumSlider { key: "cg_edge"; label: "Rounded edge"; lo: 0; hi: 0.12; d: 0.03; dec: 3; tip: H.tip("cog") }
                NumSlider { key: "cg_drop"; label: "Shadow behind"; lo: 0; hi: 1.2; d: 1; tip: H.tip("cog") }
                NumSlider { key: "cg_lamp"; label: "Light comes from"; lo: -180; hi: 180; d: 0; mul: 1; dec: 0; suffix: "°"; tip: H.tip("cog") }
            }
            // ================================================================ ITEM: the menu button, and the menu it opens
            UiSection {
                id: mbSec
                open: true; title: "Menu button"
                tip: H.tip("menubutton")
                shown: ins.isTab("style") && ins.type === "menu"
                note: M.nameIn(M.menuBtnLooks, ins.cl().mb_look || "tab", "Your own")
                function look(g) { var c = M.withAll(ins.bcl(), { mb_icon: "", mb_word: "", mb_size: "", mb_look: g.k === "tab" ? "" : g.k }); for (var k in g.c) c[k] = g.c[k]; return { cluster: c, bare: g.p.bare, shape: g.p.shape } }
                UiTiles { tip: H.tip("menubutton"); columns: 3; lift: true
                          options: !mbSec.shown || !mbSec.open ? [] : M.menuBtnLooks.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith(mbSec.look(g)) } })
                          current: ins.cl().mb_look || "tab"
                          onPicked: (k) => { ins.clearTry(); ins.put(mbSec.look(M.menuBtnLooks.filter(function (g) { return g.k === k })[0])) } }
                UiChoice { label: "Icon"; tip: H.tip("menubutton"); width: parent.width; cfgFor: ins.clPic("mb_icon", ""); options: M.menuIcons
                           current: ins.cl().mb_icon || ""; onPicked: (k) => ins.setCl("mb_icon", k) }
                UiChoice { label: "Icon style"; tip: H.tip("menubutton"); visible: ins.cl().mb_icon !== "none"; width: parent.width; cfgFor: ins.clPic("mb_pack", ""); options: M.iconStyles
                           current: ins.cl().mb_pack || ""; onPicked: (k) => ins.setCl("mb_pack", k) }
                UiField { id: mbWord; label: "Word (empty: icon only)"; tip: H.tip("menubutton"); width: parent.width; text: ins.type === "menu" ? "" + (ins.cl().mb_word || "") : ""; placeholder: "MENU"
                          onDone: if (ins.type === "menu" && mbWord.text !== (ins.cl().mb_word || "")) ins.setCl("mb_word", mbWord.text) }
                NumSlider { key: "mb_size"; label: "Icon and word size"; lo: 0.5; hi: 1.6; d: 1; tip: H.tip("menubutton") }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "Its shape, edge and material: Card tab. Drag it anywhere: it always stays on top, over a running app too." }
            }
            UiSection {
                id: mnSec
                title: "The menu"
                tip: H.tip("menulook")
                shown: ins.isTab("style") && ins.keepsMenu
                note: "From the " + M.nameIn(M.menuFroms, ins.cl().mn_from || "", "Left").toLowerCase() + ", " + M.nameIn(M.menuRows, ins.cl().mn_rows || "", "Lines").toLowerCase()
                UiChoice { visible: ins.type === "controls"; label: "Icon on the Menu button"; tip: H.tip("menulook"); width: parent.width; options: M.menuIcons.filter(function (o) { return o.k !== "none" })
                           cfgFor: (function (k) { var c = M.with1(ins.bcl(), "mb_icon", k); c.variant = "single"; c.button = "amenu"; return { cfg: ins.cfgWith({ cluster: c }) } })
                           current: ins.cl().mb_icon || ""; onPicked: (k) => ins.setCl("mb_icon", k) }
                UiChoice { label: "Opens from"; tip: H.tip("menulook"); width: parent.width; options: M.menuFroms
                           current: ins.cl().mn_from || ""; onPicked: (k) => ins.setCl("mn_from", k) }
                UiTiles { tip: H.tip("menulook"); columns: 3
                          options: !mnSec.shown || !mnSec.open ? [] : M.menuRows.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ type: "menu", menuPic: true, bare: true, shape: "", fx: ({}), cluster: M.with1(ins.bcl(), "mn_rows", g.k) }) } })
                          current: ins.cl().mn_rows || ""; onPicked: (k) => ins.setCl("mn_rows", k) }
                NumSlider { visible: ins.cl().mn_from !== "bottom"; key: "mn_w"; label: "Width"; lo: 0.3; hi: 0.9; d: 0.46; tip: H.tip("menulook") }
                NumSlider { key: "mn_text"; label: "Rows and words"; lo: 0.8; hi: 1.3; d: 1; tip: H.tip("menulook") }
                NumSlider { key: "mn_op"; label: "Background"; lo: 0.4; hi: 1; d: 1; tip: H.tip("menulook") }
                NumSlider { key: "mn_dim"; label: "Theme behind goes dark"; lo: 0; hi: 0.8; d: 0.35; tip: H.tip("menulook") }
            }
            UiSection {
                id: mnBox
                title: "Icons and buttons in the menu"
                tip: H.tip("menulook")
                shown: ins.isTab("style") && ins.keepsMenu
                note: M.nameIn(M.menuShapes, ins.cl().mn_shape || "", "Cut corners")
                UiTiles { tip: H.tip("menulook"); columns: 2
                          options: !mnBox.shown || !mnBox.open ? [] : M.menuShapes.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ type: "menu", menuPic: true, bare: true, shape: "", fx: ({}), cluster: M.with1(ins.bcl(), "mn_shape", g.k) }) } })
                          current: ins.cl().mn_shape || ""; onPicked: (k) => ins.setCl("mn_shape", k) }
                UiChoice { label: "Icon style"; tip: H.tip("menulook"); width: parent.width; options: M.iconStyles
                           cfgFor: (function (k) { return { cfg: ins.cfgWith({ type: "menu", menuPic: true, bare: true, shape: "", fx: ({}), cluster: M.with1(ins.bcl(), "mn_pack", k) }) } })
                           current: ins.cl().mn_pack || ""; onPicked: (k) => ins.setCl("mn_pack", k) }
            }
            // ================================================================ ITEM: words
            UiSection {
                id: lbSec
                open: true; title: "Words"
                tip: H.tip("words")
                note: ins.cl().lb_text || "Label"
                shown: ins.isTab("style") && ins.type === "label"
                UiField { id: lbText; label: "What it says"; tip: H.tip("words"); width: parent.width; text: ins.type === "label" ? "" + (ins.cl().lb_text || "") : ""; placeholder: "Label"
                          onDone: if (ins.type === "label" && lbText.text !== (ins.cl().lb_text || "")) ins.setCl("lb_text", lbText.text) }
                UiTiles { tip: H.tip("words"); columns: 3; lift: true
                          options: !lbSec.shown || !lbSec.open ? [] : [{ k: "", n: "Plain" }, { k: "engraved", n: "Engraved" }, { k: "raised", n: "Raised" }, { k: "stamped", n: "Stamped" }, { k: "outline", n: "Outline" }, { k: "neon", n: "Neon" }].map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "lb_look", g.k) }) } })
                          current: ins.cl().lb_look || ""; onPicked: (k) => ins.setCl("lb_look", k) }
                UiSwitch { label: "Bold"; tip: H.tip("words"); checked: ins.cl().lb_bold === true; onToggled: (on) => ins.setCl("lb_bold", on ? true : "") }
            }
            UiHead { text: "Materials and lettering"; shown: ins.isTab("style") && ins.madePieces.length > 0 }
            MadePanel { insp: ins; shown: ins.isTab("style") && ins.madePieces.length > 0 }
            // the lettering: any item with words or numbers of its own
            UiSection {
                id: fontSec
                title: "Lettering"
                tip: H.tip("lettering")
                readonly property string now: ins.cl().font || ""
                note: SF.find(now) ? SF.find(now).n : now.indexOf("own_") === 0 ? now.slice(4).replace(/_/g, " ") : M.nameIn(Fonts.list, now, "Standard")
                shown: ins.isTab("style") && ins.item !== null && (ins.gauge || ins.type === "label" || ins.type === "menu" || ins.type === "controls" || ins.type === "volume" || ins.type === "music" || (M.isKit(ins.item) && (ins.type !== "camera" || ["title", "speed"].some(function (p) { return Kit.shows("camera", ins.cl(), p) }))))
                property string kindPick: ""                 // the kind looked at; "" = the one the item's lettering is of
                readonly property string kind: kindPick !== "" ? kindPick : SF.kindOf(now)
                onNowChanged: kindPick = ""
                UiChoice { label: "Kind"; tip: H.tip("lettering"); width: fontSec.width - 24; options: SF.kinds; current: fontSec.kind; onPicked: (k) => fontSec.kindPick = k }
                Text { visible: fontSec.kind === "own" && ins.ownOf("lettering").length === 0; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "None yet. Upload a .ttf or .otf file: it goes into this theme, so it shows on the head unit too." }
                UiTiles { tip: H.tip("lettering"); columns: 3; lift: ins.type === "label"
                          options: !fontSec.shown || !fontSec.open ? [] : Fonts.list.filter(function (f) { return SF.basic[f.k] === fontSec.kind }).map(function (f) { return { k: f.k, n: f.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "font", f.k) }) } }).concat(SF.list.filter(function (f) { return f.g === fontSec.kind }).map(function (f) { return { k: SF.key(f), n: f.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "font", "fam:" + f.f) }) } })).concat((fontSec.kind === "own" ? ins.ownOf("lettering") : []).map(function (f) {
                              return { k: "own:" + f.file, n: f.name, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "font", "fam:" + f.family) }) } }))
                          current: SF.find(fontSec.now) ? fontSec.now : fontSec.now.indexOf("own_") === 0 ? "own:" + (ins.ownOf("lettering").filter(function (f) { return "own_" + Studio.slugOf(f.name) === fontSec.now })[0] || {}).file : fontSec.now
                          onPicked: (k) => { var st = SF.find(k); if (st) { var sf = Studio.useMade("lettering", ":/studiofonts/" + st.file + ".ttf"); if (sf.font) ins.setCl("font", sf.font); return }
                                             if (k.indexOf("own:") !== 0) { ins.setCl("font", k); return } var u = Studio.useMade("lettering", k.slice(4)); if (u.font) ins.setCl("font", u.font) } }
                OwnParts { kind: "lettering"; what: "typeface"; add: "Upload a font"; onAdded: fontSec.kindPick = "own" }
                // the scale's numbers lie in a drawing that can be made of a material
                UiSwitch { visible: ins.numsOnMat; label: "Plain scale numbers"; hint: "They keep their own colour, not the material's"; tip: H.tip("plainnums")
                           checked: ins.cl().nums_tied !== true; onToggled: (on) => ins.setCl("nums_tied", on ? "" : true) }
            }
            // ================================================================ S3g: ITEM: line
            UiSection {
                id: lineSec
                open: true; title: "Line style"
                tip: H.tip("lineitem")
                note: M.nameIn(M.lineStyles, ins.cl().ln || "", "Solid")
                shown: ins.isTab("style") && ins.type === "line"
                function v(k, d) { var c = ins.cl(); return c[k] !== undefined && c[k] !== "" ? Number(c[k]) : d }
                UiTiles { tip: H.tip("lineitem"); columns: 3
                          options: !lineSec.shown || !lineSec.open ? [] : M.lineStyles.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "ln", g.k) }) } })
                          current: ins.cl().ln || ""; onPicked: (k) => ins.setCl("ln", k) }
            }
            UiSection {
                id: lineLook
                title: "Line and glow"
                tip: H.tip("lineitem")
                shown: ins.isTab("style") && ins.type === "line"
                VisSlider { panel: ins; width: parent.width; pre: "ln_"; key: "gap"; tip: H.tip("lineitem"); label: "Gaps"; lo: 0.4; hi: 4; st: 0.1
                            visible: ["dash", "dots", "blocks", "double", "ticks"].indexOf(ins.cl().ln || "") >= 0
                            fmt: function (v) { return Math.round(v * 100) + " %" }
                            getv: function (c, k) { return Number(c.ln_gap) || 1 }
                            stdv: function (c, k) { return 1 } }
                UiChoice { tip: H.tip("lineitem"); label: "Glow"; cfgFor: ins.clPic("glow", "off"); width: lineLook.width - 24
                           options: [{ k: "off", n: "Off" }, { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" }]
                           current: ins.cl().glow || "off"; onPicked: (k) => ins.setCl("glow", k) }
                UiChoice { tip: H.tip("lineitem"); label: "Ends"; cfgFor: ins.clPic("cap", ""); width: lineLook.width - 24
                           options: [{ k: "", n: "Square" }, { k: "round", n: "Round" }]
                           current: ins.cl().cap || ""; onPicked: (k) => ins.setCl("cap", k) }
                Text { width: lineLook.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Where its ends are and how thick it is: Move and size tab. Its colour: Colours tab > Line." }       // S3v
            }
            // ================================================================ S3g: GAUGE: pictures, dial layout, segments

            // ================================================================ ITEM: controls
            // S3p: the Buttons item, in fold-out sections like the gauges (each shows its value on the right). The
            // effects (glow, glass, finish, rim, tilt, start-up) are set for the whole tray and drawn on every button.
            // ---- S3v: the apps tray (a Buttons item with cluster tray: true; fdc2ui/Controls.qml) ----
            UiSection {
                id: trayStyleSec
                title: "Apps tray"
                tip: H.tip("apptray")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray === true
                open: true
                function at(k, d) { var v = ins.cl()["at_" + k]; return v === undefined || v === "" || v === null ? d : v }
                function set(k, v) { ins.setCl("at_" + k, v) }
                note: (at("mode", "grid") === "grid" ? "Always showing" : "Opens from a button") + ", " + (at("icons", "buttons") === "plain" ? "plain icons" : "button look")
                UiSegment { tip: H.tip("apptray"); width: parent.width
                            options: [{ k: "grid", n: "Always showing" }, { k: "button", n: "Opens from a button" }]
                            current: trayStyleSec.at("mode", "grid"); onPicked: (k) => trayStyleSec.set("mode", k) }
                UiDropdown { tip: H.tip("apptray"); label: "App icons"; width: parent.width
                             options: [{ k: "buttons", n: "In the button look (Look below)" }, { k: "plain", n: "Plain icons" }]
                             current: trayStyleSec.at("icons", "buttons"); onPicked: (k) => trayStyleSec.set("icons", k === "buttons" ? "" : k) }
                UiSwitch { tip: H.tip("apptray"); label: "App names"; checked: trayStyleSec.at("names", true) === true; onToggled: (on) => trayStyleSec.set("names", on ? "" : false) }
                UiSwitch { tip: H.tip("apptray"); label: "Letter row (A, B, C ...)"; checked: trayStyleSec.at("letters", true) === true; onToggled: (on) => trayStyleSec.set("letters", on ? "" : false) }
                UiSwitch { tip: H.tip("apptray"); label: "Search box"; checked: trayStyleSec.at("search", false) === true; onToggled: (on) => trayStyleSec.set("search", on ? true : "") }
                UiSwitch { tip: H.tip("apptray"); label: "Recent apps first"; checked: trayStyleSec.at("recent", true) === true; onToggled: (on) => trayStyleSec.set("recent", on ? "" : false) }
                UiSwitch { tip: H.tip("apptray"); label: "Background behind the tray"; visible: trayStyleSec.at("mode", "grid") === "grid"
                           hint: "The pop-out always has one; its colour is in the Colours tab"
                           checked: trayStyleSec.at("bg", false) === true; onToggled: (on) => trayStyleSec.set("bg", on ? true : "") }
                Column {
                    visible: trayStyleSec.at("mode", "grid") === "button"
                    width: parent.width; spacing: S.sp1
                    UiField { id: trayLab; tip: H.tip("apptray"); label: "Button name (empty: icon only)"; width: parent.width; text: "" + trayStyleSec.at("label", "APPS")
                              onDone: trayStyleSec.set("label", trayLab.text === "APPS" ? "" : trayLab.text) }
                }
                Text { width: trayStyleSec.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "The Studio shows pretend apps; the car shows its own. How the buttons look (style, glow, glass, finish, rim) is in the sections below, the same as any Buttons item. Sizes and where it opens: Move and size tab > Apps tray layout." }
            }
            UiSection {
                id: ctlLookSec
                open: true; title: "Button style"; tip: H.tip("controlsitem")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.ctlLooks, ins.cl().look || "oem", "OEM")
                UiTiles { tip: H.tip("controlsitem"); columns: 3
                          options: !(ctlLookSec.open && ins.type === "controls") ? [] : M.ctlLooks.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "look", g.k) }) } })
                          current: ins.cl().look || "oem"; onPicked: (k) => ins.setCl("look", k) }
            }
            UiSection {
                id: ctlGroupSec
                title: "What the buttons do"; tip: H.tip("controlsitem")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray !== true
                note: M.nameIn(M.ctlGroups, ins.cl().group || "roof", "Roof")
                UiTiles { tip: H.tip("controlsitem"); columns: 3
                          options: !(ctlGroupSec.open && ins.type === "controls") ? [] : M.ctlGroups.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(M.with1(ins.bcl(), "buttons", ""), "group", g.k) }) } })
                          current: ins.cl().group || "roof"
                          onPicked: (k) => { var c = M.with1(ins.cl(), "group", k); delete c.buttons; delete c.button; delete c.appCount; ins.clearTry(); ins.put({ cluster: c }) } }
            }
            UiSection {
                id: ctlTypeSec
                title: "Button type"; tip: H.tip("controlsitem")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray !== true
                note: M.nameIn(M.ctlVariants, ins.cl().variant || "full", "Full set")
                UiTiles { tip: H.tip("controlsitem"); columns: 3
                          options: !(ctlTypeSec.open && ins.type === "controls") ? [] : M.ctlVariants.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "variant", g.k) }) } })
                          current: ins.cl().variant || "full"; onPicked: (k) => ins.setCl("variant", k) }
            }
            UiSection {
                id: ctlBtnSec
                title: "What it shows"; tip: H.tip("btnsetup")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray !== true
                note: (ins.cl().variant || "full") === "single" ? M.nameIn(M.ctlAllButtons(), ins.cl().button || ((M.ctlButtons[ins.cl().group || "roof"] || [{ k: "" }])[0].k), "")
                                                              : btnSetup.list.length + (btnSetup.list.length === 1 ? " button" : " buttons")
                UiDropdown { tip: H.tip("controlsitem"); visible: (ins.cl().variant || "full") === "single"; label: "Button shown"; width: parent.width
                          options: M.ctlAllButtons()
                          current: ins.cl().button || ((M.ctlButtons[ins.cl().group || "roof"] || [{ k: "" }])[0].k)
                          onPicked: (k) => ins.setCl("button", k === M.ctlButtons[ins.cl().group || "roof"][0].k ? "" : k) }
                Column {
                    id: btnSetup
                    width: parent.width; spacing: S.sp1
                    visible: ins.type === "controls" && (ins.cl().variant || "full") !== "single"
                    readonly property var list: ins.type === "controls" ? M.ctlButtonsNow(ins.cl()) : []
                    readonly property var all: M.ctlAllButtons()
                    function setList(a) {
                        var own = M.ctlButtonsNow({ group: ins.cl().group || "roof" })
                        var c = M.with1(ins.cl(), "buttons", JSON.stringify(a) === JSON.stringify(own) ? "" : a)   // the set's own buttons again: nothing stored
                        delete c.appCount
                        ins.put({ cluster: c })
                    }
                    function resize(n) {
                        var a = list.slice(), own = M.ctlButtonsNow({ group: ins.cl().group || "roof" })
                        while (a.length > n) a.pop()
                        while (a.length < n) a.push(own.filter(function (x) { return a.indexOf(x) < 0 })[0] || all.filter(function (b) { return b.k !== "amenu" && a.indexOf(b.k) < 0 })[0].k)
                        setList(a)
                    }
                    Row {
                        spacing: S.sp2
                        Text { anchors.verticalCenter: parent.verticalCenter; color: S.text; font.pixelSize: S.fs
                               text: btnSetup.list.length + (btnSetup.list.length === 1 ? " button" : " buttons") }
                        UiButton { icon: "\u2212"; label: "Fewer"; tip: H.tip("btnsetup"); enabled: btnSetup.list.length > 1; onClicked: btnSetup.resize(btnSetup.list.length - 1) }
                        UiButton { icon: "+"; label: "More"; tip: H.tip("btnsetup"); enabled: btnSetup.list.length < 8; onClicked: btnSetup.resize(btnSetup.list.length + 1) }
                    }
                    Repeater {
                        model: btnSetup.list.length
                        UiDropdown {
                            required property int index
                            tip: H.tip("btnsetup"); width: btnSetup.width
                            label: "Button " + (index + 1)
                            options: btnSetup.all; current: btnSetup.list[index] || ""
                            onPicked: (k) => { var a = btnSetup.list.slice(); a[index] = k; btnSetup.setList(a) }
                        }
                    }
                }
            }
            UiSection {
                id: ctlAppSec
                title: "App buttons show"; tip: H.tip("appbuttons")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray !== true
                       && M.ctlButtonsNow(ins.cl()).concat([ins.cl().button || ""]).some(function (k) { return /^app[1-8]$/.test(k) })
                note: M.nameIn(M.appShows, ins.cl().appShow || "last", "Last apps")
                UiTiles { tip: H.tip("appbuttons"); columns: 2
                          options: !(ctlAppSec.open && ins.type === "controls") ? [] : M.appShows.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "appShow", g.k) }) } })
                          current: ins.cl().appShow || "last"; onPicked: (k) => ins.setCl("appShow", k) }
            }
            UiSection {
                id: ctlLaySec
                title: "Layout"; tip: H.tip("traylayout")
                shown: ins.isTab("style") && ins.type === "controls" && ins.cl().tray !== true && (ins.cl().variant || "full") === "full"
                note: M.nameIn(M.ctlLayouts, ins.cl().layout || "grid", "Grid")
                UiTiles { tip: H.tip("traylayout"); columns: 3
                          options: !(ctlLaySec.open && ins.type === "controls") ? [] : M.ctlLayouts.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "layout", g.k) }) } })
                          current: ins.cl().layout || "grid"; onPicked: (k) => ins.setCl("layout", k) }
            }
            UiSection {
                id: ctlAnimSec
                title: "Sub menu"; tip: H.tip("traylayout")
                shown: ins.isTab("style") && ins.type === "controls" && (ins.cl().variant || "full") === "menu"
                note: M.nameIn(M.ctlMenuLayouts, ins.cl().menuLayout || "line", "Line") + ", " + M.nameIn(M.ctlAnims, ins.cl().anim || "pop", "Pop")
                // S3q: two fold-outs: how the sub menu lays out when open (thumbnails), and how it opens
                UiSection {
                    id: ctlMenuLaySec
                    title: "Opens as"; tip: H.tip("traylayout")
                    note: M.nameIn(M.ctlMenuLayouts, ins.cl().menuLayout || "line", "Line")
                    UiTiles { tip: H.tip("traylayout"); columns: 2
                              options: !(ctlMenuLaySec.open && ctlAnimSec.open && ins.type === "controls") ? []
                                       : M.ctlMenuLayouts.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "menuLayout", g.k), previewMenu: true }) } })
                              current: ins.cl().menuLayout || "line"; onPicked: (k) => ins.setCl("menuLayout", k === "line" ? "" : k) }
                }
                UiSection {
                    id: ctlMenuAnimSec
                    title: "Animation"; tip: H.tip("traylayout")
                    note: M.nameIn(M.ctlAnims, ins.cl().anim || "pop", "Pop")
                    UiChoice { tip: H.tip("traylayout"); options: M.ctlAnims; current: ins.cl().anim || "pop"; onPicked: (k) => ins.setCl("anim", k === "pop" ? "" : k) }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: M.nameIn(M.ctlAnimHints, ins.cl().anim || "pop", "") + "  Press Test it here and tap the menu button to watch it." }
                }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Which side it opens to, its button size, gap and distance: Move and size tab > Sub menu." }       // S3v

            }
            UiSection {
                id: ctlIconSec
                title: "Icon style"; tip: H.tip("iconstyle")
                shown: ins.isTab("style") && ins.type === "controls"
                readonly property string now: ins.cl().iconset || ""
                note: now.indexOf("own_") === 0 ? now.slice(4).replace(/_/g, " ") : M.nameIn(M.iconStyles, now, "Line")
                UiTiles { tip: H.tip("iconstyle"); columns: 3
                          options: !(ctlIconSec.open && ins.type === "controls") ? [] : M.iconStyles.map(function (g) { return { k: g.k, n: g.n, h: g.h, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "iconset", g.k) }) } }).concat(ins.ownOf("icons").map(function (r) {
                              return { k: "own:" + r.file, n: r.name, cfg: ins.cfgWith({ cluster: M.withAll(ins.bcl(), { iconset: "own", icurls: r.urls }) }) } }))
                          current: ctlIconSec.now.indexOf("own_") === 0 ? "own:" + (ins.ownOf("icons").filter(function (r) { return "own_" + Studio.slugOf(r.name) === ctlIconSec.now })[0] || {}).file : ctlIconSec.now
                          onPicked: (k) => { if (k.indexOf("own:") !== 0) { ins.setCl("iconset", k); return } var u = Studio.useMade("icons", k.slice(4)); if (u.set) ins.setCl("iconset", u.set) } }
                OwnParts { kind: "icons"; what: "icon set" }
            }
            UiSection {
                id: ctlTileSec
                title: "Tile shape"; tip: H.tip("controlsitem")
                shown: ins.isTab("style") && ins.type === "controls" && (ins.cl().look || "oem") === "tile"
                note: M.nameIn(M.shapeList, ins.cl().tileShape || "pod", "Hex pod")
                UiTiles { tip: H.tip("controlsitem"); columns: 3
                          options: !(ctlTileSec.open && ins.type === "controls") ? [] : M.shapeList.filter(function (g) { return g.k !== "" }).map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "tileShape", g.k) }) } })
                          current: ins.cl().tileShape || "pod"; onPicked: (k) => ins.setCl("tileShape", k) }
            }
            UiSection {
                id: ctlFx_bglow
                title: "Glow"; tip: H.tip("btneffects")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.btnGlows, ins.cl().bglow || "", "Off")
                UiTiles { tip: H.tip("btneffects"); columns: 3
                          options: !(ctlFx_bglow.open && ins.type === "controls") ? [] : M.btnGlows.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "bglow", g.k) }) } })
                          current: ins.cl().bglow || M.btnGlows[0].k; onPicked: (k) => ins.setCl("bglow", k === M.btnGlows[0].k ? "" : k) }
                InkButton { role: "glow" }
            }
            UiSection {
                id: ctlFx_bglass
                title: "Glass reflection"; tip: H.tip("btneffects")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.btnGlass, ins.cl().bglass || "", "Off")
                UiTiles { tip: H.tip("btneffects"); columns: 3
                          options: !(ctlFx_bglass.open && ins.type === "controls") ? [] : M.btnGlass.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "bglass", g.k) }) } })
                          current: ins.cl().bglass || M.btnGlass[0].k; onPicked: (k) => ins.setCl("bglass", k === M.btnGlass[0].k ? "" : k) }
                InkButton { role: "btGlass" }
            }
            UiSection {
                id: ctlFx_bfin
                title: "Surface finish"; tip: H.tip("btneffects")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.btnFinishes, ins.cl().bfin || "", "Flat")
                UiTiles { tip: H.tip("btneffects"); columns: 3
                          options: !(ctlFx_bfin.open && ins.type === "controls") ? [] : M.btnFinishes.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "bfin", g.k) }) } })
                          current: ins.cl().bfin || M.btnFinishes[0].k; onPicked: (k) => ins.setCl("bfin", k === M.btnFinishes[0].k ? "" : k) }
            }
            UiSection {
                id: ctlFx_brim
                title: "Rim"; tip: H.tip("btneffects")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.btnRims, ins.cl().brim || "", "None")
                UiTiles { tip: H.tip("btneffects"); columns: 3
                          options: !(ctlFx_brim.open && ins.type === "controls") ? [] : M.btnRims.map(function (g) { return { k: g.k, n: g.n, cfg: ins.cfgWith({ cluster: M.with1(ins.bcl(), "brim", g.k) }) } })
                          current: ins.cl().brim || M.btnRims[0].k; onPicked: (k) => ins.setCl("brim", k === M.btnRims[0].k ? "" : k) }
            }
            UiSection {
                id: ctlFx_bstart
                title: "Start-up"; tip: H.tip("btneffects")
                shown: ins.isTab("style") && ins.type === "controls"
                note: M.nameIn(M.btnStarts, ins.cl().bstart || "none", "None")
                UiChoice { tip: H.tip("btneffects"); options: M.btnStarts; current: ins.cl().bstart || "none"; onPicked: (k) => ins.setCl("bstart", k === "none" ? "" : k) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "The buttons appear one after another when the screen comes on. Pick it again to watch." }
            }

            // ================================================================ ITEM: info text
            UiSection {
                open: true; title: "Text layout"
                tip: H.tip("textitem")
                shown: ins.isTab("style") && M.isInfoType(ins.type) && !ins.kit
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
                UiSwitch { label: "Keep text inside the shape"; tip: H.tip("tab_text"); checked: ins.item !== null && ins.item.tfit !== false; onToggled: (on) => ins.put({ tfit: on }) }
                UiSwitch { label: "Wrap text onto more lines"; tip: H.tip("tab_text"); checked: ins.item !== null && ins.item.wrap === true; onToggled: (on) => ins.put({ wrap: on }) }
            }

            // ================================================================ ITEM: the model widget (S3h: one drop-down per slot)
            UiSection {                               // the whole scene's intensity, above the slots
                title: "Whole scene"
                open: true
                tip: H.tip("zc_intensity")
                shown: ins.isTab("style") && ins.type === "zcar"
                UiSlider { from: 0; to: 200; stepBy: 5; std: 100; label: "Intensity"; tip: H.tip("zc_intensity")
                           value: (ins.cl().zc_intensity !== undefined ? Number(ins.cl().zc_intensity) : 1) / 2
                           valueText: Math.round((ins.cl().zc_intensity !== undefined ? Number(ins.cl().zc_intensity) : 1) * 100) + " %"
                           onMoved: (v) => ins.tryProps = { cluster: M.with1(ins.cl(), "zc_intensity", Math.round(v * 40) / 20) }
                           onReleased: (v) => { var x = Math.round(v * 40) / 20; ins.tryProps = null; ins.setCl("zc_intensity", Math.abs(x - 1) < 0.01 ? "" : x) } }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Where everything sits (the whole scene and each part): Move and size tab > Model scene." }       // S3v
                UiSwitch { label: "Keep the view still"; hint: "The view and the model stay put; only its parts move"; tip: H.tip("zc_fixed"); checked: ins.cl().zc_fixed === true; onToggled: (on) => ins.setCl("zc_fixed", on ? true : "") }
                UiChoice { visible: ins.cl().zc_fixed === true; label: "Seen from"; tip: H.tip("zc_fixed"); options: [{ k: "", n: "Behind" }, { k: "front", n: "In front" }]
                           current: ins.cl().zc_front === true ? "front" : ""; onPicked: (k) => ins.setCl("zc_front", k === "front" ? true : "") }
                UiSlider { visible: ins.cl().zc_fixed === true; from: 0; to: 60; stepBy: 1; std: 17; label: "Height of the view"; tip: H.tip("zc_fixed")
                           readonly property real cur: ins.cl().zc_height !== undefined && ins.cl().zc_height !== "" ? Number(ins.cl().zc_height) : 17
                           value: cur / 60; valueText: Math.round(cur) + " °"
                           onMoved: (v) => ins.tryProps = { cluster: M.with1(ins.cl(), "zc_height", Math.round(v * 60)) }
                           onReleased: (v) => { ins.tryProps = null; ins.setCl("zc_height", Math.round(v * 60) === 17 ? "" : Math.round(v * 60)) } }
                UiSlider { from: -100; to: 100; stepBy: 5; std: 0; label: "Curve in the road"; tip: H.tip("zc_bend")
                           readonly property real cur: Number(ins.cl().zc_bend || 0)
                           function at(v) { return Math.round((v * 2 - 1) * 20) / 20 }
                           value: (cur + 1) / 2; valueText: Math.round(cur * 100) + " %"
                           onMoved: (v) => ins.tryProps = { cluster: M.with1(ins.cl(), "zc_bend", at(v)) }
                           onReleased: (v) => { ins.tryProps = null; ins.setCl("zc_bend", at(v) === 0 ? "" : at(v)) } }
            }
            // one section for each of Model, Ground, Edging, Prop 1, Prop 2, FX 1 and FX 2; each can be stacked up to 5 times
            Repeater {
                model: ins.type === "zcar" ? Z.shownSlots(ins.cl(), ({})) : []
                UiSection {
                    id: zsec
                    required property var modelData
                    readonly property string k: modelData.k
                    readonly property var keys: ins.type === "zcar" ? Z.stackKeys(ins.cl(), ({}), k) : [k]
                    readonly property bool isOn: ins.zcGet(k + "_on") === true
                    title: Z.slotName(modelData)
                    tip: H.tip("zc" + modelData.kind)
                    shown: ins.isTab("style") && ins.type === "zcar"
                    note: (!isOn ? "Off" : (Z.name(ins.zcList(k), ins.zcGet(k)) || "Missing") + ", " + Z.lookName(ins.zcGet(k + "_look")))
                          + (isOn && keys.length > 1 ? "  +" + (keys.length - 1) : "")
                    Repeater {
                        model: zsec.keys
                        SlotControls {
                            required property string modelData
                            insp: ins
                            key: modelData
                        }
                    }
                }
            }
            UiSection {
                title: "Effects"
                tip: H.tip("zceffects")
                shown: ins.isTab("style") && ins.type === "zcar"
                note: Z.effects.filter(function (e) { return ins.zcGet(e.k) === true }).map(function (e) { return e.n }).join(", ") || "None"
                Repeater {
                    model: ins.type === "zcar" ? Z.effects : []
                    UiSwitch { tip: H.tip("zceffects")
                        required property var modelData
                        label: modelData.n
                        checked: ins.zcGet(modelData.k) === true
                        onToggled: (on) => ins.zcSet1(modelData.k, on)
                    }
                }
            }

            // ================================================================ ITEM: card and edge
            // S3g: the Card tab is laid out like the Style tab: one drop-down per setting, and every setting here is
            // the card's own (the gauge or item on it keeps its Style settings)
            UiSection {
                id: cardSec
                title: "Card behind"
                open: true
                tip: H.tip("cardbehind")
                shown: ins.isTab("shape") && ins.type !== "shape"     // a plain shape is its own card
                note: ins.item === null ? "" : (ins.item.bare === true ? "Off" : "On")
                UiSwitch { visible: ins.type !== "shape"; label: "Card behind"; hint: "A panel behind the item"; tip: H.tip("cardbehind"); checked: ins.item !== null && ins.item.bare !== true
                           onToggled: (on) => ins.put({ bare: !on }) }
                UiButton {
                    visible: ins.gauge && ins.cardOn
                    label: "Copy from the gauge"
                    tip: H.tip("cardmatch")
                    onClicked: {
                        var c = ins.cl(), f = M.copy(ins.fxOf(ins.item))
                        function setK(k, v) { if (v) f[k] = v; else delete f[k] }
                        function on(v, offs) { return v && offs.indexOf(v) < 0 }
                        setK("cpat", on(c.bg, ["plain"]) && c.bg !== "picture" ? c.bg : "")
                        setK("ctex", on(c.texture, ["none"]) ? "scan" : "")
                        setK("cfin", on(c.depth, ["flat"]) ? (c.depth === "rich" ? "rich" : "soft") : "")
                        setK("cglow", on(c.glow, ["off"]) ? (c.glow === "strong" ? "strong" : "soft") : "")
                        setK("cglowdir", c.glowdir || "")
                        setK("cglass", on(c.glass, ["off", "none"]) ? "soft" : "")
                        setK("cvig", on(c.vignette, ["off"]) ? "soft" : "")
                        setK("cshim", on(c.shimmer, ["off", "none"]) ? "soft" : "")
                        ins.put({ fx: f })
                    }
                }
            }
            UiSection {
                id: cornerSec
                title: "Corner rounding"
                tip: H.tip("cornerround")
                shown: ins.isTab("shape") && ins.cardOn
                note: (ins.fxOf(ins.item).radius !== undefined && ins.fxOf(ins.item).radius !== "") ? Number(ins.fxOf(ins.item).radius).toFixed(1) : "Theme"
                // S3e: corner rounding is per item now (it was one value for the whole theme, on the Look page)
                UiSlider { from: 0; to: 3; stepBy: 0.1; label: "Corner rounding"; tip: H.tip("cornerround")
                           readonly property bool own: { var v = ins.fxOf(ins.item).radius; return v !== undefined && v !== null && v !== "" }
                           readonly property real rv: own ? Number(ins.fxOf(ins.item).radius) : Theme.radius
                           value: rv / 3; valueText: own ? rv.toFixed(1) : rv.toFixed(1) + " (theme)"
                           onMoved: (v) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "radius", Math.round(v * 30) / 10) }
                           onReleased: (v) => { ins.tryProps = null; ins.setFx("radius", Math.round(v * 30) / 10) } }
            }
            UiSection {
                id: shapeSec
                title: "Shape"
                tip: H.tip("tab_shape")
                shown: ins.isTab("shape") && ins.item !== null
                note: ins.item ? M.nameIn(M.shapeList, ins.item.shape || "", "Rectangle") : ""
                UiTiles {
                    tip: H.tip("tab_shape"); columns: 3; lift: true
                    options: !(ins.item && shapeSec.open) ? [] : M.shapeList.map(function (o) { return { k: o.k === "" ? "rect0" : o.k, n: o.n, cfg: ins.cfgWith({ shape: o.k, shapeadj: ({}), bare: ins.cardOn ? ins.baseCfg.bare : false, fx: M.with1(ins.baseCfg.fx, "", "") }) } })
                    current: ins.item && !((ins.item.shapeadj || ({})).pts) ? (ins.item.shape || "rect0") : ""
                    trying: ins.tryTag.indexOf("shape:") === 0 ? (ins.tryTag.slice(6) || "rect0") : ""
                    onPicked: (k) => { if (k !== current) ins.tryOrUse("shape:" + (k === "rect0" ? "" : k), { shape: k === "rect0" ? "" : k, shapeadj: ({}) }) }
                }
                Text { visible: Studio.customShapes.length > 0; text: "Your own shapes"; color: S.dim; font.pixelSize: S.fs }
                Grid {
                    columns: 3; spacing: S.sp2; width: parent.width
                    // S3e: shapes saved from the points editor
                    Repeater {
                        model: ins.item && shapeSec.open ? Studio.customShapes : []
                        Rectangle {
                            id: csh
                            required property var modelData
                            required property int index
                            width: (parent.width - 2 * S.sp2) / 3; height: width * 0.62 + 22; radius: S.radius
                            color: cshm.containsMouse ? S.hover : S.row
                            border.color: S.line; border.width: 1
                            ShapeCard { x: 6; y: 6; width: parent.width - 12; height: parent.height - 26; shape: "rect"
                                        adjPts: csh.modelData.pts || []; adjSmooth: csh.modelData.smooth === true
                                        fill: S.hover; stroke: S.dim; strokeW: 1 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 17; width: parent.width - 4; elide: Text.ElideRight; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 10
                                   horizontalAlignment: Text.AlignHCenter; text: csh.modelData.name; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: cshm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: (m) => {
                                            var a = { pts: csh.modelData.pts }; if (csh.modelData.smooth === true) a.smooth = true
                                            ins.put({ shape: (ins.item.shape || "") === "" ? "rect" : ins.item.shape, shapeadj: a })
                                        } }
                            UiKey { name: csh.modelData.name; onPress: cshm.clicked(null) }
                            UiTip { text: H.tip("customshape"); hovered: cshm.containsMouse }
                            // removing one deletes its file, so it asks first (it used to go on a right-click, without a word)
                            Rectangle {
                                id: cshDel
                                property bool sure: false
                                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 2
                                visible: cshm.containsMouse || cshx.containsMouse || sure || cshk.activeFocus
                                width: sure ? parent.width - 4 : 20; height: 20; radius: 4; color: sure ? S.danger : S.panel2; border.color: S.line
                                Text { anchors.centerIn: parent; text: cshDel.sure ? "Delete?" : "✕"; color: cshDel.sure ? S.bg : S.text; font.pixelSize: S.fsSmall; font.bold: cshDel.sure }
                                function go() { if (sure) Studio.deleteCustomShape(csh.index); else { sure = true; unsure.restart() } }
                                Timer { id: unsure; interval: 4000; onTriggered: cshDel.sure = false }
                                MouseArea { id: cshx; anchors.fill: parent; hoverEnabled: true; onClicked: cshDel.go() }
                                UiKey { id: cshk; radius: 4; name: (cshDel.sure ? "Really delete " : "Delete ") + csh.modelData.name; onPress: cshDel.go() }
                            }
                        }
                    }
                }
            }
            // S3g: the card's own points, as a drop-down of its own (it was inside Shape)
            UiSection {
                id: ptsSec
                title: "Shape points"
                tip: H.tip("customshape")
                shown: ins.isTab("shape") && ins.item !== null && (ins.item.shape || "") !== "" && ins.item.bare !== true
                note: (ins.item && ins.item.shapeadj && ins.item.shapeadj.pts) ? "Edited" : "Standard"
                // shape points: drag a dot to reshape the card
                Column {
                    width: parent.width; spacing: S.sp2
                    Text { text: "Drag a dot to reshape the card"; color: S.faint; font.pixelSize: S.fsSmall }
                    Rectangle {
                        id: ptsBox
                        width: parent.width; height: Math.min(150, width / Math.max(0.5, ins.itemAspect)); color: S.bg; radius: S.radius
                        readonly property var pts: ins.item ? (ins.ptsDrag ? ins.ptsDrag : ins.tryProps && ins.tryProps.shapeadj ? ins.tryProps.shapeadj.pts : M.shapeNorm(ins.item, ins.itemAspect)) : []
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
                                    onPositionChanged: (m) => { if (pressed) ins.ptsMove(moveTo(m)) }
                                    onReleased: (m) => { var f = moveTo(m); ptsBox.gx = -1; ptsBox.gy = -1; ins.ptsDone(f) }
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
            UiHead { text: "Made of"; shown: ins.isTab("shape") && ins.cardOn }
            UiSection {
                id: matSec
                title: "Material and pattern"
                tip: H.tip("matpattern")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                readonly property string now: ins.fxOf(ins.item).mat || ""
                readonly property string own: ins.fxOf(ins.item).mat_name || ""
                readonly property var def: Mat.get(now)
                readonly property string pat: "" + (ins.fxOf(ins.item).cpat || "")
                readonly property string show: ins.matShow !== "" ? ins.matShow : now === "" && pat !== "" ? "pat" : "mat"        // opens on the one this card has
                note: [own !== "" ? own : def ? def.n : "", pat !== "" ? M.nameIn(M.cardPatterns, pat, "") : ""].filter(function (x) { return x !== "" }).join(", ") || "None"
                UiSegment { options: [{ k: "mat", n: "Material" }, { k: "pat", n: "Pattern" }]; current: matSec.show; tip: H.tip("matpattern"); onPicked: (k) => ins.matShow = k }
                UiTiles { visible: matSec.show === "mat"; tip: H.tip("material"); columns: 3; lift: true
                          options: !(ins.curTab === "shape" && matSec.open && matSec.show === "mat") ? [] : ins.matTiles(function (p) { var f = M.withAll(ins.baseCfg.fx || ({}), p); if (p.mat !== "") delete f.card
                                                                                                        return ins.cfgWith(p.mat === "" ? { fx: f } : { fx: f, palette: "x", cols: M.with1(ins.baseCfg.cols || ({}), "card", p.mat_col || Mat.get(p.mat).col) }) })
                          current: matSec.own !== "" ? "own:" + matSec.own : matSec.now; onPicked: (k) => { var p = ins.matWith(k); if (p) ins.put(p) } }
                OwnParts { visible: matSec.show === "mat"; kind: "materials"; what: "material" }
                Row {                            // this material, as it is set now, kept for other themes
                    visible: matSec.show === "mat" && matSec.def !== null; width: parent.width; spacing: S.sp1
                    UiField { id: matNameF; width: parent.width - matSaveB.width - S.sp1; placeholder: "Name, to keep it as your own"; tip: H.tip("ownparts") }
                    UiButton { id: matSaveB; label: "Save"; tip: H.tip("ownparts"); enabled: matNameF.text.trim() !== ""
                               onClicked: { var f = ins.fxOf(ins.item), d = { made_of: f.mat === "own" ? "" : f.mat, picture: f.mat_pic || "", colour: ("" + ins.roleColour("card")).slice(0, 7), pattern_size: Mat.num(f, "mat_g", 1), pattern_depth: Mat.num(f, "mat_b", 1), shine: Mat.num(f, "mat_s", 1), rounded_edge: Mat.num(f, "mat_edge", 0.02) }
                                            if (Studio.saveMaterial(matNameF.text, d)) matNameF.text = "" } }
                }
                FxSlider { visible: matSec.show === "mat" && matSec.def !== null && Mat.sized.indexOf(matSec.now) >= 0; label: "Pattern size"; tip: H.tip("material"); key: "mat_g"; lo: 0.4; hi: 4; d: 1 }
                FxSlider { visible: matSec.show === "mat" && matSec.def !== null && (Mat.deep.indexOf(matSec.now) >= 0 || (matSec.now === "own" && Theme.pictures[(ins.fxOf(ins.item).mat_pic || "") + "__n"] !== undefined)); label: "Pattern depth"; tip: H.tip("material"); key: "mat_b"; lo: 0; hi: 2; d: 1 }
                FxSlider { visible: matSec.show === "mat" && matSec.def !== null; label: "Shine"; tip: H.tip("material"); key: "mat_s"; lo: 0; hi: 2; d: 1 }
                FxSlider { visible: matSec.show === "mat" && matSec.def !== null; label: "Rounded edge"; tip: H.tip("material"); key: "mat_edge"; lo: 0; hi: 0.2; d: 0.02; dec: 3 }
                UiSwitch { visible: matSec.show === "mat" && matSec.def !== null; label: "Pressed in"; hint: "A hollow instead of a raised panel"; tip: H.tip("material"); checked: ins.fxOf(ins.item).mat_sunk === true; onToggled: (on) => ins.setFx("mat_sunk", on ? true : "") }
                Text { visible: matSec.show === "mat" && matSec.def !== null; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "Its colour: Colours tab > Card." }
                CardPart { visible: matSec.show === "pat"; key: "cpat"; opts: M.cardPatterns; tip: H.tip("cardpattern"); open: matSec.open && matSec.show === "pat" }
                FxSlider { visible: matSec.show === "pat" && matSec.pat !== ""; label: "Pattern size"; tip: H.tip("cardpattern"); key: "cpat_scale"; lo: 0.3; hi: 3; d: 1 }
                FxSlider { visible: matSec.show === "pat" && matSec.pat !== ""; label: "Pattern strength"; tip: H.tip("cardpattern"); key: "cpat_amt"; lo: 0; hi: 1; d: 1 }
            }
            UiSection {
                id: rimSec
                title: "Rim"
                tip: H.tip("cardrim")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                readonly property string now: ins.fxOf(ins.item).rim || ""
                note: (now === "" ? "None" : M.nameIn(Mat.rims, now, "")) + (ins.fxOf(ins.item).frame === true && now !== "" ? ", open in the middle" : "")
                UiTiles { tip: H.tip("cardrim"); columns: 3; lift: true
                          options: !(ins.curTab === "shape" && rimSec.open) ? [] : Mat.rims.map(function (m) { var f = M.with1(ins.baseCfg.fx || ({}), "rim", m.k); if (m.k === "") f = M.with1(f, "frame", ""); return { k: m.k, n: m.n, cfg: ins.cfgWith({ fx: f }) } })
                          current: rimSec.now; onPicked: (k) => ins.put({ fx: k === "" ? M.with1(M.with1(ins.fxOf(ins.item), "rim", ""), "frame", "") : M.with1(ins.fxOf(ins.item), "rim", k) }) }
                MatFold { visible: rimSec.now !== ""; insp: ins; ready: ins.curTab === "shape" && rimSec.open; now: ins.fxOf(ins.item).rim_m || ({})
                    cfgOf: function (o) { return ins.cfgWith({ fx: M.with1(ins.baseCfg.fx || ({}), "rim_m", Object.keys(o).length ? o : "") }) }
                    put: function (o, live) { var f = M.with1(ins.fxOf(ins.item), "rim_m", Object.keys(o).length ? o : "")
                        if (live) { ins.tryProps = { fx: f }; return }
                        ins.tryProps = null; var p = { fx: f }; if (ins.ownColours) p.cols = M.with1((ins.item && ins.item.cols) || ({}), "matRim", o.mat ? Mat.rimCol({ rim_m: o }) : ""); ins.put(p) } }
                LayerSteps { visible: rimSec.now !== ""; insp: ins; card: true; part: "rim" }
                UiSwitch { visible: rimSec.now !== ""; label: "Only the rim"; hint: "Open in the middle, like a frame"; tip: H.tip("cardrim"); checked: ins.fxOf(ins.item).frame === true; onToggled: (on) => ins.setFx("frame", on ? true : "") }
                Text { visible: rimSec.now !== ""; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "How wide it is: Move and size tab > Rim, screws and stitches. Its colour: Colours tab > Card." }
            }
            UiSection {
                id: fixSec
                title: "Screws and stitches"
                tip: H.tip("cardfix")
                shown: ins.isTab("shape") && M.madeOf(ins.item); canBeOn: true
                readonly property string now: ins.fxOf(ins.item).fix || ""
                note: [now !== "" ? M.nameIn(Mat.fixes, now, "") : "", ins.fxOf(ins.item).seam === true ? "Stitched" : ""].filter(function (x) { return x !== "" }).join(", ") || "None"
                UiTiles { tip: H.tip("cardfix"); columns: 3; lift: true
                          options: !(ins.curTab === "shape" && fixSec.open) ? [] : Mat.fixes.map(function (m) { return { k: m.k, n: m.n, cfg: ins.cfgWith({ fx: M.with1(M.with1(ins.baseCfg.fx || ({}), "fix", m.k), "fix_s", 0.09) }) } })
                          current: fixSec.now; onPicked: (k) => ins.setFx("fix", k) }
                UiDropdown { visible: fixSec.now !== ""; tip: H.tip("cardfix"); label: "Where the screws go"; width: parent.width; options: Mat.plans.map(function (p) { return { k: p.k, n: p.n } }); current: ins.fxOf(ins.item).fix_n || ""; onPicked: (k) => ins.setFx("fix_n", k) }
                UiSwitch { label: "Stitched edge"; hint: "A row of thread just inside the edge"; tip: H.tip("cardfix"); checked: ins.fxOf(ins.item).seam === true; onToggled: (on) => ins.setFx("seam", on ? true : "") }
            }
            UiSection {
                id: litSec
                title: "Shadow and light"
                tip: H.tip("cardlight")
                shown: ins.isTab("shape") && M.madeOf(ins.item); canBeOn: true
                note: { var f = ins.fxOf(ins.item), a = []; if (f.drop) a.push("Shadow"); if (f.lamp) a.push("Light turned"); if (f.lamp_move === true) a.push("Moves"); return a.join(", ") || "Standard" }
                FxSlider { label: "Shadow behind"; tip: H.tip("cardlight"); key: "drop"; lo: 0; hi: 1.2; d: 0 }
                FxSlider { label: "Light comes from"; tip: H.tip("cardlight"); key: "lamp"; lo: -180; hi: 180; d: 0; dec: 0; mul: 1; suffix: "°" }
                UiSwitch { label: "Light moves in corners"; hint: "The shine slides across as the car turns"; tip: H.tip("cardlight"); checked: ins.fxOf(ins.item).lamp_move === true; onToggled: (on) => ins.setFx("lamp_move", on ? true : "") }
            }
            UiHead { text: "Card effects"; shown: ins.isTab("shape") && ins.cardOn }
            UiSection {
                id: fxSec
                title: "Card effect"
                tip: H.tip("cardfx")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardFxList, ins.fxOf(ins.item).card || "", "Plain")
                UiTiles { tip: H.tip("cardfx"); columns: 3; lift: true
                          options: !(ins.curTab === "shape" && fxSec.open) ? [] : M.cardFxList.map(function (f) { return { k: f.k, n: f.n, cfg: ins.cfgWith({ fx: M.with1(ins.fxOf(ins.item), "card", f.k) }) } })
                          current: ins.item ? (ins.fxOf(ins.item).card || "") : ""
                          onPicked: (k) => ins.setFx("card", k) }
            }
            UiSection {
                id: cglowSec
                title: "Glow"
                tip: H.tip("cardglow")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardGlows, "" + (ins.fxOf(ins.item).cglow || ""), "Off")
                CardPart { key: "cglow"; opts: M.cardGlows; tip: H.tip("cardglow"); open: cglowSec.open }
                UiChoice { visible: !!ins.fxOf(ins.item).cglow; label: "Glow direction"; cfgFor: (function (k) { return { cfg: ins.cfgWith({ fx: M.with1(ins.fxOf(ins.item), "cglowdir", k) }) } }); tip: H.tip("glowdir"); options: M.glowDirs
                           current: ins.fxOf(ins.item).cglowdir || ""; onPicked: (k) => ins.setFx("cglowdir", k) }
            }
            UiSection {
                id: cstartSec
                title: "Start-up"
                tip: H.tip("cardstart")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardStarts, "" + (ins.fxOf(ins.item).cstart || ""), "None")
                CardPart { key: "cstart"; opts: M.cardStarts; moves: true; tip: H.tip("cardstart"); open: cstartSec.open }
            }
            UiSection {
                id: ctexSec
                title: "Screen effect"
                tip: H.tip("cardscreen")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardScreens, "" + (ins.fxOf(ins.item).ctex || ""), "None")
                CardPart { key: "ctex"; opts: M.cardScreens; tip: H.tip("cardscreen"); open: ctexSec.open }
            }
            UiSection {
                id: cfinSec
                title: "Sheen"
                tip: H.tip("cardsheen")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardSheens, "" + (ins.fxOf(ins.item).cfin || ""), "Off")
                CardPart { key: "cfin"; opts: M.cardSheens; tip: H.tip("cardsheen"); open: cfinSec.open }
            }
            UiSection {
                id: cglassSec
                title: "Glass reflection"
                tip: H.tip("cardglass")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardGlass, "" + (ins.fxOf(ins.item).cglass || ""), "Off")
                CardPart { key: "cglass"; opts: M.cardGlass; tip: H.tip("cardglass"); open: cglassSec.open }
            }
            UiSection {
                id: cvigSec
                title: "Edge shading"
                tip: H.tip("cardshade")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardShades, "" + (ins.fxOf(ins.item).cvig || ""), "Off")
                CardPart { key: "cvig"; opts: M.cardShades; tip: H.tip("cardshade"); open: cvigSec.open }
                FxSlider { visible: !!ins.fxOf(ins.item).cvig; label: "Strength"; tip: H.tip("cardshade"); key: "cvig_amt"; lo: 0; hi: 2; d: 1 }
            }
            UiSection {
                id: cshimSec
                title: "Moving light sweep"
                tip: H.tip("cardsweep")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: M.nameIn(M.cardSweeps, "" + (ins.fxOf(ins.item).cshim || ""), "Off")
                CardPart { key: "cshim"; opts: M.cardSweeps; tip: H.tip("cardsweep"); open: cshimSec.open }
            }
            UiSection {
                id: cpicSec
                title: "Picture"
                tip: H.tip("picplace")
                shown: ins.isTab("shape") && ins.cardOn; canBeOn: true
                note: ins.fxOf(ins.item).cardpic ? (ins.fxOf(ins.item).cardpic.name || ins.fxOf(ins.item).cardpic.pic || "On") : "None"
                // S3g: a picture filling the card's shape, kept in proportion
                PicturePicker {
                    id: cardPic
                    keys: ["a"]                   // S3v: its size, place and turn are in the Move and size tab
                    width: parent.width; label: "Card picture"
                    readonly property var cp: ins.item ? (ins.fxOf(ins.item).cardpic || null) : null
                    name: cp ? (cp.name || cp.pic || "") : ""
                    place: { var p = JSON.parse(JSON.stringify(cp || {})); delete p.pic; delete p.name; return p }
                    function full(p) { var o = JSON.parse(JSON.stringify(p || {})); o.pic = cp.pic; o.name = cp.name || cp.pic; return o }
                    onChosen: (f) => { var id = ins.itemId, b = Studio.useAsset("picture", f, ""), nm = ("" + f).split("/").pop().replace(/\.[^.]+$/, "")
                                       if (b !== "") Qt.callLater(function () {
                                           Layouts.updateWidget(id, { fx: M.with1(ins.fxOf(ins.item), "cardpic", { pic: b, name: nm }) }) }) }
                    onCleared: ins.setFx("cardpic", "")
                    onPlacing: (p) => ins.tryProps = { fx: M.with1(ins.fxOf(ins.item), "cardpic", full(p)) }
                    onPlaced: (p) => { ins.tryProps = null; ins.setFx("cardpic", full(p)) }
                }
                LayerSteps { visible: !!ins.fxOf(ins.item).cardpic; insp: ins; card: true; part: "pic" }
            }
            UiSection {                      // every layer of the card, front first, as Layers in this gauge in the Style tab
                id: cardLaySec
                title: "Layers in this card"
                tip: H.tip("cardlayers")
                readonly property var act: shown ? ins.cardLayerActive() : []
                shown: ins.isTab("shape") && ins.cardOn
                note: shown ? act.length + (act.length === 1 ? " layer" : " layers") : ""
                Repeater {
                    model: cardLaySec.act.slice().reverse()
                    Row {
                        id: clr
                        required property string modelData
                        width: parent ? parent.width : 280; spacing: S.sp2
                        readonly property int at: cardLaySec.act.indexOf(modelData)
                        Text { width: parent.width - upC.width - dnC.width - 2 * S.sp2; anchors.verticalCenter: parent.verticalCenter
                               text: CL.names[clr.modelData] || clr.modelData; color: S.text; font.pixelSize: S.fs; elide: Text.ElideRight }
                        UiButton { id: upC; icon: "\u25B2"; tip: H.tip("cardlayers"); enabled: clr.at > 0 && clr.at < cardLaySec.act.length - 1; onClicked: ins.cardLayerMove(clr.modelData, 1) }
                        UiButton { id: dnC; icon: "\u25BC"; tip: H.tip("cardlayers"); enabled: clr.at > 1; onClicked: ins.cardLayerMove(clr.modelData, -1) }
                    }
                }
                UiButton { visible: CL.custom(ins.fxOf(ins.item)); label: "Standard order"; tip: H.tip("cardlayers"); onClicked: ins.setFx("corder", "") }
                Text { visible: cardLaySec.act.length < 3; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Switch on a glow, a pattern, a rim or another effect above, then put them in the order you want here." }
            }
            UiSection {
                id: edgeSec
                title: "Edge"
                tip: H.tip("edge")
                shown: ins.isTab("shape") && ins.item !== null
                note: ins.item ? M.edgeList[M.edgeIndex(ins.item)].n + ((ins.fxOf(ins.item).edgeTone || "") === "" ? "" : (ins.fxOf(ins.item).edgeTone === "dark" ? ", darken" : ", colour")) : ""
                UiTiles { tip: H.tip("edge"); columns: 5; tileAspect: 0.7
                          options: !(ins.curTab === "shape" && edgeSec.open) ? [] : M.edgeList.map(function (e, i) { return { k: "" + i, n: e.n, cfg: ins.cfgWith({ clip: e.clip, fade: e.fade }) } })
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
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                           text: "What the soft edge fades into: Colours tab > Card." }       // S3v
                    UiSwitch { tip: H.tip("edge"); label: "Each side on its own"; hint: "Off: left and right together, top and bottom together"
                               checked: edgeCol.ed.split === true
                               onToggled: (on) => { var e = M.copy(edgeCol.ed); if (on) { e.split = true; e.l = edgeCol.ev("h"); e.r = edgeCol.ev("h"); e.t = edgeCol.ev("v"); e.b = edgeCol.ev("v") } else delete e.split; ins.setFx("edge", e) } }
                    Repeater {
                        model: edgeCol.ed.split === true
                               ? [{ k: "l", t: "Left edge distance" }, { k: "r", t: "Right edge distance" }, { k: "t", t: "Top edge distance" }, { k: "b", t: "Bottom edge distance" }]
                               : [{ k: "h", t: "Left and right distance" }, { k: "v", t: "Top and bottom distance" }]
                        UiSlider { from: 0; to: 300; stepBy: 1; std: 100; tip: H.tip("edge");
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

            // ================================================================ ITEM: colours (S3v)
            // Every colour of the item, whatever part or setting it belongs to, is here and nowhere else: one drop-down
            // per part (only the parts this item has). Picking any colour gives the item its own colours (the rest
            // start from the theme's, so nothing jumps); Own colours off goes back to the theme's.
            UiSection {
                title: "Colours"
                tip: H.tip("tab_colours")
                shown: ins.isTab("colours")
                open: true
                UiSwitch { label: "Own colours"; tip: H.tip("owncolours"); hint: ins.ownColours ? "This item keeps its own colours" : "Follows the theme's colours (pick any colour below to make it this item's own)"
                           checked: ins.ownColours; onToggled: (on) => ins.setOwnColours(on) }
            }
            UiSection {
                title: "Card"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && (ins.rolesIn("card").length > 0 || (ins.item !== null && ins.item.bare !== true) || (ins.item !== null && M.edgeIndex(ins.item) >= 2))
                note: ins.groupNote("card")
                RoleRows { group: "card" }
                // the card's fill as your own gradient (2 to 5 colours and a direction)
                Text { visible: ins.item !== null && ins.item.bare !== true; text: "Gradient"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                GradientEditor {
                    visible: ins.item !== null && ins.item.bare !== true
                    width: parent.width
                    grad: ins.item ? (ins.fxOf(ins.item).grad || null) : null
                    startA: Qt.lighter(Theme.card, 1.6); startB: Theme.card
                    onEdited: (g) => ins.setFx("grad", g === null ? "" : g)
                }
                // what the soft edge fades into (see-through by default; Card tab > Edge sets how far)
                Text { visible: ins.item !== null && M.edgeIndex(ins.item) >= 2; text: "Soft edge fades into"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                FadeTone {
                    visible: ins.item !== null && M.edgeIndex(ins.item) >= 2
                    tone: ins.fxOf(ins.shownItem).edgeTone || ""; col: ins.fxOf(ins.shownItem).edgeCol || ""
                    function withTone(t, c) { return M.with1(M.with1(ins.fxOf(ins.item), "edgeTone", t), "edgeCol", c) }
                    onChosen: (t, c) => { ins.clearTry(); ins.put({ fx: withTone(t, c) }) }
                    onPicking: (t, c) => ins.tryProps = { fx: withTone(t, c) }
                }
            }
            UiSection {
                title: "Face and pattern"; tip: H.tip("tab_colours")
                readonly property bool vigOn: ins.gauge && (ins.cl().vignette || "off") !== "off"
                readonly property bool dialC: ins.gauge && ins.item !== null && M.gaugeComp(ins.item) === "dial"
                shown: ins.isTab("colours") && (ins.rolesIn("face").length > 0 || vigOn || dialC)
                note: ins.groupNote("face")
                RoleRows { group: "face" }
                Text { visible: ins.gauge && ins.item !== null && M.gaugeComp(ins.item) === "dial"; text: "Dial centre"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                GradientEditor {
                    visible: ins.gauge && ins.item !== null && M.gaugeComp(ins.item) === "dial"
                    width: parent.width
                    radialOption: true
                    grad: ins.cl().face_grad || null
                    startA: Qt.lighter(Theme.bg, 2.2); startB: Theme.bg
                    onEdited: (g) => ins.setCl("face_grad", g === null ? "" : g)
                }
                Text { visible: ins.gauge && (ins.cl().vignette || "off") !== "off"; text: "Edge shading fades into"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                FadeTone {
                    visible: ins.gauge && (ins.cl().vignette || "off") !== "off"
                    tone: ins.cl().vig_tone || ""; col: ins.cl().vig_col || ""
                    function withTone(base, t, c) { return M.with1(M.with1(base, "vig_tone", t), "vig_col", c) }
                    onChosen: (t, c) => { ins.clearTry(); ins.put({ cluster: withTone((ins.item && ins.item.cluster) || ({}), t, c) }) }
                    onPicking: (t, c) => ins.tryProps = { cluster: withTone((ins.item && ins.item.cluster) || ({}), t, c) }
                }
            }
            UiSection {
                title: "Needle"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("needle").length > 0
                note: ins.groupNote("needle")
                RoleRows { group: "needle" }
            }
            UiSection {
                title: "Fill, bar and scale"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && (ins.rolesIn("fill").length > 0 || ins.gauge)
                note: ins.groupNote("fill")
                RoleRows { group: "fill" }
                // S3e: the angled path's bar colour: one colour, or a colour shift of up to 5 points (each at an rpm,
                // speed ... in the gauge's own unit), shown on the whole bar or painted along it
                Column {
                    id: barCol
                    width: parent.width; spacing: S.sp2
                    visible: ins.item !== null && ins.gauge && M.gaugeComp(ins.item) === "step"
                    Text { text: "Bar colour"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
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
                    UiChoice { visible: (ins.cl().stepfill || "") === "shift"; tip: H.tip("colourshift"); label: "How it shows"; cfgFor: ins.clPic("cshiftmode", "whole")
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
                                            UiKey { name: "Colour " + (cp.index + 1); onPress: cpm.clicked(null) }
                                            UiTip { text: H.tip("colourshift"); hovered: cpm.containsMouse } }
                                UiSlider { from: barCol.lo; to: barCol.hi; stepBy: barCol.info.st || 1; width: parent.width - S.ctrlH * 2 - S.sp2 * 2; label: "Colour " + (cp.index + 1) + " at"; tip: H.tip("colourshift")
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



            }
            SweepPanel { insp: ins; shown: ins.isTab("colours") && ins.gauge }
            UiSection {
                title: "Text and numbers"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("text").length > 0
                note: ins.groupNote("text")
                RoleRows { group: "text" }
            }
            UiSection {
                title: "Warnings"; tip: H.tip("tab_colours")
                readonly property bool segs: ins.gauge && ins.item !== null && M.inPieces(ins.item)
                shown: ins.isTab("colours") && (ins.rolesIn("warn").length > 0 || segs)
                note: ins.groupNote("warn")
                RoleRows { group: "warn" }
                Text { visible: ins.gauge && ins.item !== null && M.inPieces(ins.item); text: "Red zone segments"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
                ColourPicker {
                    visible: ins.gauge && ins.item !== null && M.inPieces(ins.item)
                    value: ("" + (ins.cl().seg_red || "")).charAt(0) === "#" ? ins.cl().seg_red : Theme.redZone
                    onPicked: (c) => ins.setCl("seg_red", "" + c)
                }
                UiButton { label: "Theme's red"; tip: H.tip("segments"); visible: !!ins.cl().seg_red && ins.gauge; onClicked: ins.setCl("seg_red", "") }
            }
            UiSection {
                title: "Glow"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("glow").length > 0
                note: ins.groupNote("glow")
                RoleRows { group: "glow" }
            }
            UiSection {
                title: "Effects"; tip: H.tip("fxcolours")
                shown: ins.isTab("colours") && ins.rolesIn("fx").length > 0
                note: ins.groupNote("fx")
                RoleRows { group: "fx" }
            }
            UiSection {
                title: "Shift lights"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("shift").length > 0
                note: ins.groupNote("shift")
                RoleRows { group: "shift" }
            }
            UiSection {
                title: "Highlights"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("accent").length > 0
                note: ins.groupNote("accent")
                RoleRows { group: "accent" }
            }
            UiSection {
                title: "Lamps"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("lamps").length > 0
                note: ins.groupNote("lamps")
                RoleRows { group: "lamps" }
            }
            UiSection {
                title: "Scene"; tip: H.tip("scene"); open: true
                shown: ins.isTab("colours") && ins.rolesIn("scene").length > 0
                note: ins.groupNote("scene")
                RoleRows { group: "scene" }
            }
            UiSection {
                title: "Cog wheel"; tip: H.tip("cog"); open: true
                shown: ins.isTab("colours") && ins.rolesIn("cog").length > 0
                note: ins.groupNote("cog")
                RoleRows { group: "cog" }
            }
            UiSection {
                id: mnCols
                title: "The menu"; tip: H.tip("menulook"); open: ins.type === "menu"
                shown: ins.isTab("colours") && ins.keepsMenu && ins.rolesIn("menu").length > 0
                note: ins.groupNote("menu")
                RoleRows { group: "menu" }
            }
            UiSection {
                title: "Parts"; tip: H.tip("madeof"); open: true
                shown: ins.isTab("colours") && ins.rolesIn("made").length > 0
                note: ins.groupNote("made")
                RoleRows { group: "made" }
            }
            UiSection {
                title: "Line"; tip: H.tip("lineitem")
                shown: ins.isTab("colours") && ins.type === "line"
                ColourPicker {
                    value: { var c = "" + (ins.cl().col || ""); return c.charAt(0) === "#" ? c : (Theme[c || "accent"] !== undefined ? Theme[c || "accent"] : Theme.accent) }
                    onPicked: (c) => ins.setCl("col", "" + c)
                }
                RoleRows { group: "line" }
            }
            UiSection {
                title: "Model"; tip: H.tip("zcmodelcolours")
                shown: ins.isTab("colours") && (ins.type === "zcar" || ins.rolesIn("model").length > 0)
                note: ins.groupNote("model")
                RoleRows { group: "model" }
                Repeater {
                    model: ins.type === "zcar" ? Z.stackKeys(ins.cl(), ({}), "model") : []
                    ModelColours {
                        required property string modelData
                        insp: ins
                        key: modelData
                    }
                }
            }
            UiSection {
                title: "Visualiser"; tip: H.tip("vis_look")
                shown: ins.isTab("colours") && ins.rolesIn("vis").length > 0
                note: ins.groupNote("vis")
                open: true
                RoleRows { group: "vis" }
            }
            UiSection {
                title: "Other"; tip: H.tip("tab_colours")
                shown: ins.isTab("colours") && ins.rolesIn("other").length > 0
                note: ins.groupNote("other")
                RoleRows { group: "other" }
            }
            // ================================================================ THEME: what it is for
            UiSection {
                id: forSec
                open: true; title: "Screen and car"
                tip: H.tip("themefor")
                shown: ins.isThemeTab("colours")
                UiDropdown { label: "Screen"; tip: H.tip("screen"); current: Studio.profileId
                             options: ins.onTheme ? Profiles.list.map(function (p) { return { k: p.id, n: p.name } }) : []
                             onPicked: (k) => Studio.setProfile(k) }
                UiDropdown { label: "Car"; tip: H.tip("car"); current: ins.carId
                             options: ins.onTheme ? Vehicles.list.map(function (c) { return { k: c.id, n: c.name } }) : []
                             onPicked: (k) => ins.carPicked(k) }
                Flow { width: parent.width; spacing: S.sp2
                       UiButton { label: "Add a screen"; tip: H.tip("newprofile"); onClicked: ins.pageAsked("newprofile") }
                       UiButton { label: "Add or change a car"; tip: H.tip("caradd"); onClicked: ins.pageAsked("car") } }
                Text { text: "Used as"; color: S.dim; font.pixelSize: S.fsSmall }
                UiSegment {
                    options: [{ k: "head_unit", n: "Head unit" }, { k: "cluster", n: "Cluster" }]
                    current: Studio.hasDoc ? Studio.themeMode : ""
                    warnKey: Studio.hasDoc && Studio.themeMode === "cluster" && Studio.clusterMissing.length > 0 ? "cluster" : ""
                    tip: H.tip("mode")
                    onPicked: (k) => Studio.setThemeMode(k)
                }
                Text { visible: Studio.hasDoc && Studio.themeMode === "cluster" && Studio.clusterMissing.length > 0; width: parent.width; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall
                       text: visible ? "A cluster needs these before it can be saved: " + Studio.clusterMissing.join(", ") + "." : "" }
            }
            // ================================================================ THEME: colour set
            UiSection {
                open: true; title: "Colour set"
                tip: H.tip("colourset")
                shown: ins.isThemeTab("colours")
                note: ""
                Grid {
                    columns: 3; spacing: S.sp2; width: parent.width
                    Repeater {
                        model: ins.onTheme ? Theme.themeList() : []
                        Rectangle {
                            id: setc
                            required property var modelData
                            readonly property bool trying: ins.trySet === modelData.key
                            readonly property bool now: Theme.choiceName === modelData.name && !Theme.editing
                            width: Math.floor((parent.width - 2 * S.sp2) / 3); height: 62; radius: S.radius
                            color: now ? S.accentDim : stm.containsMouse ? S.hover : S.row; border.color: trying ? S.warn : now ? S.accent : S.line; border.width: trying || now ? 2 : 1
                            UiTick { visible: setc.now }
                            Row { x: 6; y: 6; spacing: S.sp1
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.bg; border.color: S.line }
                                  Rectangle { width: 16; height: 16; radius: 3; color: setc.modelData.accent } }
                            Text { x: 6; y: 26; width: parent.width - 12; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95; text: setc.modelData.name; color: S.text; font.pixelSize: S.fsSmall }
                            MouseArea { id: stm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            ins.endSetPreview(); Theme.select(setc.modelData.key)
                                        } }
                            UiKey { name: setc.modelData.name; on: setc.now ? "yes" : "no"; onPress: stm.clicked(null) }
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
                UiSwitch { tip: H.tip("theme_look"); label: "Outlines"; hint: "A thin line round cards and the app window"; checked: Theme.outlines
                           onToggled: (on) => ins.themeLook(function () { Theme.setEditOutlines(on) }) }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
                       text: "Only the colours the items on the screen use are listed, plus the menu colours the car always uses." }
                Repeater {
                    model: ins.onTheme ? ins.themeRowsShown : []
                    Column {
                        id: tr
                        required property var modelData
                        required property int index
                        width: parent.width; spacing: S.sp2
                        Text { visible: tr.index === 0 || ins.themeRowsShown[tr.index - 1].group !== tr.modelData.group
                               topPadding: S.sp2; text: "" + tr.modelData.group; color: S.faint; font.pixelSize: S.fsHead; font.bold: true }
                        Rectangle {
                            width: parent.width; height: S.ctrlH; radius: S.radius; color: trm.containsMouse ? S.hover : "transparent"
                            Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 4
                                        color: ins.themeValue(tr.modelData.key); border.color: S.line }
                            Text { x: 32; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; elide: Text.ElideRight
                                   text: tr.modelData.label; color: S.text; font.pixelSize: S.fs }
                            MouseArea { id: trm; anchors.fill: parent; hoverEnabled: true
                                        onClicked: ins.themeRole = ins.themeRole === tr.modelData.key ? "" : tr.modelData.key }
                            UiKey { name: tr.modelData.label; onPress: trm.clicked(null) }
                        }
                        ColourPicker {
                            visible: ins.themeRole === tr.modelData.key
                            value: ins.themeValue(tr.modelData.key)
                            onChanging: (c) => ins.themeEdit(tr.modelData.key, c, false)
                            onPicked: (c) => ins.themeEdit(tr.modelData.key, c, true)
                        }
                        // S3g: the background can also be a picture (over the background colours, under everything)
                        PicturePicker {
                            visible: ins.themeRole === tr.modelData.key && tr.modelData.key === "bg"
                            width: parent.width; label: "Background picture"
                            name: Theme.bgPicture
                            place: Theme.bgPicPlace
                            onChosen: (f) => { var b = Studio.useAsset("picture", f, "")
                                               if (b !== "") Qt.callLater(function () { ins.themeLook(function () { Theme.setEditBgPicture(b, ({})) }) }) }
                            onCleared: ins.themeLook(function () { Theme.setEditBgPicture("", ({})) })
                            onPlacing: (p) => { if (!Theme.editing) Theme.startEdit(); Theme.setEditBgPicture(Theme.bgPicture, p) }
                            onPlaced: (p) => ins.themeLook(function () { Theme.setEditBgPicture(Theme.bgPicture, p) })
                        }
                    }
                }
            }


            // ================================================================ THEME: icons and buttons
            Text {
                visible: !Studio.hasDoc
                x: 12; width: parent.width - 24; topPadding: 20; wrapMode: Text.WordWrap
                text: "Open a theme or start a new one (File > New theme or Library)."; color: S.faint; font.pixelSize: S.fs
            }
        }
    }

    LayersPanel { visible: ins.panelTab === "layers" && Studio.hasDoc; insp: ins; x: 0; y: mainTabs.height; width: parent.width; height: parent.height - y; z: 3 }
}
