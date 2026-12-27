// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// Cog wheels (item type "cog"): their outlines, drawn as plain shapes and made of metal by the material shader.
// teeth / arms: whether a style has that many of them to set; swing: it swings to and fro instead of turning
var list = [
    { k: "spoke",   n: "Spoked",        teeth: 30, arms: 5 }, { k: "solid",  n: "Solid",       teeth: 24, arms: 0 },
    { k: "holes",   n: "Drilled",       teeth: 32, arms: 6 }, { k: "skel",   n: "Skeleton",    teeth: 40, arms: 3 },
    { k: "ratchet", n: "Ratchet",       teeth: 18, arms: 4 }, { k: "ring",   n: "Ring gear",   teeth: 44, arms: 0 },
    { k: "balance", n: "Balance wheel", teeth: 0,  arms: 2, swing: true },
    { k: "turbine", n: "Turbine",       teeth: 0,  arms: 13 }, { k: "disc",  n: "Brake disc",  teeth: 0,  arms: 10 } ]
function get(k) { for (var i = 0; i < list.length; ++i) if (list[i].k === k) return list[i]; return list[0] }
function draw(c, kind, R, teeth, arms) {      // centred on 0, 0
    var P = Math.PI * 2, i, a
    function ring(ro, ri) { c.strokeStyle = "#FFFFFF"; c.lineWidth = ro - ri; c.beginPath(); c.arc(0, 0, (ro + ri) / 2, 0, P); c.stroke() }
    function hole(x, y, r) { c.globalCompositeOperation = "destination-out"; c.beginPath(); c.arc(x, y, r, 0, P); c.fill(); c.globalCompositeOperation = "source-over" }
    function rimTeeth(ro, h, saw) { c.beginPath(); for (i = 0; i < teeth; ++i) { a = i / teeth * P; var s = P / teeth, r = ro - h
            if (saw) { c.lineTo(Math.cos(a) * r, Math.sin(a) * r); c.lineTo(Math.cos(a + s * 0.12) * ro, Math.sin(a + s * 0.12) * ro); c.lineTo(Math.cos(a + s * 0.25) * ro, Math.sin(a + s * 0.25) * ro) }
            else [[0, r], [0.17, r], [0.30, ro - h * 0.1], [0.36, ro], [0.52, ro], [0.58, ro - h * 0.1], [0.71, r]].forEach(function (q) { c.lineTo(Math.cos(a + s * q[0]) * q[1], Math.sin(a + s * q[0]) * q[1]) }) } c.closePath(); c.fill() }
    function spokes(ri, ro, w0, w1, bend) { for (i = 0; i < arms; ++i) { c.save(); c.rotate(i / arms * P); c.beginPath(); c.moveTo(-w0, -ri * 0.6)
            c.quadraticCurveTo(-w1 * 0.8 + bend, -(ri + ro) / 2, -w1 * 1.7, -ro); c.lineTo(w1 * 1.7, -ro); c.quadraticCurveTo(w1 * 0.8 + bend, -(ri + ro) / 2, w0, -ri * 0.6); c.closePath(); c.fill(); c.restore() } }
    var h = teeth > 0 ? Math.min(R * 0.16, R * 4.6 / teeth) : 0
    c.fillStyle = "#FFFFFF"
    if (kind === "solid" || kind === "holes") { rimTeeth(R, h, false); if (kind === "holes") for (i = 0; i < arms; ++i) { a = i / arms * P; hole(Math.cos(a) * R * 0.52, Math.sin(a) * R * 0.52, Math.min(R * 0.17, R * 1.25 / arms)) } hole(0, 0, R * 0.07); return }
    if (kind === "ring") { rimTeeth(R, h, false); hole(0, 0, R * 0.74); return }
    if (kind === "turbine") { for (i = 0; i < arms; ++i) { c.save(); c.rotate(i / arms * P); c.beginPath(); c.moveTo(0, -R * 0.12); c.quadraticCurveTo(R * 0.05, -R * 0.6, -R * 0.16, -R * 0.93); c.lineTo(R * 1.7 / arms, -R * 0.93); c.quadraticCurveTo(R * 0.30, -R * 0.5, R * 0.16, -R * 0.1); c.closePath(); c.fill(); c.restore() } ring(R, R * 0.92); ring(R * 0.24, R * 0.04); return }
    if (kind === "disc") { ring(R, R * 0.44); for (i = 0; i < arms * 2; ++i) for (var j = 0; j < 4; ++j) { a = (i / arms / 2 + j * 0.017) * P; var rr = R * (0.53 + j * 0.125); hole(Math.cos(a) * rr, Math.sin(a) * rr, R * 0.026) }
                           ring(R * 0.40, R * 0.10); for (i = 0; i < 5; ++i) { a = i / 5 * P; hole(Math.cos(a) * R * 0.25, Math.sin(a) * R * 0.25, R * 0.045) } for (i = 0; i < arms; ++i) { c.save(); c.rotate(i / arms * P); c.fillRect(-R * 0.035, -R * 0.47, R * 0.07, R * 0.1); c.restore() } return }
    if (kind === "balance") { ring(R * 0.96, R * 0.85); spokes(R * 0.1, R * 0.9, R * 0.05, R * 0.045, 0); ring(R * 0.13, R * 0.03); for (i = 0; i < 12; ++i) { a = (i + 0.5) / 12 * P; c.beginPath(); c.arc(Math.cos(a) * R * 0.955, Math.sin(a) * R * 0.955, R * 0.042, 0, P); c.fill() } return }
    rimTeeth(R, h, kind === "ratchet"); hole(0, 0, R - h - R * (kind === "skel" ? 0.085 : 0.15)); ring(R * (kind === "skel" ? 0.14 : 0.21), R * 0.05); spokes(R * 0.18, R - h - R * 0.05, R * (kind === "skel" ? 0.045 : 0.085), R * (kind === "skel" ? 0.028 : 0.045), kind === "skel" ? R * 0.16 : 0)
}
