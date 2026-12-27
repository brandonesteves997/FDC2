// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Colours tab > Colour sweep: any number of colour points along the scale (cluster.cswst), what they colour, and which reading
// they follow. A point is [place 0..1, colour], or [how far below the red line, colour, "r"] so it moves with the car.
UiSection {
    id: sw
    property var insp
    readonly property var cl: insp && insp.item ? insp.cl() : ({})
    readonly property bool on: cl.csw === true
    canBeOn: true; title: "Colour sweep"; tip: H.tip("coloursweep"); note: on ? pts.length + " colours" : "Off"
    readonly property var parts: { var p = cl.cswparts; return p && p.length !== undefined ? p : ["fill", "needle", "num", "glow"] }
    readonly property real lo: insp && insp.item ? Number(M.limVal(insp.item, "min", insp.limUnit)) : 0
    readonly property real hi: insp && insp.item ? Math.max(lo + 0.001, Number(M.limVal(insp.item, "max", insp.limUnit))) : 1
    readonly property real red: { var r = insp && insp.item ? Number(M.limVal(insp.item, "red", insp.limUnit)) : -1; return r > lo ? Math.min(1, (r - lo) / (hi - lo)) : 1 }
    readonly property bool hasRed: red < 1 || (insp && insp.item ? Number(M.limVal(insp.item, "red", insp.limUnit)) > lo : false)
    readonly property var info: insp && insp.item ? M.limInfo(insp.item.type, insp.limUnit, insp.item) : ({ unit: "", st: 1 })
    readonly property string follows: cl.cswsrc && insp && cl.cswsrc !== insp.type ? cl.cswsrc : ""
    readonly property var pts: {
        if (cl.cswst && cl.cswst.length >= 2) return cl.cswst
        var c = cl.cswc && cl.cswc.length === 3 ? cl.cswc : ["#3CD070", "#FFC400", "#FF3B30"], p = cl.cswp && cl.cswp.length === 3 ? cl.cswp.map(Number) : [0, 0.5, 1]
        return c.map(function (x, i) { return [p[i], x] })
    }
    property int pick: -1
    function place(q) { return Math.max(0, Math.min(1, q[2] === "r" ? red - Number(q[0]) : Number(q[0]))) }
    function fmt(f) { if (follows !== "") return Math.round(f * 100) + " %"; var v = lo + f * (hi - lo); return (info.st < 1 ? v.toFixed(1) : Math.round(v)) + " " + info.unit }
    function withPts(a) { var c = M.copy(cl); delete c.cswc; delete c.cswp; c.cswst = a; return c }
    function edit(i, j, v) { var a = JSON.parse(JSON.stringify(pts)); a[i][j] = v; return withPts(a) }
    function save(c) { insp.tryProps = null; insp.put({ cluster: c }) }
    function r3(v) { return Math.round(v * 1000) / 1000 }
    onFollowsChanged: pick = -1

    UiSwitch { tip: H.tip("coloursweep"); label: "Colour sweep"; hint: sw.on ? "The colour changes with the reading" : "Off: the gauge's own colours"
               checked: sw.on; onToggled: (v) => sw.insp.setCl("csw", v ? true : "") }
    UiDropdown {
        visible: sw.on; tip: H.tip("sweepfollow"); label: "Follows"
        options: !sw.insp || !sw.on ? [] : [{ k: "", n: "This gauge" }].concat(M.gaugeTypes.filter(function (t) { return t !== sw.insp.type }).map(function (t) { return { k: t, n: M.itemName({ type: t }) } }))
        current: sw.follows
        onPicked: (k) => sw.insp.setCl("cswsrc", k)
    }
    Text { visible: sw.on && sw.follows !== ""; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Here the other reading is shown as high as this one. In the car it is the real one." }
    UiChoice { visible: sw.on && sw.follows === ""; tip: H.tip("coloursweep"); label: "How it shows"; cfgFor: sw.insp ? sw.insp.clPic("cswmode", "whole") : null
               options: [{ k: "along", n: "Painted along the scale" }, { k: "whole", n: "Whole fill changes" }]
               current: (sw.cl.cswmode || "") === "along" ? "along" : "whole"
               onPicked: (k) => sw.insp.setCl("cswmode", k === "along" ? "along" : "") }
    Repeater {
        model: sw.on ? sw.pts.length : 0
        Column {
            id: rw
            required property int index
            readonly property var q: sw.pts[index] || [0, "#808080"]
            readonly property bool tied: q[2] === "r"
            readonly property real at: sw.place(q)
            width: parent.width; spacing: S.sp1
            Row {
                width: parent.width; spacing: S.sp2
                Rectangle { width: S.ctrlH; height: S.ctrlH; radius: S.radius; color: rw.q[1]; border.color: sw.pick === rw.index ? S.accent : S.line
                            MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; onClicked: sw.pick = sw.pick === rw.index ? -1 : rw.index }
                            UiKey { name: "Colour " + (rw.index + 1); onPress: swm.clicked(null) }
                            UiTip { text: "Click to change this colour and what it is tied to"; hovered: swm.containsMouse } }
                UiSlider {
                    width: parent.width - S.ctrlH - rm.width - S.sp2 * 2; tip: H.tip("coloursweep")
                    label: "Colour " + (rw.index + 1) + (rw.tied ? " below the red line by" : " full at")
                    readonly property real room: Math.max(0.05, sw.red)
                    from: rw.tied ? 0 : sw.follows !== "" ? 0 : sw.lo; to: rw.tied ? Math.round(room * (sw.follows !== "" ? 100 : sw.hi - sw.lo) * 100) / 100 : sw.follows !== "" ? 100 : sw.hi
                    stepBy: sw.follows !== "" ? 1 : Math.max(sw.info.st || 1, (sw.hi - sw.lo) / 100)
                    value: rw.tied ? Number(rw.q[0]) / room : rw.at
                    valueText: rw.tied ? (sw.follows !== "" ? Math.round(rw.q[0] * 100) + " %" : (sw.info.st < 1 ? (rw.q[0] * (sw.hi - sw.lo)).toFixed(1) : Math.round(rw.q[0] * (sw.hi - sw.lo))) + " " + sw.info.unit) : sw.fmt(rw.at)
                    onMoved: (x) => sw.insp.tryProps = { cluster: sw.edit(rw.index, 0, sw.r3(rw.tied ? x * room : x)) }
                    onReleased: (x) => sw.save(sw.edit(rw.index, 0, sw.r3(rw.tied ? x * room : x)))
                }
                UiButton { id: rm; icon: "✕"; tip: "Remove this colour"; visible: sw.pts.length > 2
                           onClicked: { var a = JSON.parse(JSON.stringify(sw.pts)); a.splice(rw.index, 1); sw.pick = -1; sw.save(sw.withPts(a)) } }
            }
            UiSwitch {
                visible: sw.pick === rw.index && sw.hasRed && sw.follows === ""; tip: H.tip("sweepred")
                label: "Tied to the red line"; hint: checked ? "Moves with the car's own red line" : "Stays at its place on the scale"; checked: rw.tied
                onToggled: (v) => { var a = JSON.parse(JSON.stringify(sw.pts)); a[rw.index] = v ? [sw.r3(Math.max(0, sw.red - rw.at)), rw.q[1], "r"] : [sw.r3(rw.at), rw.q[1]]; sw.save(sw.withPts(a)) }
            }
            ColourPicker {
                visible: sw.pick === rw.index
                value: rw.q[1]
                onChanging: (c) => sw.insp.tryProps = { cluster: sw.edit(rw.index, 1, "" + c) }
                onPicked: (c) => sw.save(sw.edit(rw.index, 1, "" + c))
            }
        }
    }
    UiButton {
        visible: sw.on && sw.pts.length < 12; icon: "+"; label: "Add a colour point"; tip: H.tip("coloursweep")
        onClicked: {                             // in the middle of the widest gap, in the colour that is there now
            var a = JSON.parse(JSON.stringify(sw.pts)).sort(function (x, y) { return sw.place(x) - sw.place(y) }), b = 0, w = -1
            for (var i = 1; i < a.length; ++i) if (sw.place(a[i]) - sw.place(a[i - 1]) > w) { w = sw.place(a[i]) - sw.place(a[i - 1]); b = i }
            var p = Qt.color("" + a[b - 1][1]), q = Qt.color("" + a[b][1])
            a.splice(b, 0, [sw.r3((sw.place(a[b - 1]) + sw.place(a[b])) / 2), "" + Qt.rgba((p.r + q.r) / 2, (p.g + q.g) / 2, (p.b + q.b) / 2, 1)])
            sw.pick = b; sw.save(sw.withPts(a))
        }
    }
    Text { visible: sw.on; text: "Colour these"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    Repeater {
        model: {
            if (!sw.on || !sw.insp || !sw.insp.item) return []
            var o = sw.insp.item, c = M.gaugeComp(o), have = M.gaugeRoles[c] || [], a = [], t = o.txt || {}
            if (c.indexOf("dig") !== 0 && c.indexOf("text") !== 0 && c !== "shiftStrip") a.push({ k: "fill", n: c === "dial" ? "Lit marks" : c === "spark" ? "Graph line" : "Bar or arc fill" })
            if (c === "dial" || c === "artDial" || (c === "path" && (sw.cl.gp_head || "off") !== "off")) a.push({ k: "needle", n: c === "path" ? "Head at the value" : "Needle" })
            if (t.val !== false) a.push({ k: "num", n: "Number" })
            if (M.labelMode(o) !== "off" || M.isDialRenderer(M.renderer(o))) a.push({ k: "label", n: "Label and scale numbers" })
            if (have.indexOf("track") >= 0) a.push({ k: "track", n: "Unlit part" })
            if ((sw.cl.glow || "off") !== "off") a.push({ k: "glow", n: "Glow" })
            if (o.bare !== true) a.push({ k: "line", n: "Card outline" }, { k: "card", n: "Card fill" })
            return a
        }
        UiSwitch {
            required property var modelData
            tip: H.tip("sweepparts"); label: modelData.n
            checked: sw.parts.indexOf(modelData.k) >= 0
            onToggled: (v) => { var std = ["fill", "needle", "num", "glow"], a = sw.parts.filter(function (x) { return x !== modelData.k }); if (v) a.push(modelData.k)
                                sw.insp.setCl("cswparts", a.length === 4 && std.every(function (x) { return a.indexOf(x) >= 0 }) ? "" : a) }
        }
    }
    Text { visible: sw.on; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Warnings still take over: the warning colour (and any fade into it, set in the Data tab) goes on top." }
}
