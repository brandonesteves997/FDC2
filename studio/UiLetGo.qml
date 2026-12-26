import QtQuick

// A click anywhere outside a box that is being typed in finishes that box (its value is kept), and still does what it was
// clicked for. One of these over the whole window; it takes nothing away from what is underneath.
Item {
    id: lg
    anchors.fill: parent
    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: {
            if (!active) return
            var f = lg.Window.activeFocusItem
            if (!f || !("cursorPosition" in f)) return
            var p = f.mapFromItem(null, point.scenePosition.x, point.scenePosition.y)
            if (p.x < -10 || p.y < -8 || p.x > f.width + 10 || p.y > f.height + 8) f.focus = false
        }
    }
}
