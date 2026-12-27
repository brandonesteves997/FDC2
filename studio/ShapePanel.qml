// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/FDC2/PathShape.js" as PS

// Style tab > Gauge shape: draw a gauge's line, or turn today's dial, wing, arc or bar into one and change it (PathLayer draws
// the points on the canvas).
UiSection {
    id: sh
    property var insp
    readonly property var cl: insp && insp.item ? insp.cl() : ({})
    readonly property bool is: insp !== null && insp !== undefined && insp.isPath
    readonly property var gp: insp ? insp.gpNow : ({ pts: [] })
    readonly property int sel: is && insp.pathSel >= 0 && insp.pathSel < gp.pts.length && !insp.pathDraft ? insp.pathSel : -1
    title: "Gauge shape"; tip: H.tip("gaugeshape")
    note: is ? gp.pts.length + " points" : ""
    // ---- another gauge type: make its shape one you can edit
    Text { visible: !sh.is; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Turn this gauge into a line of points you can pull about. It starts out where it is now, and you can go back." }
    Flow {
        visible: !sh.is; width: parent.width; spacing: S.sp2
        UiButton { primary: true; icon: "✥"; label: "Edit this gauge's shape"; tip: H.tip("gaugeshape")
                   onClicked: { sh.insp.shapeFrom(); Qt.callLater(function () { sh.insp.pathOnScreen = true }) } }
        UiButton { label: "Draw a new shape"; tip: H.tip("pathdraw"); onClicked: sh.draw() }
    }
    function draw() {
        if (!is) { var o = insp.item, c = M.copy(o.cluster || ({})), was = { style: o.style || "dial", cluster: M.copy(o.cluster || ({})) }; delete was.cluster.was
                   delete c.barup; delete c.art; c.dialv = "path"; c.was = was; insp.clearTry(); insp.put({ style: "dial", cluster: c }) }
        Qt.callLater(function () { insp.pathOnScreen = true; insp.pathSel = -1; insp.pathDraft = [] })
    }
    // ---- a drawn shape
    Flow {
        visible: sh.is; width: parent.width; spacing: S.sp2
        UiButton { icon: "✥"; label: sh.is && sh.insp.pathOnScreen && !sh.insp.pathDraft ? "Done editing" : "Edit on screen"; active: sh.is && sh.insp.pathOnScreen && !sh.insp.pathDraft; tip: H.tip("pathedit")
                   onClicked: { if (sh.insp.pathDraft) { sh.insp.pathDraft = null; return } sh.insp.pathOnScreen = !sh.insp.pathOnScreen } }
        UiButton { label: "Draw a new line"; active: sh.is && sh.insp.pathDraft !== null; tip: H.tip("pathdraw"); onClicked: sh.draw() }
        UiButton { visible: sh.cl.was !== undefined; label: "Back to the original"; tip: H.tip("pathback"); onClicked: sh.insp.shapeBack() }
    }
    // the point that is picked on the canvas
    Column {
        visible: sh.sel >= 0; width: parent.width; spacing: S.sp1
        readonly property var p: sh.sel >= 0 ? sh.gp.pts[sh.sel] : [0, 0, 0, 0, 0, 0, 0, 1]
        id: ptBox
        Text { text: "Point " + (sh.sel + 1) + " of " + sh.gp.pts.length; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true }
        UiChoice { tip: H.tip("pathpoint"); label: "The line here is"; cfgFor: (function (k) { return { cfg: sh.insp.cfgWith({ cluster: M.with1(sh.insp.bcl(), "gp", PS.withKind(sh.gp, sh.sel, Number(k))) }) } }); options: [{ k: "0", n: "A corner" }, { k: "1", n: "Smooth" }, { k: "2", n: "Set by handles" }]
                   current: "" + PS.num(ptBox.p[2], 0); onPicked: (k) => sh.insp.pathPut(PS.withKind(sh.gp, sh.sel, Number(k))) }
        UiSlider { tip: H.tip("pathpoint"); label: "Thickness here"; from: 10; to: 300; std: 100; stepBy: 5
                   value: (PS.num(ptBox.p[7], 1) - 0.1) / 2.9; valueText: Math.round(PS.num(ptBox.p[7], 1) * 100) + " %"
                   function put_(x) { var g = PS.clone(sh.gp); g.pts[sh.sel][7] = Math.round((0.1 + x * 2.9) * 100) / 100; return g }
                   onMoved: (x) => sh.insp.pathMove(put_(x)); onReleased: (x) => sh.insp.pathPut(put_(x)) }
        UiButton { visible: sh.gp.pts.length > (sh.gp.closed ? 3 : 2); danger: true; label: "Remove this point"; tip: H.tip("pathpoint"); onClicked: { var i = sh.sel; sh.insp.pathSel = -1; sh.insp.pathPut(PS.remove(sh.gp, i)) } }
    }
    Text { visible: sh.is; text: "Start from"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    UiTiles {
        visible: sh.is; columns: 3; tip: H.tip("pathstart")
        function clFor(s) { var c = M.copy(sh.insp.bcl()); c.gp = PS.clone(s.gp); return c }
        options: !(sh.is && sh.open && sh.insp.curTab === "style") ? [] : PS.starts.map(function (s) { return { k: s.key, n: s.n, h: s.h, aspect: s.a, cfg: sh.insp.cfgWith({ cluster: clFor(s) }) } })
        current: { function key(p) { return JSON.stringify([p.pts, p.closed === true, p.pair || "", p.rev === true, p.pins || []]) } var g = key(sh.gp); for (var i = 0; i < PS.starts.length; ++i) if (key(PS.starts[i].gp) === g) return PS.starts[i].key; return "" }
        onPicked: (k) => { var s = PS.starts.find(function (x) { return x.key === k }); sh.insp.pathSel = -1; sh.insp.pathDraft = null; sh.insp.pathPut(PS.clone(s.gp)) }
    }
    Text { visible: sh.is; text: "The whole line"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    Flow {
        visible: sh.is; width: parent.width; spacing: S.sp2
        UiButton { label: "All smooth"; tip: H.tip("pathwhole"); onClicked: sh.insp.pathPut(PS.allKind(sh.gp, 1)) }
        UiButton { label: "All corners"; tip: H.tip("pathwhole"); onClicked: sh.insp.pathPut(PS.allKind(sh.gp, 0)) }
        UiButton { label: "Fill the box"; tip: H.tip("pathwhole"); onClicked: sh.insp.pathPut(PS.fitted(sh.gp)) }
    }
    UiSwitch { visible: sh.is; tip: H.tip("pathwhole"); label: "Joined up"; hint: checked ? "The end meets the start" : "Two free ends"; checked: sh.gp.closed === true
               onToggled: (v) => { if (v && sh.gp.pts.length < 3) return; var g = PS.clone(sh.gp); if (v) g.closed = true; else delete g.closed; sh.insp.pathPut(g) } }
    UiSwitch { visible: sh.is; tip: H.tip("pathwhole"); label: "Runs the other way"; hint: "The scale starts at the other end"; checked: sh.gp.rev === true
               onToggled: (v) => { var g = PS.clone(sh.gp); if (v) g.rev = true; else delete g.rev; sh.insp.pathPut(g) } }
    UiChoice { visible: sh.is; tip: H.tip("pathpair"); label: "Second line, mirrored"; cfgFor: (function (k) { var g = PS.clone(sh.gp); if (k) g.pair = k; else delete g.pair; return { cfg: sh.insp.cfgWith({ cluster: M.with1(sh.insp.bcl(), "gp", g) }) } }); options: [{ k: "", n: "None" }, { k: "x", n: "Left and right" }, { k: "y", n: "Top and bottom" }]
               current: sh.gp.pair || ""; onPicked: (k) => { var g = PS.clone(sh.gp); if (k) g.pair = k; else delete g.pair; sh.insp.pathPut(g) } }
    // ---- a mirrored copy for another reading
    Text { visible: sh.is; text: "Mirrored copy for another reading"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    UiDropdown { id: rd; property string pick: ""; visible: sh.is; tip: H.tip("pathcopy"); label: "It shows"
                 options: !sh.is ? [] : M.gaugeTypes.map(function (t) { return { k: t, n: M.itemName({ type: t }) } })
                 current: pick !== "" ? pick : sh.is && sh.insp.type === "rpm" ? "speed" : "rpm"; onPicked: (k) => pick = k }
    UiSwitch { id: lk; property bool on_: true; visible: sh.is; tip: H.tip("pathcopy"); label: "Keep them linked"; hint: "Change one and the other follows"; checked: on_; onToggled: (v) => on_ = v }
    Flow {
        visible: sh.is; width: parent.width; spacing: S.sp2
        UiButton { label: "Copy left to right"; tip: H.tip("pathcopy"); onClicked: sh.make("x") }
        UiButton { label: "Copy top to bottom"; tip: H.tip("pathcopy"); onClicked: sh.make("y") }
    }
    function make(axis) { var id = insp.shapeCopy(axis, rd.current, lk.on_); if (id !== "") insp.shapeMade(id) }
    readonly property var twin: is && insp.item ? insp.shapeTwin() : null
    Row {
        visible: sh.twin !== null; width: parent.width; spacing: S.sp2
        Text { width: parent.width - ul.width - S.sp2; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall
               text: "Linked with: " + (sh.twin ? M.itemName(sh.twin) : "") }
        UiButton { id: ul; label: "Unlink"; tip: H.tip("pathcopy"); onClicked: sh.insp.setCl("gplink", "") }
    }
}
