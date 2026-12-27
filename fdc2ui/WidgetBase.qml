// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Common base of every widget: gives the widget its configuration (cfg, from
// the layout JSON), a size unit derived from ITS OWN cell, and theme colours.
Item {
    id: base
    property var cfg: ({})

    readonly property real u: Math.max(1, Math.min(width, height))
    // A widget can have its own colour preset (cfg.palette, set in the menu under "Widget colours").
    // Empty = it follows the active theme. Only the widget's own drawing changes; the card behind it stays the theme's.
    readonly property string palKey: (cfg && cfg.palette) ? cfg.palette : ""
    // single-colour overrides (cfg.cols: role -> "#rrggbb"), set in the colour strip; they sit on top of the preset
    readonly property var pal: {
        var b = palKey !== "" ? Theme.presetColors(palKey) : ({})
        var c = (cfg && cfg.cols) ? cfg.cols : ({})
        for (var k in c) b[k] = c[k]
        return b
    }
    readonly property bool ownColours: palKey !== ""
    property color accent: pc("accent", Theme.accent)
    property color needle: pc("needle", Theme.needle)
    property color dialText: pc("dialText", Theme.dialText)          // the numbers on gauges
    property color textColor: Theme.night ? Qt.darker(pc("text", Theme.text), 1.5) : (pc("text", Theme.text))
    readonly property color dimText: Theme.night ? Qt.darker(pc("dimText", Theme.dimText), 1.5) : (pc("dimText", Theme.dimText))
    property color dimColor: pc("track", Theme.track)
    // step 18 roles
    property color redZone: pc("redZone", Theme.redZone)
    property color warningZone: pc("warningZone", Theme.warningZone)
    property color scaleMarks: pc("scaleMarks", Theme.scaleMarks)
    property color infill: pc("infill", Theme.infill)
    property color needleHub: pc("needleHub", Theme.needleHub)
    property color gaugeLabels: pc("gaugeLabels", Theme.gaugeLabels)

    // Z4 car and warning-lamp colours: the item's own set when it has one, otherwise the theme's
    // S3v: every colour this widget can draw with, as one string: canvases redraw when it changes (a colour picked
    // in the Studio's Colours tab, a palette, the theme or night mode)
    readonly property string colourKey: palKey + "|" + JSON.stringify(pal) + "|" + [accent, needle, dialText, textColor, dimText, dimColor,
        redZone, warningZone, scaleMarks, infill, needleHub, gaugeLabels, Theme.night].join("|")
    function pc(k, fallback) { return (ownColours && pal[k] !== undefined) ? pal[k] : fallback }
    readonly property color warnColor: pc("warning", Theme.warning)
    readonly property color carLines: pc("carLines", Theme.carLines)
    readonly property color carRoof: pc("carRoof", Theme.carRoof)
    readonly property color carWheels: pc("carWheels", Theme.carWheels)
    readonly property color carGlass: pc("carGlass", Theme.carGlass)
    readonly property color carPaint: pc("carPaint", Theme.carPaint)
    readonly property color solidPaint: pc("solidPaint", Theme.solidPaint)
    readonly property color solidRoof: pc("solidRoof", Theme.solidRoof)
    readonly property color solidWheels: pc("solidWheels", Theme.solidWheels)
    readonly property color solidTyres: pc("solidTyres", Theme.solidTyres)
    readonly property color solidBrakes: pc("solidBrakes", Theme.solidBrakes)
    readonly property color solidGlass: pc("solidGlass", Theme.solidGlass)
    readonly property color solidInterior: pc("solidInterior", Theme.solidInterior)
    readonly property color solidSeats: pc("solidSeats", Theme.solidSeats)
    readonly property color solidTrim: pc("solidTrim", Theme.solidTrim)
    readonly property color solidChrome: pc("solidChrome", Theme.solidChrome)
    readonly property color solidExhaust: pc("solidExhaust", Theme.solidExhaust)
    readonly property color solidMirrors: pc("solidMirrors", Theme.solidMirrors)
    readonly property color roadMarks: pc("roadMarks", Theme.roadMarks)
    readonly property color carHighlight: pc("carHighlight", Theme.carHighlight)
    readonly property color carFault: pc("carFault", Theme.carFault)
    readonly property color carHeadlights: pc("carHeadlights", Theme.carHeadlights)
    readonly property color carHighbeam: pc("carHighbeam", Theme.carHighbeam)
    readonly property color carTaillights: pc("carTaillights", Theme.carTaillights)
    readonly property color carSignal: pc("carSignal", Theme.carSignal)
    readonly property color carReverse: pc("carReverse", Theme.carReverse)
    readonly property color lampOff: pc("lampOff", Theme.lampOff)
    readonly property color lampSignal: pc("lampSignal", Theme.lampSignal)
    readonly property color lampBeam: pc("lampBeam", Theme.lampBeam)
    readonly property color lampHigh: pc("lampHigh", Theme.lampHigh)
    readonly property color lampAlert: pc("lampAlert", Theme.lampAlert)
    readonly property color lampInfo: pc("lampInfo", Theme.lampInfo)

    // Bright warning colours are made a little deeper on light themes so they stay readable
    function vivid(c) { return Theme.light ? Qt.darker(c, 1.5) : c }

    // Theme changes fade smoothly
    Behavior on accent { ColorAnimation { duration: 400 } }
    Behavior on needle { ColorAnimation { duration: 400 } }
    Behavior on dialText { ColorAnimation { duration: 400 } }
    Behavior on textColor { ColorAnimation { duration: 400 } }
}
