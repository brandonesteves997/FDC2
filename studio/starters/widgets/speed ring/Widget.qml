import QtQuick

// Copy this folder, give the copy a new name, and change what you like.
// car      the readings:      car.speed, car.rpm, car.coolant ... (the whole list is in the README one folder up)
// look     the theme:         look.accent, look.text, look.track ...
// settings your own settings: settings.top is the one called "top" in widget.json
Item {
    id: w
    readonly property real side: Math.min(width, height)
    property real part: Math.max(0, Math.min(1, car.speed / settings.top))
    Behavior on part { enabled: !look.still; NumberAnimation { duration: 200 } }

    Canvas {
        id: ring
        anchors.centerIn: parent
        width: w.side; height: w.side
        // draw again whenever one of these changes
        property var why: [w.part, settings.width, settings.look, settings.warn, look.accent, look.track, width]
        onWhyChanged: requestPaint()
        onPaint: {
            var c = getContext("2d"), t = w.side * settings.width / 100, r = w.side / 2 - t / 2 - 1, from = Math.PI * 0.75, all = Math.PI * 1.5
            c.reset()
            if (r < 2) return
            c.lineWidth = t; c.lineCap = settings.look
            c.strokeStyle = "" + look.track
            c.beginPath(); c.arc(w.side / 2, w.side / 2, r, from, from + all); c.stroke()
            if (w.part < 0.005) return
            c.strokeStyle = w.part > 0.9 ? "" + settings.warn : "" + look.accent
            c.beginPath(); c.arc(w.side / 2, w.side / 2, r, from, from + all * w.part); c.stroke()
        }
    }
    Text {
        anchors.centerIn: parent
        text: car.live ? Math.round(car.speed) : "--"
        color: look.numbers; font.bold: true; font.pixelSize: Math.max(8, w.side * 0.3)
    }
    Text {
        visible: settings.unit
        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 + w.side * 0.19
        text: car.speedUnit
        color: look.dimText; font.pixelSize: Math.max(7, w.side * 0.1)
    }
}
