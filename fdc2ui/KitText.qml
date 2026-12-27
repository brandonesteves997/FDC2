// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "GaugeStyles.js" as GS
import "Fonts.js" as Fonts

// A line of text or a number in one of the looks (PartKit.js LOOKS): plain, bold, thin, hollow, seven segment, flip tiles, counter
// drums. It always fits its box: what is too long is drawn smaller, never cut.
Item {
    id: t
    property string text: ""
    property string look: "plain"
    property color ink: Theme.dialText
    property color back: Theme.track          // the tiles
    property int side: Text.AlignHCenter
    property bool ghost: false                // seven segment: the unlit ones show faintly
    property real glow: 0
    property string glowInk: ""               // the glow's own colour ("": the letters')
    readonly property string fam: Fonts.of(t.parent) || Qt.application.font.family       // the item's own lettering
    property real fill: 0.92                  // how much of the box's height the letters take
    property real most: 0                     // no bigger than this, so figures side by side come out the same size (0: as big as fits)
    readonly property real fits: Math.min(height * fill, height * fill * width / Math.max(1, nat.advanceWidth))
    readonly property real px: Math.max(5, most > 0 ? Math.min(most, height * fill) : height * fill)
    TextMetrics { id: nat; font.family: t.fam; font.pixelSize: Math.max(5, t.height * t.fill); font.bold: tm.font.bold; text: t.text }
    // seven segment only has figures and a few letters: other words are drawn bold
    readonly property bool segOk: { for (var i = 0; i < text.length; ++i) { var ch = text.charAt(i).toUpperCase(); if (":.,".indexOf(ch) < 0 && GS.seg7[ch] === undefined) return false } return true }
    readonly property string kind: look === "seg" && !segOk ? "bold" : look
    readonly property bool drawn: kind === "seg" || kind === "hollow"
    readonly property bool tiled: kind === "tiles" || kind === "drum"

    // how wide it comes out, so a unit can stand right behind it
    readonly property real used: {
        if (tiled) return tiles.width
        if (kind === "seg") { var W = 0; for (var i = 0; i < text.length; ++i) W += cv.wide(text.charAt(i)); return Math.min(height * fill * W, width) }
        return Math.min(width, tm.advanceWidth)
    }
    TextMetrics { id: tm; font.family: t.fam; font.pixelSize: t.px; font.bold: t.kind === "bold" || t.kind === "hollow"; text: t.text }
    Canvas {                                   // the glow round plain letters: the same letters, soft, behind them
        id: halo
        readonly property real pad: Math.ceil(t.height * 0.35)
        visible: !t.drawn && !t.tiled && t.glow > 0.01
        x: -pad; y: -pad; width: visible ? t.width + 2 * pad : 1; height: visible ? t.height + 2 * pad : 1
        readonly property string key: [t.text, t.kind, t.ink, t.glow, t.glowInk, t.side, t.width, t.height, letters.fontInfo.pixelSize, letters.baselineOffset, visible].join("|")
        onKeyChanged: if (visible) requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset(); if (!visible || t.width < 2 || t.height < 2) return
            c.translate(pad, pad); c.font = (t.kind === "bold" ? "bold " : t.kind === "thin" ? "300 " : "") + Math.max(4, Math.round(letters.fontInfo.pixelSize)) + "px \"" + letters.fontInfo.family + "\""      // the letters' own font: another one shows round their edges
            c.textBaseline = "alphabetic"; c.textAlign = t.side === Text.AlignLeft ? "left" : t.side === Text.AlignRight ? "right" : "center"      // on the letters' own line: "middle" sat higher than they do
            var gi = t.glowInk !== "" ? t.glowInk : "" + t.ink
            c.shadowColor = gi; c.shadowBlur = pad * (0.35 + 0.65 * t.glow); c.globalAlpha = 0.35 + 0.65 * t.glow; c.fillStyle = gi
            c.fillText(t.text, t.side === Text.AlignLeft ? 0 : t.side === Text.AlignRight ? t.width : t.width / 2, letters.baselineOffset)
        }
    }
    readonly property var itemCfg: { for (var p = t.parent; p; p = p.parent) if (p.cfg !== undefined && p.cfg.cluster !== undefined) return p.cfg; return ({}) }
    MadeInk { anchors.fill: parent; cfg: t.itemCfg; piece: "letters"; mask: figs }
    Item {
        id: figs
        anchors.fill: parent
    Text {
        id: letters
        visible: !t.drawn && !t.tiled
        anchors.fill: parent
        text: t.text; color: t.ink; textFormat: Text.PlainText
        font.family: t.fam; font.pixelSize: t.px; font.bold: t.kind === "bold"; font.weight: t.kind === "thin" ? Font.Light : t.kind === "bold" ? Font.Bold : Font.Normal
        fontSizeMode: Text.Fit; minimumPixelSize: 4
        verticalAlignment: Text.AlignVCenter; horizontalAlignment: t.side
    }
    Canvas {
        id: cv
        readonly property real pad: Math.ceil(t.height * 0.2)
        visible: t.drawn
        x: -pad; y: -pad; width: t.width + 2 * pad; height: t.height + 2 * pad
        readonly property string key: [t.text, t.kind, t.ink, t.ghost, t.glow, t.glowInk, t.side, t.width, t.height, t.fam].join("|")
        onKeyChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        Component.onCompleted: if (visible) requestPaint()
        function wide(ch) { return ch === ":" || ch === "." || ch === "," ? 0.26 : 0.68 }
        onPaint: {
            var c = getContext("2d"); c.reset()
            if (!t.drawn || t.width < 2 || t.height < 2 || t.text === "") return
            c.translate(pad, pad)
            if (t.glow > 0.01) { c.shadowColor = t.glowInk !== "" ? t.glowInk : "" + t.ink; c.shadowBlur = pad * t.glow }
            var s = t.text.toUpperCase(), i, h = t.height * t.fill, W = 0
            if (t.kind === "hollow") {
                c.font = "bold " + Math.round(h) + "px \"" + t.fam + "\""; W = c.measureText(t.text).width
                var k = Math.min(1, t.width * 0.98 / Math.max(1, W)); h *= k
                c.font = "bold " + Math.max(4, Math.round(h)) + "px \"" + t.fam + "\""
                c.textBaseline = "middle"; c.textAlign = t.side === Text.AlignLeft ? "left" : t.side === Text.AlignRight ? "right" : "center"
                c.strokeStyle = "" + t.ink; c.lineWidth = Math.max(1, h * 0.035); c.lineJoin = "round"
                c.strokeText(t.text, t.side === Text.AlignLeft ? c.lineWidth : t.side === Text.AlignRight ? t.width - c.lineWidth : t.width / 2, t.height / 2 + h * 0.03)
                return
            }
            for (i = 0; i < s.length; ++i) W += wide(s.charAt(i))
            h = Math.min(h, t.width / Math.max(0.1, W))
            var x = t.side === Text.AlignLeft ? 0 : t.side === Text.AlignRight ? t.width - W * h : (t.width - W * h) / 2, y = (t.height - h) / 2, off = t.ghost ? "" + Qt.rgba(t.ink.r, t.ink.g, t.ink.b, 0.09) : ""
            for (i = 0; i < s.length; ++i) {
                var ch = s.charAt(i), cw = wide(ch) * h
                if (cw < h * 0.4) {
                    c.fillStyle = "" + t.ink; var d = h * 0.12
                    if (ch === ":") { c.fillRect(x + (cw - d) / 2 + h * 0.015, y + h * 0.27, d, d); c.fillRect(x + (cw - d) / 2 - h * 0.015, y + h * 0.63, d, d) }
                    else c.fillRect(x + (cw - d) / 2 - h * 0.03, y + h - d, d, d)
                } else GS.digit7(c, ch, x + cw * 0.1, y, cw * 0.8, h, "" + t.ink, off)
                x += cw
            }
        }
    }
    Row {                                      // one tile for each figure; a colon or a point has none
        id: tiles
        visible: t.tiled
        readonly property var cs: t.tiled ? t.text.split("") : []
        function wide(ch) { return ":.,".indexOf(ch) >= 0 ? 0.24 : ch === " " ? 0.2 : t.kind === "drum" ? 0.66 : 0.7 }
        readonly property real sum: { var s = 0; cs.forEach(function (c) { s += tiles.wide(c) }); return Math.max(0.2, s) }
        readonly property real gap: t.kind === "drum" ? 0 : h * 0.045
        readonly property real h: Math.min(t.height, t.width / (sum + Math.max(0, cs.length - 1) * (t.kind === "drum" ? 0 : 0.045)))
        spacing: gap; height: h; y: (t.height - h) / 2
        x: t.side === Text.AlignLeft ? 0 : t.side === Text.AlignRight ? t.width - width : (t.width - width) / 2
        Repeater {
            model: tiles.cs.length
            Item {
                id: tile
                required property int index
                readonly property string ch: tiles.cs[index] || ""
                readonly property bool bare: ":.,".indexOf(ch) >= 0 || ch === " "
                width: tiles.wide(ch) * tiles.h; height: tiles.h
                Rectangle {
                    visible: !tile.bare
                    anchors.fill: parent; radius: t.kind === "drum" ? 0 : height * 0.09
                    gradient: Gradient {
                        GradientStop { position: 0; color: t.kind === "drum" ? Qt.darker(t.back, 2.4) : Qt.lighter(t.back, 1.25) }
                        GradientStop { position: 0.5; color: t.kind === "drum" ? Qt.lighter(t.back, 1.2) : t.back }
                        GradientStop { position: 1; color: t.kind === "drum" ? Qt.darker(t.back, 2.4) : Qt.darker(t.back, 1.2) }
                    }
                    border.color: t.kind === "drum" ? Qt.rgba(0, 0, 0, 0.55) : "transparent"; border.width: t.kind === "drum" ? Math.max(1, height * 0.02) : 0
                }
                Text {
                    anchors.centerIn: parent; text: tile.ch; color: t.ink; font.family: t.fam; font.bold: true; font.pixelSize: Math.max(4, tiles.h * 0.74); textFormat: Text.PlainText
                    transform: Scale { id: flip; origin.y: tiles.h * 0.44; yScale: 1 }
                    property real last: 0          // a figure that changes faster than it can turn (tenths) just changes
                    onTextChanged: { var now = Date.now(), quick = now - last < 500; last = now
                                     if (quick) { turn.stop(); flip.yScale = 1 }
                                     else if (t.kind === "tiles" && !Config.reduceMotion && t.visible) turn.restart() }
                    NumberAnimation { id: turn; target: flip; property: "yScale"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
                }
                Rectangle { visible: !tile.bare && t.kind === "tiles"; width: parent.width; height: Math.max(1, parent.height * 0.018); y: parent.height / 2; color: Qt.rgba(0, 0, 0, 0.45) }      // the fold
            }
        }
    }
    }
}
