// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "TelltaleArt.js" as TA
import "LampFit.js" as LF
import "Made.js" as Made

// OEM-style warning symbols, nearly invisible until lit.
// S2: the symbols come from the project's fixed warning-lamp set (assets/telltales, fdc2-telltales, ISO 2575 shapes)
// and their lit colours are fixed by the set (red, amber, green, blue, white). Icon packs and theme colours never
// restyle them; a theme only chooses which lamps, their size, position and the look around them.
// Lamps the set has no symbol for yet (hazard, locked, reverse) keep their drawn symbol, also in a fixed colour.
WidgetBase {
    id: tt
    // cfg.cluster = { group: all | signals | lights | warn | status | one, lamp: <id> (when group is "one"),
    //                 look: oem | glow | chip | led, show: always | lit }
    readonly property var cl: (cfg && cfg.cluster) ? cfg.cluster : ({})
    readonly property string group: cl.group || "all"
    readonly property string look: cl.look || "oem"
    readonly property bool onlyLit: cl.show === "lit"
    readonly property var groups: ({
        all: ["left", "beam", "high", "fog", "hazard", "hand", "brake", "engine", "dsc", "dscoff", "sport", "cruise", "doorR", "doorL", "lock", "rev", "right"],
        signals: ["left", "hazard", "right"],
        lights: ["beam", "high", "fog"],
        warn: ["hand", "brake", "engine", "dsc", "dscoff"],
        status: ["sport", "cruise", "doorR", "doorL", "lock", "rev"] })
    // plugin trial: read by the FDC2 Studio's lamp contrast check
    readonly property bool plated: Theme.light                      // lit lamps sit on a dark plate (see below)
    readonly property color plateColour: "#14181E"
    readonly property var lampColours: [TA.colours.white, TA.colours.amber, TA.colours.green, TA.colours.red, TA.colours.blue]
    readonly property var hidden: cl.lm_off || ({})                    // lamps left out: { lamp: true }
    readonly property var keys: group === "one" ? [cl.lamp || "left"] : (groups[group] || groups.all).filter(function (k) { return tt.hidden[k] !== true })
    readonly property var at: cl.lm_at || ({})                         // lamps moved by hand: { lamp: [x, y, w, h] }
    function num(k, d) { var v = cl["lm_" + k]; return v === undefined || v === "" ? d : Number(v) }
    readonly property real faint: num("unlit", 0.09)                   // how much an unlit lamp shows
    readonly property string line: cl.lm_line || "auto"                // auto | row | column
    readonly property var names: ({ left: "Left", right: "Right", hazard: "Hazard", beam: "Low beam", high: "High beam", fog: "Fog", hand: "Handbrake", brake: "Brake", engine: "Engine", dsc: "DSC", dscoff: "DSC off", sport: "Sport", cruise: "Cruise",
                                    doorR: "Driver door", doorL: "Passenger door", lock: "Locked", rev: "Reverse" })
    function partRects() {
        var out = []
        if (n < 2) return out
        for (var i = 0; i < rep.count; ++i) { var b = rep.itemAt(i); if (b) out.push({ key: keys[i], label: names[keys[i]] || keys[i], r: [b.x / width, b.y / height, b.width / width, b.height / height] }) }
        return out
    }
    readonly property int n: keys.length
    // S3u: each look's room round a lamp (a tile, a halo, a bar underneath), and the number of rows that gives the
    // biggest lamps, so every look fits inside its own box (tiles and halos used to spill out and wrap off it)
    readonly property bool housed: Made.of(cfg, "housing") !== null       // each lamp in a housing made of a material
    readonly property real fw: housed ? 1.5 : ["chip", "lens", "ring", "flat"].indexOf(look) >= 0 ? 1.35 : (look === "glow" ? 1.6 : 1)
    readonly property real fh: housed ? 1.5 : ["chip", "lens", "ring", "flat"].indexOf(look) >= 0 ? 1.35 : (look === "glow" ? 1.6 : (look === "led" ? 1.2 : 1))
    readonly property real gapF: num("gap", look === "glow" ? 0.05 : 0.25)
    readonly property var fit: line === "auto" ? LF.fit(n, width, height, fw, fh, gapF) : LF.straight(n, width, height, fw, fh, gapF, line === "column")       // LampFit.js (see there why)
    readonly property real s: Math.max(6, (n === 1 ? fit.s * 0.9 : fit.s) * num("size", 1))
    function meta(id) {
        switch (id) {
        case "left": return { kind: "left", label: "" }
        case "right": return { kind: "right", label: "" }
        case "hazard": return { kind: "hazard", label: "" }
        case "beam": return { kind: "beam", label: "" }
        case "high": return { kind: "high", label: "" }
        case "fog": return { kind: "fog", label: "" }
        case "hand": return { kind: "circle", label: "P" }
        case "brake": return { kind: "circle", label: "!" }
        case "engine": return { kind: "engine", label: "" }
        case "dsc": return { kind: "skid", label: "" }
        case "dscoff": return { kind: "skid", label: "OFF" }
        case "sport": return { kind: "ring", label: "SPT" }
        case "cruise": return { kind: "ring", label: "CC" }
        case "doorR": return { kind: "car", label: "R" }
        case "doorL": return { kind: "car", label: "L" }
        case "lock": return { kind: "lock", label: "" }
        case "rev": return { kind: "ring", label: "R" }
        }
        return { kind: "ring", label: "?" }
    }
    // S3: lit for a preview (the parts gallery shows every lamp lit; the item preview's test switch)
    readonly property bool testLit: cfg && cfg.testlit === true
    function isOn(id) {
        if (testLit) return true
        switch (id) {
        case "left": return Vehicle.leftInd
        case "right": return Vehicle.rightInd
        case "hazard": return Vehicle.leftInd && Vehicle.rightInd
        case "beam": return Vehicle.lowBeam
        case "high": return Vehicle.highBeam
        case "fog": return Vehicle.fogLight
        case "hand": return Vehicle.handbrake
        case "brake": return Vehicle.brake
        case "engine": return Vehicle.mil
        case "dsc": return Vehicle.dscActive
        case "dscoff": return Vehicle.dscOff
        case "sport": return Vehicle.sport
        case "cruise": return Vehicle.cruise
        case "doorR": return Vehicle.doorDriver
        case "doorL": return Vehicle.doorPass
        case "lock": return Vehicle.locked
        case "rev": return Vehicle.reverse
        }
        return false
    }
    // lamp -> symbol of the fixed set ("" = not in the set yet, the drawn symbol is used)
    readonly property var setId: ({ left: "turn_left", right: "turn_right", beam: "low_beam", high: "high_beam", fog: "front_fog",
                                    hand: "parking_brake", brake: "brake_warning", engine: "check_engine", dsc: "dsc", dscoff: "dsc_off",
                                    sport: "sport", cruise: "cruise", doorR: "door_open", doorL: "door_open" })
    function artOf(id) { var k = setId[id]; return (k && TA.icons[k]) ? TA.icons[k] : null }
    function availKey(id) {
        return ({ left: "leftInd", right: "rightInd", hazard: "leftInd", beam: "lowBeam", high: "highBeam", fog: "fogLight",
                  hand: "handbrake", brake: "brake", engine: "mil", dsc: "dscActive", dscoff: "dscOff", sport: "sport",
                  cruise: "cruise", doorR: "doors", doorL: "doors", lock: "locked", rev: "reverse" })[id] || id
    }
        function litOf(id) {
        var k = setId[id]
        if (k && TA.lit[k]) return TA.lit[k]
        return id === "hazard" ? TA.colours.red : TA.colours.white       // ISO 2575: hazard red, information white
    }

    component Lamp: Canvas {
        id: l
        property bool on: false
        property color lit: Theme.warning
        property string kind
        property string label: ""
        property var art: null                  // drawing commands from the fixed set (TelltaleArt.js)
        onArtChanged: requestPaint()
        width: tt.s; height: tt.s
        opacity: ["chip", "flat", "lens", "ring"].indexOf(tt.look) >= 0 ? (on ? 1 : 0.35) : (on ? 1 : (tt.onlyLit ? 0 : tt.faint))
        onOnChanged: requestPaint()
        onLitChanged: requestPaint()
        Connections { target: Theme; function onChanged() { l.requestPaint() } }
        Connections { target: tt; function onLampOffChanged() { l.requestPaint() } }
        onWidthChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset()
            if (art !== null) {                     // the fixed set: 48 x 48 grid, round line ends like the SVGs
                c.scale(width / TA.grid, height / TA.grid)
                c.strokeStyle = c.fillStyle = "" + (on ? lit : tt.lampOff)
                c.lineCap = "round"; c.lineJoin = "round"
                for (var ai = 0; ai < art.length; ++ai) {
                    var op = art[ai]
                    c.save()
                    if (op.r) { c.translate(TA.grid / 2, TA.grid / 2); c.rotate(op.r * Math.PI / 180); c.translate(-TA.grid / 2, -TA.grid / 2) }
                    if (op.k === "t") {
                        c.font = "bold " + op.fs + "px sans-serif"; c.textAlign = op.a; c.textBaseline = "alphabetic"
                        c.fillText(op.t, op.x, op.y)
                    } else {
                        c.beginPath()
                        c.path = op.d
                        if (op.f) c.fill()
                        if (op.s) { c.lineWidth = op.w; c.stroke() }
                    }
                    c.restore()
                }
                return
            }
            c.scale(width / 24, height / 24)
            c.strokeStyle = c.fillStyle = "" + (on ? lit : tt.lampOff)
            c.lineWidth = 1.8; c.lineCap = "round"; c.textAlign = "center"; c.textBaseline = "middle"
            function path(d) { c.beginPath(); c.moveTo(d[0], d[1]); for (var i = 2; i < d.length; i += 2) c.lineTo(d[i], d[i+1]); c.stroke() }
            function ring(x, y, r) { c.beginPath(); c.arc(x, y, r, 0, 7); c.stroke() }
            var i
            if (kind === "left" || kind === "right") {
                if (kind === "right") { c.translate(24, 0); c.scale(-1, 1) }
                c.beginPath(); c.moveTo(2,12); c.lineTo(11,4); c.lineTo(11,8); c.lineTo(22,8); c.lineTo(22,16); c.lineTo(11,16); c.lineTo(11,20); c.fill()
            } else if (kind === "hazard") { path([12,3,22,20,2,20,12,3]); path([12,9,17,17,7,17,12,9]) }
            else if (kind === "beam" || kind === "high" || kind === "fog") {
                c.beginPath(); c.moveTo(13,5); c.bezierCurveTo(24,5,24,19,13,19); c.closePath(); c.stroke()
                for (i = 6; i <= 18; i += 4) path([2, kind === "high" ? i : i + 2, 10, i])
                if (kind === "fog") path([6,4,8,8,5,13,8,20])
            } else if (kind === "car") {
                path([7,3,17,3,18,8,18,21,6,21,6,8,7,3]); path([8,9,16,9])
                if (label === "L") path([6,9,1,14]); if (label === "R") path([18,9,23,14])
            } else if (kind === "engine") { path([4,9,8,9,10,6,16,6,16,9,19,9,19,12,22,10,22,18,19,16,19,19,9,19,7,16,4,16,4,9]); path([1,10,1,16]); path([1,13,4,13]) }
            else if (kind === "lock") { c.strokeRect(5,11,14,10); c.beginPath(); c.arc(12,11,4.5,Math.PI,0); c.stroke() }
            else if (kind === "skid") { path([6,10,8,5,16,5,18,10,18,13,6,13,6,10]); path([8,15,6,18,9,22]); path([16,15,14,18,17,22]) }
            else { ring(12,12,8); if (kind === "circle") { c.beginPath(); c.arc(12,12,11,2.4,3.9); c.stroke(); c.beginPath(); c.arc(12,12,11,-0.75,0.75); c.stroke() }
                   c.font = "bold " + (label.length > 1 ? 7 : 11) + "px sans-serif"; c.fillText(label, 12, 12.5) }
            if (kind === "skid" && label) { c.font = "bold 6px sans-serif"; c.fillText(label, 3, 20) }
        }
    }

    Rectangle {                                                  // plate look: one dark plate behind them all
        visible: tt.look === "plate"
        anchors.centerIn: parent; width: Math.min(tt.width, field.width + tt.s * 0.5); height: Math.min(tt.height, field.height + tt.s * 0.3); radius: Math.min(width, height) * 0.24; color: tt.plateColour
    }
    Item {
        id: field
        anchors.centerIn: parent
        readonly property real sp: tt.s * tt.gapF
        readonly property int rows: Math.ceil(tt.n / Math.max(1, tt.fit.cols))
        width: tt.fit.cols * tt.s * tt.fw + (tt.fit.cols - 1) * sp; height: rows * tt.s * tt.fh + (rows - 1) * sp
    }
    Item {
        anchors.fill: parent
        Repeater {
            id: rep
            readonly property string list: tt.keys.join("|")          // as text: made again only when the list itself changes
            model: list === "" ? [] : list.split("|")
            delegate: Item {
                id: cell
                required property string modelData
                readonly property bool on: tt.isOn(modelData)
                readonly property color lit: tt.litOf(modelData)
                required property int index
                readonly property var own: { var a = tt.at[modelData]; return a && a.length === 4 && tt.n > 1 ? a : null }
                readonly property real s: own ? Math.max(4, Math.min(own[2] * tt.width / tt.fw, own[3] * tt.height / tt.fh)) : tt.s
                x: own ? own[0] * tt.width : field.x + (index % tt.fit.cols) * (tt.s * tt.fw + field.sp)
                y: own ? own[1] * tt.height : field.y + Math.floor(index / tt.fit.cols) * (tt.s * tt.fh + field.sp)
                width: own ? own[2] * tt.width : s * tt.fw; height: own ? own[3] * tt.height : s * tt.fh
                // S3m: a lamp the car data source cannot give (most of them on OBD-II) is greyed out
                readonly property bool noData: !tt.testLit && Vehicle.avail[tt.availKey(modelData)] === false
                opacity: tt.onlyLit && (!on || noData) ? 0 : (noData ? 0.25 : 1)
                MadeOf { cfg: tt.cfg; piece: "housing"; anchors.centerIn: parent; width: Math.min(parent.width, parent.height); height: width; radius: ["chip", "flat"].indexOf(tt.look) >= 0 ? width * 0.22 : width / 2; base: "#20262E"; enabled: false }
                Rectangle {                                    // glow look: a soft halo behind a lit lamp
                    visible: tt.look === "glow"
                    anchors.centerIn: lamp
                    width: cell.s * 1.6; height: width; radius: width / 2
                    color: cell.lit
                    opacity: cell.on ? 0.22 : 0
                }
                Rectangle {
                    visible: tt.look === "glow"
                    anchors.centerIn: lamp
                    width: cell.s * 1.25; height: width; radius: width / 2
                    color: cell.lit
                    opacity: cell.on ? 0.3 : 0
                }
                Rectangle {                                    // chip look: a tile that fills with the lamp colour
                    visible: tt.look === "chip"
                    anchors.fill: parent
                    radius: width * 0.22
                    color: cell.on ? Qt.rgba(cell.lit.r, cell.lit.g, cell.lit.b, 0.28) : Theme.button
                    border.color: cell.on ? cell.lit : Theme.outline; border.width: 1.5
                }
                // plugin trial (ISO 2575 4.6: a symbol must contrast well with what is behind it): the lamp colours are
                // fixed, and on a light theme white, amber and green almost vanish (1.0 to 1.9:1), so a lit lamp sits
                // on a small dark plate there. Dark themes are unchanged.
                Rectangle {
                    visible: Theme.light && cell.on && ["lens", "flat", "plate"].indexOf(tt.look) < 0
                    anchors.centerIn: lamp
                    width: lamp.width * 1.28; height: width; radius: width * 0.24
                    color: tt.plateColour
                }
                Rectangle {                                    // lens look: a round coloured glass in a rim
                    visible: tt.look === "lens"
                    anchors.centerIn: parent; width: cell.s * 1.3; height: width; radius: width / 2
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(cell.on ? cell.lit : Theme.button, cell.on ? 1.45 : 1.2) } GradientStop { position: 1; color: Qt.darker(cell.on ? cell.lit : Theme.button, cell.on ? 1.5 : 1.6) } }
                    border.color: Qt.lighter(Theme.button, 2.2); border.width: Math.max(1.5, width * 0.05)
                    Rectangle { x: parent.width * 0.22; y: parent.height * 0.1; width: parent.width * 0.56; height: parent.height * 0.3; radius: height / 2; color: Qt.rgba(1, 1, 1, cell.on ? 0.3 : 0.07) }
                }
                Rectangle {                                    // ring look: a thin ring round each
                    visible: tt.look === "ring"
                    anchors.centerIn: parent; width: cell.s * 1.32; height: width; radius: width / 2; color: "transparent"; opacity: cell.on ? 1 : 0.4
                    border.color: cell.on ? cell.lit : tt.lampOff; border.width: Math.max(1.5, width * 0.045)
                }
                Rectangle {                                    // flat look: a solid tile in the lamp's colour, the symbol dark on it
                    visible: tt.look === "flat"
                    anchors.centerIn: parent; width: cell.s * 1.32; height: width; radius: width * 0.2; color: cell.on ? cell.lit : "transparent"; border.color: cell.on ? cell.lit : tt.lampOff; border.width: Math.max(1, width * 0.03); opacity: cell.on ? 1 : 0.5
                }
                Lamp {
                    id: lamp
                    x: (parent.width - width) / 2
                    y: tt.look === "led" ? 0 : (parent.height - height) / 2
                    width: ["chip", "lens", "ring", "flat"].indexOf(tt.look) >= 0 ? cell.s * 0.8 : cell.s; height: width
                    kind: tt.meta(cell.modelData).kind
                    label: tt.meta(cell.modelData).label
                    art: tt.artOf(cell.modelData)
                    on: cell.on
                    lit: tt.look === "flat" || tt.look === "lens" ? "#101418" : cell.lit
                    // pop: a lamp jumps a little as it comes on
                    scale: 1
                    onOnChanged: if (on && tt.cl.lm_pop === true && !Config.reduceMotion && !tt.testLit) pop.restart()
                    SequentialAnimation { id: pop; NumberAnimation { target: lamp; property: "scale"; from: 1; to: 1.35; duration: 110 } NumberAnimation { target: lamp; property: "scale"; to: 1; duration: 160; easing.type: Easing.OutCubic } }
                }
                Rectangle {                                    // led look: a little bar under the symbol
                    visible: tt.look === "led"
                    x: (parent.width - width) / 2; y: cell.s * 1.08
                    width: cell.s * 0.8; height: Math.max(2, cell.s * 0.07); radius: height / 2
                    color: cell.on ? cell.lit : tt.lampOff
                    opacity: cell.on ? 1 : 0.5
                }
            }
        }
    }
}
