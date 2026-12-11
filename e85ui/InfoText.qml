import QtQuick

// Text readouts: cfg.type "clock" (time from the cluster, outside temp,
// ignition) or "obc" (trip computer text from the cluster).
// The theme can choose the layout (Theme.clockStyle / Theme.obcStyle) and give a
// background picture (theme folder: info/clock.svg, info/obc.svg or info/default.svg).
//   clock styles: stacked (time + temp, ignition below) | big (time only, big) | inline (one line)
//   obc styles:   list (three lines) | columns (three labelled columns)
// Lines are fixed in number for a style and only their text changes.
WidgetBase {
    id: it

    readonly property var ignNames: ["OFF", "ACC", "RUN", "START"]
    readonly property bool isClock: cfg.type === "clock"
    readonly property string style: isClock ? Theme.clockStyle : Theme.obcStyle
    readonly property bool columns: !isClock && style === "columns"
    readonly property int nLines: columns ? 0 : (isClock ? (style === "inline" ? 1 : 2) : 3)
    // text alignment chosen for this tile (cfg.align: left | centre | right; empty = the style's own)
    readonly property int hAlign: cfg.align === "left" ? Text.AlignLeft
                                  : (cfg.align === "right" ? Text.AlignRight
                                  : (cfg.align === "centre" ? Text.AlignHCenter : -1))
    readonly property bool wrapOn: cfg.wrap === true
    readonly property string art: Theme.infoArt[cfg.type] || Theme.infoArt["default"] || ""

    readonly property string timeText: Vehicle.clockText === "" ? "--:--" : Vehicle.clockText
    readonly property string tempText: (Vehicle.ibusStale ? "--" : Vehicle.extTemp) + " °C"
    readonly property string ignText: Vehicle.ibusStale ? "--" : (ignNames[Vehicle.ignition] || "?")

    function lineText(i) {
        if (isClock) {
            if (style === "inline")
                return timeText + "   " + tempText + "   " + ignText
            if (style === "big")
                return i === 0 ? timeText : tempText + "   Ignition " + ignText
            return i === 0 ? timeText + "   " + tempText : "Ignition " + ignText
        }
        if (i === 0) return "Avg   " + Vehicle.obcSpeed
        if (i === 1) return "Cons  " + Vehicle.obcCons
        return "Range " + Vehicle.obcRange
    }
    function lineHeight(i) {
        if (!isClock) return 1 / 3
        if (style === "inline") return 1
        if (style === "big") return i === 0 ? 0.7 : 0.3
        return i === 0 ? 0.64 : 0.36
    }

    Image {                                   // theme picture behind the text (if the theme has one)
        anchors.fill: parent
        visible: it.art !== ""
        source: it.art
        sourceSize: Qt.size(Math.max(1, width), Math.max(1, height))
        fillMode: Image.Stretch
        asynchronous: true
    }

    Column {
        visible: !it.columns
        anchors.fill: parent
        Repeater {
            model: it.nLines
            delegate: FitText {
                required property int index
                width: it.width
                height: it.height * it.lineHeight(index)
                text: it.lineText(index)
                color: (it.isClock && index === 0) ? it.textColor : it.dimText
                font.bold: it.isClock && index === 0
                wrapMode: it.wrapOn ? Text.WordWrap : Text.NoWrap
                horizontalAlignment: it.hAlign >= 0 ? it.hAlign
                                     : (it.isClock && it.style !== "stacked" ? Text.AlignHCenter : Text.AlignLeft)
            }
        }
    }

    Row {                                     // trip computer as three labelled columns
        visible: it.columns
        anchors.fill: parent
        Repeater {
            model: 3
            delegate: Item {
                id: col
                required property int index
                width: it.width / 3
                height: it.height
                FitText {
                    width: parent.width; height: parent.height * 0.3
                    horizontalAlignment: it.hAlign >= 0 ? it.hAlign : Text.AlignHCenter
                    color: it.dimText
                    text: ["AVG", "CONS", "RANGE"][col.index]
                }
                FitText {
                    y: parent.height * 0.3
                    width: parent.width; height: parent.height * 0.7
                    horizontalAlignment: it.hAlign >= 0 ? it.hAlign : Text.AlignHCenter
                    wrapMode: it.wrapOn ? Text.WordWrap : Text.NoWrap
                    font.bold: true
                    color: it.textColor
                    text: [Vehicle.obcSpeed, Vehicle.obcCons, Vehicle.obcRange][col.index]
                }
            }
        }
    }
}
