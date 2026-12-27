// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "FaceFx.js" as FX

// S3: a glow that follows an element's own outline. dir: in (default: from the edge inwards, inside the
// element) | out (from the edge out into whatever is behind) | both | centre (from the middle out, inside).
// Place it over the element (faceW x faceH at 0, 0); it reaches out by mg on every side for the outward glow.
// faceShape / pathFn: as EdgeShade (Gauge.bgShape / Gauge.regionPath); no pathFn = the element's box.
Canvas {
    id: gf
    property string faceShape: "box"
    property var pathFn: null
    property var geomFn: null                   // S3k: the face's box when it is not a standard one (the bars)
    property color colour: "#FFFFFF"
    property real strength: 0.3
    property string dir: "in"
    property real faceW: 0
    property real faceH: 0
    readonly property real mg: Math.max(4, Math.min(faceW, faceH) * 0.16)
    x: -mg; y: -mg
    width: faceW + 2 * mg; height: faceH + 2 * mg
    property var redrawKey: null                // anything else that changes the outline (e.g. the gauge's Flip)
    readonly property string key: JSON.stringify([redrawKey, faceShape, "" + colour, strength, dir, faceW, faceH, pathFn !== null])
    onKeyChanged: requestPaint()
    Component.onCompleted: requestPaint()
    onPaint: {
        var c = getContext("2d"); c.reset()
        var w = faceW, h = faceH
        if (w < 4 || h < 4) return
        var f = geomFn ? geomFn(w, h) : FX.geom(faceShape, w, h), pf = pathFn
        c.save(); c.translate(mg, mg)
        FX.glow(c, { dir: dir, col: colour, a: strength, g: f, M: mg,
                     rgba: function (r, g, b, a) { return Qt.rgba(r, g, b, a) },
                     path: function (cx) { if (pf) pf(cx, w, h); else { cx.beginPath(); cx.rect(f.x, f.y, f.w, f.h) } } })
        c.restore()
    }
}
