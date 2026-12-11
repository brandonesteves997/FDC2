import QtQuick

// A tiny picture of a gauge type (dial, bar, digits ...) for the type picker.
Canvas {
    id: gl
    property string kind: "dial"
    property color col: Theme.text
    property color dim: Theme.dimText
    onKindChanged: requestPaint()
    onColChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var w = width, h = height, m = Math.min(w, h), lw = Math.max(1.5, m * 0.08)
        ctx.lineWidth = lw
        ctx.lineCap = "round"
        ctx.strokeStyle = gl.col
        ctx.fillStyle = gl.col
        if (kind === "dial") {
            ctx.beginPath(); ctx.arc(w / 2, h * 0.58, m * 0.38, Math.PI * 0.8, Math.PI * 2.2); ctx.stroke()
            ctx.strokeStyle = gl.dim
            ctx.beginPath(); ctx.moveTo(w / 2, h * 0.58); ctx.lineTo(w * 0.68, h * 0.34); ctx.stroke()
        } else if (kind === "arc") {
            ctx.beginPath(); ctx.arc(w / 2, h * 0.62, m * 0.36, Math.PI * 1.05, Math.PI * 1.95); ctx.stroke()
            ctx.lineWidth = lw * 1.8
            ctx.beginPath(); ctx.arc(w / 2, h * 0.62, m * 0.36, Math.PI * 1.05, Math.PI * 1.6); ctx.stroke()
        } else if (kind === "bar") {
            ctx.strokeStyle = gl.dim
            ctx.strokeRect(w * 0.1, h * 0.38, w * 0.8, h * 0.24)
            ctx.fillRect(w * 0.1, h * 0.38, w * 0.5, h * 0.24)
        } else if (kind === "vbar") {
            ctx.strokeStyle = gl.dim
            ctx.strokeRect(w * 0.38, h * 0.1, w * 0.24, h * 0.8)
            ctx.fillRect(w * 0.38, h * 0.5, w * 0.24, h * 0.4)
        } else if (kind === "segments") {
            for (var i = 0; i < 5; ++i) {
                ctx.globalAlpha = i < 3 ? 1.0 : 0.35
                ctx.fillRect(w * (0.08 + i * 0.18), h * 0.4, w * 0.13, h * 0.2)
            }
        } else if (kind === "digital") {
            ctx.font = "bold " + Math.round(m * 0.5) + "px monospace"
            ctx.textAlign = "center"; ctx.textBaseline = "middle"
            ctx.fillText("88", w / 2, h / 2)
        } else if (kind === "text") {
            ctx.font = "bold " + Math.round(m * 0.5) + "px sans-serif"
            ctx.textAlign = "center"; ctx.textBaseline = "middle"
            ctx.fillText("Aa", w / 2, h / 2)
        } else if (kind === "spark") {
            ctx.beginPath()
            ctx.moveTo(w * 0.08, h * 0.65); ctx.lineTo(w * 0.3, h * 0.4); ctx.lineTo(w * 0.5, h * 0.55)
            ctx.lineTo(w * 0.7, h * 0.25); ctx.lineTo(w * 0.92, h * 0.45)
            ctx.stroke()
        } else {                                   // minimal
            ctx.beginPath(); ctx.arc(w * 0.3, h / 2, m * 0.1, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.moveTo(w * 0.5, h / 2); ctx.lineTo(w * 0.9, h / 2); ctx.stroke()
        }
    }
}
