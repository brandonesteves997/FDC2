// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The marks of the Clock's watch face. In a file of its own: inside ClockWidget.qml it took the Qt 6.4 compiler over six minutes.
function paint(c, R, o) {
    var i, m = o.face, roman = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    c.reset(); if (R < 6) return
    c.translate(R, R)
    if (o.disc) {
        var gr = c.createRadialGradient(0, -R * 0.3, R * 0.1, 0, 0, R); gr.addColorStop(0, o.panelTop); gr.addColorStop(1, o.panel)
        c.fillStyle = gr; c.beginPath(); c.arc(0, 0, R * 0.985, 0, 6.2832); c.fill()
    }
    c.strokeStyle = o.edge; c.lineWidth = Math.max(1, R * 0.03); c.beginPath(); c.arc(0, 0, R * 0.97, 0, 6.2832); c.stroke()
    if (m === "plain") return
    for (i = 0; i < 60; ++i) {
        var a = i * Math.PI / 30, big = i % 5 === 0, q = i % 15 === 0
        if (!big && (m === "dots" || m === "roman" || m === "numbers") && m !== "numbers") continue
        c.save(); c.rotate(a)
        c.fillStyle = big ? o.text : o.dim
        if (m === "dots") { c.beginPath(); c.arc(0, -R * 0.84, R * (q ? 0.045 : 0.028), 0, 6.2832); c.fill() }
        else if (m === "race") { if (i >= 55 || i === 0) c.fillStyle = o.accent; c.fillRect(-R * (big ? 0.022 : 0.008), -R * 0.92, R * (big ? 0.044 : 0.016), R * (big ? 0.17 : 0.09)) }
        else c.fillRect(-R * (big ? 0.012 : 0.006), -R * 0.92, R * (big ? 0.024 : 0.012), R * (big ? (m === "ticks" ? (q ? 0.16 : 0.11) : 0.06) : 0.04))
        c.restore()
    }
    if (m === "numbers" || m === "roman" || m === "race") {
        c.fillStyle = o.text; c.textAlign = "center"; c.textBaseline = "middle"
        c.font = (m === "race" ? "bold " : "") + Math.round(R * (m === "roman" ? 0.15 : m === "race" ? 0.2 : 0.19)) + "px " + (m === "roman" ? "serif" : "sans-serif")
        for (i = 0; i < 12; ++i) {
            if (m === "race" && i % 3 !== 0) continue
            var b = i * Math.PI / 6, rr = R * (m === "race" ? 0.62 : 0.72); c.fillText(m === "roman" ? roman[i] : "" + (i === 0 ? 12 : i), Math.sin(b) * rr, -Math.cos(b) * rr + R * 0.01)
        }
    }
}
