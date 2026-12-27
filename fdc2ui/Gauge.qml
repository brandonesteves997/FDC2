// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Made.js" as Made
import "FaceFx.js" as FX
import "GaugeLayers.js" as GL
import "GaugeStyles.js" as GS
import "Fonts.js" as Fonts
import "PathShape.js" as PS
import "Speeds.js" as Speeds

// Gauge widget. cfg.type picks the quantity, cfg.style the look:
//   dial | bar | digital | text | arc | segments | vbar | spark | minimal
// A theme folder may supply SVG graphics for the dial style (see THEME_SPEC.txt):
//   dials/<type>.svg or dials/default.svg      replaces the built-in tick scale
//   needles/<type>.svg or needles/default.svg  replaces the built-in needle + hub
WidgetBase {
    id: g
    // every colour the gauge draws with, in one string: each canvas below redraws when any of them changes
    readonly property string gaugeColourKey: [fam, numsFree, "" + patDefault, "" + patColor, "" + artNumColour, "" + artFrom, "" + artTo, "" + markColor, "" + segRed, "" + patColor2, "" + patSun, "" + glowColor, "" + texInk, "" + glassInk, "" + peakInk, "" + bezelInk, "" + mainColor, "" + needleColor, "" + tickColor, "" + hubColor, "" + labelColor, "" + valueColor, "" + shLow, "" + shMidC, "" + shHighC, "" + shFlashC, "" + accent, "" + needle, "" + dialText, "" + textColor, "" + dimText, "" + dimColor, "" + redZone, "" + warningZone, "" + scaleMarks, "" + infill, "" + needleHub, "" + gaugeLabels, "" + warnColor, fitKey].join("|")

    readonly property var specs: ({
        "rpm":      { label: "RPM",      unit: "rpm", min: 0,  max: 7200, red: 6500, low: -1,   dec: 0, stale: "none" },
        "speed":    { label: "SPEED",    unit: "mph", min: 0,  max: 160,  red: -1,   low: -1,   dec: 0, stale: "none" },
        "coolant":  { label: "COOLANT",  unit: "°C",  min: 40, max: 130,  red: 115,  low: -1,   dec: 0, stale: "can" },
        "oil":      { label: "OIL",      unit: "°C",  min: 40, max: 150,  red: 135,  low: -1,   dec: 0, stale: "can" },
        "fuel":     { label: "FUEL",     unit: "%",   min: 0,  max: 100,  red: -1,   low: 15,   dec: 0, stale: "ibus" },
        "volt":     { label: "BATTERY",  unit: "V",   min: 9,  max: 16,   red: -1,   low: 11.5, dec: 1, stale: "ibus" },
        "throttle": { label: "THROTTLE", unit: "%",   min: 0,  max: 100,  red: -1,   low: -1,   dec: 0, stale: "none" },
        // S3: boost from an add-on sensor, relative to outside air (below 0 = vacuum). bar, or psi (1 bar = 14.5038 psi)
        "boost":    { label: "BOOST",    unit: "bar", min: -1, max: 2,    red: -1,   low: -1,   dec: 1, stale: "boost" },
        "boostpsi": { label: "BOOST",    unit: "psi", min: -15, max: 30,  red: -1,   low: -1,   dec: 0, stale: "boost" },
        // OBD-II readings (any car with an OBD adapter)
        "iat":      { label: "INTAKE",   unit: "°C",  min: -20, max: 80,  red: 60,   low: -1,   dec: 0, stale: "can" },
        "maf":      { label: "AIRFLOW",  unit: "g/s", min: 0,  max: 250,  red: -1,   low: -1,   dec: 1, stale: "can" },
        "baro":     { label: "PRESSURE", unit: "kPa", min: 70, max: 110,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "load":     { label: "LOAD",     unit: "%",   min: 0,  max: 100,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "timing":   { label: "TIMING",   unit: "°",   min: -10, max: 50,  red: -1,   low: -1,   dec: 1, stale: "can" },
        "runtime":  { label: "RUN TIME", unit: "min", min: 0,  max: 240,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "stft":     { label: "SHORT TRIM", unit: "%", min: -25, max: 25,  red: -1,   low: -1,   dec: 1, stale: "can" },
        "ltft":     { label: "LONG TRIM", unit: "%",  min: -25, max: 25,  red: -1,   low: -1,   dec: 1, stale: "can" },
        "o2":       { label: "O2",       unit: "V",   min: 0,  max: 1.1,  red: -1,   low: -1,   dec: 2, stale: "can" },
        "fuelp":    { label: "FUEL PRESS", unit: "kPa", min: 0, max: 700, red: -1,   low: -1,   dec: 0, stale: "can" },
        // S3n: the European-standard (EOBD) extras
        "fuelrate": { label: "FUEL RATE", unit: "l/h", min: 0, max: 40,   red: -1,   low: -1,   dec: 1, stale: "can" },
        "lambdacmd":{ label: "LAMBDA TGT", unit: "λ", min: 0.6, max: 1.4, red: -1,   low: -1,   dec: 2, stale: "can" },
        "lambda":   { label: "LAMBDA",   unit: "λ",   min: 0.6, max: 1.4, red: -1,   low: -1,   dec: 2, stale: "can" },
        "pedal":    { label: "PEDAL",    unit: "%",   min: 0,  max: 100,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "torque":   { label: "TORQUE",   unit: "%",   min: 0,  max: 100,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "milkm":    { label: "LIGHT ON", unit: "km",  min: 0,  max: 1000, red: -1,   low: -1,   dec: 0, stale: "can" },
        "cat":      { label: "CATALYST", unit: "°C",  min: 0,  max: 1000, red: 900,  low: -1,   dec: 0, stale: "can" },
        "egt":      { label: "EXHAUST",  unit: "°C",  min: 0,  max: 1000, red: 850,  low: -1,   dec: 0, stale: "can" },
        "dpfp":     { label: "DPF",      unit: "kPa", min: 0,  max: 50,   red: 30,   low: -1,   dec: 1, stale: "can" },
        "dpft":     { label: "DPF TEMP", unit: "°C",  min: 0,  max: 800,  red: 700,  low: -1,   dec: 0, stale: "can" },
        "rail":     { label: "RAIL",     unit: "bar", min: 0,  max: 2000, red: -1,   low: -1,   dec: 0, stale: "can" },
        "egr":      { label: "EGR",      unit: "%",   min: 0,  max: 100,  red: -1,   low: -1,   dec: 0, stale: "can" },
        "boostcmd": { label: "BOOST TGT", unit: "bar", min: -1, max: 2.5, red: -1,   low: -1,   dec: 2, stale: "can" }
    })
    // S3m: the car data source (CAN bus or OBD-II) cannot give this reading: greyed out, showing dashes
    readonly property bool noData: !testing && Vehicle.avail[cfg.type] === false
    // this gauge's own limits (cfg.lim: min, max, red, low, high, divs, mark, markCol) sit over the car's normal ones
    readonly property var lim: cfg.lim || ({})
    // the printed scale moved about on its own (Move and size > Part sizes): its numbers in / out, sideways, up and down, bigger or
    // smaller, and its marks in / out. All fractions of the gauge
    readonly property real numSz: Math.max(0.3, Math.min(3, num(cl.art_numsz, 1)))
    readonly property real numOutBy: artNumDist * 0.18
    readonly property real numDx: num(cl.num_dx, 0)
    readonly property real numDy: num(cl.num_dy, 0)
    readonly property real markOutBy: Math.max(-1, Math.min(1, num(cl.mark_r, 0))) * 0.12
    readonly property string limKey: JSON.stringify(lim) + (numSz !== 1 || numOutBy !== 0 || numDx !== 0 || numDy !== 0 || markOutBy !== 0 ? [numSz, numOutBy, numDx, numDy, markOutBy].join() : "")
    readonly property bool psi: cfg.type === "boost" && lim.unit === "psi"
    // S3e: the chosen car's gauge ranges (File > Car) replace these built-in ones where it gives them
    readonly property var carRange: {
        var R = (typeof Vehicles !== "undefined" && Vehicles) ? Vehicles.ranges : null
        if (!R || psi) return null
        var k = cfg.type === "speed" ? (Config.speedUnit === "kmh" ? "speed_kmh" : "speed_mph") : cfg.type
        return R[k] || null
    }
    readonly property var specBase: {
        var b = specs[psi ? "boostpsi" : cfg.type] || specs["speed"], c = carRange
        if (!c) return b
        function n(v, d) { return v !== undefined && v !== null && v !== "" ? Number(v) : d }
        return { label: b.label, unit: b.unit, dec: b.dec, stale: b.stale,
                 min: n(c.min, b.min), max: n(c.max, b.max), red: n(c.danger, b.red), low: n(c.low, b.low) }
    }
    // lim.even: a rev counter that ends on a whole thousand and is numbered 1, 2, 3... (7200 split in seven read 1, 2.1, 3.1).
    // New rev counters have it; ones made before keep their scale
    readonly property bool evenRpm: lim.even === true && cfg.type === "rpm" && lim.max === undefined
    function wholeRpm(top, red) { var w = Math.round(top / 1000) * 1000; return w < red + 250 ? w + 1000 : w }
    function lv(k, d) { return (lim[k] !== undefined && lim[k] !== null) ? lim[k] : d }
    readonly property var spec: ({
        label: specBase.label, unit: specBase.unit, dec: specBase.dec, stale: specBase.stale,
        min: lv("min", specBase.min),
        max: lv("max", (cfg.type === "speed" && Config.speedUnit === "kmh" && !carRange) ? 260 : evenRpm ? wholeRpm(specBase.max, lv("red", specBase.red)) : specBase.max),
        red: lv("red", specBase.red),
        low: lv("low", specBase.low),
        shift: lv("shift", -1)
    })
    // Invert: the scale runs the other way (0 on the right, the dial sweeps anticlockwise, a vertical bar fills from the top).
    // The whole drawn shape is mirrored; every readout and number counter-mirrors itself so text stays readable.
    readonly property bool inv: lim.inv === true && ["dial", "bar", "arc", "segments", "vbar", "minimal", "shift"].indexOf(cfg.style || "digital") >= 0
    // S3s: inv2 flips the other way (up/down on a lying gauge, left/right on an upright bar)
    readonly property bool inv2: lim.inv2 === true && ["dial", "bar", "arc", "segments", "vbar", "minimal", "shift"].indexOf(cfg.style || "digital") >= 0
    readonly property real mirrorX: (inv && !barUp) !== (inv2 && barUp) ? -1 : 1
    readonly property real mirrorY: (inv && barUp) !== (inv2 && !barUp) ? -1 : 1
    function needleRot(f) { var r = dA0 + dSpan * f; if (mirrorX < 0) r = -r; if (mirrorY < 0) r = 180 - r; return r }
    // ---- S3k: one Bar. Flat, rising ramp, LED blocks, hairline and slanted bar, each lying down or turned upright
    // (cluster.barup). Older themes' "Upright bar" (style vbar) and "Segments" (style segments) are this bar too.
    readonly property bool isBar: ["bar", "vbar", "segments"].indexOf(cfg.style || "digital") >= 0
    readonly property bool barUp: (cfg.style || "") === "vbar" || (isBar && (cfg.cluster || {}).barup === true)
    readonly property string barShape: (cfg.style || "") === "segments" ? "blocks"
                                      : (["flat", "ramp", "blocks", "line", "slant", "hex", "tube", "chev", "therm", "tacho", "pointer", "centre", "dots", "fins", "pills", "fade", "rail"].indexOf((cfg.cluster || {}).barv || "flat") >= 0 ? ((cfg.cluster || {}).barv || "flat") : "flat")
    // the bar's own box (its track), in the gauge's space: lying down along the bottom, upright down the middle
    function barBox(w, h) {
        var s = { hex: "slant", chev: "slant", tube: "flat", therm: "slant", tacho: "ramp", pointer: "ramp", centre: "flat", dots: "flat", fins: "slant", pills: "flat", fade: "slant", rail: "flat" }[barShape] || barShape
        if (!barUp) {
            var k = s === "flat" ? 0.3 : (s === "slant" ? 0.36 : (s === "ramp" ? 0.52 : (s === "line" ? 0.34 : Math.min(0.9, 0.5 * Math.min(1.8, segW)))))
            var th = Math.min(h * k, w * k)          // S3u: in a tall box the bar keeps a bar's thickness (it became a round blob)
            return { x: 0, y: h - th, w: w, h: th, up: false }
        }
        var top = h * 0.21, len = h * 0.59
        var t = s === "flat" ? Math.min(w * 0.4, h * 0.14) : (s === "line" ? Math.min(w * 0.4, h * 0.22)
                : (s === "blocks" ? Math.min(w * 0.5, h * 0.2 * Math.min(1.8, segW)) : Math.min(w * 0.5, h * 0.3)))
        return { x: (w - t) / 2, y: top, w: t, h: len, up: true }
    }
    // a point of the bar: u along it (0 = empty end, 1 = full end), v across it (0 = its base edge, 1 = its far edge)
    function barPt(B, u, v) { return B.up ? [B.x + v * B.w, B.y + B.h - u * B.h] : [B.x + u * B.w, B.y + B.h - v * B.h] }
    // the bar's outline between u = a and u = b. kind: "track" (the bar itself), "region" (what the face effects fill)
    function barPath(c, w, h, a, b, kind) {
        var B = barBox(w, h), s = barShape, L = B.up ? B.h : B.w, T = B.up ? B.w : B.h, p, i
        function poly(P) { p = barPt(B, P[0][0], P[0][1]); c.moveTo(p[0], p[1])
                           for (i = 1; i < P.length; ++i) { p = barPt(B, P[i][0], P[i][1]); c.lineTo(p[0], p[1]) }
                           c.closePath() }
        function rr(u0, u1, v0, v1, r) {
            var p0 = barPt(B, u0, v0), p1 = barPt(B, u1, v1)
            var x = Math.min(p0[0], p1[0]), y = Math.min(p0[1], p1[1]), rw = Math.abs(p1[0] - p0[0]), rh = Math.abs(p1[1] - p0[1])
            r = Math.max(0, Math.min(r, rw / 2, rh / 2))
            c.moveTo(x + r, y); c.lineTo(x + rw - r, y); c.arcTo(x + rw, y, x + rw, y + r, r)
            c.lineTo(x + rw, y + rh - r); c.arcTo(x + rw, y + rh, x + rw - r, y + rh, r)
            c.lineTo(x + r, y + rh); c.arcTo(x, y + rh, x, y + rh - r, r)
            c.lineTo(x, y + r); c.arcTo(x, y, x + r, y, r); c.closePath()
        }
        if (s === "slant") {
            var su = Math.min(0.45, T * 0.8 / Math.max(1, L))
            poly([[su * 0 + (1 - su) * a, 0], [(1 - su) * b, 0], [su + (1 - su) * b, 1], [su + (1 - su) * a, 1]]); return
        }
        if (s === "hex") {                       // a point at each end
            var hu = Math.min(0.3, T * 0.55 / Math.max(1, L)), up = [], dn = []
            var hv = function (u) { return u < hu ? 0.5 * u / hu : (u > 1 - hu ? 0.5 * (1 - u) / hu : 0.5) }
            ;[a, hu, 1 - hu, b].forEach(function (u, k) { if (k === 0 || k === 3 || (u > a && u < b)) { up.push([u, 0.5 + hv(u)]); dn.unshift([u, 0.5 - hv(u)]) } })
            poly(dn.reverse().concat(up.reverse())); return
        }
        if (s === "tacho") { poly([[a, 0], [b, 0], [b, 0.3 + 0.7 * Math.pow(b, 1.6)], [a, 0.3 + 0.7 * Math.pow(a, 1.6)]]); return }
        if (s === "pointer") { rr(a, b, 0.08, 0.5, 2); return }
        if (s === "centre") { rr(a, b, 0, 1, Math.min(3, T * 0.12)); return }
        if (s === "therm") {                     // a bulb at the empty end, a slim tube with a round far end
            var bu = Math.min(0.4, T / Math.max(1, L)), a1 = bu * 0.6 + (1 - bu * 0.6) * a, b1 = bu * 0.6 + (1 - bu * 0.6) * b
            var full = kind === "region" || b >= 0.999, eu = full ? Math.min(b1 - a1, T * 0.21 / L) : 0, Q = [], th = Math.asin(0.42), k
            if (a <= 0) for (k = 0; k <= 24; ++k) { var ba = th + (2 * Math.PI - 2 * th) * k / 24; Q.push([bu / 2 + Math.cos(ba) * bu / 2, 0.5 + Math.sin(ba) * 0.5]) }
            else { Q.push([a1, 0.71]); Q.push([a1, 0.29]) }
            for (k = 0; k <= (full ? 10 : 1); ++k) { var ea = -Math.PI / 2 + Math.PI * k / (full ? 10 : 1); Q.push([Math.max(bu * 0.96, b1 - eu + (full ? Math.cos(ea) * eu : 0)), 0.5 + Math.sin(ea) * 0.21]) }
            poly(Q)
            return
        }
        if (s === "ramp") { poly([[a, 0], [b, 0], [b, 0.12 + 0.88 * b], [a, 0.12 + 0.88 * a]]); return }
        if (s === "line") {
            if (kind === "region") { rr(a, b, 0, 1, T * 0.15); return }
            rr(a, b, 0.46, 0.54, 0); return
        }
        if (s === "blocks") { rr(a, b, 0, 1, Math.min(2, T * 0.1)); return }
        rr(a, b, 0, 1, T / 2)
    }
    // face pattern: its own colour (role "pattern"); the default is a light touch of the track colour
    readonly property color patDefault: Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)
    readonly property color patColor: pc("pattern", patDefault)
    // the face pattern always stays inside the face's own outline: outside it is the card's job (Card behind / card layers).
    // Older themes that chose "outside the rim" or "whole item" now show it inside too.
    readonly property string pBgFit: "inside"
    // how strong the pattern is, 0..1 (cluster.bg_amt; not set = full strength)
    readonly property real pBgAmt: cl.bg_amt !== undefined && cl.bg_amt !== null && cl.bg_amt !== "" ? Math.max(0, Math.min(1, Number(cl.bg_amt))) : 1
    // ---- S3k: artwork parts. Each part of an artwork (face, lit arc or lit part, needle) can come from another
    // artwork of the same kind or be switched off ("off"); the scale numbers are drawn (cluster.art_nums "off" hides them).
    function artPart(k, d) { var v = cl[k]; return v === undefined || v === null || v === "" ? d : "" + v }
    readonly property var artNumCols: ({ retro: "#8FF0DF", jdm: "#F4F4F4", cockpit: "#F2F2F4", curved: "#ECECF0", future: "#B4ECFA",
                                          race: "#E8F4EE", headunit: "#F5E6CC", classic: "#1E1E1E" })
    readonly property string artFaceNow: artShape !== "" ? artPart("art_face", pArt.split("_")[1] || "") : artPart("art_face", pArt)
    readonly property bool artNumsOn: (cl.art_nums || "") !== "off" && (artShape === "" || ["wing", "arcbar", "vbar"].indexOf(artShape) >= 0 || cl.art_nums === "on")
    readonly property color artNumColour: pc("artNums", artShape !== "" ? "#F4F6FA" : (artNumCols[artFaceNow] || "#EEEEEE"))
    readonly property real artNumSize: Math.max(0.4, Math.min(2.5, num(cl.art_numsz, 1)))
    readonly property real artNumDist: Math.max(-1, Math.min(1, num(cl.art_numr, 0)))
    // the number at mark i of n on the scale (thousands for rpm-sized scales: 0 1 2 ... 8)
    function scaleLabel(i, n) { var v = spec.min + (maxV - spec.min) * i / n
                                return maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v * 10) / 10 }
    // S3k: text drawn on a canvas inside the gauge stays readable when the gauge is flipped
    // the numbers of the scale. Over a drawing made of a material they are kept back and drawn plain on top (GaugeNums.qml), so the
    // material does not break them up; cluster.nums_tied lets them take it too. o: { font, col, al, rot, edge, ew, sh }
    readonly property string numPiece: shapeLoader.sourceComponent === dialC ? "scale" : drawPiece === "strip" ? "strip" : ""
    readonly property bool numsFree: cl.nums_tied !== true && numPiece !== "" && Config.shaderMask && (((cl.mo || ({}))[numPiece] || ({})).mat || "") !== ""
    property var numList: []
    property var numTmp: []
    property string numKey: ""
    onNumsFreeChanged: if (!numsFree) { numList = []; numKey = "" }
    function numBegin() { numTmp = [] }
    function numDraw(c, x, y, t, o) {
        c.translate(x, y); c.scale(g.mirrorX, g.mirrorY); if (o.rot) c.rotate(o.rot)
        c.font = o.font; c.textAlign = o.al || "center"; c.textBaseline = "middle"
        if (o.ew) { c.lineWidth = o.ew; c.lineJoin = "round"; c.strokeStyle = o.edge; c.strokeText(t, 0, 0) }
        if (o.sh) { c.fillStyle = "rgba(0,0,0,0.55)"; c.fillText(t, o.sh, o.sh * 1.5) }
        c.fillStyle = o.col; c.fillText(t, 0, 0)
    }
    function numText(c, cv, x, y, t, o) {
        if (!numsFree) { c.save(); numDraw(c, x, y, t, o); c.restore(); return }
        var p = numPiece === "scale" ? Qt.point(x, y) : cv.mapToItem(shapeLoader, x, y)
        numTmp.push({ x: p.x, y: p.y, t: t, o: o })
    }
    function numEnd() { if (!numsFree) return; var k = JSON.stringify(numTmp); if (k !== numKey) { numKey = k; numList = numTmp } }
    function readableText(c, t, x, y) { c.save(); c.translate(x, y); c.scale(g.mirrorX, g.mirrorY); c.fillText(t, 0, 0); c.restore() }
    // S3k: the face's box for the effects (glass, glow, shading); the bars use their own box
    // S3u: in the flipped gauge's own place, as regionPath draws the outline (the glass, glows and shading used the
    // unflipped box, so on a flipped bar they sat where the bar used to be)
    function faceGeom(w, h) {
        var f = faceGeomPlain(w, h), o = {}
        for (var k in f) o[k] = f[k]
        if (mirrorX < 0) { o.x = w - f.x - f.w; o.cx = w - f.cx }
        if (mirrorY < 0) { o.y = h - f.y - f.h; o.cy = h - f.cy }
        return o
    }
    function faceGeomPlain(w, h) {
        if (bgShape === "bar") { var B = barBox(w, h); return { round: false, cx: B.x + B.w / 2, cy: B.y + B.h / 2, r: 0, x: B.x, y: B.y, w: B.w, h: B.h } }
        if (bgShape === "graph") return { round: false, cx: w / 2, cy: h * 0.69, r: 0, x: 0, y: h * 0.38, w: w, h: h * 0.62 }
        return FX.geom(bgShape, w, h)
    }
    // which outline the face pattern follows: a round dial / open arc / twin arcs / wing use a circle, the angled path uses its line
    readonly property string bgShape: {
        if (style === "arc") return "arc"                   // S3: the arc gauge is its band, not a box
        // S3g: the bars are their own shape too, so effects (sheen, pattern, glow ...) form to the bar, not a box
        if (isBar && artShape === "vbar" && dialSrc === "") return "vbarart"      // S3u: a bar in the ladder artwork
        if (isBar) return "bar"                             // S3k: every bar shape, lying down or upright, is its own outline
        if (style === "spark") return "graph"
        if (style === "digital" && pDig === "boxed") return "digbox"
        if (style !== "dial") return "box"
        if (pArt.indexOf("step_") === 0) return "step"      // S3v: the angled path's own artwork follows the path too
        if (pArt !== "" && dialSrc === "" && artShape !== "")
            return artShape === "step" ? "step" : (artShape === "wing" ? "wing" : (["prog", "arcbar", "dots"].indexOf(artShape) >= 0 ? "semi"
                 : (artShape === "hex" ? "hex" : (artShape === "vbar" ? "vbarart" : "box"))))
        if (pArt !== "" && pDial === "round" && dialSrc === "") return "circle"
        if (pDial === "wing") return "wing"
        if (pDial === "arc") return "arc"
        if (pDial === "twin") return "twin"
        if (pDial === "step") return "step"
        if (pDial === "path") return "path"
        return "circle"
    }
    // the face outline every face effect is cut to (pattern, scan lines, glass, sweep, glow, edge shading).
    // It follows Flip, like the gauge drawing itself: built in a mirrored space, then the space is put back
    // (the path keeps its mirrored points; a canvas's path is not part of save/restore).
    // S3v: eff names the effect (bg, texture, glass, vignette, shimmer, glow); each has its own fit (Studio: Style tab >
    // the effect > Follows): band = only the strip the gauge draws along, shape = the area the gauge outlines (an arc closed
    // across its open end, the twin arcs' barrel, a round dial's circle, the angled path's pocket), box = the whole item
    function fitOf(eff) { var v = eff ? cl["fit_" + eff] : ""; return v === "band" || v === "box" ? v : "shape" }
    readonly property string fitKey: ["bg", "texture", "glass", "vignette", "shimmer", "glow"].map(function (e) { return g.fitOf(e) }).join(",")
    function regionPath(c, w, h, outside, eff) {
        c.save()
        if (g.mirrorX < 0) { c.translate(w, 0); c.scale(-1, 1) }
        if (g.mirrorY < 0) { c.translate(0, h); c.scale(1, -1) }
        regionPathPlain(c, w, h, outside, fitOf(eff))
        c.restore()
    }
    // the curved designs' geometry, as each is drawn: centre, the open arc(s) (canvas angles, clockwise), the band's
    // outer radius and inner radius at each end (the wing tapers). null for the others.
    function arcGeom(w, h) {
        var s = g.bgShape, D = Math.PI / 180
        if (g.pArt !== "" && g.dialSrc === "" && ["wing", "prog", "arcbar", "dots"].indexOf(g.artShape) >= 0) {
            // the artwork pictures (800 x 500, drawn centred and fitted), measured from art/*_face_gen.png
            var sc = Math.min(w / 800, h / 500), ox = (w - 800 * sc) / 2, oy = (h - 500 * sc) / 2
            var A = ({ wing: [400, 485, 202, 338, 360, 300, 262], prog: [400, 440, 180, 360, 340, 300, 300],
                       arcbar: [400, 450, 180, 360, 342, 248, 248], dots: [400, 440, 180, 360, 340, 320, 320] })[g.artShape]
            var mirA = g.artShape === "wing" && g.rpmMir
            return { cx: ox + A[0] * sc, cy: oy + A[1] * sc, segs: [[A[2] * D, A[3] * D]], ro: A[4] * sc,
                     ri0: (mirA ? A[6] : A[5]) * sc, ri1: (mirA ? A[5] : A[6]) * sc }
        }
        var m = Math.min(w, h)
        if (s === "arc") {
            var lw = m * 0.085 * g.segW * 1.15, r = m * 0.5 - m * 0.085 * g.segW / 2 - m * 0.03
            return { cx: w / 2, cy: h / 2, segs: [[135 * D, 405 * D]], ro: r + lw / 2, ri0: r - lw / 2, ri1: r - lw / 2 }
        }
        if (s === "twin") {
            var rt = Math.min(w * 0.44, h * 0.46), lt = rt * 0.16 * 1.15
            return { cx: w / 2, cy: h / 2, segs: [[135 * D, 225 * D], [315 * D, 405 * D]], ro: rt + lt / 2, ri0: rt - lt / 2, ri1: rt - lt / 2 }
        }
        if (s === "wing") {
            var R = Math.min(w * 0.42, h * 0.78), mir = g.rpmMir
            return { cx: w / 2, cy: h * 0.97, segs: [[Math.PI * 1.12, Math.PI * 1.88]], ro: R * 1.01,
                     ri0: R - R * (0.05 + 0.16 * (mir ? 1 : 0)) - R * 0.01, ri1: R - R * (0.05 + 0.16 * (mir ? 0 : 1)) - R * 0.01 }
        }
        if (s === "circle") { var rc = m * 0.47; return { cx: w / 2, cy: h / 2, segs: [], ro: rc, ri0: rc * 0.78, ri1: rc * 0.78, full: true } }
        return null
    }
    // one outline from point lists: fill contours (+1) and holes (-1), put the right way round for the canvas's
    // non-zero rule; outside = the item's box with the outline cut out
    function polyPath(c, w, h, contours, outside) {
        function area(p) { var a = 0; for (var i = 0; i < p.length; ++i) { var q = p[(i + 1) % p.length]; a += p[i][0] * q[1] - q[0] * p[i][1] } return a }
        if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath() }
        for (var k = 0; k < contours.length; ++k) {
            var p = contours[k].pts.slice(), want = contours[k].sign * (outside ? -1 : 1)
            if (p.length < 3) continue
            if ((area(p) > 0 ? 1 : -1) !== want) p.reverse()
            c.moveTo(p[0][0], p[0][1])
            for (var i = 1; i < p.length; ++i) c.lineTo(p[i][0], p[i][1])
            c.closePath()
        }
    }
    function arcPts(A, a0, a1, rFn, n) {
        var out = []
        for (var i = 0; i <= n; ++i) { var t = i / n, a = a0 + (a1 - a0) * t, r = rFn(t); out.push([A.cx + Math.cos(a) * r, A.cy + Math.sin(a) * r]) }
        return out
    }
    function curvedRegion(c, w, h, outside, fit, A) {
        var n = 48, cs = [], k
        if (A.full) {                                          // a round dial: its circle, or the ring at its rim
            cs.push({ pts: arcPts(A, 0, Math.PI * 2, function () { return A.ro }, 72), sign: 1 })
            if (fit === "band") cs.push({ pts: arcPts(A, 0, Math.PI * 2, function () { return A.ri0 }, 72), sign: -1 })
            polyPath(c, w, h, cs, outside); return
        }
        if (fit === "band") {
            for (k = 0; k < A.segs.length; ++k) {
                var sg = A.segs[k]
                var outer = arcPts(A, sg[0], sg[1], function () { return A.ro }, n)
                var inner = arcPts(A, sg[0], sg[1], function (t) { return A.ri0 + (A.ri1 - A.ri0) * t }, n).reverse()
                cs.push({ pts: outer.concat(inner), sign: 1 })
            }
        } else {                                                // the shape the arc(s) outline, closed by straight lines
            var pts = []
            for (k = 0; k < A.segs.length; ++k) pts = pts.concat(arcPts(A, A.segs[k][0], A.segs[k][1], function () { return A.ro }, n))
            cs.push({ pts: pts, sign: 1 })
        }
        polyPath(c, w, h, cs, outside)
    }
    function regionPathPlain(c, w, h, outside, fit) {
        var s = g.bgShape, cx = w / 2, cy = h / 2, r = 0, TP = Math.PI * 2
        c.beginPath()
        var mg0 = Math.min(w, h) * 0.03
        if (fit === "box") {                                   // S3v: the whole item
            polyPath(c, w, h, [{ pts: [[mg0, mg0], [w - mg0, mg0], [w - mg0, h - mg0], [mg0, h - mg0]], sign: 1 }], outside); return
        }
        if (s === "path") {                                    // a drawn shape: its strip, or the area it goes round
            if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath() }
            [g.gp].concat(g.gp.pair && fit === "band" ? [PS.mirrored(g.gp, g.gp.pair)] : []).forEach(function (q) {
                if (fit === "band") {
                    var G = PS.build(q, w, h), lwP = Math.max(2, Math.min(w, h) * 0.075 * g.num(g.cl.gp_w, 1)), sg = PS.outside(G), gr = g.cl.gp_side === "out" ? 1 : g.cl.gp_side === "in" ? -1 : 0, n = 48, i, p
                    var ha = lwP * (0.5 + 0.5 * gr * sg), hb = lwP * (0.5 - 0.5 * gr * sg)
                    for (i = 0; i <= n; ++i) { p = G.at(i / n); var a = ha * G.w(i / n); if (i === 0) c.moveTo(p[0] + p[3] * a, p[1] - p[2] * a); else c.lineTo(p[0] + p[3] * a, p[1] - p[2] * a) }
                    for (i = n; i >= 0; --i) { p = G.at(i / n); var b = hb * G.w(i / n); c.lineTo(p[0] - p[3] * b, p[1] + p[2] * b) }
                    c.closePath()
                } else if (q.pair) {                           // the pair and everything between them
                    var P1 = PS.build(q, w, h), P2 = PS.build(PS.mirrored(q, q.pair), w, h), j
                    for (j = 0; j < P1.xs.length; ++j) { if (j === 0) c.moveTo(P1.xs[0], P1.ys[0]); else c.lineTo(P1.xs[j], P1.ys[j]) }
                    for (j = P2.xs.length - 1; j >= 0; --j) c.lineTo(P2.xs[j], P2.ys[j])
                    c.closePath()
                } else { PS.trace(c, q, w, h); c.closePath() }
            })
            return
        }
        var A = arcGeom(w, h)
        if (A) { curvedRegion(c, w, h, outside, fit, A); return }
        function rrect(x, y, rw, rh, rr) {                   // S3g: a rounded rectangle
            rr = Math.max(0, Math.min(rr, rw / 2, rh / 2))
            c.moveTo(x + rr, y); c.lineTo(x + rw - rr, y); c.arcTo(x + rw, y, x + rw, y + rr, rr)
            c.lineTo(x + rw, y + rh - rr); c.arcTo(x + rw, y + rh, x + rw - rr, y + rh, rr)
            c.lineTo(x + rr, y + rh); c.arcTo(x, y + rh, x, y + rh - rr, rr)
            c.lineTo(x, y + rr); c.arcTo(x, y, x + rr, y, rr); c.closePath()
        }
        if (s === "bar") {                                   // S3k: the bar's own shape (as barAllC draws its track)
            if (outside) { c.moveTo(0, 0); c.lineTo(0, h); c.lineTo(w, h); c.lineTo(w, 0); c.closePath() }
            g.barPath(c, w, h, 0, 1, "region"); return
        }
        if (s === "graph") { rrect(0, h * 0.38, w, h * 0.62, Math.min(w, h) * 0.03); return }        // the graph's own area
        if (s === "digbox") { var dm = h * 0.04; rrect(dm, dm, w - 2 * dm, h - 2 * dm, Math.min(w - 2 * dm, h - 2 * dm) * 0.08); return }
        if (s === "step" && fit === "band") {                // S3v: only the angled path's own line
            var blw = Math.max(3, h * 0.07), bp0 = blw * 0.7, bTop = blw * 2.3 + h * 0.05, hw = blw * 0.62
            var L = [[bp0, h - bp0], [w * 0.34, bTop], [w, bTop]], left = [], right = []
            for (var bi = 0; bi < L.length; ++bi) {
                var pa = L[Math.max(0, bi - 1)], pb = L[Math.min(L.length - 1, bi + 1)]
                var dx = pb[0] - pa[0], dy = pb[1] - pa[1], dl = Math.max(1e-6, Math.hypot(dx, dy)), nx = -dy / dl * hw, ny = dx / dl * hw
                left.push([L[bi][0] + nx, L[bi][1] + ny]); right.push([L[bi][0] - nx, L[bi][1] - ny])
            }
            polyPath(c, w, h, [{ pts: left.concat(right.reverse()), sign: 1 }], outside); return
        }
        if (s === "step") {
            if (!outside) {                                   // inside: only the pocket under the path, stopping at the bar's own ends
                // S3g: the same path as stepC draws (right into the corners)
                var slw = Math.max(3, h * 0.07), sp0 = slw * 0.7, sTop = slw * 2.3 + h * 0.05, yb = h, xr = w
                c.moveTo(sp0, h - sp0); c.lineTo(w * 0.34, sTop); c.lineTo(xr, sTop); c.lineTo(xr, yb); c.lineTo(sp0, yb)
                c.closePath(); return
            }
            var op0 = Math.max(3, h * 0.07) * 0.7, oTop = Math.max(3, h * 0.07) * 2.3 + h * 0.05
            var C = [[0, h - op0], [op0, h - op0], [w * 0.34, oTop], [w - op0, oTop], [w, oTop]], i
            c.moveTo(C[0][0], C[0][1])
            for (i = 1; i < C.length; ++i) c.lineTo(C[i][0], C[i][1])
            c.lineTo(w, 0); c.lineTo(0, 0)
            c.closePath(); return
        }
        if (s === "arc") {                                     // S3: only the arc's own band
            if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath(); FX.arcBand(c, w, h, true) }
            else FX.arcBand(c, w, h, false)
            return
        }
        if (s === "hex" || s === "vbarart") {                  // the hexagon and vertical-bar artwork: their own outline,
            // measured from the artwork pictures (art/hex_*_face_*.png, art/vbar_*_face_*.png) as fractions of the picture,
            // which is drawn centred and fitted like artShapeC does
            var sh = g.artShapes[s === "hex" ? "hex" : "vbar"], sc = Math.min(w / sh.iw, h / sh.ih)
            var iw = sh.iw * sc, ih = sh.ih * sc, ox = (w - iw) / 2, oy = (h - ih) / 2
            var P = s === "hex" ? [[0.236, 0.09], [0.762, 0.09], [0.942, 0.5], [0.762, 0.908], [0.236, 0.908], [0.056, 0.5]]
                                : [[0.362, 0.065], [0.734, 0.065], [0.734, 0.928], [0.362, 0.928]]
            if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath()
                           c.moveTo(ox + P[0][0] * iw, oy + P[0][1] * ih)
                           for (var pi = P.length - 1; pi > 0; --pi) c.lineTo(ox + P[pi][0] * iw, oy + P[pi][1] * ih) }
            else { c.moveTo(ox + P[0][0] * iw, oy + P[0][1] * ih)
                   for (var pj = 1; pj < P.length; ++pj) c.lineTo(ox + P[pj][0] * iw, oy + P[pj][1] * ih) }
            c.closePath(); return
        }
        if (s === "semi") {                                    // S3: half-round artwork (progressive arc, arc bar, dots)
            var sf = FX.geom("semi", w, h)
            if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath()
                           c.moveTo(sf.cx - sf.r, sf.cy); c.lineTo(sf.cx + sf.r, sf.cy); c.arc(sf.cx, sf.cy, sf.r, 0, Math.PI, true) }
            else { c.moveTo(sf.cx - sf.r, sf.cy); c.arc(sf.cx, sf.cy, sf.r, Math.PI, 2 * Math.PI, false) }
            c.closePath(); return
        }
        if (s === "circle") r = Math.min(w, h) * 0.47
        else if (s === "arc") r = Math.min(w, h) * 0.45
        else if (s === "twin") r = Math.min(w * 0.44, h * 0.46)
        else if (s === "wing") { r = Math.min(w * 0.42, h * 0.78); cy = h * 0.97 }
        if (r > 0) {
            if (outside) { c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath(); c.moveTo(cx + r, cy) }
            c.arc(cx, cy, r, 0, TP, outside); c.closePath(); return
        }
        var mg = Math.min(w, h) * 0.03
        if (outside) {
            c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h); c.lineTo(0, h); c.closePath()
            c.moveTo(mg, mg); c.lineTo(mg, h - mg); c.lineTo(w - mg, h - mg); c.lineTo(w - mg, mg); c.closePath()
        } else c.rect(mg, mg, w - 2 * mg, h - 2 * mg)
    }
    function paintBg(c, w, h, st) {
        var pc0 = g.patColor, col = Qt.rgba(pc0.r, pc0.g, pc0.b, pc0.a * g.pBgAmt)      // the strength slider on top of the colour's own see-through
        c.save()
        regionPath(c, w, h, false, "bg"); c.clip()
        if (g.pBg === "picture") {                   // S3g: a picture from the patterns folder, repeated across the face
            var cv = c.canvas
            if (g.patSrc !== "" && cv) {
                // asked for, then drawn at once when it is already in memory (no "loaded" signal comes then); else it is
                // painted again once it has loaded. A picture that cannot be read: nothing
                if (!cv.isImageError(g.patSrc) && !cv.isImageLoaded(g.patSrc)) cv.loadImage(g.patSrc)
                if (cv.isImageLoaded(g.patSrc)) {
                    // S3g: size, place and turn the picture around the face's centre; repeated, or shown once
                    var ps = g.pv("pattern", "s", 1), px = g.pv("pattern", "x", 0) * w, py = g.pv("pattern", "y", 0) * h
                    c.globalAlpha = g.pBgAmt
                    c.translate(w / 2 + px, h / 2 + py); c.rotate(g.pv("pattern", "r", 0) * Math.PI / 180); c.scale(ps, ps)
                    if (true) {                      // S3g: the picture once, keeping its own shape, covering the face at 100 %
                        var pw = Math.max(1, patProbe.implicitWidth), ph = Math.max(1, patProbe.implicitHeight)
                        var cover = Math.max(w / pw, h / ph)
                        c.drawImage(g.patSrc, -pw * cover / 2, -ph * cover / 2, pw * cover, ph * cover)
                    } else {
                        // the tiles are sized to the face, not to the picture's own pixels, so the canvas and the small
                        // preview show the same number of them; one tile sits on the centre
                        var iw = Math.max(1, patProbe.implicitWidth), ih = Math.max(1, patProbe.implicitHeight)
                        var fit = Math.min(w, h) * 0.34 / Math.max(iw, ih)
                        c.scale(fit, fit); c.translate(-iw / 2, -ih / 2)
                        try { var pat = c.createPattern(g.patSrc, "repeat")
                              if (pat) { var R = Math.sqrt(w * w + h * h) / ps / fit + Math.max(iw, ih); c.fillStyle = pat; c.fillRect(-R, -R, R * 2, R * 2) } } catch (e) {}
                    }
                }
            }
        } else {
            // S3g: Pattern size zooms the whole pattern in or out around the face's centre (lines and cells keep their
            // shape and the middle stays put): drawn on a bigger or smaller sheet, centred, then scaled to fit
            var k = g.bgScale, W = w, H = h, st2 = st
            if (g.pBg === "persp" || g.pBg === "sunset") st2 = st * k     // these keep their horizon and centre: only the grid spacing changes
            else {                                       // repeating patterns: zoom around the centre, a line / cell on the centre
                W = Math.ceil(w / k / 2 / st) * st * 2; H = Math.ceil(h / k / 2 / st) * st * 2
                c.translate(w / 2, h / 2); c.scale(k, k); c.translate(-W / 2, -H / 2)
            }
            FX.pattern(c, g.pBg, W, H, col, st2, function (r, gg, b, a) { return Qt.rgba(r, gg, b, a) },   // the SEE-THRU slider is the colour's own alpha
                       { horizon: g.horizon, col2: g.patColor2, sun: g.patSun })
        }
        c.restore()
    }
    // Angled path artwork: a colour run along the path (start colour -> end colour), each end recolourable in "This item's colours"
    // S3h: dial artwork: the artwork folder's picture (ArtFiles, edited or replaced by the owner) before the built-in one
    function artUrl(name) { return (typeof ArtFiles !== "undefined" && ArtFiles[name]) ? ArtFiles[name] : Qt.resolvedUrl("art/" + name + ".png") }
    readonly property bool stepArt: pArt.indexOf("step_") === 0
    readonly property var stepPresets: ({
        step_bmw:  ["#2F7BFF", "#FF2A2A"], step_ice:  ["#D6F6FF", "#3AA4FF"],
        step_fire: ["#FFC000", "#FF2400"], step_neon: ["#00F0FF", "#B04DFF"] })
    readonly property color artFrom: pc("artFrom", stepArt && stepPresets[pArt] ? stepPresets[pArt][0] : needle)
    readonly property color artTo: pc("artTo", stepArt && stepPresets[pArt] ? stepPresets[pArt][1] : redZone)
    // ---- S3e: angled path bar ----
    // how the bar is built (its Artwork): solid, slits, slanted slits, blocks, dots, tapered
    readonly property string pStepBar: cl.stepbar || "solid"
    // how the lit part is coloured: "" = one colour (the theme's, or an old colour-run artwork), "shift" = colour shift
    readonly property string pStepFill: cl.stepfill || ""
    readonly property string pShiftMode: cl.cshiftmode || "whole"        // whole: the bar takes the colour for the value now; along: painted along its length
    // up to 5 colour points [{ v, c }] in the gauge's own unit (rpm, mph ...), sorted by value
    readonly property var cShift: {
        var a = cl.cshift && cl.cshift.length ? cl.cshift.slice() : []
        a = a.filter(function (p) { return p && p.c !== undefined && p.v !== undefined })
        a.sort(function (x, y) { return Number(x.v) - Number(y.v) })
        return a
    }
    function shiftColourAt(v) {                       // blends smoothly from one colour point to the next
        function col(x) { return Qt.lighter("" + x, 1.0) }   // a colour from its #RRGGBB text
        var a = cShift
        if (a.length === 0) return mainColor
        if (v <= Number(a[0].v)) return col(a[0].c)
        for (var i = 1; i < a.length; ++i) {
            var v0 = Number(a[i - 1].v), v1 = Number(a[i].v)
            if (v <= v1) {
                var t = v1 > v0 ? (v - v0) / (v1 - v0) : 1, c0 = col(a[i - 1].c), c1 = col(a[i].c)
                return Qt.rgba(c0.r + (c1.r - c0.r) * t, c0.g + (c1.g - c0.g) * t, c0.b + (c1.b - c0.b) * t, c0.a + (c1.a - c0.a) * t)
            }
        }
        return col(a[a.length - 1].c)
    }
    readonly property real highV: lv("high", -1)
    readonly property real markV: lv("mark", -1)
    readonly property color markColor: lim.markCol ? lim.markCol : "#33c8ff"
    readonly property real markFrac: markV < 0 ? -1 : Math.max(0, Math.min(1, (markV - spec.min) / (maxV - spec.min)))
    function nLab(d) { return lv("divs", 0) > 0 ? Math.round(lv("divs", d)) : evenRpm && spec.min === 0 && d > 2 ? Math.round(maxV / 1000) : d }
    readonly property string style: cfg.style || "digital"
    // S3g: pictures for this one gauge (Style tab > Pictures) come first: item_<id>, item_<id>_ring, item_<id>_pattern
    readonly property string artKey: { var k = ("" + (cfg.artId || cfg.id || "")).toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "").slice(0, 40)
                                       return "item_" + (k === "" ? "theme" : k) }
    readonly property string dialSrc: Theme.dials[artKey] || Theme.dials[cfg.type] || Theme.dials["default"] || ""
    readonly property string needleSrc: Theme.needles[artKey] || Theme.needles[cfg.type] || Theme.needles["default"] || ""
    readonly property string ringSrc: Theme.dials[artKey + "_ring"] || ""
    readonly property string patSrc: cfg.patUrl || Theme.dials[artKey + "_pattern"] || ""      // patUrl: a Studio thumbnail of a picture not in the theme yet
    property int patReady: 0
    Image { id: patProbe; visible: false; source: g.patSrc; asynchronous: false; onStatusChanged: g.patReady++ }      // S3g: the pattern picture's own size
    // S3g: how each picture sits: size (s, 1 = fitted), across / down (x, y, share of the face), turn (r, degrees);
    // the ring can go under the needle; the pattern picture can be repeated or shown once
    readonly property var pics: cl.pics || ({})
    function pv(kind, k, d) { var o = pics[kind] || {}; return num(o[k], d) }
    readonly property bool ringUnder: (pics.ring || {}).under === true
    readonly property bool patOnce: (pics.pattern || {}).once === true
    readonly property string picKey: JSON.stringify(pics)
    // S3g: dial layout (plain round dial): numbers inside or outside the ticks; where the drawn needle starts and ends
    readonly property bool numOut: (cl.numpos || "") === "outside"
    readonly property bool numsIn: (pScale === "numbers" || pScale === "wedge" || madeScale) && !numOut && dialSrc === ""
    readonly property real dialTextW: numsIn ? 0.3 : ((pScale === "numbers" || pScale === "wedge" || madeScale) && dialSrc === "" ? 0.4 : 0.5)
    // S3g: segmented ring / bar: how many segments (0 = one continuous band on the ring), the gap between them,
    // the band's thickness, and the colour of the segments in the red zone
    readonly property int segN: Math.max(0, Math.min(120, Math.round(num(cl.seg_n, 0))))
    readonly property real segGap: Math.max(0, Math.min(0.8, num(cl.seg_gap, 0.25)))
    readonly property real segW: Math.max(0.3, Math.min(3, num(cl.seg_w, 1)))
    readonly property color segRed: ("" + (cl.seg_red || "")).charAt(0) === "#" ? cl.seg_red : redZone
    readonly property real needleIn: cl.needle_in !== undefined && cl.needle_in !== "" ? Math.max(0, Math.min(0.45, Number(cl.needle_in))) : 0
    readonly property real needleOut: cl.needle_out !== undefined && cl.needle_out !== "" ? Math.max(0.05, Math.min(0.5, Number(cl.needle_out))) : 0.36
    readonly property bool useKmh: cfg.type === "speed" && Config.speedUnit === "kmh"
    readonly property string unitText: useKmh ? "km/h" : spec.unit
    readonly property string labUnit: unitText.toLowerCase() === ("" + spec.label).toLowerCase() ? "" : unitText      // behind the name: "RPM", not "RPM rpm"
    readonly property real maxV: Math.max(spec.min + 1, spec.max)

    // Stale data is shown as "--" (never a believable-looking old value)
    // S3: the Studio's item preview can show a test value instead of the car's (cfg.testv, preview only)
    readonly property bool testing: cfg.testv !== undefined && cfg.testv !== null && cfg.testv !== ""
    readonly property bool stale: testing ? false : noData ? true
                                  : (spec.stale === "can" ? Vehicle.canStale
                                  : (spec.stale === "ibus" ? Vehicle.ibusStale
                                  : (spec.stale === "boost" ? (!Vehicle.boostFitted || Vehicle.canStale)
                                  : typeof Studio === "undefined" && Vehicle.canStale)))        // revs, speed, throttle: dashes in the car too (the Studio shows them at rest)
    // a Read speed slower than its standard (Data tab): the reading is taken that often. Over OBD the car is simply asked
    // less; here it means less to draw
    readonly property string readSlow: { var o = cl.read || "", s = Speeds.standard(cfg, Vehicle, []); return Speeds.SPEEDS.indexOf(o) > Speeds.SPEEDS.indexOf(s) && Vehicle.source !== "obd" ? o : "" }
    property real held: 0
    Behavior on held { NumberAnimation { duration: 200 } }
    Timer { interval: g.readSlow === "slow" ? 2000 : 333; repeat: true; triggeredOnStart: true; running: g.readSlow !== "" && g.visible; onTriggered: g.held = g.liveValue }
    readonly property real value: testing ? Number(cfg.testv) : readSlow !== "" ? held : liveValue
    readonly property real liveValue: readingOf(cfg.type)
    function readingOf(t) {
        switch (t) {
        case "rpm": return Vehicle.rpm
        case "speed": return Vehicle.speedMph * (Config.speedUnit === "kmh" ? 1.609344 : 1)
        case "coolant": return Vehicle.coolant
        case "oil": return Vehicle.oil
        case "fuel": return Vehicle.fuel
        case "volt": return Vehicle.volt
        case "throttle": return Vehicle.throttle
        case "boost": return Vehicle.boost * (psi ? 14.5038 : 1)
        case "iat": return Vehicle.iat
        case "maf": return Vehicle.maf
        case "baro": return Vehicle.baro
        case "load": return Vehicle.load
        case "timing": return Vehicle.timing
        case "runtime": return Vehicle.runtime
        case "stft": return Vehicle.stft
        case "ltft": return Vehicle.ltft
        case "o2": return Vehicle.o2
        case "fuelp": return Vehicle.fuelp
        }
        var o = Vehicle.obd[t]                     // S3n: the European-standard OBD readings, by name
        return o !== undefined ? o : 0
    }
    // a reading as a share of its scale on this car (0..1), for a colour sweep that follows another reading
    function shareOf(t) {
        var b = specs[t] || specs["speed"], R = (typeof Vehicles !== "undefined" && Vehicles) ? Vehicles.ranges : null
        var c = R ? R[t === "speed" ? (Config.speedUnit === "kmh" ? "speed_kmh" : "speed_mph") : t] : null
        function n(v, d) { return v !== undefined && v !== null && v !== "" ? Number(v) : d }
        var lo = n(c ? c.min : undefined, b.min), hi = n(c ? c.max : undefined, b.max)
        return Vehicle.avail[t] === false ? 0 : Math.max(0, Math.min(1, (readingOf(t) - lo) / Math.max(0.001, hi - lo)))
    }
    readonly property real frac: stale ? 0 : Math.max(0, Math.min(1, (value - spec.min) / (maxV - spec.min)))
    // ---- cluster designer parts (theme block "cluster"; missing = the built-in look)
    readonly property var cl: cfg.cluster || ({})      // this widget's own gauge design (set in its Edit page); empty = built-in look
    readonly property bool overMade: cfg.bare === false && !!cfg.fx && (cfg.fx.mat || "") !== "" && Config.shaderMask      // its card is made of a material: that is the face
    readonly property bool madeScale: pScale === "fine" || pScale === "baton"
    readonly property string fam: Fonts.of(g.parent) || Qt.application.font.family      // the item's own lettering
    readonly property bool solidNeedle: ["sword", "leaf", "open", "tail"].indexOf(pNeedle) >= 0
    readonly property string pNeedle: cl.needle || "line"
    readonly property string pScale: cl.scale || "ticks"
    readonly property string pGlow: cl.glow || "off"
    readonly property string pStartup: cl.startup || "off"
    readonly property string pEase: "smooth"     // gauge movement follows the car data; no bounce / floaty styles
    readonly property string pBg: cl.bg || "plain"
    // S3g: perspective grid / sunset: the sky and the sun are colours of their own (the item's Colours tab)
    readonly property color patColor2: pc("patSky", Theme.secondary !== undefined ? Theme.secondary : Theme.accent)
    readonly property color patSun: pc("patSun", Qt.rgba(1, 0.78, 0.3, 1))
    function num(v, d) { var n = Number(v); return v !== undefined && v !== null && v !== "" && isFinite(n) ? n : d }   // S3g: never NaN
    readonly property real bgScale: Math.max(0.3, Math.min(3, num(cl.bg_scale, 1)))
    readonly property real horizon: Math.max(0.05, Math.min(0.95, num(cl.horizon, 0.55)))
    // S3g: repaint keys made of values. The item's settings object is rebuilt on every edit anywhere on the screen,
    // so repainting "when the settings change" redrew every gauge on every drag step; these only change when the
    // drawing really would.
    readonly property string patKey: [pBg, bgScale, horizon, "" + patColor2, "" + patSun, pBgAmt, patReady].join("|")
    readonly property string segKey: [segN, segGap, segW, "" + segRed].join("|")
    readonly property string stepKey: JSON.stringify([pStepBar, pStepFill, pShiftMode, cShift])
    readonly property string pBgLayer: cl.bglayer || "std"      // std | top (over everything) | under (behind the dial)
    readonly property string pTexture: cl.texture || "none"
    readonly property string pBezel: cl.bezel || "none"
    readonly property string pDial: cl.dialv || "round"
    readonly property var gp: PS.has(cl.gp) ? cl.gp : PS.starts[0].gp            // a shape of your own (Gauge type: Drawn shape)
    readonly property string pBar: cl.barv || "flat"
    readonly property string pBarMarks: cl.barmarks || "none"
    readonly property string pBarTrack: cl.bartrack || "filled"
    readonly property string pDig: cl.digv || "plain"
    readonly property string pText: cl.textv || "plain"
    // how each gauge type is drawn: its own style drop-down in the Studio's Style tab
    readonly property string pDialForm: ["half", "quarter", "ring", "marker", "ringblocks", "ringfins", "ringfade", "ringdots"].indexOf(cl.dialf || "") >= 0 ? cl.dialf : "full"
    readonly property bool dialRing: pDialForm.indexOf("ring") === 0
    readonly property string pWing: GS.has(cl.wingv) ? cl.wingv : "solid"
    readonly property string pArcv: GS.has(cl.arcv) ? cl.arcv : "solid"
    readonly property string pTwin: GS.has(cl.twinv) || cl.twinv === "oppose" ? cl.twinv : "solid"
    readonly property string pGraph: cl.graphv || "line"
    readonly property string pMin: cl.minv || "under"
    readonly property string pShForm: cl.sh_form || "line"
    readonly property string styleKey: [pDialForm, pWing, pArcv, pTwin, pGraph, pMin, pPeak, pPeak === "on" ? Math.round(peakF * 200) : 0].join("|")
    readonly property color markEdge: Theme.bg
    // the needle's sweep in degrees from straight up: where it starts and how far it goes
    readonly property real dA0: pDialForm === "half" ? -90 : (pDialForm === "quarter" ? -45 : -135)
    readonly property real dSpan: pDialForm === "half" ? 180 : (pDialForm === "quarter" ? 90 : 270)
    readonly property int dTicks: pDialForm === "half" ? 19 : (pDialForm === "quarter" ? 10 : 28)
    // the made scales pick steps that come out round (40, 70, 100, 130), unless the Data tab says how many
    readonly property int roundSteps: { var sp = maxV - spec.min, best = 0
        ;[8, 7, 6, 5, 4, 3, 10, 9].forEach(function (n) { if (best > 0) return; var st = sp / n, m = st / Math.pow(10, Math.floor(Math.log(st) / Math.LN10 + 1e-9)); if ([1, 2, 2.5, 3, 5].some(function (x) { return Math.abs(m - x) < 1e-6 }) && Math.abs(st - Math.round(st * 10) / 10) < 1e-6) best = n })
        return best > 0 ? best : 6 }
    readonly property int dNums: madeScale && lv("divs", 0) <= 0 ? (evenRpm && spec.min === 0 ? nLab(6) : roundSteps) : nLab(pDialForm === "half" ? 4 : (pDialForm === "quarter" ? 2 : 6))
    readonly property bool rpmMir: cfg.type === "rpm" && cl.wingdir !== "ltr"       // wings made before 25 December 2026 run the rpm right to left
    readonly property bool glowOn: pGlow !== "off"
    // S3k: the glow has its own colour (item colour "glow", the needle / bar colour as standard); warnings still take it over
    readonly property color glowColor: finish(swHas("glow") ? sweepNow : pc("glow", needle))
    // ---- S3t: colour sweep (Colours tab): start / middle / end colours, each fully on at its own point on the scale,
    // blending smoothly between. "whole": the part takes the colour for the reading now; "along": the fill is painted
    // along the scale (the needle, number and glow always take the colour for the reading now).
    readonly property bool swOn: cl.csw === true
    readonly property string swMode: cl.cswmode === "along" ? "along" : "whole"
    // the colour points: [{ u: place on the scale (0..1), c: colour }], in order. A point can be tied to the red line instead
    // ([how far below it, colour, "r"]), so it moves with the car. Three points (cswc, cswp) is how it was saved before.
    readonly property real redFrac: spec.red >= 0 && spec.red > spec.min ? Math.min(1, (spec.red - spec.min) / (maxV - spec.min)) : 1
    readonly property var swPts: {
        var a = []
        if (cl.cswst && cl.cswst.length >= 2) {
            for (var i = 0; i < cl.cswst.length; ++i) { var q = cl.cswst[i]; a.push({ u: Math.max(0, Math.min(1, q[2] === "r" ? redFrac - Number(q[0]) : Number(q[0]))), c: "" + q[1] }) }
        } else {
            var c = cl.cswc && cl.cswc.length === 3 ? cl.cswc : ["#3CD070", "#FFC400", "#FF3B30"], p = cl.cswp && cl.cswp.length === 3 ? cl.cswp.map(Number) : [0, 0.5, 1]
            p[1] = Math.max(p[0], Math.min(p[2], p[1]))
            for (var j = 0; j < 3; ++j) a.push({ u: p[j], c: "" + c[j] })
        }
        a.sort(function (x, y) { return x.u - y.u })
        return a
    }
    // the reading the colours follow: this gauge's own, or another one (cswsrc)
    readonly property string swSrc: cl.cswsrc && cl.cswsrc !== cfg.type && specs[cl.cswsrc] ? cl.cswsrc : ""
    property real swOther: swSrc !== "" && swOn && !testing ? shareOf(swSrc) : 0
    Behavior on swOther { NumberAnimation { duration: 400 } }
    readonly property var swParts: cl.cswparts && cl.cswparts.length !== undefined ? cl.cswparts : ["fill", "needle", "num", "glow"]
    readonly property string swKey: swOn ? JSON.stringify([swMode, swPts, swSrc, swParts]) : ""
    function swHas(part) { return swOn && swParts.indexOf(part) >= 0 }
    readonly property bool swAlong: swHas("fill") && swMode === "along" && swSrc === ""
    function mixC(a, b, t) { a = Qt.lighter("" + a, 1.0); b = Qt.lighter("" + b, 1.0)
                             return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t) }
    function sweepAt(f) {
        var a = swPts, n = a.length
        if (f <= a[0].u) return Qt.lighter(a[0].c, 1.0)
        for (var i = 1; i < n; ++i) if (f <= a[i].u) return mixC(a[i - 1].c, a[i].c, a[i].u > a[i - 1].u ? (f - a[i - 1].u) / (a[i].u - a[i - 1].u) : 1)
        return Qt.lighter(a[n - 1].c, 1.0)
    }
    readonly property color sweepNow: swOn ? sweepAt(Math.round((swSrc !== "" && !testing ? swOther : dfrac) * 64) / 64) : "transparent"
    // the card behind takes the colour too (WidgetHost): "" = its own
    readonly property string cardLineInk: swHas("line") ? "" + finish(sweepNow) : ""
    readonly property string cardFillInk: swHas("card") ? "" + finish(sweepNow) : ""
    dimColor: swHas("track") ? Qt.rgba(sweepNow.r, sweepNow.g, sweepNow.b, 0.3) : pc("track", Theme.track)

    // ---- near the limit (Style tab > Near the red line): what happens as the reading comes up to the red line. rlLevel goes
    // from 0, where it starts, to 1 at the limit, and stays there for a while after (rl_hold)
    readonly property bool rlOn: cl.rl_edge === true || cl.rl_tint === true || cl.rl_zone === true || cl.rl_pop === true || cl.rl_chime === true || cl.rl_trail === true
    readonly property real rlTop: redFrac - Math.max(0, Math.min(0.5, num(cl.rl_early, 0)))              // where it is full on
    readonly property real rlFrom: Math.max(0, rlTop - Math.max(0.01, Math.min(0.6, num(cl.rl_build, 0.15))))
    readonly property real rlRaw: !rlOn || (stale && !demoing && !boosting) ? 0 : Math.round(Math.max(0, Math.min(1, (dfrac - rlFrom) / Math.max(0.001, rlTop - rlFrom))) * 20) / 20
    property bool rlHeld: false
    readonly property real rlLevel: rlHeld ? 1 : rlRaw
    readonly property bool rlFull: rlRaw >= 1
    onRlFullChanged: {
        if (rlFull) { rlStay.stop(); rlHeld = num(cl.rl_hold, 0) > 0
                      if (cl.rl_chime === true && !testing && !boosting && !demoing && !rlQuiet.running && visible && cfg.id !== "ink_probe") { Audio.chime(cl.rl_tone || "limit"); rlQuiet.restart() } }
        else if (rlHeld) rlStay.restart()
    }
    Timer { id: rlStay; interval: Math.max(50, g.num(g.cl.rl_hold, 0) * 1000); onTriggered: g.rlHeld = false }
    Timer { id: rlQuiet; interval: 1500 }          // hunting round the limit does not make it chatter
    readonly property color redBase: pc("redZone", Theme.redZone)
    redZone: cl.rl_zone === true ? (rlLevel < 0.5 ? Qt.darker(redBase, 1.9 - 1.8 * rlLevel) : Qt.lighter(redBase, 1 + (rlLevel - 0.5) * 0.4)) : redBase
    readonly property real popK: cl.rl_pop === true ? 1 + rlLevel * Math.max(0.05, Math.min(0.8, num(cl.rl_popsz, 0.25))) : 1
    // the glow round the screen's edge and the tint lie over the whole screen (limitLayer); in the Studio's preview, over the gauge
    readonly property bool rlScreen: cl.rl_edge === true || cl.rl_tint === true
    property Item rlHome: null
    function rlFind() {
        if (cfg.id === "inspector_preview") { rlHome = g; return }
        for (var p = g.parent; p; p = p.parent) if (p.limitLayer) { rlHome = p.limitLayer; return }
        rlHome = null
    }
    onRlScreenChanged: if (rlScreen) rlFind()
    onParentChanged: if (rlScreen) rlFind()
    Loader {
        active: g.rlScreen && g.rlHome !== null
        parent: g.rlHome || g; anchors.fill: parent
        visible: g.visible && g.rlLevel > 0
        sourceComponent: LimitGlow { level: g.rlLevel; edge: g.cl.rl_edge === true; tint: g.cl.rl_tint === true; pulse: g.cl.rl_pulse === true && g.rlLevel >= 1
                                     col: g.pc("rlGlow", g.redBase); reach: Math.max(0.03, Math.min(0.4, g.num(g.cl.rl_wide, 0.12))) }
    }
    // the fill's colour at a point on the scale, painted along it (with the warnings on top)
    function fillAt(f) { return finish(sweepAt(f)) }
    // ---- S3t: fading into a warning: from "start fading at" (lim redFade / highFade / lowFade) the colour blends
    // step by step into the warning colour, fully on at the warning itself
    function fadeT(k, warnV, above) {
        var st = lv(k + "Fade", -1)
        if (st < 0 || warnV < 0 || stale) return 0
        var t = above ? (st < warnV ? (value - st) / (warnV - st) : 0) : (st > warnV ? (st - value) / (st - warnV) : 0)
        return Math.round(Math.max(0, Math.min(1, t)) * 20) / 20
    }
    readonly property real fadeRed: fadeT("red", spec.red, true)
    readonly property real fadeHigh: fadeT("high", highV, true)
    readonly property real fadeLow: fadeT("low", spec.low, false)
    // a part's colour with the warnings on top: the warning colour in a warning, faded towards it on the way in
    function finish(base) {
        if (danger) return redZone
        if (caution) return vivid(warningZone)
        var col = base
        if (fadeLow > 0) col = mixC(col, vivid(warningZone), fadeLow)
        if (fadeHigh > 0) col = mixC(col, vivid(warningZone), fadeHigh)
        if (fadeRed > 0) col = mixC(col, redZone, fadeRed)
        return col
    }
    // painting the fill along an arc in short pieces, each its own colour (S3t)
    function strokeArcAlong(c, cx, cy, r, a0, span, f, lw, ccw) {
        var n = Math.max(1, Math.ceil(f * 60)), cap = c.lineCap
        c.lineCap = "butt"; c.lineWidth = lw
        for (var i = 0; i < n; ++i) {
            var u0 = f * i / n, u1 = f * (i + 1) / n, e = i < n - 1 ? 0.01 : 0
            c.strokeStyle = "" + fillAt((u0 + u1) / 2)
            c.beginPath()
            if (ccw) c.arc(cx, cy, r, a0 - span * u0, a0 - span * u1 - e, true)
            else c.arc(cx, cy, r, a0 + span * u0, a0 + span * u1 + e)
            c.stroke()
        }
        if (cap === "round") {
            [0, f].forEach(function (u) {
                var a = ccw ? a0 - span * u : a0 + span * u
                c.fillStyle = "" + fillAt(u); c.beginPath(); c.arc(cx + Math.cos(a) * r, cy + Math.sin(a) * r, lw / 2, 0, Math.PI * 2); c.fill()
            })
        }
        c.lineCap = cap
    }
    // text editing (menu: Text page): show/hide value and label, size, and nudge up/down/left/right. Same for every shape.
    readonly property var tx: cfg.txt || ({})
    // only: this gauge is one piece of itself (Split into separate items): "body" | "value" | "label"
    readonly property string only: cl.only || ""
    readonly property bool tVal: tx.val !== false && (only === "" || only === "value")
    readonly property bool tLab: tx.lab !== false && (only === "" || only === "label")
    readonly property bool figCanvas: ["bar", "vbar", "segments", "dial", "text", "arc", "spark", "minimal", "shift"].indexOf(style) < 0 && ["seven", "tiles", "roll"].indexOf(pDig) >= 0   // figures drawn with the shape
    readonly property real bodyS: only === "label" || (only === "value" && !figCanvas) ? 0 : tx.bs > 0 ? tx.bs : 1       // the shape's own size
    readonly property bool hasBody: figCanvas ? false : style === "text" ? ["rule", "pill", "bracket", "box", "tag", "stripe"].indexOf(pText) >= 0 : style === "digital" || style === "" ? ["boxed", "ghost", "frame", "stripe"].indexOf(pDig) >= 0 : true
    // its pieces and where they are, as fractions of the gauge, for the Studio
    function partRects() {
        var out = [], v = null, l = null
        function grow(b, r) { return b === null ? r : [Math.min(b[0], r[0]), Math.min(b[1], r[1]), Math.max(b[2], r[2]), Math.max(b[3], r[3])] }
        function walk(o) {
            if (!o) return
            if (o.offX !== undefined && o.isLabel !== undefined) {
                if (!o.visible || ("" + o.text) === "") return
                var pw = Math.max(o.showIcon ? o.height * 0.85 : 0, Math.min(o.width, o.paintedWidth)), ph = Math.min(o.height, Math.max(o.height * 0.5, o.paintedHeight * 0.86))
                var x0 = o.horizontalAlignment === Text.AlignLeft ? 0 : o.horizontalAlignment === Text.AlignRight ? o.width - pw : (o.width - pw) / 2, y0 = (o.height - ph) / 2
                var a = o.mapToItem(g, x0, y0), b = o.mapToItem(g, x0 + pw, y0 + ph)
                var r = [Math.min(a.x, b.x), Math.min(a.y, b.y), Math.max(a.x, b.x), Math.max(a.y, b.y)]
                if (o.isLabel) l = grow(l, r); else v = grow(v, r)
                return
            }
            for (var i = 0; i < o.children.length; ++i) if (o.children[i].visible) walk(o.children[i])
        }
        walk(textLoader.item)
        function fr(r) { return [r[0] / width, r[1] / height, (r[2] - r[0]) / width, (r[3] - r[1]) / height] }
        if (figCanvas && tVal) { var k = Math.min(1.1, tScale); v = [width * (0.5 - 0.42 * k) + valDx, height * (0.34 - 0.3 * k) + valDy, width * (0.5 + 0.42 * k) + valDx, height * (0.34 + 0.3 * k) + valDy] }
        if (hasBody && bodyS > 0) {
            var sq = style === "dial" && ["round", "arc", "twin"].indexOf(pDial) >= 0 && width > height, bw = sq ? height * Math.min(1, height > 0 ? width / height : 1) : width
            var w2 = bw * bodyS / 2, h2 = height * bodyS / 2
            out.push({ key: "body", label: "Gauge", r: [(width / 2 - w2 + bodyX) / width, (height / 2 - h2 + bodyY) / height, 2 * w2 / width, 2 * h2 / height] })
        }
        if (v) out.push({ key: "value", label: "Number", r: fr(v) })
        if (l) out.push({ key: "label", label: style === "text" && tVal ? "Text" : "Label", r: fr(l) })
        return out
    }
    readonly property bool labelIcon: tx.lab === "icon" && iconNm !== ""          // label shown as a small drawn icon instead of its word
    readonly property string iconNm: ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost"].indexOf(cfg.type) >= 0 ? cfg.type : ""
    readonly property string labelOut: labelIcon ? "\u2003" : spec.label
    readonly property real tScale: tx.size > 0 ? tx.size : 1
    readonly property real tDx: tx.dx || 0
    readonly property real labScale: tx.lsize > 0 ? tx.lsize : 1       // the label's own size, separate from the value's
    readonly property real labDx: (tx.ldx || 0) * width       // the label (word or icon) has its own position, separate from the value
    readonly property real labDy: (tx.ldy || 0) * height
    readonly property real valDx: tDx * width
    readonly property real valDy: (tx.dy || 0) * height
    readonly property real bodyX: (tx.bx || 0) * width       // the shape (bar / dial) can be slid on its own; the value and label text stay where they are
    readonly property real bodyY: (tx.by || 0) * height
    readonly property real zText: 20       // S3k: the text has its own layer now (GaugeLayers.js); inside the drawing it is always on top
    readonly property real tDy: tx.dy || 0
    // depth: flat | soft | rich. Layers on top of every shape: lit face, chrome bezel, needle shadow + highlight,
    // glass sheen, gloss on bar fills. No theme setting = soft.
    // the picture artworks left with December 2026 (the Studio's artworks are ordinary settings now). A theme that still
    // names a drawn one, or one whose pictures are on this device, shows it; any other is a plain gauge.
    readonly property string pArt: { var a = cl.art || ""; return a.indexOf("vec") === 0 || a.indexOf("step_") === 0
                                     || (typeof ArtFiles !== "undefined" && ArtFiles[a + "_face_gen"]) ? a : "" }        // rendered artwork pack for round dials ("" = drawn shapes)
    readonly property string artShape: pArt.indexOf("_") > 0 ? pArt.split("_")[0] : ""   // wing_bmw -> wing
    // S3g: the angled path (drawn by stepC) is in use
    readonly property bool stepShape: style === "dial" && !vecArt && ((pArt !== "" && dialSrc === "" && artShape === "step")
                                      || (pDial === "step" && !(pArt !== "" && dialSrc === "" && artShape !== "") && !(pArt !== "" && pDial === "round" && dialSrc === "")))
    // image-space geometry of the shape artwork (art/<shape>_<palette>_face_* / _lit_*): size, progress mask, text boxes
    readonly property var artShapes: ({
        wing:   { iw: 800, ih: 500, ang: [400, 485, 201.6, 136.8], face: ["speed", "rpm"], lit: ["speed", "rpm"], tx: [0.3, 0.46, 0.4, 0.26], lb: [0.3, 0.74, 0.4, 0.08] },
        prog:   { iw: 800, ih: 500, ang: [400, 440, 180, 180], face: [], lit: [], tx: [0.3, 0.46, 0.4, 0.26], lb: [0.3, 0.74, 0.4, 0.08] },
        arcbar: { iw: 800, ih: 500, ang: [400, 450, 180, 180], face: ["speed", "rpm"], lit: [], tx: [0.3, 0.46, 0.4, 0.26], lb: [0.3, 0.74, 0.4, 0.08] },
        dots:   { iw: 800, ih: 500, ang: [400, 440, 180, 180], face: [], lit: [], tx: [0.3, 0.46, 0.4, 0.26], lb: [0.3, 0.74, 0.4, 0.08] },
        hex:    { iw: 800, ih: 500, lin: "x", face: [], lit: [], tx: [0.3, 0.3, 0.4, 0.34], lb: [0.3, 0.66, 0.4, 0.1] },
        // S3u: the ladder's reading sits beside it on the right (it was drawn over the bottom rung), its label under it
        vbar:   { iw: 300, ih: 500, lin: "y", face: ["speed", "rpm"], lit: [], tx: [0.8, 0.4, 0.2, 0.13], lb: [0.8, 0.54, 0.2, 0.06] }
    })
    readonly property string pDepth: cl.depth || "flat"
    readonly property bool lit3d: pDepth !== "flat"
    readonly property bool rich: pDepth === "rich"
    // the value as drawn: eased (movement part) and driven by the start-up sweep for a moment
    property bool boosting: false
    property real boostV: 0
    property bool demoing: false          // preview playback after a design choice is tapped in the menu
    property real demoV: 0
    readonly property real tgt: boosting ? boostV : (demoing ? demoV : frac)
    property real dfrac: 0
    Binding on dfrac { value: Math.max(0, Math.min(1, g.tgt)) }
    // Every new reading starts the easing again. On a screen too slow to draw in between, it never got past its first step and
    // the needle stood still while the number changed: when it has not moved for a while, it goes straight to the reading.
    property bool jump: false
    property real lateFrom: 0
    property real movedAt: 0
    onDfracChanged: { movedAt = Date.now(); if (Math.abs(Math.max(0, Math.min(1, tgt)) - dfrac) < 0.003) lateFrom = 0 }
    // these four come here gliding already: gliding a second time would draw the whole screen 60 times a second
    readonly property bool direct: Vehicle.easy && !testing && readSlow === "" && ["rpm", "speed", "throttle", "boost"].indexOf(cfg.type) >= 0
    onTgtChanged: {
        if (direct || boosting || pEase === "none") return
        var want = Math.max(0, Math.min(1, tgt)), now = Date.now()
        if (Math.abs(want - dfrac) < 0.003) { lateFrom = 0; return }
        if (lateFrom === 0) { lateFrom = now; return }
        if (now - Math.max(lateFrom, movedAt) > 160) { jump = true; dfrac = want; jump = false; lateFrom = 0 }
    }
    Behavior on dfrac {
        enabled: !g.boosting && !g.direct && !g.jump && g.pEase !== "none"
        NumberAnimation {
            duration: g.pEase === "snappy" ? 90 : (g.pEase === "floaty" ? 650 : (g.pEase === "bounce" ? 520 : 240))
            easing.type: g.pEase === "snappy" ? Easing.OutQuad : (g.pEase === "floaty" ? Easing.InOutSine
                         : (g.pEase === "bounce" ? Easing.OutBack : Easing.OutCubic))
        }
    }
    SequentialAnimation {
        id: bootSweep
        ScriptAction { script: g.boosting = true }
        NumberAnimation { target: g; property: "boostV"; from: 0; to: 1; duration: g.pStartup === "sweep_fast" ? 450 : 900; easing.type: Easing.InOutQuad }
        NumberAnimation { target: g; property: "boostV"; from: 1; to: 0; duration: g.pStartup === "sweep_fast" ? 450 : 900; easing.type: Easing.InOutQuad }
        ScriptAction { script: g.boosting = false }
    }
    function demoStart() { demoing = true; demoV = 0 }
    function demoSet(v) { demoV = v }
    function demoEnd() { demoing = false }
    SequentialAnimation {
        id: demoAnim
        ScriptAction { script: g.demoStart() }
        PauseAnimation { duration: 250 }
        ScriptAction { script: g.demoSet(1) }
        PauseAnimation { duration: 1150 }
        ScriptAction { script: g.demoSet(0.3) }
        PauseAnimation { duration: 850 }
        ScriptAction { script: g.demoSet(0.75) }
        PauseAnimation { duration: 850 }
        ScriptAction { script: g.demoEnd() }
    }
    function playSweep() {
        if (Config.reduceMotion) return
        if (pStartup === "fade") { fadeIn.restart(); return }
        demoAnim.stop(); g.demoing = false
        bootSweep.stop(); g.boosting = false
        bootSweep.start()
    }
    function playDemo() {
        if (Config.reduceMotion) return
        bootSweep.stop(); g.boosting = false
        demoAnim.stop()
        demoAnim.start()
    }
    property bool clReady: false
    // S3g: a Style tab thumbnail of a part that moves (start-up sweep, glow, light sweep, shift lights ...) plays it
    // over and over (cfg.loopdemo). Thumbnails only exist while their section is open, so only those play.
    Timer {
        interval: 4200 + Math.floor(Math.random() * 1200); repeat: true; triggeredOnStart: false     // staggered, not all at once
        running: g.cfg.loopdemo === true && g.visible && !Config.reduceMotion && g.clReady
        onTriggered: {
            if (g.pStartup === "fade") { g.boosting = false; fadeIn.restart() }
            else if (g.pStartup !== "off") g.playSweep()
            else g.playDemo()
        }
    }
    // explicit play token from the menu ("<n>:run" / "<n>:sweep"): plays even when the same choice is tapped again
    readonly property string demoStr: cfg.demo || ""
    onDemoStrChanged: {
        if (!clReady || demoStr === "") return
        if (demoStr.indexOf(":sweep") > 0) { if (pStartup !== "off") playSweep() }
        else playDemo()
    }
    Component.onCompleted: {
        clReady = true
        if (!Config.reduceMotion && g.pStartup === "fade") fadeIn.start()
        else if (!Config.reduceMotion && g.pStartup !== "off") bootSweep.start()      // S3g: every gauge type
    }
    readonly property bool danger: !stale && ((spec.red >= 0 && value > spec.red)
                                              || (cfg.type === "coolant" && Vehicle.overheat))
    readonly property bool cautionLow: !stale && spec.low >= 0 && value < spec.low
    readonly property bool cautionHigh: !stale && highV >= 0 && value > highV
    readonly property bool caution: cautionLow || cautionHigh

    // S3: each warning can have its own effect (cfg.lim fxRed / fxLow / fxHigh): "" steady colour (standard),
    // flash, strobe, pulse, glow, shake. Reduce motion keeps them all steady.
    readonly property string fxNow: Config.reduceMotion ? ""
        : (danger ? (lim.fxRed || "") : (cautionLow ? (lim.fxLow || "") : (cautionHigh ? (lim.fxHigh || "") : "")))
    // S3t: each warning's effect has its own speed and strength (lim fxRedSp / fxRedIn ...), 1 = standard
    readonly property string fxKey: danger ? "fxRed" : (cautionLow ? "fxLow" : (cautionHigh ? "fxHigh" : ""))
    readonly property real fxSp: fxKey !== "" && Number(lim[fxKey + "Sp"]) > 0 ? Number(lim[fxKey + "Sp"]) : 1
    readonly property real fxIn: fxKey !== "" && Number(lim[fxKey + "In"]) > 0 ? Number(lim[fxKey + "In"]) : 1
    function fxD(ms) { return Math.max(15, Math.round(ms / fxSp)) }
    onFxSpChanged: fxRestart()
    onFxInChanged: fxRestart()
    function fxRestart() { [fxFlash, fxStrobe, fxPulse, fxGlowA, fxShake].forEach(function (a) { if (a.running) { a.stop(); g.fxReset(); a.start() } }) }
    property real fxO: 1
    property real fxS: 1
    property real fxX: 0
    property real fxGlow: 0
    opacity: fxO
    scale: fxS
    // S3g: 3D tilt turns the whole gauge, every layer together. When tilted, the gauge is first drawn flat into one
    // picture (layer) and that one picture is tilted: one cheap step, instead of tilting each of a dozen layers
    // (which is very slow, and could crash, when drawing without a graphics card). Not tilted: no layer, no 3D at all.
    transform: g.tiltA !== 0 ? [tiltFit, tiltRot, fxShift] : [fxShift]
    // the layer's picture (with its room for a glow) is squeezed into the gauge's own box: this puts it back to full size
    Scale { id: tiltFit; origin.x: g.width / 2; origin.y: g.height / 2
            xScale: g.width > 0 ? (g.width + 2 * g.tiltPad) / g.width : 1; yScale: g.height > 0 ? (g.height + 2 * g.tiltPad) / g.height : 1 }
    Translate { id: fxShift; x: g.fxX }
    Rotation { id: tiltRot; origin.x: g.width / 2; origin.y: g.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: g.tiltA }
    layer.enabled: g.tiltA !== 0
    layer.smooth: true
    readonly property real tiltPad: Math.max(4, Math.min(width, height) * 0.16) + Math.abs(bodyX) + Math.abs(bodyY)
    layer.sourceRect: Qt.rect(-tiltPad, -tiltPad, width + 2 * tiltPad, height + 2 * tiltPad)   // keeps an outward glow
    function fxReset() { fxO = 1; fxS = 1; fxX = 0; fxGlow = 0 }
    onFxNowChanged: fxReset()
    GlowFx {                                    // warning glow (S3: follows the element's outline, in the chosen direction)
        id: warnGlow
        z: g.lz("glow")
        visible: g.fxGlow > 0.01
        faceW: g.width; faceH: g.height
        faceShape: g.bgShape
        redrawKey: [g.mirrorX, g.mirrorY, g.fitKey]
        pathFn: function (c, w, h) { g.regionPath(c, w, h, false, "glow") }
        geomFn: function (w, h) { return g.faceGeom(w, h) }
        colour: g.danger ? g.redZone : g.warningZone
        strength: 0.55
        dir: g.glowDir
        opacity: g.fxGlow
    }
    GlowFx {                                    // glow part: brighter as the value rises (S3: follows the outline)
        id: glowPart
        z: g.lz("glow")
        // S3g: the angled path draws its glow along the bar itself (in stepC), not around the face
        // S3u: the open arc draws its glow along its own lit part (an inside glow under the ring only lit the empty track)
        readonly property bool ownArc: g.style === "arc" || (g.style === "dial" && g.pDial === "arc" && g.pArt === "" && g.dialSrc === "")
        visible: g.glowOn && !g.stepShape && !ownArc && g.bgShape !== "path"      // S3u: every gauge type (digital, text and minimal showed no glow at all)
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        faceW: g.width; faceH: g.height
        faceShape: g.bgShape
        // S3u: on a bar the glow is a halo round the lit part (it grows with the reading), not the whole track
        readonly property bool plainBar: g.isBar && g.bgShape === "bar"      // not the ladder artwork
        redrawKey: [g.mirrorX, g.mirrorY, plainBar ? Math.round(g.dfrac * 60) : 0, plainBar ? g.barShape + g.barUp : "", g.fitKey]
        pathFn: plainBar ? function (c, w, h) { c.save()                // flipped with the gauge, as regionPath
                                               if (g.mirrorX < 0) { c.translate(w, 0); c.scale(-1, 1) }
                                               if (g.mirrorY < 0) { c.translate(0, h); c.scale(1, -1) }
                                               c.beginPath(); if (g.dfrac > 0.004) g.barPath(c, w, h, 0, g.dfrac, "track")
                                               c.restore() }
                        : function (c, w, h) { g.regionPath(c, w, h, false, "glow") }
        geomFn: function (w, h) { return g.faceGeom(w, h) }
        colour: g.glowColor
        strength: g.pGlow === "strong" ? 0.42 : 0.22
        dir: plainBar ? "out" : g.glowDir
        opacity: 0.45 + 0.55 * Math.round(g.dfrac * 10) / 10        // S3g: steps of 10 %, not every frame
    }
    SequentialAnimation {
        id: fxFlash
        running: g.fxNow === "flash" && g.visible; loops: Animation.Infinite
        NumberAnimation { target: g; property: "fxO"; to: Math.max(0.02, 1 - 0.75 * g.fxIn); duration: g.fxD(260); easing.type: Easing.InOutQuad }
        NumberAnimation { target: g; property: "fxO"; to: 1; duration: g.fxD(260); easing.type: Easing.InOutQuad }
        onRunningChanged: if (!running) g.fxReset()
    }
    SequentialAnimation {
        id: fxStrobe
        running: g.fxNow === "strobe" && g.visible; loops: Animation.Infinite
        PropertyAction { target: g; property: "fxO"; value: Math.max(0, Math.min(0.9, 1 - 0.92 * g.fxIn)) }
        PauseAnimation { duration: g.fxD(55) }
        PropertyAction { target: g; property: "fxO"; value: 1 }
        PauseAnimation { duration: g.fxD(75) }
        onRunningChanged: if (!running) g.fxReset()
    }
    SequentialAnimation {
        id: fxPulse
        running: g.fxNow === "pulse" && g.visible; loops: Animation.Infinite
        NumberAnimation { target: g; property: "fxS"; to: 1 + 0.06 * g.fxIn; duration: g.fxD(380); easing.type: Easing.InOutSine }
        NumberAnimation { target: g; property: "fxS"; to: 1; duration: g.fxD(380); easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) g.fxReset()
    }
    SequentialAnimation {
        id: fxGlowA
        running: g.fxNow === "glow" && g.visible; loops: Animation.Infinite
        NumberAnimation { target: g; property: "fxGlow"; to: Math.min(1, 0.9 * g.fxIn); duration: g.fxD(450); easing.type: Easing.InOutSine }
        NumberAnimation { target: g; property: "fxGlow"; to: Math.min(0.5, 0.15 * g.fxIn); duration: g.fxD(450); easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) g.fxReset()
    }
    SequentialAnimation {
        id: fxShake
        running: g.fxNow === "shake" && g.visible; loops: Animation.Infinite
        NumberAnimation { target: g; property: "fxX"; to: Math.max(1, g.width * 0.012 * g.fxIn); duration: g.fxD(35) }
        NumberAnimation { target: g; property: "fxX"; to: -Math.max(1, g.width * 0.012 * g.fxIn); duration: g.fxD(70) }
        NumberAnimation { target: g; property: "fxX"; to: 0; duration: g.fxD(35) }
        PauseAnimation { duration: g.fxD(120) }
        onRunningChanged: if (!running) g.fxReset()
    }
    readonly property color mainColor: finish(swHas("fill") ? sweepNow : needle)
    readonly property color needleColor: finish(swHas("needle") ? sweepNow : needle)      // S3t: the needle on its own
    // the scale marks have their own colour (theme role "Scale marks"); warnings still override it
    // dial infill = the lit ticks / the bar as the value rises; the needle and its hub have their own colours
    readonly property color tickColor: finish(swHas("fill") ? sweepNow : infill)
    readonly property color hubColor: finish(swHas("needle") ? sweepNow : needleHub)
    readonly property color labelColor: swHas("label") ? finish(sweepNow) : Theme.night ? Qt.darker(gaugeLabels, 1.5) : gaugeLabels
    // The big numbers have their own colour (theme "dial_text"); warnings still override it
    readonly property color valueBase: finish(swHas("num") ? sweepNow : dialText)
    readonly property color valueColor: cl.rl_pop === true && rlLevel > 0 ? mixC(valueBase, redBase, rlLevel) : valueBase
    // S3u: during the start-up sweep (and the demo) the number runs with the sweep too, so digital and text gauges show it
    readonly property string valueText: stale ? "--" : ((boosting || demoing) ? (spec.min + tgt * (maxV - spec.min)).toFixed(spec.dec) : value.toFixed(spec.dec))

    // Shift light: the rpm element flashes above 6800 rpm when the theme asks for it
    property real flash: 1.0
    readonly property bool shifting: cfg.type === "rpm" && Theme.shiftLight && !stale && shiftPoint > 0 && value >= shiftPoint      // S3k: at the shift point (was a fixed 6800)
    SequentialAnimation on flash {
        running: g.shifting
        loops: Animation.Infinite
        NumberAnimation { to: 0.2; duration: 90 }
        NumberAnimation { to: 1.0; duration: 90 }
        onRunningChanged: if (!running) g.flash = 1.0
    }

    // history for the "spark" style: one sample every 0.5 s, the last 60 s
    property var hist: {                 // a thumbnail (a still test value) has a made-up last minute that ends on it
        if (cfg.testv === undefined || cfg.testv === "" || cfg.id === "inspector_preview") return []
        var out = [], lo = spec.min, r = maxV - lo, e = (Number(cfg.testv) - lo) / r
        for (var i = 0; i < 119; ++i) { var t = i / 118; out.push(lo + r * Math.max(0.04, Math.min(0.96, e + (1 - t) * (0.30 * Math.sin(t * 17) - 0.16) + 0.05 * Math.sin(t * 41) * (1 - t)))) }
        return out
    }
    Timer {
        interval: 500; repeat: true; running: g.style === "spark" && g.visible
        onTriggered: { var a = g.hist.slice(-119); a.push(g.stale ? -1 : g.value); g.hist = a }
    }

    // the drawing, the numbers and the shift lights made of a material (Made.js > ink)
    readonly property string drawPiece: { if (style === "bar" || style === "vbar" || style === "segments") return artShape === "vbar" ? "art" : "strip"
        if (shapeLoader.sourceComponent === dialC) return ""
        if (shapeLoader.sourceComponent === vecDialC || shapeLoader.sourceComponent === artDialC || shapeLoader.sourceComponent === artShapeC) return "art"
        return Made.drawing(style === "dial" ? ({ round: "dial" })[pDial] || pDial : style === "digital" ? "digital" : style, cl) }
    MadeInk { anchors.fill: parent; z: shapeLoader.z; cfg: g.cfg; piece: g.drawPiece; mask: shapeLoader; opacity: shapeLoader.opacity
              transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.mirrorX * g.bodyS; yScale: g.mirrorY * g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ] }
    Loader { active: g.numsFree && g.numPiece === "strip"; anchors.fill: parent; z: shapeLoader.z; opacity: shapeLoader.opacity
             sourceComponent: Component { GaugeNums { g: base_ } }
             transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.mirrorX * g.bodyS; yScale: g.mirrorY * g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ] }
    MadeInk { anchors.fill: parent; z: textLoader.z; cfg: g.cfg; piece: "letters"; mask: textLoader; opacity: textLoader.opacity
              transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.mirrorX; yScale: g.mirrorY }, Translate { x: g.bodyX; y: g.bodyY } ] }
    MadeInk { anchors.fill: parent; z: shiftLayer.z; cfg: g.cfg; piece: "lights"; mask: shiftLayer; visible: shiftLayer.visible
              transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ] }
    Loader {
        id: shapeLoader
        anchors.fill: parent
        z: g.lz("gauge")
        property bool textPass: false            // S3k: the drawing only; its value and label text are drawn by textLoader
        transform: [
            Scale { origin.x: shapeLoader.width / 2; origin.y: shapeLoader.height / 2; xScale: g.mirrorX * g.bodyS; yScale: g.mirrorY * g.bodyS },
            Translate { x: g.bodyX; y: g.bodyY }
        ]
        sourceComponent: {
            switch (g.style) {
            case "dial":
                if (g.vecArt) return vecDialC
                if (g.pArt !== "" && g.dialSrc === "" && g.artShape !== "") return g.artShape === "step" ? stepC : artShapeC
                if (g.pArt !== "" && g.pDial === "round" && g.dialSrc === "") return artDialC
                if (g.pDial === "wing") return wingC
                if (g.pDial === "arc") return arcC
                if (g.pDial === "twin") return twinC
                if (g.pDial === "step") return stepC
                if (g.pDial === "path") return pathC
                return dialC
            // S3u: a bar can wear the vertical ladder artwork (it had no way to be picked since the Bar types merged)
            case "bar": return g.artShape === "vbar" && g.dialSrc === "" ? artShapeC : barAllC          // S3k: every bar shape, lying down or upright
            case "vbar": return g.artShape === "vbar" && g.dialSrc === "" ? artShapeC : barAllC
            case "segments": return barAllC
            case "text":
                if (g.pText === "caps") return textCapsC
                if (g.pText === "rule") return textRuleC
                if (g.pText === "stack") return textStackC
                if (["pill", "bracket", "box", "tag", "stripe"].indexOf(g.pText) >= 0) return textPillC
                return textC
            case "arc": return arcC
            case "spark": return sparkC
            case "shift": return shiftOnlyC        // S3k: the Shift lights gauge type (the lights are drawn by shiftLayer)
            case "minimal": return minC
            }
            if (g.pDig === "boxed") return digBoxC
            if (g.pDig === "ghost") return digGhostC
            if (g.pDig === "split") return digSplitC
            if (g.pDig === "seven") return digSevenC
            if (g.pDig === "tiles" || g.pDig === "roll") return digTilesC
            if (g.pDig === "hollow") return digHollowC
            if (g.pDig === "frame" || g.pDig === "stripe") return digFrameC
            return digitalC
        }
    }
    // S3k: the value and label text, as their own layer (on top by default). The same drawing is loaded again with
    // everything but its text hidden, so the text sits exactly where the drawing puts it.
    Loader {
        id: textLoader
        anchors.fill: parent
        z: g.lz("text")
        property bool textPass: true
        opacity: shapeLoader.opacity
        transform: [
            Scale { origin.x: textLoader.width / 2; origin.y: textLoader.height / 2; xScale: g.mirrorX; yScale: g.mirrorY },
            Translate { x: g.bodyX; y: g.bodyY }
        ]
        sourceComponent: shapeLoader.sourceComponent
        function isText(o) { return o && o.offX !== undefined && o.isLabel !== undefined }
        function hasText(o) { if (isText(o)) return true
                              var ch = o ? o.children : []
                              for (var i = 0; i < ch.length; ++i) if (hasText(ch[i])) return true
                              return false }
        function keepText(o) {                    // hides every part of the drawing that is not text (or does not hold any)
            var ch = o.children
            for (var i = 0; i < ch.length; ++i) {
                var c = ch[i]
                if (isText(c)) continue
                if (hasText(c)) {
                    if (c.color !== undefined && c.border !== undefined) { c.color = "transparent"; c.border.width = 0; c.gradient = null }
                    keepText(c)
                    watch(c)
                } else c.visible = false
            }
        }
        property var watched: []
        function watch(o) { if (watched.indexOf(o) >= 0) return; watched.push(o)
                            var me = textLoader
                            o.childrenChanged.connect(function () { try { if (me && me.item) me.keepText(o) } catch (e) {} }) }
        onLoaded: { watched = []; keepText(item); watch(item) }
    }
    // Background pattern, glow bloom and scan lines for every dial shape that does not draw its own (arc, wing, twin, stepped, artwork).
    // The plain round drawn dial has its own versions inside dialC.
    // S3g: every gauge type (not only dials) gets the face overlays (pattern, scan lines), cut to its own shape
    readonly property bool dialOverlay: style !== "dial" || !(pArt === "" && pDial === "round" && dialSrc === "")
    Item {
        id: ovl
        anchors.fill: parent
        z: g.lz("texture")
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        visible: g.dialOverlay && g.pTexture === "scan"       // S3g: only when there are scan lines to show
        Canvas {                          // scan lines (S3: inside the element's own outline)
            readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
            onColourKeyNowChanged: requestPaint()
            id: scanCv
            anchors.fill: parent
            visible: g.pTexture === "scan"
            onPaint: {
                var c = getContext("2d"); c.reset()
                c.save(); g.regionPath(c, width, height, false, "texture"); c.clip()
                c.fillStyle = g.wash(g.texInk, 0.22)
                for (var sy = 0; sy < height; sy += 4) c.fillRect(0, sy, width, 2)
                c.restore()
            }
            Connections { target: g; function onBgShapeChanged() { scanCv.requestPaint() } function onMirrorXChanged() { scanCv.requestPaint() } function onMirrorYChanged() { scanCv.requestPaint() } }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: requestPaint()
        }
    }
    Loader {                          // the face made of a material (Style tab > Face pattern), on every gauge that is not a plain round dial
        anchors.fill: parent; z: g.lz("pattern"); opacity: g.pBgAmt
        active: g.dialOverlay && GL.faced(g.cl) && Config.shaderMask
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        sourceComponent: Component { Item {
            Canvas {
                id: faceArea
                anchors.fill: parent
                readonly property string key: [width, height, g.bgShape, g.fitKey, g.patKey, g.mirrorX, g.mirrorY].join("|")
                onKeyChanged: requestPaint(); Component.onCompleted: requestPaint()
                onPaint: { var c = getContext("2d"); c.reset(); if (width < 6 || height < 6) return; c.fillStyle = "#FFFFFF"; g.regionPath(c, width, height, false, "bg"); c.fill() }
            }
            MadeOf { anchors.fill: parent; cfg: g.cfg; piece: "dface"; mask: faceArea; base: Theme.bg }
        } }
    }
    Canvas {                          // face pattern (its own layer: over everything or behind the dial)
        readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
        onColourKeyNowChanged: requestPaint()
        id: pcv1
        anchors.fill: parent
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]   // S3g: tilts with the gauge
        z: g.lz("pattern")
        visible: g.dialOverlay && g.pBg !== "plain"
        onPaint: {
            var c = getContext("2d"); c.reset()
            var w = width, h = height, st = Math.max(8, Math.min(w, h) / 12)
            g.paintBg(c, w, h, st)
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onImageLoaded: requestPaint()
        Connections { target: g; function onPatSrcChanged() { pcv1.requestPaint() } function onPatKeyChanged() { pcv1.requestPaint() }
                                   function onPicKeyChanged() { pcv1.requestPaint() } }
        Connections { target: g; function onPBgChanged() { pcv1.requestPaint() } function onPatColorChanged() { pcv1.requestPaint() } function onPBgFitChanged() { pcv1.requestPaint() } function onPBgAmtChanged() { pcv1.requestPaint() } function onMirrorXChanged() { pcv1.requestPaint() } function onMirrorYChanged() { pcv1.requestPaint() } function onBgShapeChanged() { pcv1.requestPaint() } }
    }
    Canvas {                          // glass sheen (depth soft / rich), S3: inside the element's outline, only on shaped faces
        readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
        onColourKeyNowChanged: requestPaint()
        id: sheenCv
        anchors.fill: parent
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        z: g.lz("gauge") + 1
        visible: g.lit3d && ["bar", "vbar", "segments", "arc"].indexOf(g.style) >= 0
        readonly property string key: [g.rich, g.bgShape, g.mirrorX, g.mirrorY, width, height, visible].join("|")
        onKeyChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"); c.reset()
            if (width < 4 || height < 4) return
            c.save(); g.regionPath(c, width, height, false, "glass"); c.clip()
            var gr = c.createLinearGradient(0, 0, 0, height)
            gr.addColorStop(0, Qt.rgba(1, 1, 1, g.rich ? 0.16 : 0.07)); gr.addColorStop(0.45, Qt.rgba(1, 1, 1, 0))
            gr.addColorStop(1, Qt.rgba(0, 0, 0, g.rich ? 0.12 : 0.04))
            c.fillStyle = gr; c.fillRect(0, 0, width, height)
            c.restore()
        }
    }

    // ---- extra effects (cluster parts glass / vignette / shimmer / tilt / trail / peak / shift)
    readonly property string pGlass: cl.glass || "off"
    readonly property string pVig: cl.vignette || "off"
    readonly property string pShim: cl.shimmer || "off"
    // S3v: a gauge's own tilt is now the whole item's (WidgetHost, around its centre); an old cluster.tilt is read there
    readonly property real tiltA: 0
    // S3g: each effect has its own layer: "under" (below the gauge's own drawing) or "over" (above it); "" keeps its usual place
    // S3k: the gauge's own layers, bottom to top (GaugeLayers.js): z of a part
    readonly property string layerKey: JSON.stringify([cl.order || null, cl.bglayer || "", cl.shiftlayer || "", cl.fxlayer || "", tx.layer || "",
                                                       cl.layer_glow || "", cl.layer_texture || "", cl.layer_glass || "", cl.layer_vignette || "",
                                                       cl.layer_shimmer || "", cl.layer_trail || "", cl.layer_peak || ""])
    readonly property var layerZs: { var k = layerKey, o = {}; GL.parts.forEach(function (p) { o[p] = GL.z(g.cl, g.tx, p) }); return o }
    function lz(p) { return layerZs[p] || 0 }
    function layerZ(part, usual) {
        var v = cl["layer_" + part]
        if (v === undefined || v === "") v = (part === "glass" || part === "vignette" || part === "shimmer") ? (cl.fxlayer || "") : ""
        return v === "under" ? -1 : (v === "over" ? 46 : usual)
    }
    // the effects' own colours (Colours tab > Effects)
    readonly property color texInk: pc("gTex", "#000000")
    readonly property color glassInk: pc("gGlass", "#FFFFFF")
    readonly property color shimInk: pc("gShim", "#FFFFFF")
    readonly property color trailInk: pc("gTrail", needleColor)
    readonly property color peakInk: pc("gPeak", redZone)
    readonly property color bezelInk: pc("gBezel", lit3d ? "#FFFFFF" : dimColor)        // chrome is tinted by it
    function chrome(v, a) { return Qt.rgba(v * bezelInk.r, v * bezelInk.g, Math.min(1, v * 1.03) * bezelInk.b, a * bezelInk.a) }
    function wash(v, a) { return Qt.rgba(v.r, v.g, v.b, v.a * a) }
    readonly property string pTrail: cl.trail || "off"
    readonly property string pPeak: cl.peak || "off"
    readonly property string pShift: cl.shift || (style === "shift" ? "leds" : "off")      // S3k: the Shift lights gauge type has them on
    readonly property real zShift: cl.shiftlayer === "under" ? -1 : 41
    readonly property real zFx: cl.fxlayer === "under" ? -1 : 40
    readonly property bool shOuter: (cl.shiftside || "outer") === "outer"
    readonly property string shQty: cl.shiftqty || "many"
    readonly property bool vecArt: pArt.indexOf("vec") === 0 && dialSrc === ""
    readonly property bool shimClip: pShim !== "off" && !Config.reduceMotion && Config.shaderMask && bgShape !== "box"
    // S3: glow direction (glow part and warning glow): in (default) | out | both | centre
    readonly property string glowDir: cl.glowdir || "in"
    readonly property bool roundShape: style === "dial" && (pArt === "" || vecArt) && pDial === "round" && dialSrc === ""
    NumberAnimation { id: fadeIn; target: shapeLoader; property: "opacity"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutQuad }
    // peak marker: the highest value of the last few seconds, held for 3 s and then falling back
    property real peakF: 0
    property real peakAt: 0
    Timer {
        interval: 100; repeat: true; running: g.pPeak === "on" && g.visible
        onTriggered: {
            var now = Date.now()
            if (g.dfrac >= g.peakF) { g.peakF = g.dfrac; g.peakAt = now }
            else if (now - g.peakAt > 3000) g.peakF = Math.max(g.dfrac, g.peakF - 0.02)
        }
    }
    // shift lights (rpm only): 12 LEDs across the top, or a segmented bar along the bottom; green, amber, red; all flash red at the limit
    property bool shiftBlink: false
    readonly property real shiftPoint: spec.shift > 0 ? spec.shift : spec.red
    readonly property real shiftFrac: shiftPoint > 0 ? Math.max(0.2, Math.min(1, (shiftPoint - spec.min) / (spec.max - spec.min))) : 1
    readonly property bool atLimit: cfg.type === "rpm" && !stale && shiftPoint > 0 && value >= shiftPoint
    Timer { interval: Math.round(500 / g.shRate); repeat: true; running: g.atLimit && g.pShift !== "off" && g.shFlash !== "off" && !Config.reduceMotion
            onTriggered: g.shiftBlink = !g.shiftBlink; onRunningChanged: if (!running) g.shiftBlink = false }
    // S3g: glass and edge shading each have their own layer (they shared one before)
    Item {
        id: glassLayer
        anchors.fill: parent
        z: g.lz("glass")
        enabled: false
        clip: true
        visible: g.pGlass !== "off"
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        Canvas {                                      // glass reflection, S3: inside the element's own outline
            readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
            onColourKeyNowChanged: requestPaint()
            id: glassCv
            visible: g.pGlass !== "off"
            anchors.fill: parent
            readonly property string key: [g.pGlass, g.bgShape, g.mirrorX, g.mirrorY, width, height, visible].join("|")
            onKeyChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                if (width < 4 || height < 4) return
                var f = g.faceGeom(width, height)
                c.save(); g.regionPath(c, width, height, false, "glass"); c.clip()
                var gr = c.createLinearGradient(0, f.y, 0, f.y + f.h)
                gr.addColorStop(0, g.wash(g.glassInk, g.pGlass === "strong" ? 0.30 : 0.14)); gr.addColorStop(0.5, g.wash(g.glassInk, 0))
                gr.addColorStop(1, g.wash(g.glassInk, g.pGlass === "strong" ? 0.08 : 0.03))
                c.fillStyle = gr; c.fillRect(0, 0, width, height)
                c.restore()
            }
        }
    }
    Item {
        id: vigLayer
        anchors.fill: parent
        z: g.lz("vignette")
        enabled: false
        clip: true
        visible: g.pVig !== "off"
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        EdgeShade {                                   // edge shading: soft / strong vignette, or a curved-screen look
            id: fxVig
            anchors.fill: parent
            // S3: only the face fades (its own outline, nothing outside it). See-through (the default) is done by the
            // gauge's mask in WidgetHost; here only Darken or a colour. Without the mask shader, see-through falls back
            // to fading into what is usually behind: the card colour, or the screen background for a gauge with no card.
            readonly property string tn: g.cl.vig_tone || ""
            visible: g.pVig !== "off" && (tn !== "" || !Config.shaderMask)
            style: visible ? g.pVig : "off"
            cl: g.cl
            faceShape: g.bgShape
            redrawKey: [g.mirrorX, g.mirrorY, g.fitKey]
            pathFn: function (c, w, h) { g.regionPath(c, w, h, false, "vignette") }
        geomFn: function (w, h) { return g.faceGeom(w, h) }
            readonly property color behind: g.cfg.bare === true ? Theme.bg
                                          : ((g.cfg.palette || "") !== "" && g.cfg.cols && g.cfg.cols.card !== undefined ? g.cfg.cols.card : Theme.card)
            tone: tn === "dark" ? "#000000"
                : (tn === "colour" ? (("" + (g.cl.vig_col || "")).charAt(0) === "#" ? g.cl.vig_col : (Theme[g.cl.vig_col || "bg"] !== undefined ? Theme[g.cl.vig_col || "bg"] : Theme.bg))
                                   : Qt.rgba(Theme.bg.r * (1 - behind.a) + behind.r * behind.a, Theme.bg.g * (1 - behind.a) + behind.g * behind.a,
                                             Theme.bg.b * (1 - behind.a) + behind.b * behind.a, 1))      // a see-through card seen over the screen
        }
    }
    Item {
        id: fxLayer                                   // the light sweep
        anchors.fill: parent
        z: g.lz("shimmer")
        enabled: false
        clip: true
        visible: g.pShim !== "off"
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        Item {                                        // S3: holds the sweep so it can be cut to the outline
            id: shimHost
            anchors.fill: parent
        Rectangle {                                   // moving light sweep
            id: shimBar
            visible: g.pShim !== "off" && !Config.reduceMotion
            y: -height * 0.15
            height: parent.height * 1.5
            width: parent.width * 0.16
            rotation: 18
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: g.wash(g.shimInk, 0) }
                GradientStop { position: 0.5; color: g.wash(g.shimInk, 42 / 255) }
                GradientStop { position: 1.0; color: g.wash(g.shimInk, 0) }
            }
            SequentialAnimation {
                running: g.pShim !== "off" && g.visible && !Config.reduceMotion
                loops: Animation.Infinite
                NumberAnimation { target: shimBar; property: "x"; from: -shimBar.width * 1.5; to: fxLayer.width + shimBar.width; duration: g.pShim === "fast" ? 1800 : 4200; easing.type: Easing.InOutSine }
                PauseAnimation { duration: g.pShim === "fast" ? 900 : 3000 }
            }
        }
        }
        Canvas {                                      // the outline as a white mask for the sweep
            readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
            onColourKeyNowChanged: requestPaint()
            id: faceMaskCv
            anchors.fill: parent
            visible: g.shimClip
            readonly property string key: [g.bgShape, g.mirrorX, g.mirrorY, width, height, visible].join("|")
            onKeyChanged: requestPaint()
            onPaint: { var c = getContext("2d"); c.reset(); c.fillStyle = "#FFFFFFFF"; g.regionPath(c, width, height, false, "shimmer"); c.fill() }
        }
        ShaderEffectSource { id: shimSrc; visible: false; live: true; hideSource: g.shimClip; sourceItem: g.shimClip ? shimHost : null }
        ShaderEffectSource { id: faceMaskSrc; visible: false; live: true; hideSource: true; sourceItem: g.shimClip ? faceMaskCv : null }
        Loader {
            active: g.shimClip
            anchors.fill: parent
            sourceComponent: ShaderEffect {
                property variant source: shimSrc
                property variant maskTex: faceMaskSrc
                property variant vigTex: faceMaskSrc
                fragmentShader: "qrc:/shaders/shapemask.frag.qsb"
            }
        }
    }
    Item {                                            // needle trail: faded copies of the needle that follow it a moment later (plain round dial)
        id: trailLayer
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height); height: width
        z: g.lz("trail")
        visible: g.pTrail !== "off" && g.roundShape && (g.cl.rl_trail !== true || g.rlLevel > 0)
        opacity: g.cl.rl_trail === true ? g.rlLevel : 1
        Repeater {
            model: 3
            delegate: Item {
                id: ghost
                property real f: g.dfrac
                Behavior on f { NumberAnimation { duration: (index + 1) * (g.pTrail === "long" ? 380 : 170); easing.type: Easing.OutCubic } }
                anchors.fill: parent
                rotation: g.needleRot(f)
                Rectangle {
                    x: (parent.width - width) / 2; y: parent.height * 0.14
                    width: Math.max(2, parent.width * 0.014); height: parent.height * 0.34; radius: width / 2
                    color: g.trailInk; opacity: 0.30 - index * 0.08
                }
            }
        }
    }
    Item {                                            // peak marker (plain round dial)
        id: peakLayer
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height); height: width
        z: g.lz("peak")
        visible: g.pPeak === "on" && g.roundShape
        rotation: g.needleRot(g.peakF)
        Rectangle {
            x: (parent.width - width) / 2; y: parent.height * 0.015
            width: Math.max(3, parent.width * 0.022); height: parent.height * 0.06; radius: 1
            color: g.peakInk
        }
    }
    // ---- S3k: shift lights, reworked. They follow the gauge's shape (the angled path, round the dial, along the
    // wing / arc, beside the bar) or, as the Shift lights gauge type, fill their own box as a strip.
    // cluster: shift (look), sh_n (how many), sh_from (rpm of the first light), sh_fill (up | ends | centre | travel | solo),
    // sh_place (rpm: each at its own rpm on the scale | even: spread over the whole scale), shiftside (outer | inner),
    // sh_size, sh_dist (in / out), sh_mid / sh_high (where amber and red start, share of the lit range),
    // sh_flash (all: they all flash at the shift point | off: they stay lit), sh_rate (flashes a second),
    // sh_unlit (dim | hide | outline), sh_glow (a glow round each lit light). Colours: shLow, shMid, shHigh, shFlash.
    // The shift point itself is the Data tab's "Shift lights flash at" (or the danger point).
    readonly property string shiftShape: {
        if (style === "shift") return "strip"
        if (isBar) return "bar"
        if (style === "dial") {
            if (pArt.indexOf("step_") === 0 || pDial === "step") return "step"
            if (pDial === "path" && pArt === "") return "path"
            if (artShape === "wing" || pDial === "wing") return "wing"
            if (artShape === "prog" || artShape === "arcbar" || artShape === "dots") return "semi"
            if (artShape === "hex" || artShape === "vbar") return "line"
            return "circle"
        }
        if (style === "arc") return "circle"
        return "line"
    }
    readonly property string shFill: cl.sh_fill ? cl.sh_fill : (shQty === "travel" ? "travel" : (shQty === "solo" ? "solo" : "up"))
    readonly property int shiftBase: pShift === "leds" ? 12 : (pShift === "bar" ? 24 : (pShift === "ribbon" ? 60 : (pShift === "ticks" ? 20 : (pShift === "beacon" ? 40 : (pShift === "hex" ? 14 : (pShift === "chev" ? 16 : 0))))))
    readonly property int shiftCount: shFill === "solo" ? 1 : Math.max(2, Math.min(80, Math.round(num(cl.sh_n, shQty === "few" ? Math.round(shiftBase / 2) : (shFill === "travel" ? Math.max(shiftBase, 24) : shiftBase)))))
    readonly property real shiftT0: pShift === "leds" ? 0.55 : (pShift === "ticks" ? 0.5 : (pShift === "beacon" ? 0.7 : 0.45))
    readonly property real shFromV: { var d = spec.min + (shiftPoint - spec.min) * shiftT0; var v = num(cl.sh_from, d)
                                      return Math.max(spec.min, Math.min(shiftPoint - 1, v)) }
    readonly property real shFromFrac: Math.max(0, Math.min(1, (shFromV - spec.min) / (spec.max - spec.min)))
    readonly property string shPlace: style === "shift" ? "even" : (cl.sh_place || "rpm")
    readonly property real shSize: Math.max(0.3, Math.min(3, num(cl.sh_size, 1)))
    readonly property real shDist: Math.max(-1, Math.min(1, num(cl.sh_dist, 0)))
    readonly property real shMid: Math.max(0, Math.min(1, num(cl.sh_mid, 0.7)))
    readonly property real shHigh: Math.max(shMid, Math.min(1, num(cl.sh_high, 0.85)))
    readonly property string shFlash: cl.sh_flash || "all"
    readonly property real shRate: Math.max(1, Math.min(15, num(cl.sh_rate, 4.5)))
    readonly property string shUnlit: cl.sh_unlit || (pShift === "beacon" ? "dim" : "dim")
    readonly property bool shGlow: cl.sh_glow === true
    readonly property color shLow: pc("shLow", "#33DD66")
    readonly property color shMidC: pc("shMid", "#FFB020")
    readonly property color shHighC: pc("shHigh", "#FF3030")
    readonly property color shFlashC: pc("shFlash", redZone)
    // how far through the lit range the value is (0 at the first light, 1 at the shift point)
    readonly property real shU: stale ? 0 : Math.max(0, Math.min(1, (value - shFromV) / Math.max(1, shiftPoint - shFromV)))
    readonly property real shiftBig: shFill === "solo" ? 2.2 : 1
    readonly property real shiftW: shiftBig * (pShift === "leds" ? 1 : (pShift === "bar" ? 1.8 : (pShift === "ribbon" ? 1.3 : (pShift === "ticks" ? 0.35 : (pShift === "hex" ? 1.15 : 1.0)))))
    readonly property real shiftH: shiftBig * (pShift === "leds" ? 1 : (pShift === "bar" ? 0.7 : (pShift === "ribbon" ? 0.7 : (pShift === "ticks" ? 2.4 : (pShift === "chev" ? 1.3 : 0.9)))))
    // the stage a light belongs to (lights in one stage come on together) and how many stages there are
    readonly property int shStages: shFill === "ends" || shFill === "centre" ? Math.ceil(shiftCount / 2) : shiftCount
    function shStage(i) {
        var n = shiftCount
        if (shFill === "ends") return Math.min(i, n - 1 - i)
        if (shFill === "centre") return Math.ceil(n / 2) - 1 - Math.min(i, n - 1 - i)
        return i
    }
    function shColour(f) { return f < shMid ? shLow : (f < shHigh ? shMidC : shHighC) }
    // position of a light at fraction t (of the scale, or of the strip): [x, y, rotation in degrees, size]
    function shiftPos(t) {
        var w = width, h = height, sz = Math.max(4, Math.min(w, h) * (pShift === "leds" ? 0.036 : 0.032)) * shSize, x, y, rot, a, r, cx, cy
        var k = shiftShape, out = shDist * sz * 4
        if (k === "strip") {
            var across = w >= h, txtOn = across && (tVal || tLab)        // S3u: the rpm text below, not on top of the lights
            sz = Math.max(4, (across ? Math.min(h * (txtOn ? 0.42 : 0.8), w / Math.max(1, shiftCount) * 0.7) : Math.min(w * 0.8, h / Math.max(1, shiftCount) * 0.7))) * shSize / Math.max(shiftW, 0.6) / shiftBig * (shFill === "solo" ? 0.7 : 1)
            if (across && pShForm === "arc") {                   // bowed like the lights round a race wheel
                var ah = h * (txtOn ? 0.4 : 0.6), ar = (w * w * 0.2116 + ah * ah) / (2 * ah), at = Math.asin(Math.min(1, w * 0.46 / ar)), aa = at * (2 * t - 1)
                x = w / 2 + ar * Math.sin(aa); y = h * 0.16 + ar * (1 - Math.cos(aa)) + shDist * h * 0.4; rot = aa * 180 / Math.PI
            } else if (across) { x = w * (0.04 + 0.92 * t); y = (txtOn ? h * 0.26 : h / 2) + shDist * h * 0.4; rot = 0 }
            else { x = w / 2 + shDist * w * 0.4; y = h * (0.96 - 0.92 * t); rot = 90 }
        } else if (k === "bar") {
            var B = barBox(w, h), p = barPt(B, Math.max(0, Math.min(1, t)), shOuter ? 1 : 0)
            var n0 = B.up ? [shOuter ? 1 : -1, 0] : [0, shOuter ? -1 : 1], gap = sz * 1.3 + out
            x = p[0] + n0[0] * gap; y = p[1] + n0[1] * gap; rot = B.up ? 90 : 0
        } else if (k === "step") {
            var pad0 = Math.max(3, h * 0.07) * 0.7, topY = Math.max(3, h * 0.07) * 2.3 + h * 0.05     // S3g: as stepC draws it
            var P = [[pad0, h - pad0], [w * 0.34, topY], [w - pad0, topY]]
            var dx = P[1][0] - P[0][0], dy = P[1][1] - P[0][1], l1 = Math.sqrt(dx * dx + dy * dy), l2 = P[2][0] - P[1][0], d = t * (l1 + l2)
            var lw = Math.max(3, h * 0.07), off = (shOuter ? -1 : 1) * (lw * 1.5 + out), ux, uy, bx, by
            if (d <= l1) { ux = dx / l1; uy = dy / l1; bx = P[0][0] + ux * d; by = P[0][1] + uy * d }
            else { ux = 1; uy = 0; bx = P[1][0] + (d - l1); by = P[1][1] }
            x = bx - uy * off; y = by + ux * off
            rot = Math.atan2(uy, ux) * 180 / Math.PI
        } else if (k === "path") {
            var pq = PS.build(gp, w, h), pa = pq.at(t), side = PS.outside(pq) * (shOuter ? 1 : -1), pd = Math.max(2, Math.min(w, h) * 0.075 * num(cl.gp_w, 1)) * pq.w(t) * (0.5 + (shOuter ? 0.5 : -0.5) * (cl.gp_side === "out" ? 1 : cl.gp_side === "in" ? -1 : 0)) + sz * 1.1 + out
            x = pa[0] + pa[3] * side * pd; y = pa[1] - pa[2] * side * pd; rot = Math.atan2(pa[3], pa[2]) * 180 / Math.PI
        } else if (k === "line") {
            x = w * (0.1 + 0.8 * t); y = (shOuter ? h * 0.96 : h * 0.96 - sz * 3) - out; rot = 0
        } else {
            if (k === "wing") { cx = w / 2; cy = h * 0.97; r = Math.min(w * 0.43, h * 0.83) - (shOuter ? 0 : sz * 3); a = (195 + 150 * t) * Math.PI / 180 }
            else if (k === "semi") { cx = w / 2; cy = h * 0.9; r = Math.min(w * 0.47, h * 0.82) - (shOuter ? 0 : sz * 3); a = (180 + 180 * t) * Math.PI / 180 }
            else { cx = w / 2; cy = h / 2; r = Math.min(w, h) * 0.5 - (shOuter ? sz * 0.6 : sz * 3.4); a = (roundShape ? dA0 - 90 + dSpan * t : -225 + 270 * t) * Math.PI / 180 }
            r += out
            x = cx + r * Math.cos(a); y = cy + r * Math.sin(a); rot = a * 180 / Math.PI + 90
        }
        if (mirrorX < 0) { x = w - x; rot = 180 - rot }
        if (mirrorY < 0) { y = h - y; rot = -rot }
        return [x, y, rot, sz]
    }
    Item {                                            // shift lights (rpm only)
        id: shiftLayer
        anchors.fill: parent
        transform: [ Scale { origin.x: g.width / 2; origin.y: g.height / 2; xScale: g.bodyS; yScale: g.bodyS }, Translate { x: g.bodyX; y: g.bodyY } ]
        z: g.lz("shift")
        visible: g.pShift !== "off" && g.cfg.type === "rpm"
        Repeater {
            model: shiftLayer.visible ? g.shiftCount : 0
            delegate: Item {
                id: sl
                required property int index
                readonly property int stage: g.shStage(index)
                readonly property real sf: (stage + 0.5) / g.shStages                    // this light's place in the lit range
                readonly property real tt: g.shPlace === "even" ? (index + 0.5) / g.shiftCount
                                           : g.shFromFrac + (g.shiftFrac - g.shFromFrac) * (g.shFill === "solo" ? 0.96 : (index + 0.5) / g.shiftCount)
                readonly property var p: g.shiftPos(tt)
                readonly property bool on: g.stale ? false
                                           : (g.pShift === "beacon" ? false
                                           : (g.shFill === "solo" ? g.value >= g.shFromV
                                           : (g.shFill === "travel" ? Math.min(g.shStages - 1, Math.floor(g.shU * g.shStages)) === stage && g.value >= g.shFromV
                                           : g.shU >= sf - 0.5 / g.shStages && g.value >= g.shFromV)))
                readonly property bool flashing: g.atLimit && g.shFlash !== "off"
                readonly property bool lit: flashing ? g.shiftBlink : (g.atLimit ? true : on)
                readonly property color litCol: flashing ? g.shFlashC : (g.shFill === "solo" ? g.shColour(g.shU) : g.shColour(sf))
                width: p[3] * g.shiftW; height: p[3] * g.shiftH
                x: p[0] - width / 2; y: p[1] - height / 2
                rotation: p[2]
                Rectangle {                                // glow round a lit light
                    visible: g.shGlow && sl.lit
                    anchors.centerIn: parent
                    width: parent.width + parent.height * 1.6; height: parent.height * 2.6
                    radius: height / 2
                    color: sl.litCol
                    opacity: 0.28
                }
                Canvas {                                   // hexagon and arrow lights
                    anchors.fill: parent
                    visible: (g.pShift === "hex" || g.pShift === "chev") && (sl.lit || g.shUnlit !== "hide")
                    readonly property string key: [g.pShift, width, height, sl.lit, "" + sl.litCol, g.shUnlit, visible].join("|")
                    onKeyChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        if (!visible) return
                        var w = width, h = height, P = g.pShift === "hex" ? [[0.25, 0.02], [0.75, 0.02], [1, 0.5], [0.75, 0.98], [0.25, 0.98], [0, 0.5]]
                                                                          : [[0, 0.02], [0.5, 0.02], [1, 0.5], [0.5, 0.98], [0, 0.98], [0.45, 0.5]]
                        c.beginPath(); P.forEach(function (p, i) { if (i === 0) c.moveTo(p[0] * w, p[1] * h); else c.lineTo(p[0] * w, p[1] * h) }); c.closePath()
                        if (sl.lit || g.shUnlit !== "outline") { c.fillStyle = sl.lit ? "" + sl.litCol : Qt.rgba(1, 1, 1, 0.1); c.fill() }
                        else { c.strokeStyle = Qt.rgba(1, 1, 1, 0.3); c.lineWidth = Math.max(1, w * 0.08); c.stroke() }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: g.pShift === "leds" ? width / 2 : (g.pShift === "ribbon" ? 0 : 1)
                    visible: g.pShift !== "hex" && g.pShift !== "chev" && (sl.lit || g.shUnlit !== "hide")
                    color: sl.lit ? sl.litCol : (g.shUnlit === "outline" ? "transparent" : Qt.rgba(1, 1, 1, g.pShift === "beacon" ? 0.05 : 0.10))
                    border.width: !sl.lit && g.shUnlit === "outline" ? Math.max(1, Math.min(width, height) * 0.14) : 0
                    border.color: Qt.rgba(1, 1, 1, 0.3)
                }
            }
        }
    }

    // ---------------------------------------------------------------- digital
    Component {
        id: digitalC
        Item {
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.68
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.26
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // ---------------------------------------------------------------- text
    Component {
        id: textC
        Item {
            FitText {
                isLabel: true
                visible: g.tVal || g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors.fill: parent
                horizontalAlignment: Text.AlignLeft
                text: (g.tLab ? g.labelOut + "  " : "") + (g.tVal ? g.valueText + " " + g.unitText : "")
                color: g.finish(g.swHas("num") ? g.sweepNow : g.textColor)       // S3u: fades and the colour sweep too
            }
        }
    }


    // ---------------------------------------------------------------- S3k: Shift lights gauge type: only the lights
    // (drawn by shiftLayer across the whole box) and, if switched on in the Text tab, the rpm and its label
    Component {
        id: shiftOnlyC
        Item {
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                readonly property bool across: parent.width >= parent.height
                x: (parent.width - width) / 2; y: across ? parent.height * 0.5 : (parent.height - height) / 2
                width: parent.width * 0.5; height: parent.height * (across ? (g.tLab ? 0.3 : 0.45) : 0.5)
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                width: parent.width * 0.4; height: parent.height * 0.17
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }
    // ---------------------------------------------------------------- S3k: the one Bar
    // Flat, rising ramp, LED blocks, hairline, slanted; lying down (label and value above it) or upright
    // (value above, label below). Everything is drawn from barPath, so the face effects use the very same outline.
    Component {
        id: barAllC
        Item {
            id: baRoot
            readonly property bool up: g.barUp
            readonly property var box: { var b = g.barBox(width, height); return b }
            readonly property real textH: Math.min(height * 0.5, Math.max(height * 0.18, box.y - height * 0.04))
            // S3u: lying down, the label and the value share the line at one size (the size both fit at), each as wide as
            // its own text: a short label (OIL, EGR) no longer blows up to twice the size of a long one (THROTTLE)
            TextMetrics { id: baLm; font.pixelSize: 100; text: g.tLab ? g.labelOut : "" }
            TextMetrics { id: baVm; font.pixelSize: 100; font.bold: true; text: g.tVal ? g.valueText + " " + g.unitText : "" }
            readonly property real lineGap: (g.tLab && g.tVal) ? 0.35 : 0
            readonly property real linePx: Math.max(6, Math.min(textH * 0.86, width * 0.97 * 100 / Math.max(1, baLm.advanceWidth + baVm.advanceWidth + lineGap * 100)))
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: 0; y: baRoot.up ? baRoot.height * 0.83 : 0
                width: baRoot.up ? baRoot.width : Math.min(baRoot.width, baLm.advanceWidth * baRoot.linePx / 100 + 2)
                height: baRoot.up ? baRoot.height * 0.17 : baRoot.textH
                font.pixelSize: baRoot.up ? Math.max(8, height) : baRoot.linePx
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: baRoot.up ? Text.AlignHCenter : Text.AlignLeft
                text: baRoot.up ? g.labelOut + " " + g.labUnit : g.labelOut
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: baRoot.up ? 0 : baRoot.width - width; y: 0
                width: baRoot.up ? baRoot.width : Math.min(baRoot.width, baVm.advanceWidth * baRoot.linePx / 100 + 2)
                height: baRoot.up ? baRoot.height * 0.18 : baRoot.textH
                font.pixelSize: baRoot.up ? Math.max(8, height) : baRoot.linePx
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: baRoot.up ? Text.AlignHCenter : Text.AlignRight
                font.bold: true
                text: baRoot.up ? g.valueText : g.valueText + " " + g.unitText
                color: g.valueColor
            }
            MadeOf {                             // the case the bar lies in
                readonly property real t: baRoot.up ? baRoot.box.w : baRoot.box.h
                readonly property real over: Math.max(3, Math.min(t * 0.32, 16))
                cfg: g.cfg; piece: "casing"; x: baRoot.box.x - over; y: baRoot.box.y - over; width: baRoot.box.w + 2 * over; height: baRoot.box.h + 2 * over; radius: over * 1.6; base: g.dimColor
            }
            // what does not move: the empty bar, the danger zone, marks and numbers, the extra marker
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: baTrack
                anchors.fill: parent
                readonly property string key: [g.barShape, g.barUp, width, height, g.limKey, g.segKey, g.pBarTrack, g.pBarMarks,
                                               "" + g.dimColor, "" + g.redZone, "" + g.markColor, "" + Theme.bg, g.mirrorX, g.mirrorY, "" + g.scaleMarks].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height
                    if (w < 4 || h < 4) return
                    var B = g.barBox(w, h), s = g.barShape, L = B.up ? B.h : B.w, T = B.up ? B.w : B.h
                    var redF = g.spec.red >= 0 ? Math.max(0, Math.min(1, (g.spec.red - g.spec.min) / (g.maxV - g.spec.min))) : -1
                    function band(a, b, kind) { c.beginPath(); g.barPath(c, w, h, a, b, kind || "track") }
                    var dim = g.dimColor
                    if (["chev", "dots", "fins", "pills", "fade", "rail"].indexOf(s) >= 0) return    // drawn whole by the lit canvas (GaugeStyles)
                    if (s === "pointer") {                      // the normal range is a lighter band, the danger range a red one
                        band(0, 1); c.fillStyle = "" + dim; c.fill()
                        var loF = g.spec.low >= 0 ? Math.max(0, (g.spec.low - g.spec.min) / (g.maxV - g.spec.min)) : 0, hiF = redF >= 0 ? redF : 1
                        c.beginPath(); g.barPath(c, w, h, loF, hiF, "track"); c.fillStyle = Qt.rgba(g.scaleMarks.r, g.scaleMarks.g, g.scaleMarks.b, 0.32); c.fill()
                        if (redF >= 0 && redF < 1) { band(redF, 1); c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.75); c.fill() }
                        if (loF > 0) { band(0, loF); c.fillStyle = Qt.rgba(g.warningZone.r, g.warningZone.g, g.warningZone.b, 0.6); c.fill() }
                        return
                    }
                    if (s === "tacho") {                        // 70 thin segments that grow along the bar
                        var nt = g.segN > 0 ? g.segN : (L > 260 ? 70 : (L > 130 ? 50 : 30))
                        for (var ti = 0; ti < nt; ++ti) { var tm = (ti + 0.5) / nt; band(ti / nt + 0.12 / nt, (ti + 1) / nt - 0.12 / nt)
                                                          c.fillStyle = redF >= 0 && tm > redF ? Qt.rgba(g.segRed.r, g.segRed.g, g.segRed.b, 0.35) : "" + dim; c.fill() }
                        return
                    }
                    if (s === "blocks") {                       // the unlit blocks
                        var n = g.segN > 0 ? g.segN : 24, gp = L * 0.012 * (g.segGap / 0.25), bl = (L - (n - 1) * gp) / n
                        c.fillStyle = "" + Qt.tint(Theme.light ? "#FFFFFF" : "#000000", Qt.rgba(dim.r, dim.g, dim.b, 0.9))
                        for (var i = 0; i < n; ++i) { var u0 = i * (bl + gp) / L; band(u0, u0 + bl / L); c.fill() }
                    } else if (s === "tube" || (s === "flat" && g.pBarTrack === "outline")) {
                        band(0, 1); c.strokeStyle = "" + dim; c.lineWidth = Math.max(1, T * 0.1); c.stroke()
                    } else { band(0, 1); c.fillStyle = "" + dim; c.fill() }
                    if (s === "line") {                         // ticks beside the hairline
                        c.fillStyle = "" + dim
                        for (var t = 0; t <= 10; ++t) {
                            var tl = t % 5 === 0 ? 0.4 : 0.22, tw = Math.max(1, T * 0.05) / L
                            c.beginPath()
                            var q0 = g.barPt(B, Math.max(0, t / 10 - tw / 2), 0.38 - tl), q1 = g.barPt(B, Math.min(1, t / 10 + tw / 2), 0.38)
                            c.rect(Math.min(q0[0], q1[0]), Math.min(q0[1], q1[1]), Math.max(1, Math.abs(q1[0] - q0[0])), Math.max(1, Math.abs(q1[1] - q0[1])))
                            c.fill()
                        }
                    }
                    if (redF >= 0) {                            // the danger zone: a band on the solid shapes, a line on the thin ones
                        if (s === "slant" || s === "ramp" || s === "hex" || s === "therm") { band(redF, 1); c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.4); c.fill() }
                        else if (s !== "blocks" && s !== "tube") { var rw = Math.max(2, T * 0.14) / L; band(Math.min(1 - rw, redF), Math.min(1, redF + rw), "region")
                                                   c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.85); c.fill() }
                    }
                    if (g.markFrac >= 0) {
                        var mw = Math.max(2, T * 0.12) / L
                        band(Math.max(0, g.markFrac - mw / 2), Math.min(1, g.markFrac + mw / 2), s === "line" ? "region" : "track")
                        c.fillStyle = "" + g.markColor; c.fill()
                    }
                }
            }
            // what moves: the lit part (and the hairline's marker)
            MadeOf { cfg: g.cfg; piece: "fill"; anchors.fill: parent; mask: baFill; base: g.tickColor; z: 1; opacity: g.flash; visible: on && ["flat", "ramp", "slant", "hex", "tube", "therm"].indexOf(g.barShape) >= 0 }
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: baFill
                anchors.fill: parent
                opacity: g.flash
                readonly property string key: [g.barShape, g.barUp, width, height, Math.round(g.dfrac * 1000), g.segKey, g.lit3d, g.stale,
                                               "" + g.tickColor, "" + g.mainColor, g.limKey, g.pBarMarks, "" + Theme.bg, g.mirrorX, g.mirrorY, g.swKey, g.styleKey, g.glowOn].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height, f = g.dfrac
                    if (w < 4 || h < 4) return
                    var B = g.barBox(w, h), s = g.barShape, L = B.up ? B.h : B.w, T = B.up ? B.w : B.h
                    function band(a, b, kind) { c.beginPath(); g.barPath(c, w, h, a, b, kind || "track") }
                    function along() {                        // S3t: the colour sweep painted along the bar
                        var p0 = g.barPt(B, 0, 0.5), p1 = g.barPt(B, 1, 0.5)
                        var gr = c.createLinearGradient(p0[0], p0[1], p1[0], p1[1])
                        gr.addColorStop(0, "" + g.fillAt(0))
                        for (var si = 0; si <= 12; ++si) gr.addColorStop(si / 12, "" + g.fillAt(si / 12))
                        gr.addColorStop(1, "" + g.fillAt(1))
                        return gr
                    }
                    function lit(col) {                       // gloss across the bar when Depth is on
                        if (!g.lit3d) return "" + col
                        var p0 = g.barPt(B, 0, 1), p1 = g.barPt(B, 0, 0)
                        var gr = c.createLinearGradient(p0[0], p0[1], p1[0], p1[1])
                        gr.addColorStop(0, Qt.lighter(col, 1.5)); gr.addColorStop(0.5, col); gr.addColorStop(1, Qt.darker(col, 1.5))
                        return gr
                    }
                    var line = { len: L, at: function (u) { var q = g.barPt(B, u, 0.5); return [q[0], q[1], B.up ? 0 : 1, B.up ? -1 : 0] } }
                    if (["chev", "dots", "fins", "pills", "fade", "rail"].indexOf(s) >= 0) { GS.draw(c, Qt, g, line, T, s); return }
                    GS.peak(c, g, line, T)
                    if (s === "tacho") {
                        if (g.stale) return
                        var nt = g.segN > 0 ? g.segN : (L > 260 ? 70 : (L > 130 ? 50 : 30)), rf = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / (g.maxV - g.spec.min) : 2
                        for (var ti = 0; ti < nt; ++ti) { var tm = (ti + 0.5) / nt; if (tm > f) break
                                                          band(ti / nt + 0.12 / nt, (ti + 1) / nt - 0.12 / nt); c.fillStyle = lit(tm > rf ? g.segRed : (g.swAlong ? g.fillAt(tm) : g.tickColor)); c.fill() }
                        return
                    }
                    if (s === "pointer") {                      // an arrow points at the value; it never shrinks away at the low end
                        if (g.stale) return
                        var aw = Math.min(0.06, T * 0.32 / L), q0 = g.barPt(B, f, 0.42), q1 = g.barPt(B, f - aw, 1), q2 = g.barPt(B, f + aw, 1)
                        c.beginPath(); c.moveTo(q0[0], q0[1]); c.lineTo(q1[0], q1[1]); c.lineTo(q2[0], q2[1]); c.closePath()
                        c.fillStyle = "" + (g.swOn ? g.sweepNow : g.mainColor); c.fill(); c.strokeStyle = "" + Theme.bg; c.lineWidth = Math.max(1, T * 0.05); c.stroke()
                        return
                    }
                    if (s === "centre") {                       // fills both ways from zero (or the middle when the scale has no zero in it)
                        var zf = g.spec.min < 0 && g.maxV > 0 ? -g.spec.min / (g.maxV - g.spec.min) : 0.5, zw = Math.max(2, T * 0.08) / L
                        if (!g.stale && Math.abs(f - zf) > 0.003) { band(Math.min(f, zf), Math.max(f, zf)); c.fillStyle = g.swAlong ? along() : lit(g.tickColor); c.fill() }
                        band(zf - zw / 2, zf + zw / 2); c.fillStyle = "" + g.labelColor; c.fill()
                        return
                    }
                    if (s === "tube") {                         // the fill sits inside the outline with a gap round it
                        if (g.stale || f < 0.01) return
                        var inU = T * 0.2 / L, p0 = g.barPt(B, inU, 0.2), p1 = g.barPt(B, inU + (1 - 2 * inU) * f, 0.8)
                        var rx = Math.min(p0[0], p1[0]), ry = Math.min(p0[1], p1[1]), rw2 = Math.abs(p1[0] - p0[0]), rh2 = Math.abs(p1[1] - p0[1]), rr2 = Math.min(rw2, rh2) / 2
                        c.beginPath(); c.moveTo(rx + rr2, ry); c.arcTo(rx + rw2, ry, rx + rw2, ry + rh2, rr2); c.arcTo(rx + rw2, ry + rh2, rx, ry + rh2, rr2)
                        c.arcTo(rx, ry + rh2, rx, ry, rr2); c.arcTo(rx, ry, rx + rw2, ry, rr2); c.closePath(); c.fillStyle = g.swAlong ? along() : lit(g.tickColor); c.fill()
                        return
                    }
                    if (s === "blocks") {
                        if (g.stale) return
                        var n = g.segN > 0 ? g.segN : 24, gp = L * 0.012 * (g.segGap / 0.25), bl = (L - (n - 1) * gp) / n
                        var redF = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / (g.maxV - g.spec.min) : 2
                        for (var i = 0; i < n; ++i) {
                            var pos = (i + 1) / n
                            if (pos - 0.5 / n > f) break
                            var u0 = i * (bl + gp) / L
                            band(u0, u0 + bl / L); c.fillStyle = lit(pos > redF ? g.segRed : (g.swAlong ? g.fillAt(pos - 0.5 / n) : g.tickColor)); c.fill()
                        }
                        return
                    }
                    if (s === "line") {
                        if (f > 0.002) { c.beginPath(); var q0 = g.barPt(B, 0, 0.44), q1 = g.barPt(B, f, 0.56)
                                         c.rect(Math.min(q0[0], q1[0]), Math.min(q0[1], q1[1]), Math.abs(q1[0] - q0[0]), Math.abs(q1[1] - q0[1]))
                                         c.fillStyle = g.swAlong ? along() : "" + g.tickColor; c.fill() }
                        var mk = Math.max(3, T * 0.12) / L
                        band(Math.max(0, f - mk / 2), Math.min(1, f + mk / 2), "region"); c.save(); c.clip()
                        c.beginPath(); var r0 = g.barPt(B, Math.max(0, f - mk / 2), 0.15), r1 = g.barPt(B, Math.min(1, f + mk / 2), 1)
                        c.rect(Math.min(r0[0], r1[0]), Math.min(r0[1], r1[1]), Math.abs(r1[0] - r0[0]), Math.abs(r1[1] - r0[1]))
                        c.fillStyle = "" + g.mainColor; c.fill(); c.restore()
                        return
                    }
                    if (f >= 0.004) { band(0, f); c.fillStyle = g.swAlong ? along() : lit(g.tickColor); c.fill() }
                    // marks along the flat bar sit over the lit part and the empty part alike
                    if (s === "flat" && g.pBarMarks !== "none") {      // marks along the flat bar
                        c.fillStyle = Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.8)
                        for (var m = 0; m <= 10; ++m) {
                            var ml = m % 5 === 0 ? 0.55 : 0.3, mt = Math.max(1, T * 0.06) / L
                            var a0 = g.barPt(B, Math.max(0, m / 10 - mt / 2), 0), a1 = g.barPt(B, Math.min(1, m / 10 + mt / 2), ml)
                            c.fillRect(Math.min(a0[0], a1[0]), Math.min(a0[1], a1[1]), Math.abs(a1[0] - a0[0]), Math.abs(a1[1] - a0[1]))
                        }
                        if (g.pBarMarks === "numbers") {
                            var nn = g.nLab(5), cw = (g.maxV >= 1000 ? 3 : ("" + Math.round(g.maxV)).length) * 0.62
                            // S3u: each number sits on its own mark; lying down, the end ones line up with the bar's ends
                            // (instead of being pushed in onto their neighbours) and the size leaves a gap between them all
                            var fs = Math.max(6, Math.min(T * 0.5, B.up ? L / (nn + 1) / 1.2 : Math.max(1, L / nn - T * 0.3) / (1.7 * cw)))
                            c.font = "bold " + Math.round(fs) + "px \"" + g.fam + "\""; c.textBaseline = "middle"
                            c.fillStyle = "" + Theme.bg
                            g.numBegin()
                            for (var k = 0; k <= nn; ++k) {
                                var v = g.spec.min + (g.maxV - g.spec.min) * k / nn
                                var tx = g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v)
                                var uu = B.up ? Math.max(fs * 0.7 / L, Math.min(1 - fs * 0.7 / L, k / nn)) : k / nn, pp = g.barPt(B, uu, 0.68)
                                var al = "center"
                                if (!B.up && k === 0) al = g.mirrorX < 0 ? "right" : "left"
                                if (!B.up && k === nn) al = g.mirrorX < 0 ? "left" : "right"
                                c.textAlign = al
                                c.fillStyle = uu <= f ? "" + Theme.bg : "" + g.labelColor      // S3u: dark on the lit part, light on the empty track
                                g.numText(c, baFill, pp[0] + (!B.up && k === 0 ? T * 0.3 : 0) - (!B.up && k === nn ? T * 0.3 : 0), pp[1], tx, { font: "bold " + Math.round(fs) + "px \"" + g.fam + "\"", al: al, col: uu <= f ? "" + Theme.bg : "" + g.labelColor })
                            }
                            g.numEnd()
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- dial
    // Built from rotated rectangles (no Canvas / extra Qt modules needed).
    // 28 ticks over a 270 degree sweep; the needle sweeps -135 .. +135 degrees.
    Component {
        id: dialC
        Item {
            id: dialRoot
            readonly property real d: Math.min(width, height)
            Item {
                id: face
                anchors.centerIn: parent
                width: dialRoot.d
                height: dialRoot.d

                Image {                       // dial face from the theme folder (if any)
                    id: faceImg
                    anchors.fill: parent
                    visible: g.dialSrc !== ""
                    transform: [ Scale { origin.x: faceImg.width / 2; origin.y: faceImg.height / 2; xScale: g.pv("face", "s", 1); yScale: g.pv("face", "s", 1) },
                                 Rotation { origin.x: faceImg.width / 2; origin.y: faceImg.height / 2; angle: g.pv("face", "r", 0) },
                                 Translate { x: g.pv("face", "x", 0) * faceImg.width; y: g.pv("face", "y", 0) * faceImg.height } ]   // S3g
                    source: g.dialSrc
                    sourceSize.width: width
                    sourceSize.height: height
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    cache: false
                }

                Canvas {                      // S3g: the dial centre filled with your own gradient (Style tab > Dial centre gradient)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: faceGradCv
                    anchors.fill: parent
                    readonly property var fg: g.cl.face_grad || null
                    readonly property string fgKey: JSON.stringify(fg)
                    visible: g.dialSrc === "" && !faceMade.active && fg !== null && fg.stops !== undefined && fg.stops.length >= 2
                    onFgKeyChanged: requestPaint()
                    onVisibleChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        if (!visible) return
                        var w = width, r = w * 0.5, gr
                        if (fg.radial === true) gr = c.createRadialGradient(w / 2, w / 2, 0, w / 2, w / 2, r)
                        else {
                            var a = (Number(fg.angle) || 0) * Math.PI / 180, dx = Math.sin(a) * r, dy = Math.cos(a) * r
                            gr = c.createLinearGradient(w / 2 - dx, w / 2 - dy, w / 2 + dx, w / 2 + dy)
                        }
                        for (var i = 0; i < fg.stops.length; ++i) gr.addColorStop(Math.max(0, Math.min(1, Number(fg.stops[i][0]))), "" + fg.stops[i][1])
                        c.fillStyle = gr; c.beginPath(); c.arc(w / 2, w / 2, r * 0.985, 0, Math.PI * 2); c.fill()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                }
                Canvas {                      // lit dial face: lighter in the middle, dark rim, inner shadow under the bezel
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: pcv3
                    anchors.fill: parent
                    visible: g.dialSrc === "" && g.lit3d && !faceGradCv.visible && !g.overMade && !faceMade.active
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width, r = w * 0.5
                        var base = Theme.bg
                        var gr = c.createRadialGradient(w * 0.42, w * 0.38, w * 0.02, w / 2, w / 2, r)
                        gr.addColorStop(0, Qt.lighter(base, g.rich ? 2.2 : 1.6))
                        gr.addColorStop(0.7, base)
                        gr.addColorStop(1, Qt.darker(base, 1.8))
                        c.fillStyle = gr
                        c.beginPath(); c.arc(w / 2, w / 2, r * 0.985, 0, Math.PI * 2); c.fill()
                        var sh = c.createRadialGradient(w / 2, w / 2, r * 0.86, w / 2, w / 2, r)
                        sh.addColorStop(0, Qt.rgba(0, 0, 0, 0)); sh.addColorStop(1, Qt.rgba(0, 0, 0, g.rich ? 0.55 : 0.3))
                        c.fillStyle = sh
                        c.beginPath(); c.arc(w / 2, w / 2, r * 0.985, 0, Math.PI * 2); c.fill()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    Connections { target: Theme; function onChanged() { pcv3.requestPaint() } }
                    Connections { target: g; function onPDepthChanged() { pcv3.requestPaint() } }
                }
                Loader {                      // the dial face made of a material
                    id: faceMade
                    active: g.dialSrc === "" && Made.of(g.cfg, "dface") !== null
                    anchors.fill: parent; anchors.margins: face.width * 0.0075; z: g.lz("pattern") < g.lz("gauge") ? -2 : 49; opacity: g.pBgAmt
                    sourceComponent: Component { MadeOf { cfg: g.cfg; piece: "dface"; radius: width / 2; base: Theme.bg } }
                }
                Loader {                      // a ring round the dial made of a material
                    id: bezelMade
                    active: Made.of(g.cfg, "bezel") !== null
                    anchors.fill: parent
                    sourceComponent: Component { MadeOf { cfg: g.cfg; piece: "bezel"; radius: width / 2; base: g.dimColor } }
                }
                Item {                        // dial background part
                    anchors.fill: parent
                    z: g.lz("pattern") < g.lz("gauge") ? -1 : 50       // S3k: the face pattern below or above the dial drawing
                    visible: g.dialSrc === "" && g.pBg !== "plain"
                    Canvas {
                        readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                        onColourKeyNowChanged: requestPaint()
                        id: pcv4
                        anchors.fill: parent
                        onPaint: {
                            var c = getContext("2d"); c.reset()
                            var w = width, st = w / 12
                            g.paintBg(c, w, w, st)
                        }
                        Component.onCompleted: requestPaint()
                        onWidthChanged: requestPaint()
                        onImageLoaded: requestPaint()                 // S3g: a picture pattern has loaded
                        Connections {
                            target: g
                            function onPatSrcChanged() { pcv4.requestPaint() }
                            function onPatKeyChanged() { pcv4.requestPaint() }
                            function onPicKeyChanged() { pcv4.requestPaint() }
                            function onPBgChanged() { pcv4.requestPaint() }
                            function onPatColorChanged() { pcv4.requestPaint() }
                            function onPBgFitChanged() { pcv4.requestPaint() }
                            function onPBgAmtChanged() { pcv4.requestPaint() }
                            function onMirrorXChanged() { pcv4.requestPaint() }
                            function onBgShapeChanged() { pcv4.requestPaint() }
                        }
                    }
                }
                Canvas {                      // chrome bezel (depth soft / rich)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: pcv5
                    anchors.fill: parent
                    visible: g.pBezel !== "none" && g.lit3d && !bezelMade.active
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width, r = w * 0.5, t = w * (g.pBezel === "double" ? 0.05 : 0.032)
                        var lg = c.createLinearGradient(0, 0, w, w)
                        lg.addColorStop(0, g.chrome(1, g.rich ? 0.95 : 0.7))
                        lg.addColorStop(0.35, g.chrome(0.45, 1))
                        lg.addColorStop(0.65, g.chrome(0.12, 1))
                        lg.addColorStop(1, g.chrome(0.85, g.rich ? 0.9 : 0.6))
                        c.strokeStyle = lg; c.lineWidth = t
                        c.beginPath(); c.arc(w / 2, w / 2, r - t / 2 - w * 0.004, 0, Math.PI * 2); c.stroke()
                        if (g.pBezel === "double") {
                            c.strokeStyle = "" + g.tickColor; c.lineWidth = Math.max(1, w * 0.006)
                            c.beginPath(); c.arc(w / 2, w / 2, r - t - w * 0.02, 0, Math.PI * 2); c.stroke()
                        }
                        c.strokeStyle = Qt.rgba(0, 0, 0, 0.6); c.lineWidth = Math.max(1, w * 0.008)
                        c.beginPath(); c.arc(w / 2, w / 2, r - t - w * 0.004, 0, Math.PI * 2); c.stroke()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    Connections { target: g; function onPBezelChanged() { pcv5.requestPaint() } function onPDepthChanged() { pcv5.requestPaint() } function onTickColorChanged() { pcv5.requestPaint() } }
                }
                Rectangle {                   // bezel part (flat)
                    anchors.fill: parent
                    anchors.margins: face.width * 0.005
                    visible: g.pBezel !== "none" && !g.lit3d && !bezelMade.active
                    radius: width / 2
                    color: "transparent"
                    border.color: g.bezelInk
                    border.width: Math.max(1, face.width * 0.012)
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: face.width * 0.025
                        visible: g.pBezel === "double"
                        radius: width / 2
                        color: "transparent"
                        border.color: g.tickColor
                        border.width: Math.max(1, face.width * 0.006)
                    }
                }

                MadeInk { anchors.fill: parent; cfg: g.cfg; piece: "scale"; mask: marksBox }
                Item {                        // the scale: marks, numbers, red zone and marker
                    id: marksBox
                    anchors.fill: parent
                Repeater {
                    model: (g.dialSrc === "" && g.pScale !== "none" && !g.madeScale) ? g.dTicks : 0   // wedge keeps small ticks
                    delegate: Rectangle {
                        id: tk
                        required property int index
                        readonly property bool major: index % 3 === 0
                        readonly property real pos: index / (g.dTicks - 1)
                        readonly property bool inRed: g.spec.red >= 0
                                                      && pos >= (g.spec.red - g.spec.min) / (g.maxV - g.spec.min)
                        readonly property bool lit: !g.stale && pos <= g.dfrac
                        width: face.width * (g.pScale === "dots" ? (major ? 0.034 : 0.022)
                                             : (g.pScale === "bars" ? 0.034 : (major ? 0.024 : 0.014)))
                        height: g.pScale === "dots" ? width
                                : face.width * (g.pScale === "bars" ? (major ? 0.11 : 0.07) : (major ? 0.085 : 0.05))
                        x: face.width / 2 - width / 2
                        y: face.width * ((g.numOut ? 0.11 : 0.02) - g.markOutBy)        // S3g: the ticks move in when the numbers sit outside them
                        radius: g.pScale === "bars" ? width * 0.15 : width / 2
                        color: lit ? (inRed ? g.redZone : (g.swAlong ? g.fillAt(pos) : g.tickColor))
                                   : (inRed ? Qt.tint(Theme.light ? "#FFFFFF" : "#000000", Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, Theme.light ? 0.28 : 0.35)) : g.dimColor)
                        transform: Rotation {
                            origin.x: tk.width / 2
                            origin.y: face.height / 2 - tk.y
                            angle: g.dA0 + g.dSpan * tk.pos
                        }
                    }
                }
                Canvas {                      // "Instrument marks" and "Raised batons": a printed scale, a mark for every step and finer ones between
                    readonly property string key: [g.gaugeColourKey, g.limKey, g.pScale, g.dNums, g.dA0, g.dSpan, g.spec.min, g.maxV, g.spec.red, g.numOut, g.mirrorX, g.mirrorY, width].join("|")
                    anchors.fill: parent; visible: g.dialSrc === "" && g.madeScale
                    onKeyChanged: requestPaint(); onVisibleChanged: requestPaint(); Component.onCompleted: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset(); if (!visible || width < 12) return
                        var w = width, n = g.dNums, D = Math.PI / 180, sub = w < 130 ? 2 : (n > 9 ? 4 : 5), bat = g.pScale === "baton", ro = w * ((g.numOut ? 0.385 : 0.49) + g.markOutBy), redAt = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / (g.maxV - g.spec.min) : 2
                        function box(a, r0, r1, t, col) { c.save(); c.translate(w / 2, w / 2); c.rotate(a); c.fillStyle = "" + col; c.fillRect(-t / 2, -r0, t, r0 - r1); c.restore() }
                        if (redAt < 1) { c.strokeStyle = "" + g.redZone; c.lineWidth = w * 0.014; c.beginPath(); c.arc(w / 2, w / 2, ro - c.lineWidth / 2, (g.dA0 + g.dSpan * redAt - 90) * D, (g.dA0 + g.dSpan - 90) * D, g.dSpan < 0); c.stroke() }
                        for (var i = 0; i <= n * sub; ++i) {
                            var f = i / (n * sub), a = (g.dA0 + g.dSpan * f) * D, big = i % sub === 0, col = f >= redAt - 1e-6 ? g.redZone : g.tickColor
                            if (!big) { box(a, ro, ro - w * 0.026, Math.max(1, w * 0.0045), col); continue }
                            if (!bat) { box(a, ro, ro - w * 0.05, Math.max(1.4, w * 0.011), col); continue }
                            var t = Math.max(2.5, w * 0.021), L = w * 0.066
                            c.save(); c.translate(w * 0.004, w * 0.006); box(a, ro, ro - L, t, "#8C000000"); c.restore()
                            c.save(); c.translate(w / 2, w / 2); c.rotate(a); var up = Math.cos(a + 0.6) > 0
                            c.fillStyle = "" + Qt.lighter(col, up ? 1.5 : 0.9); c.fillRect(-t / 2, -ro, t / 2, L); c.fillStyle = "" + Qt.darker(col, up ? 1.5 : 1.05); c.fillRect(0, -ro, t / 2, L); c.restore()
                        }
                        var nf = "bold " + Math.round(Math.max(6, w * (n > 9 ? 0.07 : 0.088) * g.numSz)) + "px \"" + g.fam + "\""; g.numBegin()
                        for (i = 0; i <= n; ++i) {
                            var v = g.spec.min + i * (g.maxV - g.spec.min) / n, b = (g.dA0 + g.dSpan * i / n) * D, rr = (g.numOut ? w * 0.44 : w * (bat ? 0.355 : 0.37)) + g.numOutBy * w, s = g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v)
                            g.numText(c, null, w / 2 + Math.sin(b) * rr + g.numDx * w, w / 2 - Math.cos(b) * rr + g.numDy * w, s, { font: nf, col: "" + (i / n >= redAt - 1e-6 ? g.redZone : g.labelColor), sh: bat ? w * 0.004 : 0 })
                        }
                        g.numEnd()
                    }
                }
                Rectangle {                   // the extra marker on the dial
                    id: dMark
                    visible: g.dialSrc === "" && g.markFrac >= 0
                    width: face.width * 0.03; height: face.width * 0.13
                    x: face.width / 2 - width / 2
                    y: face.width * (g.numOut ? 0.1 : 0.01)
                    radius: width / 2
                    color: g.markColor
                    transform: Rotation {
                        origin.x: dMark.width / 2
                        origin.y: face.height / 2 - dMark.y
                        angle: g.dA0 + g.dSpan * g.markFrac
                    }
                }
                Canvas {                      // "Big numbers + red wedge": the red zone as a solid block (VW / Audi look)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: pcv6
                    anchors.fill: parent
                    visible: g.dialSrc === "" && g.pScale === "wedge" && g.spec.red >= 0
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width, rs = (g.spec.red - g.spec.min) / (g.maxV - g.spec.min)
                        var a0 = (g.dA0 + g.dSpan * rs - 90) * Math.PI / 180, a1 = (g.dA0 + g.dSpan - 90) * Math.PI / 180
                        c.fillStyle = "" + g.redZone
                        c.beginPath(); c.arc(w / 2, w / 2, w * 0.475, a0, a1); c.arc(w / 2, w / 2, w * 0.36, a1, a0, true); c.closePath(); c.fill()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    Connections { target: g; function onPScaleChanged() { pcv6.requestPaint() } function onRedZoneChanged() { pcv6.requestPaint() } function onLimKeyChanged() { pcv6.requestPaint() } function onStyleKeyChanged() { pcv6.requestPaint() } }
                }
                Item { parent: g.numsFree ? numHold : marksBox; anchors.fill: parent
                Repeater {                    // "Ticks + numbers"
                    model: (g.dialSrc === "" && (g.pScale === "numbers" || g.pScale === "wedge")) ? g.dNums + 1 : 0
                    delegate: Text {
                        id: nm
                        required property int index
                        transform: Scale { origin.x: nm.width / 2; origin.y: nm.height / 2; xScale: g.mirrorX; yScale: g.mirrorY }
                        readonly property real a: (g.dA0 + g.dSpan * index / g.dNums) * Math.PI / 180
                        readonly property real v: g.spec.min + index * (g.maxV - g.spec.min) / g.dNums
                        width: face.width * 0.16; height: face.width * 0.1
                        x: face.width / 2 + Math.sin(a) * face.width * ((g.numOut ? 0.455 : 0.33) + g.numOutBy) - width / 2 + g.numDx * face.width      // S3g: outside the ticks
                        y: face.width / 2 - Math.cos(a) * face.width * ((g.numOut ? 0.455 : 0.33) + g.numOutBy) - height / 2 + g.numDy * face.width
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: Math.max(6, face.width * (g.pScale === "wedge" ? 0.1 : 0.07) * g.numSz)
                        font.bold: g.pScale === "wedge"; font.family: g.fam
                        text: g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v)
                        color: g.labelColor
                    }
                }
                }
                }
                Item { id: numHold; anchors.fill: parent                 // the numbers, while the marks are made of a material and they are not
                       Loader { anchors.fill: parent; active: g.numsFree && g.madeScale; sourceComponent: Component { GaugeNums { g: base_ } } } }

                MadeInk { anchors.fill: parent; cfg: g.cfg; piece: "ring"; mask: formCv; visible: g.dialRing; opacity: g.flash }
                Canvas {                      // "Filled ring": the scale fills behind the needle; "Marker": an arrow rides round the scale instead of a needle
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: formCv
                    anchors.fill: parent
                    opacity: g.flash
                    visible: g.dialRing || g.pDialForm === "marker"
                    readonly property string key: [g.pDialForm, width, g.dialRing || g.pDialForm === "marker" ? Math.round(g.dfrac * 1000) : 0, g.stale, "" + g.mainColor, g.swKey, g.pScale, g.numOut, g.limKey].join("|")
                    onKeyChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        if (!visible || g.stale || width < 8) return
                        var w = width, D = Math.PI / 180, a0 = (g.dA0 - 90) * D, sp = g.dSpan * D
                        // just inside the ticks: under their inner ends, and clear of numbers that sit inside
                        var r = w * (g.numOut ? 0.27 : 0.36), lw = w * 0.035
                        if (g.dialRing) {
                            if (g.numsIn) r = w * 0.245
                            GS.draw(c, Qt, g, GS.arcLine(w / 2, w / 2, r, a0, sp), lw * (g.pDialForm === "ring" ? 1 : 1.25), g.pDialForm === "ring" ? "even" : g.pDialForm.slice(4))
                        } else {
                            var a = a0 + sp * g.dfrac, ro = w * (g.numOut ? 0.33 : 0.405), h = w * 0.075, hw = w * 0.034
                            if (g.numsIn) { ro = w * 0.26 }
                            c.save(); c.translate(w / 2, w / 2); c.rotate(a)
                            c.fillStyle = "" + g.needleColor; c.beginPath(); c.moveTo(ro, 0); c.lineTo(ro - h, -hw); c.lineTo(ro - h, hw); c.closePath(); c.fill()
                            c.restore()
                        }
                    }
                }

                Image {                       // needle from the theme folder (if any)
                    id: needleImg
                    anchors.fill: parent
                    visible: g.needleSrc !== "" && g.pDialForm !== "marker"
                    source: g.needleSrc
                    sourceSize.width: width
                    sourceSize.height: height
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    cache: false
                    opacity: g.flash
                    // S3g: size and pivot offset (Style tab > Pictures > Needle), then the turn with the value
                    transform: [ Scale { origin.x: needleImg.width / 2; origin.y: needleImg.height / 2; xScale: g.pv("needle", "s", 1); yScale: g.pv("needle", "s", 1) },
                                 Translate { x: g.pv("needle", "x", 0) * needleImg.width; y: g.pv("needle", "y", 0) * needleImg.height },
                                 Rotation { origin.x: needleImg.width / 2 + g.pv("needle", "x", 0) * needleImg.width
                                            origin.y: needleImg.height / 2 + g.pv("needle", "y", 0) * needleImg.height
                                            angle: g.dA0 + g.dSpan * g.dfrac + g.pv("needle", "r", 0) } ]
                }

                MadeOf {                      // the needle made of a material: drawn once, then turned
                    id: needleMade
                    cfg: g.cfg; piece: "needle"; anchors.fill: parent; mask: needleCv; base: g.needleColor; z: 1
                    visible: on && g.needleSrc === "" && g.pDialForm !== "marker"; opacity: g.flash
                    transform: Rotation { origin.x: needleMade.width / 2; origin.y: needleMade.height / 2; angle: g.dA0 + g.dSpan * g.dfrac }
                }
                Canvas {                      // built-in needle (shape from the "needle" part, glow from the "glow" part)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: needleCv
                    visible: g.needleSrc === "" && g.pDialForm !== "marker"
                    anchors.fill: parent
                    opacity: g.flash
                    readonly property bool made: needleMade.on && Config.shaderMask      // only its outline: the material does the rest
                    onMadeChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width, cx = w / 2, cy = w / 2, L = w * Math.max(g.needleOut, g.needleIn + 0.03), k = g.pNeedle
                        var col = g.needleColor
                        var lw = k === "bar" ? w * 0.04 : (k === "line" ? w * 0.014 : w * 0.02)
                        var tail = g.needleIn > 0 ? -w * g.needleIn : w * 0.04       // S3g: a needle that starts away from the centre has no tail
                        function body(width_, a, cc) {
                            if (!cc) cc = col
                            c.strokeStyle = Qt.rgba(cc.r, cc.g, cc.b, a)
                            c.lineWidth = width_
                            c.lineCap = k === "bar" ? "butt" : "round"
                            c.beginPath(); c.moveTo(cx, cy + tail); c.lineTo(cx, cy - L); c.stroke()
                        }
                        if (g.lit3d && !g.solidNeedle && !made) {        // drop shadow under the needle
                            c.save(); c.translate(w * 0.012, w * 0.018)
                            c.strokeStyle = Qt.rgba(0, 0, 0, g.rich ? 0.5 : 0.3); c.lineWidth = lw * 1.3; c.lineCap = "round"
                            c.beginPath(); c.moveTo(cx, cy + tail); c.lineTo(cx, cy - L); c.stroke()
                            c.restore()
                        }
                        var gl = g.pGlow
                        if (gl !== "off" && !made) {
                            var m = gl === "strong" ? [3, 0.30, 6, 0.15, 9, 0.07] : [2.5, 0.18, 4, 0.08]
                            for (var i = m.length - 2; i >= 0; i -= 2)
                                body(lw * m[i], m[i + 1], g.glowColor)
                        }
                        if (k === "blade") {
                            c.fillStyle = Qt.rgba(col.r, col.g, col.b, 1)
                            c.beginPath(); c.moveTo(cx, cy - L); c.lineTo(cx - w * 0.024, cy + tail); c.lineTo(cx + w * 0.024, cy + tail)
                            c.closePath(); c.fill()
                        } else if (k === "arrow") {
                            c.strokeStyle = Qt.rgba(col.r, col.g, col.b, 1); c.lineWidth = lw; c.lineCap = "round"
                            c.beginPath(); c.moveTo(cx, cy + tail); c.lineTo(cx, cy - L * 0.78); c.stroke()
                            c.fillStyle = c.strokeStyle
                            c.beginPath(); c.moveTo(cx, cy - L); c.lineTo(cx - w * 0.04, cy - L * 0.74); c.lineTo(cx + w * 0.04, cy - L * 0.74)
                            c.closePath(); c.fill()
                        } else if (g.solidNeedle) {                  // made ones: two facets, lit from the left, with a shadow
                            var ty = g.needleIn > 0 ? -w * g.needleIn : k === "tail" ? w * 0.13 : w * 0.05, y1 = cy - L, y0 = cy + ty, hw = w * (k === "sword" ? 0.021 : k === "leaf" ? 0.026 : k === "open" ? 0.024 : 0.017)
                            var pts = k === "sword" ? [[0.5, y0], [1, cy - L * 0.72], [0, y1]] : k === "leaf" ? [[0.35, y0], [0.35, cy - L * 0.1], [1, cy - L * 0.55], [0, y1]]
                                    : k === "tail" ? [[2.0, y0], [1.6, cy + w * 0.055], [1, cy + w * 0.035], [0.22, y1]] : [[1, y0], [1, cy - L * 0.80], [0, y1]]
                            function side(s, dx, dy) { c.beginPath(); c.moveTo(cx + dx, y0 + dy); pts.forEach(function (q) { c.lineTo(cx + dx + s * q[0] * hw, q[1] + dy) }); c.closePath() }
                            c.fillStyle = "rgba(0,0,0,0.20)"; for (var sh = made ? 9 : 1; sh <= 3; ++sh) { side(-1, w * 0.006 * sh, w * 0.008 * sh); c.fill(); side(1, w * 0.006 * sh, w * 0.008 * sh); c.fill() }
                            c.fillStyle = "" + Qt.lighter(col, 1.45); side(-1, 0, 0); c.fill(); c.fillStyle = "" + Qt.darker(col, 1.45); side(1, 0, 0); c.fill()
                            if (k === "open") { c.globalCompositeOperation = "destination-out"; c.fillStyle = "#000000"; c.beginPath(); c.moveTo(cx - hw * 0.45, cy - L * 0.25); c.lineTo(cx + hw * 0.45, cy - L * 0.25); c.lineTo(cx + hw * 0.45, cy - L * 0.74); c.lineTo(cx, cy - L * 0.84); c.lineTo(cx - hw * 0.45, cy - L * 0.74); c.closePath(); c.fill(); c.globalCompositeOperation = "source-over" }
                        } else if (k === "glow" && !made) {
                            body(lw * 2.2, 0.35)
                            body(lw, 1)
                            c.strokeStyle = Qt.rgba(1, 1, 1, 0.55); c.lineWidth = Math.max(1, lw * 0.35); c.lineCap = "round"
                            c.beginPath(); c.moveTo(cx, cy + (g.needleIn > 0 ? tail : 0)); c.lineTo(cx, cy - L * 0.97); c.stroke()
                        } else {
                            body(lw, 1)
                        }
                        if (g.rich && k !== "glow" && !g.solidNeedle) { // specular highlight along the needle
                            c.strokeStyle = Qt.rgba(1, 1, 1, 0.35); c.lineWidth = Math.max(1, lw * 0.3); c.lineCap = "round"
                            c.beginPath(); c.moveTo(cx - lw * 0.15, cy + (g.needleIn > 0 ? tail : 0)); c.lineTo(cx - lw * 0.15, cy - L * 0.95); c.stroke()
                        }
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    Connections {
                        target: g
                        function onNeedleColorChanged() { needleCv.requestPaint() }
                        function onPNeedleChanged() { needleCv.requestPaint() }
                        function onPGlowChanged() { needleCv.requestPaint() }
                        function onGlowColorChanged() { needleCv.requestPaint() }
                        function onPDepthChanged() { needleCv.requestPaint() }
                        function onNeedleInChanged() { needleCv.requestPaint() } function onNeedleOutChanged() { needleCv.requestPaint() }
                    }
                    transform: Rotation {
                        origin.x: needleCv.width / 2
                        origin.y: needleCv.height / 2
                        angle: g.dA0 + g.dSpan * g.dfrac
                    }
                }
                Image {                       // S3g: a ring picture (bezel / scale ring) over the face and needle; it does not turn
                    id: ringImg
                    anchors.fill: parent
                    visible: g.ringSrc !== ""
                    source: g.ringSrc
                    sourceSize.width: width; sourceSize.height: height
                    fillMode: Image.PreserveAspectFit
                    smooth: true; cache: false
                    z: g.ringUnder ? -1 : 2
                    transform: [ Scale { origin.x: ringImg.width / 2; origin.y: ringImg.height / 2; xScale: g.pv("ring", "s", 1); yScale: g.pv("ring", "s", 1) },
                                 Rotation { origin.x: ringImg.width / 2; origin.y: ringImg.height / 2; angle: g.pv("ring", "r", 0) },
                                 Translate { x: g.pv("ring", "x", 0) * ringImg.width; y: g.pv("ring", "y", 0) * ringImg.height } ]
                }
                MadeOf { cfg: g.cfg; piece: "cap"; anchors.centerIn: parent; width: face.width * 0.13; height: width; radius: width / 2; base: g.hubColor; z: 3; visible: on && g.pDialForm !== "marker" }
                Canvas {                      // domed hub cap (depth soft / rich)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    id: pcv7
                    visible: g.needleSrc === "" && (g.lit3d || g.solidNeedle) && g.pDialForm !== "marker"
                    anchors.centerIn: parent
                    width: face.width * 0.1; height: width
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var r = width / 2
                        var gr = c.createRadialGradient(r * 0.7, r * 0.6, r * 0.05, r, r, r)
                        gr.addColorStop(0, Qt.rgba(1, 1, 1, 0.9)); gr.addColorStop(0.35, g.hubColor); gr.addColorStop(1, Qt.darker(g.hubColor, 2.2))
                        c.fillStyle = gr
                        c.beginPath(); c.arc(r, r, r * 0.95, 0, Math.PI * 2); c.fill()
                        c.strokeStyle = Qt.rgba(0, 0, 0, 0.5); c.lineWidth = 1
                        c.beginPath(); c.arc(r, r, r * 0.95, 0, Math.PI * 2); c.stroke()
                    }
                    Component.onCompleted: requestPaint()
                    Connections { target: g; function onHubColorChanged() { pcv7.requestPaint() } }
                }
                Rectangle {
                    visible: g.needleSrc === "" && !g.lit3d && !g.solidNeedle && g.pDialForm !== "marker"
                    width: face.width * 0.09
                    height: width
                    radius: width / 2
                    anchors.centerIn: parent
                    color: Theme.bg
                    border.color: g.hubColor
                    border.width: Math.max(1, face.width * 0.01)
                }

                FitText {
                    visible: g.tVal
                    scale: g.tScale
                    offX: g.tDx * g.width; offY: g.tDy * g.height
                    // S3u: narrower when the scale numbers sit inside the ticks, so it clears the end numbers
                    x: face.width * (0.5 - g.dialTextW / 2); y: face.height * 0.60
                    width: face.width * g.dialTextW; height: face.height * (g.numsIn ? 0.14 : 0.17)
                    horizontalAlignment: Text.AlignHCenter
                    font.bold: true
                    text: g.valueText
                    color: g.valueColor
                }
                FitText {
                    isLabel: true
                    visible: g.tLab
                    scale: g.tScale
                    offX: g.tDx * g.width; offY: g.tDy * g.height
                    x: face.width * (0.5 - g.dialTextW / 2); y: face.height * 0.78
                    width: face.width * g.dialTextW; height: face.height * 0.09
                    horizontalAlignment: Text.AlignHCenter
                    text: g.labelOut + " " + g.labUnit
                    color: g.labelColor
                }
                Canvas {                      // glass glare across the top of the dial (depth rich)
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    anchors.fill: parent
                    visible: g.rich
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        var w = width
                        c.save(); c.beginPath(); c.arc(w / 2, w / 2, w * 0.47, 0, Math.PI * 2); c.clip()
                        var lg = c.createLinearGradient(0, 0, 0, w * 0.55)
                        lg.addColorStop(0, Qt.rgba(1, 1, 1, 0.2)); lg.addColorStop(1, Qt.rgba(1, 1, 1, 0))
                        c.fillStyle = lg
                        c.beginPath(); c.ellipse(w * 0.1, -w * 0.22, w * 0.8, w * 0.72); c.fill()
                        c.restore()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                }
                Canvas {                      // screen texture part
                    readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                    onColourKeyNowChanged: requestPaint()
                    anchors.fill: parent
                    visible: g.pTexture === "scan"
                    onPaint: {
                        var c = getContext("2d"); c.reset()
                        c.save(); c.beginPath(); c.arc(width / 2, height / 2, width * 0.5, 0, Math.PI * 2); c.clip()
                        c.fillStyle = g.wash(g.texInk, 0.22)
                        for (var y = 0; y < height; y += 3) c.fillRect(0, y, width, 1)
                        c.restore()
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    onVisibleChanged: requestPaint()
                }
            }
        }
    }
    // ---------------------------------------------------------------- arc (modern open ring)
    Component {
        id: arcC
        Item {
            id: arcRoot
            readonly property real d: Math.min(width, height)
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: cv
                anchors.centerIn: parent
                width: arcRoot.d; height: arcRoot.d
                property int litN: -1
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var lw = width * 0.085 * g.segW, r = Math.max(lw, width * 0.5 - lw / 2 - width * 0.03), cx = width / 2, cy = height / 2
                    var a0 = Math.PI * 0.75, sweep = Math.PI * 1.5
                    if (g.pArcv !== "solid") { GS.draw(c, Qt, g, GS.arcLine(cx, cy, r, a0, sweep), lw, g.pArcv); return }
                    if (g.segN > 0) {                              // S3g: a segmented ring
                        var nS = g.segN, rsS = g.spec.red >= 0 ? (g.spec.red - g.spec.min) / (g.maxV - g.spec.min) : 2
                        c.lineCap = "butt"; c.lineWidth = lw
                        for (var si = 0; si < nS; ++si) {
                            var t0 = si / nS, t1 = (si + 1) / nS, half = g.segGap / nS / 2
                            var inR = t1 > rsS + 1e-6, lit = !g.stale && t1 - 0.5 / nS <= g.dfrac
                            c.strokeStyle = lit ? "" + (inR ? g.segRed : (g.swAlong ? g.fillAt((t0 + t1) / 2) : g.mainColor))
                                                : (inR ? Qt.rgba(g.segRed.r, g.segRed.g, g.segRed.b, 0.35) : "" + g.dimColor)
                            c.beginPath(); c.arc(cx, cy, r, a0 + sweep * (t0 + half), a0 + sweep * (t1 - half)); c.stroke()
                        }
                        if (g.markFrac >= 0) {
                            c.strokeStyle = "" + g.markColor; c.lineWidth = lw * 1.5
                            c.beginPath(); c.arc(cx, cy, r, a0 + sweep * g.markFrac - 0.03, a0 + sweep * g.markFrac + 0.03); c.stroke()
                        }
                        return
                    }
                    c.lineCap = "round"; c.lineWidth = lw
                    c.strokeStyle = "" + g.dimColor
                    c.beginPath(); c.arc(cx, cy, r, a0, a0 + sweep); c.stroke()
                    if (g.spec.red >= 0) {                          // red zone, faint
                        var rs = (g.spec.red - g.spec.min) / (g.maxV - g.spec.min)
                        c.strokeStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.35)
                        c.beginPath(); c.arc(cx, cy, r, a0 + sweep * rs, a0 + sweep); c.stroke()
                    }
                    if (g.markFrac >= 0) {
                        c.strokeStyle = "" + g.markColor; c.lineCap = "butt"; c.lineWidth = lw * 1.5
                        c.beginPath(); c.arc(cx, cy, r, a0 + sweep * g.markFrac - 0.03, a0 + sweep * g.markFrac + 0.03); c.stroke()
                        c.lineCap = "round"
                    }
                    if (g.dfrac > 0.003 && g.glowOn) {             // S3u: the glow: soft wider strokes along the lit part
                        var gm = g.glowColor, gs = g.pGlow === "strong" ? 1 : 0.6
                        for (var gi = 3; gi >= 1; --gi) {
                            c.lineWidth = lw * (1 + gi * (g.pGlow === "strong" ? 0.7 : 0.45))
                            c.strokeStyle = Qt.rgba(gm.r, gm.g, gm.b, gs * (0.06 + 0.05 * (3 - gi)))
                            c.beginPath(); c.arc(cx, cy, r, a0, a0 + sweep * g.dfrac); c.stroke()
                        }
                        c.lineWidth = lw
                    }
                    if (g.dfrac > 0.003) {
                        if (g.swAlong) g.strokeArcAlong(c, cx, cy, r, a0, sweep, g.dfrac, lw, false)
                        else {
                            c.strokeStyle = "" + g.mainColor
                            c.beginPath(); c.arc(cx, cy, r, a0, a0 + sweep * g.dfrac); c.stroke()
                        }
                    }
                    GS.peak(c, g, GS.arcLine(cx, cy, r, a0, sweep), lw)
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                Connections {
                    target: g
                    // S3g: a segmented ring only repaints when a segment lights or goes out
                    function onDfracChanged() { var sg = g.segN > 0 && g.pArcv === "solid", k = sg ? Math.floor(g.dfrac * g.segN + 0.5) : -1
                                                if (!sg || k !== cv.litN) { cv.litN = k; cv.requestPaint() } }
                    function onLimKeyChanged() { cv.requestPaint() }
                    function onMainColorChanged() { cv.requestPaint() }
                    function onSwKeyChanged() { cv.litN = -1; cv.requestPaint() }
                    function onGlowColorChanged() { cv.requestPaint() } function onGlowOnChanged() { cv.requestPaint() }
                    function onStaleChanged() { cv.requestPaint() }
                    function onSegKeyChanged() { cv.litN = -1; cv.requestPaint() }              // S3g: segments
                    function onStyleKeyChanged() { cv.litN = -1; cv.requestPaint() }
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: (arcRoot.width - arcRoot.d) / 2 + arcRoot.d * 0.2; y: (arcRoot.height - arcRoot.d) / 2 + arcRoot.d * 0.33
                width: arcRoot.d * 0.6; height: arcRoot.d * 0.24
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: (arcRoot.width - arcRoot.d) / 2 + arcRoot.d * 0.25; y: (arcRoot.height - arcRoot.d) / 2 + arcRoot.d * 0.58
                width: arcRoot.d * 0.5; height: arcRoot.d * 0.1
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // ---------------------------------------------------------------- segments (shift-light / LED bar)

    // ---------------------------------------------------------------- vbar (upright thermometer)

    // ---------------------------------------------------------------- spark (last 60 seconds)
    Component {
        id: sparkC
        Item {
            id: spRoot
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; top: parent.top }
                width: parent.width * 0.5; height: parent.height * 0.26
                text: g.labelOut
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { right: parent.right; top: parent.top }
                width: parent.width * 0.5; height: parent.height * 0.34
                horizontalAlignment: Text.AlignRight
                font.bold: true
                text: g.valueText + " " + g.unitText
                color: g.valueColor
            }
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: scv
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.62
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var a = g.hist, n = a.length
                    c.strokeStyle = "" + g.dimColor; c.lineWidth = 1
                    c.beginPath(); c.moveTo(0, height - 0.5); c.lineTo(width, height - 0.5); c.stroke()
                    if (n < 2) return
                    var lo = g.spec.min, hi = g.maxV, step = width / 119
                    var x0 = width - (n - 1) * step
                    function yy(v) { return height - Math.max(0, Math.min(1, (v - lo) / (hi - lo))) * (height - 3) - 1 }
                    var k = g.pGraph, lw = Math.max(2, height * 0.04), mc = g.mainColor, redV = g.spec.red, i, x, y
                    function colOf(v) { return "" + (redV >= 0 && v > redV ? g.segRed : (g.swAlong ? g.fillAt((v - lo) / (hi - lo)) : mc)) }
                    if (k === "band") {                         // the normal range as a soft band, the danger line on top
                        var yT = redV >= 0 ? yy(redV) : 0, yB = g.spec.low >= 0 ? yy(g.spec.low) : height - 1
                        c.fillStyle = Qt.rgba(g.scaleMarks.r, g.scaleMarks.g, g.scaleMarks.b, 0.18); c.fillRect(0, yT, width, yB - yT)
                        if (redV >= 0) { c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.7); c.fillRect(0, yT - 1, width, Math.max(1, lw * 0.4)) }
                    }
                    if (["bars", "dots", "mirror", "heat", "stems", "fan"].indexOf(k) >= 0) {     // the last minute in slots: each shows the average of its samples
                        var slots = Math.max(8, Math.min(40, Math.floor(width / Math.max(5, height * 0.09)))), sw = width / slots
                        for (var q = 0; q < slots; ++q) {
                            var a0 = Math.floor(120 * q / slots) - (120 - n), a1 = Math.floor(120 * (q + 1) / slots) - (120 - n), sum = 0, cnt = 0
                            for (i = Math.max(0, a0); i < Math.min(n, a1); ++i) if (a[i] >= lo || lo < 0) { sum += a[i]; ++cnt }
                            if (cnt === 0) continue
                            var v = sum / cnt; c.fillStyle = colOf(v); y = yy(v)
                            if (k === "heat") { c.save(); c.globalAlpha = 0.12 + 0.88 * Math.max(0, Math.min(1, (v - lo) / (hi - lo))); c.fillRect(q * sw, height * 0.18, sw + 0.6, height * 0.64); c.restore() }
                            else if (k === "fan") { c.save(); c.globalAlpha = 0.15 + 0.85 * (q + 1) / slots; c.fillRect(q * sw + sw * 0.08, y, sw * 0.84, height - y); c.restore() }
                            else if (k === "stems") { c.fillRect((q + 0.5) * sw - 0.75, y, 1.5, height - y); c.beginPath(); c.arc((q + 0.5) * sw, Math.max(sw * 0.3, y), Math.min(sw * 0.3, height * 0.06), 0, Math.PI * 2); c.fill() }
                            else if (k === "bars") c.fillRect(q * sw + sw * 0.14, y, sw * 0.72, height - y)
                            else if (k === "mirror") { var hh = Math.max(1.5, (height - y) / 2); c.fillRect(q * sw + sw * 0.2, height / 2 - hh, sw * 0.6, hh * 2) }
                            else { c.beginPath(); c.arc((q + 0.5) * sw, Math.max(sw * 0.3, Math.min(height - sw * 0.3, y)), Math.min(sw * 0.34, height * 0.07), 0, Math.PI * 2); c.fill() }
                        }
                        return
                    }
                    function trace(close) {
                        var started = false, px = 0, py = 0, sx = 0
                        c.beginPath()
                        for (i = 0; i < n; ++i) {
                            if (a[i] < 0 && lo >= 0) { if (started && close) { c.lineTo(px, height); c.lineTo(sx, height); c.closePath() } started = false; continue }     // stale sample: break the line
                            x = x0 + i * step; y = yy(a[i])
                            if (k === "steps") { if (i % 6 !== 0 && i !== n - 1) { continue } }
                            if (!started) { c.moveTo(x, y); started = true; sx = x } else { if (k === "steps") c.lineTo(x, py); c.lineTo(x, y) }
                            px = x; py = y
                        }
                        if (started && close) { c.lineTo(px, height); c.lineTo(sx, height); c.closePath() }
                        return [px, py]
                    }
                    if (k === "area") {
                        trace(true)
                        var gr = c.createLinearGradient(0, 0, 0, height)
                        gr.addColorStop(0, Qt.rgba(mc.r, mc.g, mc.b, 0.55)); gr.addColorStop(1, Qt.rgba(mc.r, mc.g, mc.b, 0.05)); c.fillStyle = gr; c.fill()
                    }
                    c.lineWidth = k === "area" ? lw * 0.7 : lw; c.lineJoin = k === "steps" ? "miter" : "round"
                    if (g.swAlong) { var sg = c.createLinearGradient(0, height, 0, 0); for (i = 0; i <= 6; ++i) sg.addColorStop(i / 6, "" + g.fillAt(i / 6)); c.strokeStyle = sg }
                    else c.strokeStyle = "" + mc
                    var end = trace(false); c.stroke()
                    if (k === "band" || k === "area") { c.fillStyle = "" + mc; c.beginPath(); c.arc(Math.min(width - lw * 1.2, end[0]), Math.max(lw * 1.2, end[1]), lw * 1.2, 0, Math.PI * 2); c.fill() }     // where it is now
                }
                Connections { target: g; function onHistChanged() { scv.requestPaint() } function onStyleKeyChanged() { scv.requestPaint() } function onSwKeyChanged() { scv.requestPaint() } function onLimKeyChanged() { scv.requestPaint() } }
                onWidthChanged: requestPaint()
            }
        }
    }

    // ---------------------------------------------------------------- minimal (thin, text first)
    Component {
        id: minC
        Item {
            id: mnRoot
            readonly property real inX: g.pMin === "side" ? width * 0.08 : (g.pMin === "corner" ? width * 0.09 : g.pMin === "frame" ? Math.min(width, height) * 0.13 : 0)
            readonly property bool mid: g.pMin === "corner"
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: mnRoot.mid ? parent.width * 0.2 : mnRoot.inX; y: mnRoot.mid ? parent.height * 0.1 : g.pMin === "frame" ? parent.height * 0.09 : 0
                width: parent.width * 0.6; height: parent.height * (mnRoot.mid ? 0.17 : 0.22)
                horizontalAlignment: mnRoot.mid ? Text.AlignHCenter : Text.AlignLeft
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: mnRoot.inX; width: parent.width - 2 * x
                y: parent.height * (mnRoot.mid ? 0.3 : (g.pMin === "tape" ? 0.2 : 0.25)); height: parent.height * (g.pMin === "tape" ? 0.42 : 0.5)
                horizontalAlignment: mnRoot.mid ? Text.AlignHCenter : Text.AlignLeft
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            Rectangle {
                visible: g.pMin === "under"
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(2, parent.height * 0.03)
                color: g.dimColor
                Item {                                 // S3t: clipped, so a colour sweep painted along stays put
                    width: parent.width * g.dfrac
                    height: parent.height
                    clip: true
                    Rectangle {
                        width: parent.parent.width; height: parent.height
                        color: g.mainColor
                        gradient: g.swAlong ? swGrad : null
                        Gradient {
                            id: swGrad
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: g.fillAt(0) }
                            GradientStop { position: 0; color: g.fillAt(0) }
                            GradientStop { position: 0.25; color: g.fillAt(0.25) }
                            GradientStop { position: 0.5; color: g.fillAt(0.5) }
                            GradientStop { position: 0.75; color: g.fillAt(0.75) }
                            GradientStop { position: 1; color: g.fillAt(1) }
                            GradientStop { position: 1; color: g.fillAt(1) }
                        }
                    }
                }
            }
            Canvas {                                       // the other ways to show the level: beside, brackets, a dot, a moving tape
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                anchors.fill: parent
                visible: g.pMin !== "under"
                readonly property string key: [g.pMin, width, height, Math.round(g.dfrac * 1000), g.stale, g.limKey, g.swKey, g.pPeak].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height, f = g.stale ? 0 : g.dfrac, k = g.pMin, t
                    if (w < 8 || h < 8) return
                    var now = "" + (g.swOn ? g.fillAt(f) : g.mainColor)
                    if (k === "side") {
                        t = Math.max(3, w * 0.022); c.fillStyle = "" + g.dimColor; c.fillRect(0, 0, t, h)
                        c.fillStyle = now; c.fillRect(0, h - h * f, t, h * f)
                    } else if (k === "corner") {                // corner brackets that light up in turn, clockwise from the bottom left
                        t = Math.max(2, h * 0.03); var a = Math.min(w, h) * 0.2, o = t / 2
                        var C = [[[o, h - a], [o, h - o], [a, h - o]], [[o, a], [o, o], [a, o]], [[w - a, o], [w - o, o], [w - o, a]], [[w - o, h - a], [w - o, h - o], [w - a, h - o]]]
                        c.lineWidth = t; c.lineCap = "butt"; c.lineJoin = "miter"
                        for (var i = 0; i < 4; ++i) {
                            c.strokeStyle = !g.stale && f > i / 4 + 0.001 ? now : "" + g.dimColor
                            c.beginPath(); c.moveTo(C[i][0][0], C[i][0][1]); c.lineTo(C[i][1][0], C[i][1][1]); c.lineTo(C[i][2][0], C[i][2][1]); c.stroke()
                        }
                    } else if (k === "blocks") {
                        var bn = Math.max(6, Math.min(24, Math.round(w / Math.max(6, h * 0.12)))), bh = h * 0.13
                        for (var bi = 0; bi < bn; ++bi) { var bm = (bi + 0.5) / bn; c.fillStyle = !g.stale && bm <= f + 1e-6 ? "" + (g.swAlong ? g.fillAt(bm) : g.mainColor) : "" + g.dimColor; c.fillRect(w * bi / bn, h - bh, w / bn * 0.74, bh) }
                    } else if (k === "frame") {                 // a line round the edge that grows clockwise from the bottom left
                        t = Math.max(2, h * 0.03); var o2 = t / 2, FW = w - t, FH = h - t, tot = 2 * (FW + FH), go = tot * f, S2 = [[o2, h - o2], [o2, o2], [w - o2, o2], [w - o2, h - o2], [o2, h - o2]]
                        c.lineWidth = t; c.lineJoin = "miter"; c.strokeStyle = "" + g.dimColor; c.strokeRect(o2, o2, FW, FH)
                        c.strokeStyle = now; c.beginPath(); c.moveTo(S2[0][0], S2[0][1])
                        for (var si = 1; si < 5 && go > 0; ++si) { var len = si % 2 ? FH : FW, pr = Math.min(1, go / len); c.lineTo(S2[si - 1][0] + (S2[si][0] - S2[si - 1][0]) * pr, S2[si - 1][1] + (S2[si][1] - S2[si - 1][1]) * pr); go -= len }
                        c.stroke()
                    } else if (k === "scale") {                 // a ruler with a pointer above it
                        var by = h * 0.995, mh = h * 0.16
                        for (var mi = 0; mi <= 20; ++mi) { var mu = mi / 20, big = mi % 5 === 0, red = g.spec.red >= 0 && g.spec.min + mu * (g.maxV - g.spec.min) >= g.spec.red - 1e-6; c.fillStyle = "" + (red ? g.redZone : big ? g.labelColor : g.dimColor); c.fillRect(mu * (w - 2), by - mh * (big ? 1 : 0.55), Math.max(1, big ? 2 : 1), mh * (big ? 1 : 0.55)) }
                        if (!g.stale) { var pr2 = h * 0.05, px = Math.max(pr2, Math.min(w - pr2, f * w)); c.fillStyle = now; c.beginPath(); c.moveTo(px, by - mh * 1.05); c.lineTo(px - pr2, by - mh * 1.05 - pr2 * 1.5); c.lineTo(px + pr2, by - mh * 1.05 - pr2 * 1.5); c.closePath(); c.fill() }
                    } else if (k === "dot") {
                        var r = Math.max(3, h * 0.055), y = h - r
                        c.fillStyle = "" + g.dimColor; c.fillRect(0, y - Math.max(1, r * 0.18), w, Math.max(2, r * 0.36))
                        if (!g.stale) { c.fillStyle = now; c.beginPath(); c.arc(r + (w - 2 * r) * f, y, r, 0, Math.PI * 2); c.fill() }
                    } else if (k === "tape") {                  // the scale slides past a fixed pointer, as an aircraft's speed tape does
                        var span = g.maxV - g.spec.min, th = h * 0.3, top = h - th, v = g.spec.min + span * f, view = span * 0.4
                        var st = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000].filter(function (q) { return view / q <= 6 })[0] || span / 5
                        if (view < 4) st = view / 4
                        c.save(); c.beginPath(); c.rect(0, top, w, th); c.clip()
                        c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.35); c.fillRect(0, top, w, th)
                        if (g.spec.red >= 0) { var rx = w / 2 + (g.spec.red - v) / view * w; if (rx < w) { c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.45); c.fillRect(Math.max(0, rx), top, w - Math.max(0, rx), th) } }
                        c.font = Math.round(Math.max(7, th * 0.44)) + "px \"" + g.fam + "\""; c.textAlign = "center"; c.textBaseline = "middle"
                        for (var u = Math.ceil((v - view / 2) / st) * st; u <= v + view / 2 + st; u += st) {
                            if (u < g.spec.min - 1e-6 || u > g.maxV + 1e-6) continue
                            var tx = w / 2 + (u - v) / view * w
                            c.fillStyle = "" + g.labelColor; c.fillRect(tx - 1, top, 2, th * 0.26)
                            g.readableText(c, st < 1 ? u.toFixed(1) : "" + Math.round(u), tx, top + th * 0.66)
                            c.fillStyle = "" + g.dimColor; c.fillRect(tx + w * st / view / 2 - 0.5, top, 1, th * 0.16)
                        }
                        c.restore()
                        c.fillStyle = now; c.beginPath(); c.moveTo(w / 2, top + th * 0.3); c.lineTo(w / 2 - th * 0.2, top - th * 0.08); c.lineTo(w / 2 + th * 0.2, top - th * 0.08); c.closePath(); c.fill()
                    }
                }
            }
        }
    }

    // ================================================================ theme-chosen shapes (cluster parts dialv/barv/digv/textv)
    // wing: a BMW-style curved, angled scale that thickens as it rises, with ticks and numbers along it.
    // The rpm gauge is mirrored (starts on the right) so a speed + rpm pair frames the middle of the screen.
    Component {
        id: wingC
        Item {
            id: wRoot
            readonly property bool mirror: g.rpmMir
            readonly property real wR: Math.min(width * 0.42, height * 0.78)     // the scale's radius (as wcv draws it)
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: wcv
                anchors.fill: parent
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height
                    var R = Math.min(w * 0.42, h * 0.78), cx = w / 2, cy = h * 0.97
                    var a0 = Math.PI * 1.12, a1 = Math.PI * 1.88, mir = wRoot.mirror
                    function ang(u) { return a0 + (a1 - a0) * (mir ? 1 - u : u) }
                    function thick(u) { return R * (0.05 + 0.16 * u) }
                    function band(u0, u1, grow) {
                        var n = Math.max(2, Math.round(40 * (u1 - u0))), i, u, a
                        c.beginPath()
                        for (i = 0; i <= n; ++i) {
                            u = u0 + (u1 - u0) * i / n; a = ang(u)
                            if (i === 0) c.moveTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R)
                            else c.lineTo(cx + Math.cos(a) * R, cy + Math.sin(a) * R)
                        }
                        for (i = n; i >= 0; --i) {
                            u = u0 + (u1 - u0) * i / n; a = ang(u)
                            c.lineTo(cx + Math.cos(a) * (R - thick(u) - grow), cy + Math.sin(a) * (R - thick(u) - grow))
                        }
                        c.closePath(); c.fill()
                    }
                    var lwS = R * 0.15, line = GS.arcLine(cx, cy, R - lwS / 2, mir ? a1 : a0, mir ? a0 - a1 : a1 - a0)
                    if (g.pWing !== "solid") GS.draw(c, Qt, g, line, lwS, g.pWing)
                    else {
                    c.fillStyle = "" + g.dimColor
                    band(0, 1, 0)
                    if (g.spec.red >= 0) {
                        var rs = (g.spec.red - g.spec.min) / (g.maxV - g.spec.min)
                        c.fillStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.45)
                        band(rs, 1, 0)
                    }
                    if (g.markFrac >= 0) {
                        c.fillStyle = "" + g.markColor
                        band(Math.max(0, g.markFrac - 0.008), Math.min(1, g.markFrac + 0.008), R * 0.04)
                    }
                    var f = g.dfrac
                    if (f > 0.004) {
                        if (g.glowOn) {
                            c.fillStyle = Qt.rgba(g.glowColor.r, g.glowColor.g, g.glowColor.b, g.pGlow === "strong" ? 0.28 : 0.16)
                            band(0, f, R * 0.05)
                        }
                        if (g.swAlong) {                   // S3t: painted along the scale, piece by piece
                            var nP = Math.max(1, Math.ceil(f * 48))
                            for (var pi = 0; pi < nP; ++pi) { c.fillStyle = "" + g.fillAt(f * (pi + 0.5) / nP); band(f * pi / nP, Math.min(f, f * (pi + 1) / nP + 0.004), 0) }
                        } else {
                            c.fillStyle = "" + g.mainColor
                            band(0, f, 0)
                        }
                    }
                    GS.peak(c, g, line, lwS)
                    }
                    // outer edge line, ticks and numbers
                    c.strokeStyle = "" + g.tickColor
                    c.lineWidth = Math.max(1, R * 0.012)
                    c.beginPath()
                    var k
                    for (k = 0; k <= 40; ++k) {
                        var aa = ang(k / 40), ox = cx + Math.cos(aa) * (R + R * 0.03), oy = cy + Math.sin(aa) * (R + R * 0.03)
                        if (k === 0) c.moveTo(ox, oy); else c.lineTo(ox, oy)
                    }
                    c.stroke()
                    var nfw = Math.max(7, Math.round(R * 0.1 * g.numSz)) + "px \"" + g.fam + "\""; g.numBegin()
                    for (k = 0; k <= g.nLab(6); ++k) {
                        var ua = k / g.nLab(6), a2 = ang(ua), v = g.spec.min + (g.maxV - g.spec.min) * ua
                        c.beginPath()
                        c.moveTo(cx + Math.cos(a2) * (R + R * 0.03), cy + Math.sin(a2) * (R + R * 0.03))
                        c.lineTo(cx + Math.cos(a2) * (R + R * 0.08), cy + Math.sin(a2) * (R + R * 0.08))
                        c.stroke()
                        g.numText(c, wcv, cx + Math.cos(a2) * R * (1.17 + 2 * g.numOutBy) + g.numDx * width, cy + Math.sin(a2) * R * (1.17 + 2 * g.numOutBy) + g.numDy * height,
                                  g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v), { font: nfw, col: "" + g.labelColor })
                    }
                    g.numEnd()
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { wcv.requestPaint() } function onLimKeyChanged() { wcv.requestPaint() }
                    function onMainColorChanged() { wcv.requestPaint() } function onSwKeyChanged() { wcv.requestPaint() }
                    function onGlowColorChanged() { wcv.requestPaint() } function onGlowOnChanged() { wcv.requestPaint() }
                    function onStaleChanged() { wcv.requestPaint() } function onStyleKeyChanged() { wcv.requestPaint() } function onSegKeyChanged() { wcv.requestPaint() }
                    function onPGlowChanged() { wcv.requestPaint() }
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                // S3u: sized and placed from the scale's own radius, inside the band (it used to run into the arc)
                x: (wRoot.width - width) / 2; y: wRoot.height * 0.97 - wRoot.wR * 0.74
                width: wRoot.wR * 1.05; height: wRoot.wR * 0.4
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: (wRoot.width - width) / 2; y: wRoot.height * 0.97 - wRoot.wR * 0.3
                width: wRoot.wR * 1.2; height: wRoot.wR * 0.16
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    Component { id: pathC; PathGauge { g: base_ } }
    readonly property var base_: g

    // step: a straight angled path with a flat top (race / bike tachometer); fills along the path
    Component {
        id: stepC
        Item {
            id: stRoot
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: stcv
                anchors.fill: parent
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height
                    // S3g: the path runs right into the item's corners (just the bar's own half-width in), so stretching
                    // the item to the screen edge takes the bar to the edge; the top leaves room for the numbers above it
                    var pad0 = Math.max(3, h * 0.07) * 0.7, topY = Math.max(3, h * 0.07) * 2.3 + h * 0.05
                    var P = [[pad0, h - pad0], [w * 0.34, topY], [w - pad0, topY]]
                    var l1 = Math.sqrt(Math.pow(P[1][0] - P[0][0], 2) + Math.pow(P[1][1] - P[0][1], 2)), l2 = P[2][0] - P[1][0], L = l1 + l2
                    function at(t) {                       // point at fraction t along the path
                        var d = t * L
                        if (d <= l1) return [P[0][0] + (P[1][0] - P[0][0]) * d / l1, P[0][1] + (P[1][1] - P[0][1]) * d / l1]
                        return [P[1][0] + (d - l1), P[1][1]]
                    }
                    function stroke(t1, col, lw) {
                        c.strokeStyle = col; c.lineWidth = lw; c.lineCap = "round"; c.lineJoin = "round"
                        c.beginPath(); c.moveTo(P[0][0], P[0][1])
                        if (t1 * L > l1) { c.lineTo(P[1][0], P[1][1]); c.lineTo(P[1][0] + (t1 * L - l1), P[1][1]) }
                        else { var q = at(t1); c.lineTo(q[0], q[1]) }
                        c.stroke()
                    }
                    var lw = Math.max(3, h * 0.07), bar = g.pStepBar
                    function dirAt(t) {                    // the path's direction at t (unit vector)
                        if (t * L <= l1) return [(P[1][0] - P[0][0]) / l1, (P[1][1] - P[0][1]) / l1]
                        return [1, 0]
                    }
                    // S3e: the bar as its Artwork builds it, from the start up to t1
                    function drawBar(t1, style, lwB) {
                        if (t1 <= 0) return
                        if (bar === "dots") {
                            var nd = 26
                            c.fillStyle = style
                            for (var di = 0; di <= nd; ++di) {
                                var td = di / nd
                                if (td > t1 + 1e-6) break
                                var qd = at(td)
                                c.beginPath(); c.arc(qd[0], qd[1], lwB * 0.42, 0, Math.PI * 2); c.fill()
                            }
                        } else if (bar === "taper") {
                            var nt = 48
                            c.strokeStyle = style; c.lineCap = "butt"
                            for (var ti = 0; ti < nt; ++ti) {
                                var a0 = ti / nt, a1 = Math.min(t1, (ti + 1) / nt)
                                if (a0 >= t1) break
                                var qa = at(a0), qb = at(a1)
                                c.lineWidth = lwB * (0.3 + 0.7 * a1)
                                c.beginPath(); c.moveTo(qa[0], qa[1])
                                if (a0 * L < l1 && a1 * L > l1) c.lineTo(P[1][0], P[1][1])
                                c.lineTo(qb[0], qb[1]); c.stroke()
                            }
                        } else stroke(t1, style, lwB)
                    }
                    // S3e: the lit part's colour: one colour, or the colour shift (whole bar, or painted along its length)
                    function litStyle() {
                        if (g.swAlong) {                           // S3t: the colour sweep painted along the path
                            var gr3 = c.createLinearGradient(P[0][0], 0, P[2][0], 0)
                            for (var sj = 0; sj <= 10; ++sj) {
                                var qj = at(sj / 10)
                                gr3.addColorStop(Math.max(0, Math.min(1, (qj[0] - P[0][0]) / (P[2][0] - P[0][0]))), "" + g.fillAt(sj / 10))
                            }
                            return gr3
                        }
                        if (g.pStepFill === "shift" && g.cShift.length > 0) {
                            if (g.pShiftMode === "along") {
                                var gr2 = c.createLinearGradient(P[0][0], 0, P[2][0], 0), span = g.maxV - g.spec.min
                                for (var si = 0; si < g.cShift.length; ++si) {
                                    var ts = Math.max(0, Math.min(1, (Number(g.cShift[si].v) - g.spec.min) / span))
                                    var qs = at(ts)
                                    gr2.addColorStop(Math.max(0, Math.min(1, (qs[0] - P[0][0]) / (P[2][0] - P[0][0]))), "" + g.cShift[si].c)
                                }
                                return gr2
                            }
                            return "" + g.shiftColourAt(g.spec.min + g.dfrac * (g.maxV - g.spec.min))
                        }
                        if (g.stepArt) {
                            var gr = c.createLinearGradient(P[0][0], P[0][1], P[2][0], P[2][1])
                            gr.addColorStop(0, "" + g.artFrom); gr.addColorStop(1, "" + g.artTo)
                            return gr
                        }
                        return "" + g.mainColor
                    }
                    if (["line", "ticks", "chev", "dbl", "hexes", "outline", "fins", "pills", "fade", "rail"].indexOf(bar) >= 0) {
                        GS.draw(c, Qt, g, { len: L, at: function (u) { var q = at(u), v = dirAt(u); return [q[0], q[1], v[0], v[1]] } }, lw * (bar === "line" ? 1.2 : 1.5), bar, true)
                    } else {
                    if (g.lit3d && bar !== "dots") stroke(1, Qt.rgba(1, 1, 1, g.rich ? 0.22 : 0.12), lw * 1.3)      // chrome rim under the track
                    drawBar(1, "" + g.dimColor, lw)
                    if (g.spec.red >= 0 && !g.stepArt && g.pStepFill !== "shift" && bar !== "dots" && bar !== "taper") {
                        var rs = (g.spec.red - g.spec.min) / (g.maxV - g.spec.min)
                        c.strokeStyle = Qt.rgba(g.redZone.r, g.redZone.g, g.redZone.b, 0.5); c.lineWidth = lw; c.lineCap = "butt"
                        var q0 = at(rs)
                        c.beginPath(); c.moveTo(q0[0], q0[1]); c.lineTo(P[2][0], P[2][1]); c.stroke()
                    }
                    if (g.markFrac >= 0) {
                        var qm = at(g.markFrac)
                        c.fillStyle = "" + g.markColor
                        c.beginPath(); c.arc(qm[0], qm[1], lw * 0.75, 0, Math.PI * 2); c.fill()
                    }
                    if (g.dfrac > 0.004) {
                        if (g.glowOn) {                            // S3g: the glow is part of the bar: soft wider strokes along the lit part
                            var gs = g.pGlow === "strong" ? 1 : 0.6, gm = g.glowColor
                            c.save(); c.lineCap = "round"
                            for (var gi = 2; gi >= 1; --gi)               // two strokes: light enough to draw on every value change
                                stroke(g.dfrac, Qt.rgba(gm.r, gm.g, gm.b, gs * (0.08 + 0.08 * (2 - gi)) * (0.5 + 0.5 * g.dfrac)), lw * (1 + gi * (g.pGlow === "strong" ? 1.0 : 0.65)))
                            c.restore()
                        }
                        drawBar(g.dfrac, litStyle(), lw)
                        if (g.lit3d && bar === "solid") {                                     // glass highlight along the lit part
                            c.save(); c.translate(0, -lw * 0.2)
                            stroke(g.dfrac, Qt.rgba(1, 1, 1, g.rich ? 0.42 : 0.24), lw * 0.28)
                            c.restore()
                        }
                    }
                    // S3e: slits, slanted slits and blocks: gaps cut across the bar (track and lit part alike)
                    if (bar === "slits" || bar === "slant" || bar === "blocks") {
                        var nc = bar === "blocks" ? 10 : 36, gap = bar === "blocks" ? lw * 0.55 : lw * 0.24
                        c.save(); c.globalCompositeOperation = "destination-out"
                        c.strokeStyle = "#000000"; c.lineWidth = gap; c.lineCap = "butt"
                        for (var ci = 1; ci < nc; ++ci) {
                            var tc = ci / nc, qc = at(tc), dv = dirAt(tc), nx = -dv[1], ny = dv[0]
                            if (bar === "slant") { var ang = 0.55, cx2 = nx * Math.cos(ang) - ny * Math.sin(ang); ny = nx * Math.sin(ang) + ny * Math.cos(ang); nx = cx2 }
                            c.beginPath(); c.moveTo(qc[0] - nx * lw * 1.4, qc[1] - ny * lw * 1.4); c.lineTo(qc[0] + nx * lw * 1.4, qc[1] + ny * lw * 1.4); c.stroke()
                        }
                        c.restore()
                    }
                    if (g.lit3d && bar === "dots") GS.draw(c, Qt, g, { len: L, at: function (u) { var q = at(u), v = dirAt(u); return [q[0], q[1], v[0], v[1]] } }, lw, "shade", true)
                    GS.peak(c, g, { len: L, at: function (u) { var q = at(u), v = dirAt(u); return [q[0], q[1], v[0], v[1]] } }, lw * 1.3)
                    }
                    c.fillStyle = "" + g.labelColor
                    var nfs = Math.max(7, Math.round(h * 0.08 * g.numSz))
                    c.font = nfs + "px \"" + g.fam + "\""
                    g.numBegin()
                    // S3u: each number stands off the path on its outer side (up and to the left on the slope, above the
                    // flat part), clear of the bar, and is kept inside the item
                    for (var k = 0; k <= g.nLab(8); ++k) {
                        var tk = k / g.nLab(8), p = at(tk), v = g.spec.min + (g.maxV - g.spec.min) * tk, dk = dirAt(tk)
                        var txk = g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v), tw = c.measureText(txk).width
                        var off = lw * 0.9 + nfs * 0.7 + (tk * L <= l1 ? tw * 0.5 * Math.abs(dk[1]) : 0) + g.numOutBy * h
                        var px = p[0] + dk[1] * off, py = p[1] - dk[0] * off
                        var pxk = Math.max(tw / 2 + 1, Math.min(w - tw / 2 - 1, px))
                        if (Math.abs(pxk - px) > 1) py -= lw * 1.3                  // pushed in from the edge: lift it clear of the bar's end
                        px = pxk; py = Math.max(nfs / 2 + 1, py)
                        g.numText(c, stcv, px + g.numDx * w, py + g.numDy * h, txk, { font: nfs + "px \"" + g.fam + "\"", col: "" + g.labelColor })
                    }
                    g.numEnd()
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { stcv.requestPaint() } function onLimKeyChanged() { stcv.requestPaint() }
                    function onMainColorChanged() { stcv.requestPaint() } function onSwKeyChanged() { stcv.requestPaint() }
                    function onGlowColorChanged() { stcv.requestPaint() } function onGlowOnChanged() { stcv.requestPaint() }
                    function onArtFromChanged() { stcv.requestPaint() } function onArtToChanged() { stcv.requestPaint() }
                    function onPDepthChanged() { stcv.requestPaint() } function onPArtChanged() { stcv.requestPaint() }
                    function onStaleChanged() { stcv.requestPaint() } function onStyleKeyChanged() { stcv.requestPaint() } function onSegKeyChanged() { stcv.requestPaint() }
                    function onPGlowChanged() { stcv.requestPaint() }
                    function onStepKeyChanged() { stcv.requestPaint() }          // S3e: bar artwork, colour shift
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: stRoot.width * 0.5; y: stRoot.height * 0.38
                width: stRoot.width * 0.4; height: stRoot.height * 0.4
                horizontalAlignment: Text.AlignRight
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: stRoot.width * 0.5; y: stRoot.height * 0.78
                width: stRoot.width * 0.4; height: stRoot.height * 0.12
                horizontalAlignment: Text.AlignRight
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // twin: two mirrored arcs either side of the value
    Component {
        id: twinC
        Item {
            id: tRoot
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: tcv
                anchors.fill: parent
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, h = height, r = Math.min(w * 0.44, h * 0.46), cx = w / 2, cy = h / 2
                    var span = Math.PI * 0.5, lw = r * 0.16, f = g.dfrac, opp = g.pTwin === "oppose"      // oppose: the right side fills from the top down
                    var left = GS.arcLine(cx, cy, r, Math.PI * 0.75, span), right = opp ? GS.arcLine(cx, cy, r, -Math.PI * 0.25, span) : GS.arcLine(cx, cy, r, Math.PI * 0.25, -span)
                    if (g.pTwin !== "solid") { var ts = opp ? "even" : g.pTwin; GS.draw(c, Qt, g, left, lw, ts); GS.draw(c, Qt, g, right, lw, ts); return }
                    c.lineWidth = lw; c.lineCap = "round"
                    c.strokeStyle = "" + g.dimColor
                    c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 0.75 + span); c.stroke()
                    c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.25, Math.PI * 0.25 - span, true); c.stroke()
                    if (f > 0.004) {
                        if (g.glowOn) {
                            c.lineWidth = lw * 1.8
                            c.strokeStyle = Qt.rgba(g.glowColor.r, g.glowColor.g, g.glowColor.b, 0.18)
                            c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 0.75 + span * f); c.stroke()
                            c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.25, Math.PI * 0.25 - span * f, true); c.stroke()
                            c.lineWidth = lw
                        }
                        if (g.swAlong) {
                            g.strokeArcAlong(c, cx, cy, r, Math.PI * 0.75, span, f, lw, false)
                            g.strokeArcAlong(c, cx, cy, r, Math.PI * 0.25, span, f, lw, true)
                        } else {
                            c.strokeStyle = "" + g.mainColor
                            c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 0.75 + span * f); c.stroke()
                            c.beginPath(); c.arc(cx, cy, r, Math.PI * 0.25, Math.PI * 0.25 - span * f, true); c.stroke()
                        }
                    }
                    GS.peak(c, g, left, lw); GS.peak(c, g, right, lw)
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { tcv.requestPaint() } function onLimKeyChanged() { tcv.requestPaint() }
                    function onMainColorChanged() { tcv.requestPaint() } function onSwKeyChanged() { tcv.requestPaint() }
                    function onGlowColorChanged() { tcv.requestPaint() } function onGlowOnChanged() { tcv.requestPaint() }
                    function onStaleChanged() { tcv.requestPaint() } function onStyleKeyChanged() { tcv.requestPaint() } function onSegKeyChanged() { tcv.requestPaint() }
                    function onPGlowChanged() { tcv.requestPaint() }
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: tRoot.width * 0.28; y: tRoot.height * 0.3
                width: tRoot.width * 0.44; height: tRoot.height * 0.28
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: tRoot.width * 0.3; y: tRoot.height * 0.6
                width: tRoot.width * 0.4; height: tRoot.height * 0.1
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // slanted bar: parallelogram track and fill (race look)

    // ramp: a wedge that rises left to right (80s tachometer bar)

    // hairline with a marker and ticks

    // boxed LCD readout
    Component {
        id: digBoxC
        Item {
            Rectangle {
                anchors { fill: parent; margins: parent.height * 0.04 }
                radius: Math.min(width, height) * 0.08
                color: Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.25)
                border.color: g.dimColor
                border.width: Math.max(1, parent.height * 0.02)
                FitText {
                    visible: g.tVal
                    scale: g.tScale
                    offX: g.tDx * g.width; offY: g.tDy * g.height
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.height * 0.06 }
                    height: parent.height * 0.62
                    horizontalAlignment: Text.AlignHCenter
                    font.bold: true
                    text: g.valueText
                    color: g.valueColor
                    opacity: g.flash
                }
                FitText {
                    isLabel: true
                    visible: g.tLab
                    scale: g.tScale
                    offX: g.tDx * g.width; offY: g.tDy * g.height
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: parent.height * 0.06 }
                    height: parent.height * 0.2
                    horizontalAlignment: Text.AlignHCenter
                    text: g.labelOut + "  " + g.labUnit
                    color: g.labelColor
                }
            }
        }
    }

    // ghost digits: unlit "8888" behind the live number (7-segment feel)
    Component {
        id: digGhostC
        Item {
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.68
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                font.family: "monospace"
                text: g.valueText.replace(/[0-9]/g, "8")
                color: g.dimColor
                opacity: 0.5
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.68
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                font.family: "monospace"
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.26
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // the digits drawn as their own shapes sit in the drawing layer: they still follow the Text tab (show, size, position)
    // seven-segment numbers: the unlit segments show faintly behind, as on a race dash or a digital clock
    Component {
        id: digSevenC
        Item {
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.68
                visible: g.tVal
                opacity: g.flash
                readonly property string key: [g.valueText, width, height, g.tScale, g.valDx, g.valDy, g.mirrorX, g.mirrorY].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var full = Math.max(g.maxV, Math.abs(g.spec.min)).toFixed(g.spec.dec), t = "" + g.valueText, n = Math.max(t.replace(".", "").length, full.replace(".", "").length), dot = full.indexOf(".") >= 0
                    if (width < 8 || height < 8) return
                    var dh = Math.min(height * 0.92, width * 0.94 / (n * 0.62 + (dot ? 0.18 : 0))) * Math.min(1.6, g.tScale), dw = dh * 0.52, gap = dh * 0.1, tot = n * (dw + gap) - gap + (dot ? dh * 0.16 : 0)
                    c.save(); c.translate(width / 2 + g.valDx, height / 2 + g.valDy); c.scale(g.mirrorX, g.mirrorY)
                    var x = tot / 2, i = t.length - 1, dc = g.dimColor, off = "" + Qt.rgba(dc.r, dc.g, dc.b, dc.a * 0.45), on = "" + g.valueColor
                    for (var k = 0; k < n; ++k) {                        // from the right, so the last digit never moves
                        if (i >= 0 && t[i] === ".") { x -= dh * 0.16; c.fillStyle = on; c.beginPath(); c.arc(x + dh * 0.04, dh / 2 - dh * 0.06, dh * 0.055, 0, Math.PI * 2); c.fill(); --i }
                        x -= dw; GS.digit7(c, i >= 0 ? t[i] : " ", x, -dh / 2, dw, dh, on, off); x -= gap; --i
                    }
                    c.restore()
                }
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.24
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }
    // each digit on its own tile; "roll": the tiles are a counter's drums, the last one turning smoothly
    Component {
        id: digTilesC
        Item {
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.7
                visible: g.tVal
                opacity: g.flash
                readonly property bool roll: g.pDig === "roll"
                readonly property string key: [g.valueText, roll ? Math.round(g.dfrac * (g.maxV - g.spec.min) * Math.pow(10, g.spec.dec) * 8) : 0, g.pDig, width, height, g.tScale, g.valDx, g.valDy, g.mirrorX, g.mirrorY].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    if (width < 8 || height < 8) return
                    var dec = g.spec.dec, full = Math.max(g.maxV, Math.abs(g.spec.min)).toFixed(dec).replace(".", ""), n = Math.max(2, full.length), P = Math.pow(10, dec)
                    var v = g.stale ? 0 : (roll ? g.spec.min + g.dfrac * (g.maxV - g.spec.min) : Number(g.valueText)), neg = v < 0
                    var av = Math.abs(v) * P, t = g.stale ? "" : ("" + Math.round(av))
                    while (t.length < dec + 1) t = "0" + t
                    if (neg) n += 1
                    var th = Math.min(height * 0.94, width * 0.94 / (n * 0.68)) * Math.min(1.6, g.tScale), tw = th * 0.62, gap = th * 0.06, tot = n * (tw + gap) - gap
                    c.save(); c.translate(width / 2 + g.valDx, height / 2 + g.valDy); c.scale(g.mirrorX, g.mirrorY)
                    c.font = "bold " + Math.round(th * 0.78) + "px \"" + g.fam + "\""; c.textAlign = "center"; c.textBaseline = "middle"
                    var dc = g.dimColor, carry = av - Math.floor(av)
                    for (var k = 0; k < n; ++k) {                        // from the right: units, tens ...
                        var x = tot / 2 - (k + 1) * tw - k * gap, rr = th * 0.09
                        c.save(); c.beginPath()
                        c.moveTo(x + rr, -th / 2); c.arcTo(x + tw, -th / 2, x + tw, th / 2, rr); c.arcTo(x + tw, th / 2, x, th / 2, rr); c.arcTo(x, th / 2, x, -th / 2, rr); c.arcTo(x, -th / 2, x + tw, -th / 2, rr); c.closePath()
                        var gr = c.createLinearGradient(0, -th / 2, 0, th / 2)
                        var e = roll ? 0.12 : 0.42; gr.addColorStop(0, Qt.rgba(dc.r, dc.g, dc.b, e)); gr.addColorStop(0.5, Qt.rgba(dc.r, dc.g, dc.b, roll ? 0.7 : 0.42)); gr.addColorStop(1, Qt.rgba(dc.r, dc.g, dc.b, e))
                        c.fillStyle = gr; c.fill(); c.clip()
                        c.fillStyle = "" + g.valueColor
                        if (neg && k === n - 1) c.fillText("-", x + tw / 2, 0)
                        else if (g.stale) c.fillText(k < 2 ? "-" : "", x + tw / 2, 0)
                        else if (!roll) { var ch = t.length - 1 - k; if (ch >= 0) c.fillText(t[ch], x + tw / 2, th * 0.03) }
                        else {
                            var d = Math.floor(av / Math.pow(10, k)) % 10, low = av % Math.pow(10, k), fr = k === 0 ? carry : (low >= Math.pow(10, k) - 1 ? carry : 0)
                            var lead = av < Math.pow(10, k) && k > dec                  // no leading zeros, but the next one may be rolling in
                            if (!lead) c.fillText("" + d, x + tw / 2, th * 0.03 + fr * th * 0.9)
                            if (fr > 0.01) c.fillText("" + (d + 1) % 10, x + tw / 2, th * 0.03 - (1 - fr) * th * 0.9)
                        }
                        c.restore()
                        if (dec > 0 && k === dec - 1) { c.fillStyle = "" + g.valueColor; c.beginPath(); c.arc(x - gap / 2, th * 0.4, th * 0.05, 0, Math.PI * 2); c.fill() }
                    }
                    c.restore()
                }
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.24
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }
    // a frame with cut corners round the number, or a stripe of the main colour beside it
    Component {
        id: digFrameC
        Item {
            id: dfRoot
            readonly property bool stripe: g.pDig === "stripe"
            Canvas {
                readonly property string key: [g.gaugeColourKey, "" + g.mainColor, g.pDig, width, height].join("|")
                onKeyChanged: requestPaint()
                anchors.fill: parent
                onPaint: {
                    var c = getContext("2d"), w = width, h = height, t = Math.max(1.5, h * 0.025), k = h * 0.16, o = t / 2; c.reset()
                    if (w < 8 || h < 8) return
                    if (dfRoot.stripe) { c.fillStyle = "" + g.mainColor; c.fillRect(0, h * 0.06, Math.max(3, h * 0.07), h * 0.88); return }
                    c.beginPath(); c.moveTo(k, o); c.lineTo(w - o, o); c.lineTo(w - o, h - k); c.lineTo(w - k, h - o); c.lineTo(o, h - o); c.lineTo(o, k); c.closePath()
                    c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.22); c.fill(); c.lineWidth = t; c.strokeStyle = "" + g.mainColor; c.stroke()
                }
            }
            FitText {
                visible: g.tVal; scale: g.tScale; offX: g.tDx * g.width; offY: g.tDy * g.height
                x: dfRoot.stripe ? parent.height * 0.2 : parent.width * 0.06; width: parent.width - x - (dfRoot.stripe ? 0 : parent.width * 0.06); y: parent.height * (dfRoot.stripe ? 0.04 : 0.09); height: parent.height * 0.56
                horizontalAlignment: dfRoot.stripe ? Text.AlignLeft : Text.AlignHCenter; font.bold: true; text: g.valueText; color: g.valueColor; opacity: g.flash
            }
            FitText {
                isLabel: true; visible: g.tLab; scale: g.tScale; offX: g.tDx * g.width; offY: g.tDy * g.height
                x: dfRoot.stripe ? parent.height * 0.2 : parent.width * 0.06; width: parent.width - x - (dfRoot.stripe ? 0 : parent.width * 0.06); y: parent.height * 0.68; height: parent.height * 0.2
                horizontalAlignment: dfRoot.stripe ? Text.AlignLeft : Text.AlignHCenter; text: g.labelOut + "  " + g.labUnit; color: g.labelColor
            }
        }
    }
    // hollow numbers: only their outline
    Component {
        id: digHollowC
        Item {
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * 0.68
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: Theme.bg
                style: Text.Outline; styleColor: g.valueColor
                opacity: g.flash
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.26
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }
    // text: the name above its value
    Component {
        id: textStackC
        Item {
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: parent.height * (g.tVal ? 0.38 : 1)
                text: g.labelOut
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * (g.tLab ? 0.58 : 1)
                font.bold: true
                text: g.valueText + " " + g.unitText
                color: g.finish(g.swHas("num") ? g.sweepNow : g.textColor)
            }
        }
    }
    // text: one line in a pill, or between brackets
    Component {
        id: textPillC
        Item {
            id: tpRoot
            readonly property real ph: Math.min(height, width * 0.3)
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                anchors.fill: parent
                readonly property string key: [g.pText, width, height, "" + g.mainColor].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, ph = tpRoot.ph, y = (height - ph) / 2, r = ph / 2, t = Math.max(1.5, ph * 0.05), o = t / 2
                    if (w < 8 || ph < 6) return
                    c.lineWidth = t; c.strokeStyle = "" + g.mainColor
                    if (g.pText === "box") { c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.35); c.fillRect(0, y, w, ph); c.fillStyle = "" + g.mainColor; c.fillRect(0, y + ph - t * 1.6, w, t * 1.6) }
                    else if (g.pText === "stripe") { c.fillStyle = "" + g.mainColor; c.fillRect(0, y, Math.max(3, ph * 0.12), ph) }
                    else if (g.pText === "tag") {                // pointed on the right, with a hole
                        c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.35); c.beginPath(); c.moveTo(o, y + o); c.lineTo(w - r, y + o); c.lineTo(w - o, y + r); c.lineTo(w - r, y + ph - o); c.lineTo(o, y + ph - o); c.closePath(); c.fill(); c.stroke()
                        c.fillStyle = "" + g.mainColor; c.beginPath(); c.arc(w - r * 0.75, y + r, r * 0.14, 0, Math.PI * 2); c.fill()
                    } else if (g.pText === "pill") {
                        c.beginPath(); c.moveTo(r, y + o); c.lineTo(w - r, y + o); c.arc(w - r, y + r, r - o, -Math.PI / 2, Math.PI / 2); c.lineTo(r, y + ph - o); c.arc(r, y + r, r - o, Math.PI / 2, Math.PI * 1.5); c.closePath()
                        c.fillStyle = Qt.rgba(g.dimColor.r, g.dimColor.g, g.dimColor.b, 0.35); c.fill(); c.stroke()
                    } else [0, 1].forEach(function (e) { var x = e ? w - o : o, d = (e ? -1 : 1) * ph * 0.22
                        c.beginPath(); c.moveTo(x + d, y + o); c.lineTo(x, y + o); c.lineTo(x, y + ph - o); c.lineTo(x + d, y + ph - o); c.stroke() })
                }
            }
            FitText {
                isLabel: true
                visible: g.tVal || g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: tpRoot.ph * 0.4; width: parent.width - 2 * x - (g.pText === "tag" ? tpRoot.ph * 0.3 : 0)
                y: (parent.height - height) / 2; height: tpRoot.ph * 0.6
                horizontalAlignment: Text.AlignHCenter
                text: (g.tLab ? g.labelOut + "  " : "") + (g.tVal ? g.valueText + " " + g.unitText : "")
                color: g.finish(g.swHas("num") ? g.sweepNow : g.textColor)
            }
        }
    }

    // big value with the label and unit small beside it
    Component {
        id: digSplitC
        Item {
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: parent.width * 0.68
                horizontalAlignment: Text.AlignRight
                font.bold: true
                text: g.valueText
                color: g.valueColor
                opacity: g.flash
            }
            FitText {
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: parent.width * 0.72; y: parent.height * 0.18
                width: parent.width * 0.28; height: parent.height * 0.26
                text: g.unitText
                color: g.labelColor
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: parent.width * 0.72; y: parent.height * 0.5
                width: parent.width * 0.28; height: parent.height * 0.26
                text: g.labelOut
                color: g.labelColor
            }
        }
    }

    // text line in capitals: label dim, value bold
    Component {
        id: textCapsC
        Item {
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: parent.width * 0.5
                text: g.labelOut.toUpperCase()
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: parent.width * 0.5
                horizontalAlignment: Text.AlignRight
                font.bold: true
                text: g.valueText + " " + g.unitText.toUpperCase()
                color: g.danger ? g.redZone : (g.caution ? g.vivid(g.warningZone) : g.textColor)
            }
        }
    }

    // text line with an underline rule
    Component {
        id: textRuleC
        Item {
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; bottomMargin: parent.height * 0.14 }
                width: parent.width * 0.5
                text: g.labelOut
                color: g.labelColor
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: parent.height * 0.14 }
                width: parent.width * 0.5
                horizontalAlignment: Text.AlignRight
                text: g.valueText + " " + g.unitText
                color: g.danger ? g.redZone : (g.caution ? g.vivid(g.warningZone) : g.textColor)
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(1, parent.height * 0.06)
                color: g.mainColor                   // the rule: the Colours tab's needle colour
            }
        }
    }

    // ================================================================ artwork dial: pre-rendered layers (art/<pack>_*.png)
    // face (rim, lit glass, ticks, numbers) + glowing arc masked to the value + needle image + live value text
    Component {
        id: artDialC
        Item {
            id: aRoot
            readonly property real d: Math.min(width, height)
            readonly property string kind: g.cfg.type === "speed" ? "speed" : (g.cfg.type === "rpm" ? "rpm" : "gen")
            // S3k: the artwork is split into parts that can each come from another artwork or be switched off:
            // its face (always the face without numbers), its lit arc, its needle, and the scale numbers, which are
            // drawn here so they follow the gauge's own scale and stay readable when flipped.
            readonly property string facePack: g.artPart("art_face", g.pArt)
            readonly property string arcPack: g.artPart("art_arc", g.pArt)
            readonly property string needlePack: g.artPart("art_needle", g.pArt)
            readonly property bool hasArc: arcPack !== "off" && arcPack !== "cockpit" && arcPack !== "classic"
            readonly property bool hasNeedle: needlePack !== "off" && needlePack !== "curved"
            readonly property url arcUrl: g.artUrl(arcPack + "_arc")
            readonly property color tx: aRoot.facePack === "classic" && !g.danger && !g.caution ? "#1d1d1d" : g.valueColor
            Image {
                visible: aRoot.facePack !== "off"
                anchors.centerIn: parent
                width: aRoot.d; height: aRoot.d
                source: aRoot.facePack === "off" ? "" : g.artUrl(aRoot.facePack + "_face_gen")
                sourceSize.width: 560; sourceSize.height: 560
                smooth: true
            }
            Canvas {                                          // S3k: the scale numbers, drawn (they used to be painted into the face)
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: artNums
                visible: g.artNumsOn
                anchors.centerIn: parent
                width: aRoot.d; height: aRoot.d
                readonly property string key: [width, g.limKey, "" + g.artNumColour, g.artNumSize, g.artNumDist, aRoot.facePack, g.mirrorX, g.useKmh, g.cfg.type].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, R = w / 2, n = g.nLab(8)
                    if (w < 16) return
                    var far = ["cockpit", "classic"].indexOf(aRoot.facePack) >= 0
                    var r = w * ((far ? 0.346 : 0.3) + g.artNumDist * 0.12), fs = Math.max(6, w * 0.046 * g.artNumSize)
                    c.font = (aRoot.facePack === "jdm" ? "italic " : "") + "bold " + Math.round(fs) + "px \"" + g.fam + "\""
                    c.textAlign = "center"; c.textBaseline = "middle"; c.fillStyle = "" + g.artNumColour
                    for (var i = 0; i <= n; ++i) {
                        var a = (-225 + 270 * i / n) * Math.PI / 180
                        g.readableText(c, g.scaleLabel(i, n), R + r * Math.cos(a), R + r * Math.sin(a))
                    }
                }
            }
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: arcMask
                visible: aRoot.hasArc
                anchors.centerIn: parent
                width: aRoot.d; height: aRoot.d
                opacity: g.flash
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    if (!isImageLoaded(aRoot.arcUrl) || g.dfrac < 0.004) return
                    var w = width, a1 = (-135 + 270 * g.dfrac - 90) * Math.PI / 180
                    c.save(); c.beginPath(); c.moveTo(w / 2, w / 2); c.arc(w / 2, w / 2, w, -225 * Math.PI / 180, a1); c.closePath(); c.clip()
                    c.drawImage(aRoot.arcUrl, 0, 0, w, w)
                    c.restore()
                }
                Component.onCompleted: loadImage(aRoot.arcUrl)
                onImageLoaded: requestPaint()
                onWidthChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { arcMask.requestPaint() } function onLimKeyChanged() { arcMask.requestPaint() }
                    function onPArtChanged() { arcMask.loadImage(aRoot.arcUrl); arcMask.requestPaint() }
                }
                Connections {
                    target: aRoot
                    function onArcUrlChanged() { arcMask.loadImage(aRoot.arcUrl); arcMask.requestPaint() }
                }
            }
            Image {
                visible: aRoot.hasNeedle
                anchors.centerIn: parent
                width: aRoot.d; height: aRoot.d
                source: aRoot.hasNeedle ? g.artUrl(aRoot.needlePack + "_needle") : ""
                sourceSize.width: 560; sourceSize.height: 560
                smooth: true
                opacity: g.flash
                transform: Rotation {
                    origin.x: aRoot.d / 2; origin.y: aRoot.d / 2
                    angle: -135 + 270 * g.dfrac
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                // S3u: as wide as the gap between the two end numbers, so it never runs into "0" and the top number
                readonly property real numR: (["cockpit", "classic"].indexOf(aRoot.facePack) >= 0 ? 0.346 : 0.3) + g.artNumDist * 0.12
                readonly property real halfW: g.artNumsOn ? Math.max(0.12, Math.min(0.23, 0.707 * numR - 0.05 * g.artNumSize - 0.015)) : 0.23
                x: (aRoot.width - width) / 2; y: (aRoot.height - aRoot.d) / 2 + aRoot.d * 0.6
                width: aRoot.d * halfW * 2; height: aRoot.d * 0.17
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: aRoot.tx
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: (aRoot.width - aRoot.d) / 2 + aRoot.d * 0.3; y: (aRoot.height - aRoot.d) / 2 + aRoot.d * 0.78
                width: aRoot.d * 0.4; height: aRoot.d * 0.07
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: aRoot.facePack === "classic" ? "#555" : g.labelColor
            }
        }
    }

    // ================================================================ drawn brand dials (art keys vecaudi, vecferrari, veclambo, vecbmw)
    // Drawn at the real size, so they stay sharp at any screen size, and they use the theme / item colours.
    Component {
        id: vecDialC
        Item {
            id: vRoot
            readonly property real d: Math.min(width, height)
            readonly property string kind: g.pArt
            readonly property bool needleStyle: kind === "vecaudi" || kind === "vecferrari"
            function rc(col, a) { return Qt.rgba(col.r, col.g, col.b, a === undefined ? col.a : a) }
            function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
            function ang(f) { return (-225 + 270 * f) * Math.PI / 180 }
            function lab(i, n) {
                var v = g.spec.min + (g.maxV - g.spec.min) * i / n
                return g.maxV >= 1000 ? "" + Math.round(v / 100) / 10 : "" + Math.round(v)
            }
            readonly property real redF: g.spec.red > 0 ? Math.max(0, Math.min(1, (g.spec.red - g.spec.min) / (g.maxV - g.spec.min))) : 1.01
            // everything that does not move: bezel, face, scale, numbers, redline
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: vFace
                anchors.centerIn: parent
                width: vRoot.d; height: vRoot.d
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, R = w / 2, cx = R, cy = R, i, n = g.nLab(8), f, a, r0, r1
                    if (w < 8) return
                    var k = vRoot.kind
                    c.lineCap = "butt"
                    c.textAlign = "center"; c.textBaseline = "middle"
                    if (k === "vecaudi") {
                        var bz = c.createLinearGradient(0, 0, w, w)
                        bz.addColorStop(0, "#F4F6F8"); bz.addColorStop(0.3, "#7C8188"); bz.addColorStop(0.5, "#E3E6EA"); bz.addColorStop(0.75, "#4A4E54"); bz.addColorStop(1, "#C9CDD2")
                        c.fillStyle = bz; c.beginPath(); c.arc(cx, cy, R * 0.985, 0, 2 * Math.PI); c.fill()
                        c.fillStyle = "#0B0C0E"; c.beginPath(); c.arc(cx, cy, R * 0.935, 0, 2 * Math.PI); c.fill()
                        var fg = c.createRadialGradient(cx * 0.9, cy * 0.85, R * 0.05, cx, cy, R * 0.9)
                        fg.addColorStop(0, Qt.lighter(Theme.bg, 2.4)); fg.addColorStop(0.65, Theme.bg); fg.addColorStop(1, Qt.darker(Theme.bg, 2))
                        c.fillStyle = fg; c.beginPath(); c.arc(cx, cy, R * 0.915, 0, 2 * Math.PI); c.fill()
                        for (i = 0; i <= n * 5; ++i) {
                            f = i / (n * 5); a = vRoot.ang(f); var major = i % 5 === 0
                            r0 = R * (major ? 0.72 : 0.78); r1 = R * 0.85
                            c.strokeStyle = f >= vRoot.redF ? vRoot.rc(g.redZone, 1) : vRoot.rc(g.scaleMarks, 1)
                            c.lineWidth = R * (major ? 0.018 : 0.008)
                            c.beginPath(); c.moveTo(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a)); c.lineTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a)); c.stroke()
                        }
                        if (vRoot.redF < 1) {
                            c.strokeStyle = vRoot.rc(g.redZone, 1); c.lineWidth = R * 0.03
                            c.beginPath(); c.arc(cx, cy, R * 0.885, vRoot.ang(vRoot.redF), vRoot.ang(1)); c.stroke()
                        }
                        c.fillStyle = vRoot.rc(g.dialText, 1); c.font = "bold " + Math.round(R * 0.115) + "px \"" + g.fam + "\""
                        for (i = 0; i <= n; ++i) { a = vRoot.ang(i / n); g.readableText(c, vRoot.lab(i, n), cx + R * 0.58 * Math.cos(a), cy + R * 0.58 * Math.sin(a)) }
                    } else if (k === "vecferrari") {
                        c.fillStyle = Qt.darker(Theme.bg, 1.6); c.beginPath(); c.arc(cx, cy, R * 0.99, 0, 2 * Math.PI); c.fill()
                        var fr = c.createRadialGradient(cx, cy, R * 0.2, cx, cy, R * 0.98)
                        fr.addColorStop(0, vRoot.rc(g.infill, 0.10)); fr.addColorStop(1, vRoot.rc(g.infill, 0.0))
                        c.fillStyle = fr; c.beginPath(); c.arc(cx, cy, R * 0.98, 0, 2 * Math.PI); c.fill()
                        c.strokeStyle = vRoot.rc(g.infill, 0.9); c.lineWidth = R * 0.012
                        c.beginPath(); c.arc(cx, cy, R * 0.975, 0, 2 * Math.PI); c.stroke()
                        c.strokeStyle = vRoot.rc(g.dimColor, 1); c.lineWidth = R * 0.085          // the rev ring (unlit part)
                        c.beginPath(); c.arc(cx, cy, R * 0.86, vRoot.ang(0), vRoot.ang(1)); c.stroke()
                        if (vRoot.redF < 1) {
                            c.strokeStyle = vRoot.rc(g.redZone, 0.45); c.lineWidth = R * 0.085
                            c.beginPath(); c.arc(cx, cy, R * 0.86, vRoot.ang(vRoot.redF), vRoot.ang(1)); c.stroke()
                        }
                        for (i = 0; i <= n * 4; ++i) {
                            f = i / (n * 4); a = vRoot.ang(f); var mj = i % 4 === 0
                            r0 = R * (mj ? 0.72 : 0.76); r1 = R * 0.79
                            c.strokeStyle = vRoot.rc(g.scaleMarks, 1); c.lineWidth = R * (mj ? 0.016 : 0.007)
                            c.beginPath(); c.moveTo(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a)); c.lineTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a)); c.stroke()
                        }
                        c.fillStyle = vRoot.rc(g.infill, 1); c.font = "bold " + Math.round(R * 0.15) + "px \"" + g.fam + "\""
                        for (i = 0; i <= n; ++i) { a = vRoot.ang(i / n); g.readableText(c, vRoot.lab(i, n), cx + R * 0.6 * Math.cos(a), cy + R * 0.6 * Math.sin(a)) }
                    } else if (k === "veclambo") {
                        c.fillStyle = Qt.darker(Theme.bg, 1.5); c.beginPath()
                        for (i = 0; i < 6; ++i) { a = Math.PI / 6 + i * Math.PI / 3; c.lineTo(cx + R * 0.97 * Math.cos(a), cy + R * 0.97 * Math.sin(a)) }
                        c.closePath(); c.fill()
                        c.strokeStyle = vRoot.rc(g.dimColor, 1); c.lineWidth = R * 0.012; c.stroke()
                        c.strokeStyle = vRoot.rc(g.infill, 0.5); c.lineWidth = R * 0.008; c.beginPath()
                        for (i = 0; i < 6; ++i) { a = Math.PI / 6 + i * Math.PI / 3; c.lineTo(cx + R * 0.5 * Math.cos(a), cy + R * 0.5 * Math.sin(a)) }
                        c.closePath(); c.stroke()
                        var nb = 36, sw = 270 / nb
                        for (i = 0; i < nb; ++i) {
                            var a0 = (-225 + sw * i + sw * 0.1) * Math.PI / 180, a1 = (-225 + sw * (i + 1) - sw * 0.1) * Math.PI / 180, sk = 0.035
                            c.fillStyle = vRoot.rc(g.dimColor, 1); c.beginPath()
                            c.moveTo(cx + R * 0.74 * Math.cos(a0), cy + R * 0.74 * Math.sin(a0))
                            c.lineTo(cx + R * 0.74 * Math.cos(a1), cy + R * 0.74 * Math.sin(a1))
                            c.lineTo(cx + R * 0.90 * Math.cos(a1 + sk), cy + R * 0.90 * Math.sin(a1 + sk))
                            c.lineTo(cx + R * 0.90 * Math.cos(a0 + sk), cy + R * 0.90 * Math.sin(a0 + sk))
                            c.closePath(); c.fill()
                        }
                        c.fillStyle = vRoot.rc(g.gaugeLabels, 1); c.font = "bold " + Math.round(R * 0.095) + "px \"" + g.fam + "\""
                        for (i = 0; i <= n; ++i) { a = vRoot.ang(i / n); g.readableText(c, vRoot.lab(i, n), cx + R * 0.62 * Math.cos(a), cy + R * 0.62 * Math.sin(a)) }
                    } else {                                                   // vecbmw: thin progressive arc
                        c.strokeStyle = vRoot.rc(g.dimColor, 1); c.lineWidth = R * 0.05; c.lineCap = "round"
                        c.beginPath(); c.arc(cx, cy, R * 0.88, vRoot.ang(0), vRoot.ang(1)); c.stroke()
                        c.lineCap = "butt"
                        if (vRoot.redF < 1) {
                            c.strokeStyle = vRoot.rc(g.redZone, 0.55); c.lineWidth = R * 0.016
                            c.beginPath(); c.arc(cx, cy, R * 0.80, vRoot.ang(vRoot.redF), vRoot.ang(1)); c.stroke()
                        }
                        for (i = 0; i <= n * 4; ++i) {
                            f = i / (n * 4); a = vRoot.ang(f); var m4 = i % 4 === 0
                            r0 = R * (m4 ? 0.70 : 0.73); r1 = R * 0.76
                            c.strokeStyle = vRoot.rc(g.scaleMarks, 0.9); c.lineWidth = R * (m4 ? 0.012 : 0.005)
                            c.beginPath(); c.moveTo(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a)); c.lineTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a)); c.stroke()
                        }
                        c.fillStyle = vRoot.rc(g.gaugeLabels, 1); c.font = Math.round(R * 0.085) + "px \"" + g.fam + "\""
                        for (i = 0; i <= n; ++i) { a = vRoot.ang(i / n); g.readableText(c, vRoot.lab(i, n), cx + R * 0.60 * Math.cos(a), cy + R * 0.60 * Math.sin(a)) }
                    }
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                Connections {
                    target: g
                    function onPArtChanged() { vFace.requestPaint() } function onLimKeyChanged() { vFace.requestPaint() }
                    function onInfillChanged() { vFace.requestPaint() } function onRedZoneChanged() { vFace.requestPaint() }
                    function onScaleMarksChanged() { vFace.requestPaint() } function onDialTextChanged() { vFace.requestPaint() }
                    function onGaugeLabelsChanged() { vFace.requestPaint() } function onDimColorChanged() { vFace.requestPaint() }
                }
                Connections { target: Theme; function onChanged() { vFace.requestPaint() } }
            }
            // the moving part: lit ring / blocks / progressive arc and the needle
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: vLive
                anchors.centerIn: parent
                width: vRoot.d; height: vRoot.d
                opacity: g.flash
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var w = width, R = w / 2, cx = R, cy = R, i, a, k = vRoot.kind, fr = g.dfrac
                    if (w < 8) return
                    if (k === "vecaudi" || k === "vecferrari") {
                        if (k === "vecferrari" && fr > 0.004) {
                            c.strokeStyle = fr >= vRoot.redF ? vRoot.rc(g.redZone, 1) : vRoot.rc(g.infill, 1); c.lineWidth = R * 0.085; c.lineCap = "butt"
                            c.beginPath(); c.arc(cx, cy, R * 0.86, vRoot.ang(0), vRoot.ang(fr)); c.stroke()
                        }
                        a = vRoot.ang(fr)
                        c.save(); c.translate(cx, cy); c.rotate(a)
                        c.shadowColor = "rgba(0,0,0,0.6)"; c.shadowBlur = R * 0.03; c.shadowOffsetY = R * 0.01
                        c.fillStyle = vRoot.rc(g.needleColor, 1); c.beginPath()
                        if (k === "vecaudi") {
                            c.moveTo(R * 0.86, 0); c.lineTo(0, -R * 0.022); c.lineTo(-R * 0.14, -R * 0.016); c.lineTo(-R * 0.14, R * 0.016); c.lineTo(0, R * 0.022)
                        } else {
                            c.moveTo(R * 0.80, 0); c.lineTo(0, -R * 0.012); c.lineTo(-R * 0.2, -R * 0.02); c.lineTo(-R * 0.2, R * 0.02); c.lineTo(0, R * 0.012)
                        }
                        c.closePath(); c.fill(); c.restore()
                        var hg = c.createRadialGradient(cx - R * 0.02, cy - R * 0.02, R * 0.005, cx, cy, R * 0.07)
                        hg.addColorStop(0, k === "vecaudi" ? "#F4F6F8" : vRoot.rc(g.hubColor, 1)); hg.addColorStop(1, k === "vecaudi" ? "#4A4E54" : Qt.darker(g.hubColor, 2))
                        c.fillStyle = hg; c.beginPath(); c.arc(cx, cy, R * 0.07, 0, 2 * Math.PI); c.fill()
                    } else if (k === "veclambo") {
                        var nb = 36, sw = 270 / nb, lit = Math.round(fr * nb), t
                        for (i = 0; i < lit; ++i) {
                            t = i / nb
                            var col = t >= vRoot.redF ? g.redZone : (t > 0.6 ? vRoot.mix(g.infill, g.warningZone, (t - 0.6) / 0.4) : g.infill)
                            var a0 = (-225 + sw * i + sw * 0.1) * Math.PI / 180, a1 = (-225 + sw * (i + 1) - sw * 0.1) * Math.PI / 180, sk = 0.035
                            c.fillStyle = vRoot.rc(col, 1); c.beginPath()
                            c.moveTo(cx + R * 0.74 * Math.cos(a0), cy + R * 0.74 * Math.sin(a0))
                            c.lineTo(cx + R * 0.74 * Math.cos(a1), cy + R * 0.74 * Math.sin(a1))
                            c.lineTo(cx + R * 0.90 * Math.cos(a1 + sk), cy + R * 0.90 * Math.sin(a1 + sk))
                            c.lineTo(cx + R * 0.90 * Math.cos(a0 + sk), cy + R * 0.90 * Math.sin(a0 + sk))
                            c.closePath(); c.fill()
                        }
                        a = vRoot.ang(fr)
                        c.save(); c.translate(cx, cy); c.rotate(a); c.fillStyle = vRoot.rc(g.needle, 1); c.beginPath()
                        c.moveTo(R * 0.70, 0); c.lineTo(R * 0.60, -R * 0.035); c.lineTo(R * 0.60, R * 0.035); c.closePath(); c.fill(); c.restore()
                    } else {
                        if (fr > 0.004) {
                            var steps = Math.max(2, Math.round(fr * 90)), s
                            c.lineWidth = R * 0.07; c.lineCap = "butt"
                            for (s = 0; s < steps; ++s) {
                                var f0 = fr * s / steps, f1 = fr * (s + 1) / steps
                                c.strokeStyle = f1 >= vRoot.redF ? vRoot.rc(g.redZone, 1) : vRoot.mix(g.infill, g.needle, f1)
                                c.beginPath(); c.arc(cx, cy, R * 0.88, vRoot.ang(f0) - 0.004, vRoot.ang(f1) + 0.004); c.stroke()
                            }
                        }
                        a = vRoot.ang(fr)
                        c.shadowColor = vRoot.rc(g.mainColor, 0.9); c.shadowBlur = R * 0.05
                        c.fillStyle = "#FFFFFF"; c.beginPath(); c.arc(cx + R * 0.88 * Math.cos(a), cy + R * 0.88 * Math.sin(a), R * 0.04, 0, 2 * Math.PI); c.fill()
                    }
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { vLive.requestPaint() } function onMainColorChanged() { vLive.requestPaint() }
                    function onPArtChanged() { vLive.requestPaint() } function onLimKeyChanged() { vLive.requestPaint() }
                    function onInfillChanged() { vLive.requestPaint() } function onNeedleChanged() { vLive.requestPaint() }
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                // S3u: with a needle the numbers run round the lower half too: kept between the two end numbers
                x: (vRoot.width - width) / 2
                y: (vRoot.height - vRoot.d) / 2 + vRoot.d * (vRoot.needleStyle ? 0.62 : 0.40)
                width: vRoot.d * (vRoot.needleStyle ? 0.3 : 0.5); height: vRoot.d * (vRoot.needleStyle ? 0.14 : 0.22)
                horizontalAlignment: Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
            }
            FitText {
                isLabel: true
                visible: g.tLab
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: (vRoot.width - vRoot.d) / 2 + vRoot.d * 0.3
                y: (vRoot.height - vRoot.d) / 2 + vRoot.d * (vRoot.needleStyle ? 0.78 : 0.62)
                width: vRoot.d * 0.4; height: vRoot.d * 0.07
                horizontalAlignment: Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }

    // ================================================================ artwork shapes: wing, progressive arc, arc bar, dots, hexagon, ladder
    // images: art/<shape>_<palette>_face_<kind>.png (frame, numbers) and _lit_<kind>.png (gradient + bloom), the lit one revealed up to the value
    Component {
        id: artShapeC
        Item {
            id: sRoot
            readonly property var sh: g.artShapes[g.artShape]
            readonly property string kind: g.cfg.type === "speed" ? "speed" : (g.cfg.type === "rpm" ? "rpm" : "gen")
            readonly property string faceKind: sh.face.indexOf(kind) >= 0 ? kind : "gen"
            readonly property string litKind: sh.lit.length === 0 ? "gen" : (sh.lit.indexOf(kind) >= 0 ? kind : sh.lit[0])
            readonly property bool mirror: g.artShape === "wing" && kind === "rpm"
            readonly property real sc: Math.min(width / sh.iw, height / sh.ih)
            // S3k: face and lit part can each come from another colour of the same shape, or be switched off;
            // the face is the one without numbers, the numbers are drawn (they follow the scale and Flip)
            readonly property string palette: g.pArt.split("_")[1] || "bmw"
            readonly property string facePal: g.artPart("art_face", palette)
            readonly property string litPal: g.artPart("art_arc", palette)
            readonly property url litUrl: litPal === "off" ? "" : g.artUrl(g.artShape + "_" + litPal + "_lit_" + litKind)
            onLitUrlChanged: { litMask.loadImage(litUrl); litMask.requestPaint() }
            Image {
                id: faceImg
                anchors.centerIn: parent
                width: sRoot.sh.iw * sRoot.sc; height: sRoot.sh.ih * sRoot.sc
                opacity: sRoot.facePal === "off" ? 0 : 1
                source: sRoot.facePal === "off" ? "" : g.artUrl(g.artShape + "_" + sRoot.facePal + "_face_gen")
                smooth: true
            }
            Canvas {                                          // S3k: the scale numbers, drawn
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: shapeNums
                anchors.centerIn: parent
                width: faceImg.width; height: faceImg.height
                visible: g.artNumsOn
                readonly property string key: [width, height, g.limKey, "" + g.artNumColour, g.artNumSize, g.artNumDist, g.artShape, g.mirrorX, g.useKmh, g.cfg.type].join("|")
                onKeyChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var sh = sRoot.sh, k = width / sh.iw, n = g.nLab(8), i, a, x, y
                    if (width < 16) return
                    c.scale(k, k)
                    c.textAlign = "center"; c.textBaseline = "middle"; c.fillStyle = "" + g.artNumColour
                    if (g.artShape === "vbar") {
                        c.font = "italic bold " + Math.round(33 * g.artNumSize) + "px \"" + g.fam + "\""
                        for (i = 0; i <= n; ++i) g.readableText(c, g.scaleLabel(i, n), sh.iw * 0.2 + g.artNumDist * 40, sh.ih * (0.916 - 0.84 * i / n))
                        return
                    }
                    var cx = 400, cy = 450, r = 369, st = 180, sw = 180
                    if (g.artShape === "wing") { cx = 400; cy = 485; r = 391; st = sh.ang[2]; sw = sh.ang[3]; if (sRoot.mirror) { st = st + sw; sw = -sw } }
                    else if (g.artShape === "prog" || g.artShape === "dots") { cx = sh.ang[0]; cy = sh.ang[1]; r = 395 }
                    r += g.artNumDist * 60
                    c.font = (g.artShape === "wing" ? "italic " : "") + "bold " + Math.round(35 * g.artNumSize) + "px \"" + g.fam + "\""
                    for (i = 0; i <= n; ++i) {
                        a = (st + sw * i / n) * Math.PI / 180
                        g.readableText(c, g.scaleLabel(i, n), cx + r * Math.cos(a), cy + r * Math.sin(a))
                    }
                }
            }
            Canvas {
                readonly property string colourKeyNow: g.gaugeColourKey      // a colour changed: draw again
                onColourKeyNowChanged: requestPaint()
                id: litMask
                anchors.centerIn: parent
                width: faceImg.width; height: faceImg.height
                opacity: g.flash
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    var f = g.dfrac
                    if (sRoot.litPal === "off" || !isImageLoaded(sRoot.litUrl) || f < 0.004) return
                    var s = width / sRoot.sh.iw
                    c.scale(s, s)
                    c.beginPath()
                    if (sRoot.sh.ang) {
                        var a = sRoot.sh.ang, st = a[2], sw = a[3]
                        if (sRoot.mirror) { st = a[2] + a[3]; sw = -a[3] }
                        c.moveTo(a[0], a[1])
                        c.arc(a[0], a[1], 900, st * Math.PI / 180, (st + sw * f) * Math.PI / 180, sw < 0)
                    } else if (sRoot.sh.lin === "x") {
                        c.rect(50, 0, 700 * f, sRoot.sh.ih)
                    } else {
                        c.rect(0, 460 - 420 * f, sRoot.sh.iw, sRoot.sh.ih)
                    }
                    c.closePath(); c.clip()
                    c.drawImage(sRoot.litUrl, 0, 0, sRoot.sh.iw, sRoot.sh.ih)
                }
                Component.onCompleted: loadImage(sRoot.litUrl)
                onImageLoaded: requestPaint()
                onWidthChanged: requestPaint()
                Connections {
                    target: g
                    function onDfracChanged() { litMask.requestPaint() } function onLimKeyChanged() { litMask.requestPaint() }
                    function onPArtChanged() { litMask.loadImage(sRoot.litUrl); litMask.requestPaint() }
                }
            }
            FitText {
                visible: g.tVal
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                x: faceImg.x + faceImg.width * sRoot.sh.tx[0]; y: faceImg.y + faceImg.height * sRoot.sh.tx[1]
                // the ladder: the room right of it in the box is its too
                width: g.artShape === "vbar" ? Math.max(faceImg.width * sRoot.sh.tx[2], sRoot.width - x - 2) : faceImg.width * sRoot.sh.tx[2]
                height: faceImg.height * sRoot.sh.tx[3]
                horizontalAlignment: g.artShape === "vbar" ? Text.AlignLeft : Text.AlignHCenter
                font.bold: true
                text: g.valueText
                color: g.valueColor
            }
            FitText {
                isLabel: true
                scale: g.tScale
                offX: g.tDx * g.width; offY: g.tDy * g.height
                visible: (g.tLab) && (sRoot.sh.lb[2] > 0)
                x: faceImg.x + faceImg.width * sRoot.sh.lb[0]; y: faceImg.y + faceImg.height * sRoot.sh.lb[1]
                width: g.artShape === "vbar" ? Math.max(faceImg.width * sRoot.sh.lb[2], sRoot.width - x - 2) : faceImg.width * sRoot.sh.lb[2]
                height: faceImg.height * sRoot.sh.lb[3]
                horizontalAlignment: g.artShape === "vbar" ? Text.AlignLeft : Text.AlignHCenter
                text: g.labelOut + "  " + g.labUnit
                color: g.labelColor
            }
        }
    }
}
