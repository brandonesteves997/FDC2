import QtQuick

// OEM-style warning symbols: drawn icons, nearly invisible until lit.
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
    readonly property var keys: group === "one" ? [cl.lamp || "left"] : (groups[group] || groups.all)
    readonly property int n: keys.length
    readonly property real s: n === 1 ? Math.max(12, Math.min(width, height) * 0.85)
                                      : Math.max(12, Math.min(height * 0.8, width / (n * 1.25)))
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
    function isOn(id) {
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
    function litOf(id) {
        switch (id) {
        case "left": case "right": return tt.lampSignal
        case "beam": case "fog": case "cruise": return tt.lampBeam
        case "high": return tt.lampHigh
        case "hazard": case "hand": case "brake": case "sport": case "doorR": case "doorL": return tt.lampAlert
        case "lock": case "rev": return tt.lampInfo
        }
        return tt.warnColor
    }

    component Lamp: Canvas {
        id: l
        property bool on: false
        property color lit: Theme.warning
        property string kind
        property string label: ""
        width: tt.s; height: tt.s
        opacity: tt.look === "chip" ? (on ? 1 : 0.35) : (on ? 1 : (tt.onlyLit ? 0 : 0.09))
        onOnChanged: requestPaint()
        onLitChanged: requestPaint()
        Connections { target: Theme; function onChanged() { l.requestPaint() } }
        Connections { target: tt; function onLampOffChanged() { l.requestPaint() } }
        onWidthChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset(); c.scale(width / 24, height / 24)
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
        width: Math.min(parent.width, tt.s * (tt.n * 1.25 + 0.5))
        spacing: tt.s * 0.25
        Repeater {
            model: tt.keys
            delegate: Item {
                id: cell
                required property string modelData
                readonly property bool on: tt.isOn(modelData)
                readonly property color lit: tt.litOf(modelData)
                readonly property real box: tt.look === "chip" ? tt.s * 1.35 : tt.s
                width: box; height: tt.look === "led" ? tt.s * 1.15 : box
                opacity: tt.onlyLit && !on ? 0 : 1
                Rectangle {                                    // glow look: a soft halo behind a lit lamp
                    visible: tt.look === "glow"
                    anchors.centerIn: lamp
                    width: tt.s * 1.7; height: width; radius: width / 2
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
                Lamp {
                    id: lamp
                    x: (parent.width - width) / 2
                    y: tt.look === "chip" ? (parent.height - height) / 2 : 0
                    width: tt.look === "chip" ? tt.s * 0.8 : tt.s; height: width
                    kind: tt.meta(cell.modelData).kind
                    label: tt.meta(cell.modelData).label
                    on: cell.on
                    lit: cell.lit
                }
                Rectangle {                                    // led look: a little bar under the symbol
                    visible: tt.look === "led"
                    x: tt.s * 0.1; y: tt.s * 1.05
                    width: tt.s * 0.8; height: Math.max(2, tt.s * 0.07); radius: height / 2
                    color: cell.on ? cell.lit : tt.lampOff
                    opacity: cell.on ? 1 : 0.5
                }
            }
        }
    }
}
