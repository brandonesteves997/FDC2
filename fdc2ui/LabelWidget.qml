// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts

// Words of your own: a name plate, a heading, a word round a dial. cluster: { lb_text, font, lb_look: plain | engraved | raised |
// neon | outline | stamped, lb_gap (letter spacing), lb_bend (-1..1: round a curve), lb_fill (share of the box), lb_bold }
Canvas {
    id: w
    property var cfg: ({})
    readonly property var cl: cfg.cluster || ({})
    property bool made: false                   // made of a material: only the shape of the letters is drawn
    function num(k, d) { var v = Number(cl[k]); return cl[k] !== undefined && cl[k] !== "" && isFinite(v) ? v : d }
    function pc(k, d) { return (cfg.palette || "") !== "" && cfg.cols && cfg.cols[k] !== undefined ? cfg.cols[k] : d }
    readonly property color ink: pc("text", Theme.text)
    readonly property color halo: pc("glow", Theme.accent)
    readonly property string words: cl.lb_text !== undefined && cl.lb_text !== "" ? "" + cl.lb_text : "Label"
    readonly property string fam: Theme.fonts[cl.font || ""] || Fonts.family(cl.font || "") || Qt.application.font.family
    readonly property string key: [words, fam, cl.lb_look, cl.lb_gap, cl.lb_bend, cl.lb_fill, cl.lb_bold, made, ink, halo, width, height].join("|")
    onKeyChanged: requestPaint()
    onPaint: {
        var c = getContext("2d"); c.reset(); if (width < 4 || height < 4) return
        var look = made ? "plain" : cl.lb_look || "plain", bend = num("lb_bend", 0), gap = num("lb_gap", 0), W = width * 0.94, H = height * 0.86
        function face(px) { c.font = (cl.lb_bold === true ? "bold " : "") + px + "px \"" + fam + "\"" }
        face(100); var ws = [], sum = 0, i; for (i = 0; i < words.length; ++i) { var a = c.measureText(words.charAt(i)).width; ws.push(a); sum += a + (i < words.length - 1 ? gap * 100 : 0) }
        var px = Math.max(4, Math.min(H * (Math.abs(bend) > 0.02 ? 0.62 : 0.92), W / Math.max(1, sum) * 100) * num("lb_fill", 1)), k = px / 100; face(Math.round(px * 10) / 10)
        c.textAlign = "center"; c.textBaseline = "alphabetic"
        var R = Math.abs(bend) > 0.02 ? sum * k / (Math.abs(bend) * Math.PI * 1.6) : 0, up = bend > 0, sag = R > 0 ? R * (1 - Math.cos(Math.min(Math.PI, sum * k / R / 2))) : 0
        function run(fn) { var x = -sum * k / 2
            for (var j = 0; j < words.length; ++j) { var m = x + ws[j] * k / 2; c.save(); c.translate(width / 2, height / 2 + px * 0.35)
                if (R > 0) { var t = m / R; c.translate(0, up ? R - sag / 2 : -R + sag / 2); c.rotate(up ? t : -t); c.translate(0, up ? -R : R) } else c.translate(m, 0)
                fn(words.charAt(j)); c.restore(); x += (ws[j] + gap * 100) * k } }
        function put(col, dx, dy) { c.fillStyle = "" + col; run(function (ch) { c.fillText(ch, dx, dy) }) }
        var e = Math.max(0.7, px * 0.022)
        if (look === "engraved") { put(Qt.rgba(1, 1, 1, 0.34), e, e); put(Qt.rgba(0, 0, 0, 0.75), -e, -e); put(ink, 0, 0) }
        else if (look === "raised") { put(Qt.rgba(0, 0, 0, 0.65), e * 2, e * 2.6); put(Qt.lighter(ink, 1.6), -e * 0.8, -e * 0.8); put(Qt.darker(ink, 1.7), e * 0.8, e * 0.8); put(ink, 0, 0) }
        else if (look === "neon") { c.lineJoin = "round"; c.shadowColor = "" + halo; c.shadowBlur = px * 0.42; put(halo, 0, 0); c.shadowBlur = px * 0.16; put(halo, 0, 0); c.shadowBlur = 0; put(Qt.tint(ink, "#66FFFFFF"), 0, 0) }
        else if (look === "outline") { c.strokeStyle = "" + ink; c.lineWidth = Math.max(1, px * 0.035); c.lineJoin = "round"; run(function (ch) { c.strokeText(ch, 0, 0) }) }
        else if (look === "stamped") { put(Qt.rgba(1, 1, 1, 0.30), e, e * 1.2); put(Qt.rgba(ink.r * 0.12, ink.g * 0.12, ink.b * 0.12, 0.9), 0, 0) }
        else put(ink, 0, 0)
    }
}
