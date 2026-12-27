// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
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
        if (i === 0) return "Avg   " + it.orDash(Vehicle.obcSpeed)
        if (i === 1) return "Cons  " + it.orDash(Vehicle.obcCons)
        return "Range " + it.orDash(Vehicle.obcRange)
    }
    function orDash(v) { return (v === undefined || v === null || ("" + v).trim() === "") ? "--" : v }     // S3u: no reading yet
    // S3u: one size for the lines that belong together: the trip computer's three lines match, and the clock's
    // second line stays smaller than the time (it used to come out bigger when the time line was the longer one)
    TextMetrics { id: tm0; font.pixelSize: 100; font.bold: it.isClock; text: it.nLines > 0 ? it.lineText(0) : "" }
    TextMetrics { id: tm1; font.pixelSize: 100; text: it.nLines > 1 ? it.lineText(1) : "" }
    TextMetrics { id: tm2; font.pixelSize: 100; text: it.nLines > 2 ? it.lineText(2) : "" }
    function fitOf(m, i) { return Math.min(height * lineHeight(i) * 0.9, width * 0.96 * 100 / Math.max(1, m.advanceWidth)) }
    readonly property var linePx: {
        var a = [fitOf(tm0, 0), fitOf(tm1, 1), fitOf(tm2, 2)]
        if (!isClock) { var m = Math.min(a[0], a[1], a[2]); return [m, m, m] }
        if (nLines > 1) a[1] = Math.min(a[1], a[0] * 0.62)
        return a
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
                font.pixelSize: it.wrapOn ? Math.max(8, height) : Math.max(6, it.linePx[index])
                verticalAlignment: Text.AlignVCenter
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
                    text: it.orDash([Vehicle.obcSpeed, Vehicle.obcCons, Vehicle.obcRange][col.index])
                }
            }
        }
    }
}
