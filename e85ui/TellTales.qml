import QtQuick
import "TelltaleArt.js" as TA

// OEM-style warning symbols, nearly invisible until lit.
// S2: the symbols come from the project's fixed warning-lamp set (assets/telltales, e85-telltales, ISO 2575 shapes)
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
    readonly property var keys: group === "one" ? [cl.lamp || "left"] : (groups[group] || groups.all)
    readonly property int n: keys.length
    // S3u: each look's room round a lamp (a tile, a halo, a bar underneath), and the number of rows that gives the
    // biggest lamps, so every look fits inside its own box (tiles and halos used to spill out and wrap off it)
    readonly property real fw: look === "chip" ? 1.35 : (look === "glow" ? 1.6 : 1)
    readonly property real fh: look === "chip" ? 1.35 : (look === "glow" ? 1.6 : (look === "led" ? 1.2 : 1))
    readonly property real gapF: look === "glow" ? 0.05 : 0.25
    readonly property var fit: {
        var best = { s: 4, cols: n, rows: 1 }
        for (var r = 1; r <= n; ++r) {
            var c = Math.ceil(n / r)
            if (r > 1 && Math.ceil(n / (r - 1)) === c) continue
            var sz = Math.min(width * 0.96 / (c * fw + (c - 1) * gapF), height * 0.92 / (r * fh + (r - 1) * gapF))
            if (sz > best.s) best = { s: sz, cols: c, rows: r }
        }
        return best
    }
    readonly property real s: Math.max(6, n === 1 ? fit.s * 0.9 : fit.s)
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
        opacity: tt.look === "chip" ? (on ? 1 : 0.35) : (on ? 1 : (tt.onlyLit ? 0 : 0.09))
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

    Flow {
        anchors.centerIn: parent
        width: tt.fit.cols * tt.s * tt.fw + (tt.fit.cols - 1) * spacing + 0.5
        spacing: tt.s * tt.gapF
        Repeater {
            model: tt.keys
            delegate: Item {
                id: cell
                required property string modelData
                readonly property bool on: tt.isOn(modelData)
                readonly property color lit: tt.litOf(modelData)
                width: tt.s * tt.fw; height: tt.s * tt.fh
                // S3m: a lamp the car data source cannot give (most of them on OBD-II) is greyed out
                readonly property bool noData: !tt.testLit && Vehicle.avail[tt.availKey(modelData)] === false
                opacity: tt.onlyLit && (!on || noData) ? 0 : (noData ? 0.25 : 1)
                Rectangle {                                    // glow look: a soft halo behind a lit lamp
                    visible: tt.look === "glow"
                    anchors.centerIn: lamp
                    width: tt.s * 1.6; height: width; radius: width / 2
                    color: cell.lit
                    opacity: cell.on ? 0.22 : 0
                }
                Rectangle {
                    visible: tt.look === "glow"
                    anchors.centerIn: lamp
                    width: tt.s * 1.25; height: width; radius: width / 2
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
                    visible: Theme.light && cell.on
                    anchors.centerIn: lamp
                    width: lamp.width * 1.28; height: width; radius: width * 0.24
                    color: tt.plateColour
                }
                Lamp {
                    id: lamp
                    x: (parent.width - width) / 2
                    y: tt.look === "led" ? 0 : (parent.height - height) / 2
                    width: tt.look === "chip" ? tt.s * 0.8 : tt.s; height: width
                    kind: tt.meta(cell.modelData).kind
                    label: tt.meta(cell.modelData).label
                    art: tt.artOf(cell.modelData)
                    on: cell.on
                    lit: cell.lit
                }
                Rectangle {                                    // led look: a little bar under the symbol
                    visible: tt.look === "led"
                    x: (parent.width - width) / 2; y: tt.s * 1.08
                    width: tt.s * 0.8; height: Math.max(2, tt.s * 0.07); radius: height / 2
                    color: cell.on ? cell.lit : tt.lampOff
                    opacity: cell.on ? 1 : 0.5
                }
            }
        }
    }
}
