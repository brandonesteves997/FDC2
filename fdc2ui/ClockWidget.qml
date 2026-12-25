import QtQuick

// The Clock: time, date, seconds, outside temperature and a watch face, in nine styles (PartKit.js "clock").
KitWidget {
    id: w
    kind: "clock"
    property date now: new Date()
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: w.visible; onTriggered: { interval = 1000 - (Date.now() % 1000) + 5; w.now = new Date() } }
    // the car's own clock where it sends one (Vehicle.clockText is this device's when it does not)
    readonly property var hm: {
        if (acting === "early") return [9, 5]
        var p = g("from") === "car" ? ("" + Vehicle.clockText).split(":") : []
        return p.length === 2 && !isNaN(parseInt(p[0])) ? [parseInt(p[0]), parseInt(p[1])] : [now.getHours(), now.getMinutes()]
    }
    readonly property bool zeroOn: g("zero")
    onZeroOnChanged: actOut("early")
    function two(n) { return (n < 10 ? "0" : "") + n }
    readonly property int hour: g("h24") ? hm[0] : (hm[0] % 12 === 0 ? 12 : hm[0] % 12)
    readonly property string hh: g("zero") ? two(hour) : "" + hour
    readonly property var loc: Qt.locale("en_GB")
    function dateText() {
        switch (g("datefmt")) {
        case "long": return now.toLocaleDateString(loc, "dddd d MMMM")
        case "mid": return now.toLocaleDateString(loc, "ddd d MMM")
        case "slash": return now.toLocaleDateString(loc, "dd/MM/yyyy")
        case "num": return "" + now.getDate()
        }
        return now.toLocaleDateString(loc, "d MMM")
    }
    readonly property bool noTemp: Vehicle.ibusStale || Vehicle.avail.extTemp === false

    KitPart {                                      // the seconds, round the outside
        id: ring
        kw: w; part: "ring"
        Canvas {
            anchors.fill: parent
            readonly property int s: ring.on ? w.now.getSeconds() : 0
            readonly property string key: [s, w.colourKey, width, height].join("|")
            onKeyChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), R = Math.min(width, height) / 2, i; c.reset(); if (R < 6) return
                c.translate(width / 2, height / 2)
                for (i = 0; i < 60; ++i) {
                    var a = i * Math.PI / 30 - Math.PI / 2, on = i <= s, big = i % 5 === 0
                    c.strokeStyle = "" + (on ? w.accent : w.dimColor); c.lineWidth = Math.max(1, R * (big ? 0.045 : 0.03)); c.lineCap = "round"
                    c.beginPath(); c.moveTo(Math.cos(a) * R * 0.95, Math.sin(a) * R * 0.95); c.lineTo(Math.cos(a) * R * (big ? 0.84 : 0.88), Math.sin(a) * R * (big ? 0.84 : 0.88)); c.stroke()
                }
            }
        }
    }
    KitPart {                                      // a watch
        id: face
        kw: w; part: "face"
        readonly property real d: Math.min(width, height)
        Canvas {
            anchors.centerIn: parent; width: face.d; height: face.d
            readonly property string key: [w.colourKey, w.g("face"), w.g("faceback"), width].join("|")
            onKeyChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"), R = width / 2, i, m = w.g("face"), roman = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
                c.reset(); if (R < 6) return
                c.translate(R, R)
                if (w.g("faceback")) {
                    var gr = c.createRadialGradient(0, -R * 0.3, R * 0.1, 0, 0, R); gr.addColorStop(0, "" + Qt.lighter(w.panel, 1.5)); gr.addColorStop(1, "" + w.panel)
                    c.fillStyle = gr; c.beginPath(); c.arc(0, 0, R * 0.985, 0, 6.2832); c.fill()
                }
                c.strokeStyle = "" + w.fade(w.dimText, 0.8); c.lineWidth = Math.max(1, R * 0.03); c.beginPath(); c.arc(0, 0, R * 0.97, 0, 6.2832); c.stroke()
                if (m === "plain") return
                for (i = 0; i < 60; ++i) {
                    var a = i * Math.PI / 30, big = i % 5 === 0, q = i % 15 === 0
                    if (!big && (m === "dots" || m === "roman" || m === "numbers") && m !== "numbers") continue
                    c.save(); c.rotate(a)
                    c.fillStyle = "" + (big ? w.dialText : w.dimText)
                    if (m === "dots") { c.beginPath(); c.arc(0, -R * 0.84, R * (q ? 0.045 : 0.028), 0, 6.2832); c.fill() }
                    else if (m === "race") { if (i >= 55 || i === 0) c.fillStyle = "" + w.accent; c.fillRect(-R * (big ? 0.022 : 0.008), -R * 0.92, R * (big ? 0.044 : 0.016), R * (big ? 0.17 : 0.09)) }
                    else c.fillRect(-R * (big ? 0.012 : 0.006), -R * 0.92, R * (big ? 0.024 : 0.012), R * (big ? (m === "ticks" ? (q ? 0.16 : 0.11) : 0.06) : 0.04))
                    c.restore()
                }
                if (m === "numbers" || m === "roman" || m === "race") {
                    c.fillStyle = "" + w.dialText; c.textAlign = "center"; c.textBaseline = "middle"
                    c.font = (m === "race" ? "bold " : "") + Math.round(R * (m === "roman" ? 0.15 : m === "race" ? 0.2 : 0.19)) + "px " + (m === "roman" ? "serif" : "sans-serif")
                    for (i = 0; i < 12; ++i) {
                        if (m === "race" && i % 3 !== 0) continue
                        var b = i * Math.PI / 6, rr = R * (m === "race" ? 0.62 : 0.72); c.fillText(m === "roman" ? roman[i] : "" + (i === 0 ? 12 : i), Math.sin(b) * rr, -Math.cos(b) * rr + R * 0.01)
                    }
                }
            }
        }
        component Hand: Rectangle {
            property real len: 0.5
            property real back: 0.08
            width: Math.max(1.5, face.d * 0.02); height: face.d * (len + back) / 2; radius: width / 2
            x: face.width / 2 - width / 2; y: face.height / 2 - face.d * len / 2
            transformOrigin: Item.Center
            property real deg: 0
            transform: Rotation { origin.x: width / 2; origin.y: face.d * len / 2; angle: deg }
        }
    }
    KitPart { id: rule; kw: w; part: "rule"; Rectangle { anchors.fill: parent; color: w.fade(w.accent, 0.8); radius: Math.min(width, height) / 2 } }
    KitPart {
        id: time
        kw: w; part: "time"
        readonly property bool two: w.g("twoline")
        KitText { width: parent.width; height: time.two ? parent.height * 0.49 : parent.height; text: time.two ? w.hh : w.hh + ":" + w.two(w.hm[1]); look: w.digits; ink: w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; side: w.across; fill: w.digits === "plain" || w.digits === "bold" || w.digits === "thin" ? 1 : 0.92 }
        KitText { visible: time.two; y: parent.height * 0.51; width: parent.width; height: parent.height * 0.49; text: w.two(w.hm[1]); look: w.digits; ink: w.digits === "bold" || w.digits === "plain" || w.digits === "thin" ? w.dimText : w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; side: w.across; fill: w.digits === "plain" || w.digits === "bold" || w.digits === "thin" ? 1 : 0.92 }
    }
    KitPart { kw: w; part: "sec"; KitText { anchors.fill: parent; text: w.two(w.now.getSeconds()); look: w.digits; ink: w.dialText; back: w.dimColor; ghost: w.unlit; glow: w.glowK; side: w.across } }
    KitPart { kw: w; part: "ampm"; KitText { anchors.fill: parent; visible: !w.g("h24"); text: w.hm[0] < 12 ? "am" : "pm"; ink: w.dimText; side: w.across } }
    KitPart { kw: w; part: "day"; KitText { anchors.fill: parent; text: w.now.toLocaleDateString(w.loc, w.g("digits") === "seg" ? "ddd" : "dddd"); look: "bold"; ink: w.dimText; side: w.across } }
    KitPart { kw: w; part: "date"; KitText { anchors.fill: parent; text: w.dateText(); ink: w.dimText; side: w.across } }
    KitPart { kw: w; part: "temp"; KitText { anchors.fill: parent; text: (w.noTemp ? "--" : Vehicle.extTemp) + " °C"; ink: w.dimText; side: w.across } }
    KitPart {                                      // the hands, over the date window
        kw: w; part: "face"
        Hand { len: 0.52; width: Math.max(2, face.d * 0.028); color: w.dialText; deg: (w.hm[0] % 12) * 30 + w.hm[1] * 0.5 }
        Hand { len: 0.8; color: w.dialText; deg: w.hm[1] * 6 }
        Hand {
            visible: w.g("second") !== "off"
            len: 0.86; back: 0.2; width: Math.max(1, face.d * 0.009); color: w.accent
            property int s: w.now.getSeconds()
            property int turns: 0
            onSChanged: if (s === 0) turns++
            deg: s * 6 + turns * 360
            Behavior on deg { enabled: w.g("second") === "sweep" && !Config.reduceMotion; NumberAnimation { duration: 1000 } }
        }
        Rectangle { anchors.centerIn: parent; width: face.d * 0.055; height: width; radius: width / 2; color: w.g("second") === "off" ? w.dialText : w.accent }
    }
}
