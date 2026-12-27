// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Style tab, a Drawn shape's own settings: Line (thickness, fill, ends, head) and Scale (ticks, numbers, stretching).
UiSection {
    id: ln
    property var insp
    property string part: "line"
    readonly property var cl: insp && insp.item ? insp.cl() : ({})
    readonly property var gp: insp ? insp.gpNow : ({ pts: [] })
    title: part === "line" ? "Line and head" : "Scale"; tip: H.tip(part === "line" ? "pathline" : "pathscale")
    note: part === "line" ? "" : (cl.gp_tick === "off" && cl.gp_num === "off" ? "Off" : "")
    component LnSlider: VisSlider { panel: ln.insp; width: parent.width; pre: "gp_"; tip: H.tip("pathline")
        readonly property var std_: ({ w: 1, numsz: 1 })
        getv: function (c, k) { var v = c["gp_" + k]; return v === undefined || v === "" ? std_[k] : v }
        stdv: function (c, k) { return std_[k] } }
    function pc(v) { return Math.round(v * 100) + " %" }
    // ---- line
    LnSlider { visible: ln.part === "line"; key: "w"; label: "Thickness"; lo: 0.2; hi: 5; st: 0.05; fmt: ln.pc }
    UiChoice { visible: ln.part === "line"; tip: H.tip("pathline"); label: "Its thickness goes"; cfgFor: ln.insp ? ln.insp.clPic("gp_side", "") : null; options: [{ k: "", n: "Both sides" }, { k: "out", n: "Outside" }, { k: "in", n: "Inside" }]
               current: ln.cl.gp_side || ""; onPicked: (k) => ln.insp.setCl("gp_side", k) }
    UiChoice { visible: ln.part === "line"; tip: H.tip("pathline"); label: "Fills from"; cfgFor: ln.insp ? ln.insp.clPic("gp_from", "") : null
               options: [{ k: "", n: "Start" }, { k: "centre", n: "Middle" }].concat(ln.insp && ln.insp.item && Number(M.limVal(ln.insp.item, "min", ln.insp.limUnit)) < 0 ? [{ k: "zero", n: "Zero" }] : [])
               current: ln.cl.gp_from || ""; onPicked: (k) => ln.insp.setCl("gp_from", k) }
    UiChoice { visible: ln.part === "line"; tip: H.tip("pathline"); label: "Unlit part"; cfgFor: ln.insp ? ln.insp.clPic("gp_track", "") : null; options: [{ k: "", n: "Dim" }, { k: "line", n: "Outline" }, { k: "hide", n: "Hidden" }]
               current: ln.cl.gp_track || ""; onPicked: (k) => ln.insp.setCl("gp_track", k) }
    UiSwitch { visible: ln.part === "line" && ln.gp.closed !== true; tip: H.tip("pathline"); label: "Ends fade away"; checked: ln.cl.gp_ends === true; onToggled: (v) => ln.insp.setCl("gp_ends", v ? true : "") }
    UiSwitch { visible: ln.part === "line"; tip: H.tip("pathline"); label: "Shade the area inside"; checked: ln.cl.gp_fill === true; onToggled: (v) => ln.insp.setCl("gp_fill", v ? true : "") }
    UiChoice { visible: ln.part === "line"; tip: H.tip("pathhead"); label: "Head at the value"; cfgFor: ln.insp ? ln.insp.clPic("gp_head", "off") : null
               options: [{ k: "off", n: "None" }, { k: "line", n: "Line" }, { k: "dot", n: "Dot" }, { k: "arrow", n: "Arrow" }, { k: "blob", n: "Glow" }, { k: "needle", n: "Needle" }]
               current: ln.cl.gp_head || "off"; onPicked: (k) => ln.insp.setCl("gp_head", k === "off" ? "" : k) }
    Repeater {                                   // where the needle turns
        model: ln.part === "line" && ln.cl.gp_head === "needle" ? ["Needle foot across", "Needle foot down"] : []
        UiSlider {
            required property string modelData
            required property int index
            readonly property var hub: ln.cl.gp_hub && ln.cl.gp_hub.length === 2 ? ln.cl.gp_hub : [0.5, 0.62]
            function put_(x) { var a = [Number(hub[0]), Number(hub[1])]; a[index] = Math.round(x * 1000) / 1000; return a }
            label: modelData; tip: H.tip("pathhead"); from: 0; to: 100; std: index === 0 ? 50 : 62; value: Number(hub[index]); valueText: Math.round(hub[index] * 100) + " %"
            onMoved: (x) => ln.insp.tryProps = { cluster: M.with1(ln.cl, "gp_hub", put_(x)) }
            onReleased: (x) => { var v = put_(x); ln.insp.tryProps = null; ln.insp.setCl("gp_hub", v) }
        }
    }
    // ---- scale
    UiChoice { visible: ln.part === "scale"; tip: H.tip("pathscale"); label: "Marks"; cfgFor: ln.insp ? ln.insp.clPic("gp_tick", "") : null; options: [{ k: "", n: "Automatic" }, { k: "out", n: "Outside" }, { k: "in", n: "Inside" }, { k: "over", n: "Across" }, { k: "off", n: "None" }]
               current: ln.cl.gp_tick || ""; onPicked: (k) => ln.insp.setCl("gp_tick", k) }
    UiChoice { visible: ln.part === "scale"; tip: H.tip("pathscale"); label: "Numbers"; cfgFor: ln.insp ? ln.insp.clPic("gp_num", "") : null; options: [{ k: "", n: "Automatic" }, { k: "out", n: "Outside" }, { k: "in", n: "Inside" }, { k: "on", n: "On the line" }, { k: "off", n: "None" }]
               current: ln.cl.gp_num || ""; onPicked: (k) => ln.insp.setCl("gp_num", k) }
    LnSlider { visible: ln.part === "scale" && ln.cl.gp_num !== "off"; key: "numsz"; label: "Number size"; lo: 0.5; hi: 2.5; st: 0.05; fmt: ln.pc }
    UiSwitch { visible: ln.part === "scale" && ln.cl.gp_num !== "off"; tip: H.tip("pathscale"); label: "Numbers turn with the line"; checked: ln.cl.gp_turn === true; onToggled: (v) => ln.insp.setCl("gp_turn", v ? true : "") }
    UiSwitch { visible: ln.part === "scale" && ln.cl.gp_num !== "off"; tip: H.tip("pathscale"); label: "Every other number"; checked: ln.cl.gp_skip === true; onToggled: (v) => ln.insp.setCl("gp_skip", v ? true : "") }
    Text { visible: ln.part === "scale" && !(ln.cl.gp_tick === "off" && ln.cl.gp_num === "off"); width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "As many as fit are shown. To choose how many: Data tab > Numbers on scale." }
    // ---- stretch parts of the scale
    Text { visible: ln.part === "scale"; text: "Stretch parts of the scale"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    Repeater {
        model: ln.part === "scale" ? (ln.gp.pins || []).length : 0
        Column {
            id: pr
            required property int index
            readonly property var q: (ln.gp.pins || [])[index] || [0.5, 0.5]
            readonly property var info: ln.insp && ln.insp.item ? M.limInfo(ln.insp.item.type, ln.insp.limUnit, ln.insp.item) : ({ unit: "", st: 1 })
            readonly property real lo: ln.insp && ln.insp.item ? Number(M.limVal(ln.insp.item, "min", ln.insp.limUnit)) : 0
            readonly property real hi: ln.insp && ln.insp.item ? Number(M.limVal(ln.insp.item, "max", ln.insp.limUnit)) : 1
            function put_(j, x) { var g = M.copy(ln.gp); g.pins = JSON.parse(JSON.stringify(g.pins)); g.pins[index][j] = Math.round(Math.max(0.02, Math.min(0.98, x)) * 1000) / 1000; return g }
            width: parent.width; spacing: 0
            UiSlider { width: parent.width; label: "Reading"; tip: H.tip("pathpins"); from: pr.lo; to: pr.hi; stepBy: Math.max(pr.info.st || 1, (pr.hi - pr.lo) / 100)
                       readonly property real v: pr.lo + Number(pr.q[0]) * (pr.hi - pr.lo)
                       value: Number(pr.q[0]); valueText: (pr.info.st < 1 ? v.toFixed(1) : Math.round(v)) + " " + pr.info.unit
                       onMoved: (x) => ln.insp.pathMove(pr.put_(0, x)); onReleased: (x) => ln.insp.pathPut(pr.put_(0, x)) }
            Row {
                width: parent.width; spacing: S.sp2
                UiSlider { width: parent.width - px.width - S.sp2; label: "sits this far along the line"; tip: H.tip("pathpins"); from: 0; to: 100; value: Number(pr.q[1]); valueText: Math.round(pr.q[1] * 100) + " %"
                           onMoved: (x) => ln.insp.pathMove(pr.put_(1, x)); onReleased: (x) => ln.insp.pathPut(pr.put_(1, x)) }
                UiButton { id: px; icon: "✕"; tip: "Remove this pin"; onClicked: { var g = M.copy(ln.gp); g.pins = g.pins.filter(function (p, i) { return i !== pr.index }); if (g.pins.length === 0) delete g.pins; ln.insp.pathPut(g) } }
            }
        }
    }
    UiButton {
        visible: ln.part === "scale" && (ln.gp.pins || []).length < 6; icon: "+"; label: "Pin a reading to a place"; tip: H.tip("pathpins")
        onClicked: {                             // half way in the widest free stretch, where that reading is now
            var g = M.copy(ln.gp), P = [[0, 0]].concat((g.pins || []).slice().sort(function (a, b) { return a[0] - b[0] }), [[1, 1]]), b = 1
            for (var i = 1; i < P.length; ++i) if (P[i][0] - P[i - 1][0] > P[b][0] - P[b - 1][0]) b = i
            g.pins = (g.pins || []).concat([[(P[b][0] + P[b - 1][0]) / 2, (P[b][1] + P[b - 1][1]) / 2]])
            ln.insp.pathPut(g)
        }
    }
}
