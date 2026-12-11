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
    property color accent: ownColours ? pal.accent : Theme.accent
    property color needle: ownColours ? pal.needle : Theme.needle
    property color dialText: ownColours ? pal.dialText : Theme.dialText          // the numbers on gauges
    property color textColor: Theme.night ? Qt.darker(ownColours ? pal.text : Theme.text, 1.5) : (ownColours ? pal.text : Theme.text)
    readonly property color dimText: Theme.night ? Qt.darker(ownColours ? pal.dimText : Theme.dimText, 1.5) : (ownColours ? pal.dimText : Theme.dimText)
    readonly property color dimColor: ownColours ? pal.track : Theme.track
    // step 18 roles
    property color redZone: ownColours ? pal.redZone : Theme.redZone
    property color warningZone: ownColours ? pal.warningZone : Theme.warningZone
    property color scaleMarks: ownColours ? pal.scaleMarks : Theme.scaleMarks
    property color infill: ownColours ? pal.infill : Theme.infill
    property color needleHub: ownColours ? pal.needleHub : Theme.needleHub
    property color gaugeLabels: ownColours ? pal.gaugeLabels : Theme.gaugeLabels

    // Z4 car and warning-lamp colours: the item's own set when it has one, otherwise the theme's
    function pc(k, fallback) { return (ownColours && pal[k] !== undefined) ? pal[k] : fallback }
    readonly property color warnColor: pc("warning", Theme.warning)
    readonly property color carLines: pc("carLines", Theme.carLines)
    readonly property color carRoof: pc("carRoof", Theme.carRoof)
    readonly property color carWheels: pc("carWheels", Theme.carWheels)
    readonly property color carGlass: pc("carGlass", Theme.carGlass)
    readonly property color carPaint: pc("carPaint", Theme.carPaint)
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
