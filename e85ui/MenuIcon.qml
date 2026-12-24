import QtQuick

// Small line icons drawn with Canvas (no image files). name = the icon to draw.
Canvas {
    id: ic
    property string name: ""
    property color color: Theme.text
    property real lineW: 1.8
    property string pack: Theme.iconPack       // S2: part of the theme. oem (FDC2 OEM) | cartoon | realistic | neon | blueprint | retro | glass
    onPackChanged: requestPaint()
    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var c = getContext("2d"); c.reset()
        if (width < 2 || height < 2) return
        c.scale(width / 24, height / 24)
        c.strokeStyle = "" + color; c.fillStyle = "" + color
        c.lineWidth = lineW; c.lineCap = ic.pack === "retro" ? "butt" : "round"; c.lineJoin = ic.pack === "retro" ? "miter" : "round"
        var pk = ic.pack, lw0 = lineW
        var dark = "#14141c", hi = "" + Qt.lighter(color, 1.55), lo = "" + Qt.darker(color, 1.6)
        // pack styling: every shape is stroked (and, for closed shapes, filled) through these two helpers
        function paintStroke() {
            if (pk === "cartoon") {                                    // thick dark outline under a bright line
                c.lineWidth = lw0 * 2.6; c.strokeStyle = dark; c.stroke()
                c.lineWidth = lw0 * 1.5; c.strokeStyle = "" + color; c.stroke()
            } else if (pk === "neon") {                                // glowing thin line
                c.shadowColor = "" + color; c.shadowBlur = 9; c.lineWidth = lw0 * 0.9; c.strokeStyle = hi; c.stroke(); c.stroke()
                c.shadowBlur = 0
            } else if (pk === "blueprint") {                           // thin dashed drawing line
                c.setLineDash([2.2, 1.6]); c.lineWidth = lw0 * 0.55; c.stroke(); c.setLineDash([])
            } else if (pk === "retro") {                               // chunky square line with a hard shadow
                c.save(); c.translate(1.3, 1.3); c.lineWidth = lw0 * 1.7; c.strokeStyle = lo; c.stroke(); c.restore()
                c.lineWidth = lw0 * 1.7; c.stroke()
            } else if (pk === "realistic") {                           // soft drop shadow under a polished line
                c.shadowColor = "rgba(0,0,0,0.65)"; c.shadowBlur = 3; c.shadowOffsetY = 1.4
                c.lineWidth = lw0 * 1.25; c.strokeStyle = "" + color; c.stroke()
                c.shadowBlur = 0; c.shadowOffsetY = 0
                c.lineWidth = lw0 * 0.35; c.strokeStyle = hi; c.stroke()
            } else if (pk === "glass") {
                c.lineWidth = lw0 * 1.2; c.strokeStyle = "rgba(255,255,255,0.55)"; c.stroke()
                c.lineWidth = lw0 * 0.5; c.strokeStyle = "" + color; c.stroke()
            } else c.stroke()
        }
        function paintFill() {                                         // closed shapes only
            if (pk === "cartoon") { c.fillStyle = "" + Qt.rgba(color.r, color.g, color.b, 0.42); c.fill() }
            else if (pk === "realistic") {
                var gr = c.createLinearGradient(0, 3, 0, 21); gr.addColorStop(0, hi); gr.addColorStop(1, lo)
                c.fillStyle = gr; c.globalAlpha = 0.85; c.fill(); c.globalAlpha = 1
            } else if (pk === "glass") { c.fillStyle = "" + Qt.rgba(color.r, color.g, color.b, 0.22); c.fill() }
            else if (pk === "retro") { c.fillStyle = "" + Qt.rgba(color.r, color.g, color.b, 0.30); c.fill() }
        }
        function line(d) { c.beginPath(); c.moveTo(d[0], d[1]); for (var i = 2; i < d.length; i += 2) c.lineTo(d[i], d[i + 1]); paintStroke() }
        function poly(d) { c.beginPath(); c.moveTo(d[0], d[1]); for (var i = 2; i < d.length; i += 2) c.lineTo(d[i], d[i + 1]); c.closePath(); paintFill(); paintStroke() }
        function ring(x, y, r) { c.beginPath(); c.arc(x, y, r, 0, 6.2832); paintFill(); paintStroke() }
        function dot(x, y, r) {
            c.beginPath(); c.arc(x, y, r, 0, 6.2832)
            if (pk === "neon") { c.shadowColor = "" + color; c.shadowBlur = 9; c.fillStyle = hi; c.fill(); c.shadowBlur = 0 }
            else if (pk === "cartoon") { c.lineWidth = lw0 * 1.2; c.strokeStyle = dark; c.stroke(); c.fillStyle = "" + color; c.fill() }
            else if (pk === "realistic") { c.shadowColor = "rgba(0,0,0,0.6)"; c.shadowBlur = 2.5; c.shadowOffsetY = 1; c.fillStyle = "" + color; c.fill(); c.shadowBlur = 0; c.shadowOffsetY = 0 }
            else c.fill()
        }
        function box(x, y, w, h, r) { c.beginPath(); c.roundedRect(x, y, w, h, r, r); paintFill(); paintStroke() }
        function arc(x, y, r, a0, a1) { c.beginPath(); c.arc(x, y, r, a0, a1); paintStroke() }
        var i, a
        switch (name) {
        case "layout":   box(3, 5, 18, 14, 2); line([10, 5, 10, 19]); line([10, 12, 21, 12]); break
        case "widgets":  box(3, 3, 8, 8, 1.5); box(13, 3, 8, 8, 1.5); box(3, 13, 8, 8, 1.5); box(13, 13, 8, 8, 1.5); break
        case "theme":    ring(12, 12, 9); dot(8, 9, 1.4); dot(13, 7.5, 1.4); dot(16.5, 11, 1.4); dot(9, 15, 1.4); break
        case "display":  box(3, 4, 18, 12, 2); line([8, 20, 16, 20]); line([12, 16, 12, 20]); break
        case "edit":     poly([4, 20, 5, 15, 16, 4, 20, 8, 9, 19]); line([14, 6, 18, 10]); break
        case "settings": ring(12, 12, 3); ring(12, 12, 7);
                         for (i = 0; i < 8; ++i) { a = i * 0.7854; line([12 + Math.cos(a) * 7, 12 + Math.sin(a) * 7, 12 + Math.cos(a) * 10, 12 + Math.sin(a) * 10]) } break
        case "back":     line([15, 5, 8, 12, 15, 19]); break
        case "next":     line([9, 5, 16, 12, 9, 19]); break
        case "home":     line([3, 12, 12, 4, 21, 12]); line([6, 10, 6, 20, 18, 20, 18, 10]); line([10, 20, 10, 14, 14, 14, 14, 20]); break
        case "recent":   box(4, 8, 12, 12, 1.5); line([8, 8, 8, 4, 20, 4, 20, 16, 16, 16]); break
        case "fullscr":  line([4, 9, 4, 4, 9, 4]); line([15, 4, 20, 4, 20, 9]); line([20, 15, 20, 20, 15, 20]); line([9, 20, 4, 20, 4, 15]); break   // S3k: full screen
        case "exithu":   line([13, 4, 5, 4, 5, 20, 13, 20]); line([10, 12, 21, 12]); line([17, 8, 21, 12, 17, 16]); break
        case "close":    line([5, 5, 19, 19]); line([19, 5, 5, 19]); break
        case "check":    line([4, 12, 10, 18, 20, 6]); break
        case "menu":     line([4, 7, 20, 7]); line([4, 12, 20, 12]); line([4, 17, 20, 17]); break
        // S3: gauge and label icons redrawn after the ISO 2575 symbols: thin even lines, room inside each shape
        case "speed":    arc(12, 15, 8.5, 3.40, 6.03)
                         for (i = 0; i < 5; ++i) { a = 3.40 + i * 0.6575; line([12 + Math.cos(a) * 8.5, 15 + Math.sin(a) * 8.5, 12 + Math.cos(a) * 6.8, 15 + Math.sin(a) * 6.8]) }
                         line([12, 15, 16.6, 10.2]); dot(12, 15, 1.5); line([7, 19.5, 17, 19.5]); break
        case "rpm":      arc(12, 15, 8.5, 3.40, 6.03)
                         for (i = 0; i < 5; ++i) { a = 3.40 + i * 0.6575; line([12 + Math.cos(a) * 8.5, 15 + Math.sin(a) * 8.5, 12 + Math.cos(a) * 6.8, 15 + Math.sin(a) * 6.8]) }
                         c.save(); c.lineWidth = lw0 * 2.2; arc(12, 15, 8.5, 5.45, 6.03); c.restore()
                         line([12, 15, 8.2, 9.6]); dot(12, 15, 1.5); line([7, 19.5, 17, 19.5]); break
        case "coolant":  box(10.6, 2.5, 2.8, 10.8, 1.4); ring(12, 15.4, 2.3); line([12, 6.5, 12, 13.4])
                         line([14.6, 4.6, 17.2, 4.6]); line([14.6, 7.6, 17.2, 7.6]); line([14.6, 10.6, 17.2, 10.6])
                         for (var wv = 0; wv < 2; ++wv) {
                             var wy = 19.6 + wv * 2.6
                             c.beginPath(); c.moveTo(3, wy)
                             for (i = 0; i < 6; ++i) c.quadraticCurveTo(3 + i * 3 + 1.5, wy + (i % 2 ? 1.5 : -1.5), 6 + i * 3, wy)
                             paintStroke()
                         } break
        case "oil":      poly([5, 11, 14, 11, 16, 13, 16, 17.5, 5, 17.5]); line([15.4, 12.4, 20.6, 9.4, 21.2, 10.3, 16, 14.6])
                         line([5, 12.6, 2.8, 10.6, 2.8, 14, 5, 15.8]); line([8.2, 11, 8.2, 9, 11.2, 9, 11.2, 11])
                         c.beginPath(); c.moveTo(20.6, 13); c.quadraticCurveTo(22.2, 15.6, 20.6, 16.8); c.quadraticCurveTo(19, 15.6, 20.6, 13); c.closePath(); paintFill(); paintStroke(); break
        case "fuel":     box(4.5, 4, 8.5, 16, 1.2); box(6.4, 6.4, 4.7, 4, 0.6); line([3, 20.2, 14.5, 20.2])
                         line([13, 9, 15.8, 9, 17.4, 10.6, 17.4, 16.6, 18.8, 18, 20.4, 16.6, 20.4, 8.2, 18.4, 5.6]); break
        case "volt":     box(3, 8, 18, 11, 1.2); box(5.6, 5.8, 3, 2.2, 0.4); box(15.4, 5.8, 3, 2.2, 0.4)
                         line([6, 13.5, 9.6, 13.5]); line([7.8, 11.7, 7.8, 15.3]); line([14.4, 13.5, 18, 13.5]); break
        case "throttle": poly([8.4, 3.5, 15.6, 3.5, 17.2, 18.4, 6.8, 18.4]); line([9.6, 8, 14.4, 8]); line([9.4, 11.4, 14.6, 11.4]); line([9.2, 14.8, 14.8, 14.8])
                         line([5.5, 21, 18.5, 21]); break
        case "boost":    ring(11, 13, 6.8); ring(11, 13, 2.4); line([11, 6.2, 20.5, 6.2, 20.5, 10.2, 17.2, 10.2])
                         arc(11, 13, 4.6, 2.2, 5.6); line([11, 13, 14.2, 9.8]); break
        case "clock":    ring(12, 12, 9); line([12, 6, 12, 12, 16, 14]); break
        case "obc":      line([5, 7, 19, 7]); line([5, 12, 19, 12]); line([5, 17, 14, 17]); dot(3, 7, 0.1); break
        case "lamps":    poly([12, 3, 22, 20, 2, 20]); line([12, 9, 12, 14]); dot(12, 17, 1); break
        case "roof":     arc(12, 14, 9, 3.4, 5.9); line([3, 14, 21, 14]); ring(7, 17, 2); ring(17, 17, 2); break
        case "zcar":     box(7, 2, 10, 20, 4); line([7, 8, 17, 8]); line([8, 16, 16, 16]); line([4, 6, 7, 6]); line([17, 6, 20, 6]); line([4, 18, 7, 18]); line([17, 18, 20, 18]); break
        case "visual":   line([4, 20, 4, 14]); line([8, 20, 8, 8]); line([12, 20, 12, 4]); line([16, 20, 16, 10]); line([20, 20, 20, 15]); break   // S3v: the visualiser
        case "carplay":  box(6, 2, 12, 20, 2.5); c.beginPath(); c.moveTo(10, 8); c.lineTo(10, 15); c.lineTo(15, 11.5); c.closePath(); c.fill(); break
        case "nav":      poly([12, 3, 19, 20, 12, 16, 5, 20]); break
        case "music":    line([9, 17, 9, 5, 19, 3, 19, 15]); ring(6.5, 17, 2.5); ring(16.5, 15, 2.5); break
        case "bluetooth": line([7, 7, 17, 17, 12, 21.5, 12, 2.5, 17, 7, 7, 17]); break
        case "wifi":     line([2.5, 9.5, 6.5, 6.3, 12, 5, 17.5, 6.3, 21.5, 9.5]); line([6, 13.5, 8.5, 11.3, 12, 10.5, 15.5, 11.3, 18, 13.5]); line([9.7, 17, 12, 15.8, 14.3, 17]); line([12, 20, 12, 20.4]); break
        case "phone":    line([6, 4, 10, 4, 11, 9, 9, 10.5, 13.5, 15, 15, 13, 20, 14, 20, 18, 17, 20, 12, 18, 6, 12, 4, 7, 6, 4]); break
        case "msg":      line([4, 5, 20, 5, 20, 16, 11, 16, 7, 20, 7, 16, 4, 16, 4, 5]); break
        case "camera":   box(3, 7, 18, 12, 2); ring(12, 13, 3.5); line([8, 7, 9.5, 4, 14.5, 4, 16, 7]); break
        case "unit":     line([4, 18, 10, 6, 14, 14]); line([14, 14, 20, 6]); line([4, 20, 20, 20]); break
        case "window":   line([4, 20, 4, 8, 14, 4, 20, 8, 20, 20, 4, 20]); line([4, 14, 20, 14]); break
        case "plus":     line([12, 4, 12, 20]); line([4, 12, 20, 12]); break
        case "search":   ring(10, 10, 6); line([14.5, 14.5, 20, 20]); break                // S3v: the apps tray search box
        case "trash":    line([5, 7, 19, 7]); poly([7, 7, 8, 20, 16, 20, 17, 7]); line([10, 4, 14, 4]); line([10, 11, 10, 16]); line([14, 11, 14, 16]); break
        case "up":       line([6, 15, 12, 8, 18, 15]); break
        case "down":     line([6, 9, 12, 16, 18, 9]); break
        case "sun":      ring(12, 12, 4); for (i = 0; i < 8; ++i) { a = i * 0.7854; line([12 + Math.cos(a) * 6.5, 12 + Math.sin(a) * 6.5, 12 + Math.cos(a) * 9.5, 12 + Math.sin(a) * 9.5]) } break
        case "moon":     ring(12, 12, 8); c.beginPath(); c.arc(12, 12, 8, 1.5708, 4.7124); c.closePath(); c.fill(); break
        case "speaker":  poly([4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15]); arc(13, 12, 4, -0.9, 0.9); arc(13, 12, 8, -0.9, 0.9); break
        case "mute":     poly([4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15]); line([16, 9, 21, 15]); line([21, 9, 16, 15]); break
        case "fan":      ring(12, 12, 9); dot(12, 12, 1.6); for (i = 0; i < 3; ++i) { a = i * 2.0944 + 0.3; line([12, 12, 12 + Math.cos(a) * 7, 12 + Math.sin(a) * 7]); arc(12 + Math.cos(a) * 4, 12 + Math.sin(a) * 4, 3, a - 1.3, a + 1.3) } break
        case "snow":     for (i = 0; i < 3; ++i) { a = i * 1.0472; line([12 - Math.cos(a) * 9, 12 - Math.sin(a) * 9, 12 + Math.cos(a) * 9, 12 + Math.sin(a) * 9]) } break
        case "recirc":   arc(12, 12, 7, 0.4, 3.0); line([6, 15, 5, 10, 10, 11]); arc(12, 12, 7, 3.54, 6.1); line([18, 9, 19, 14, 14, 13]); break
        case "defrost":  poly([4, 18, 7, 6, 17, 6, 20, 18]); line([8, 10, 9.5, 12, 8, 14]); line([12, 10, 13.5, 12, 12, 14]); line([16, 10, 17.5, 12, 16, 14]); break
        case "active":   dot(12, 12, 4); ring(12, 12, 8); break
        default:         ring(12, 12, 8); break
        }
    }
}
