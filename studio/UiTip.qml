import QtQuick
import QtQuick.Window
import "UiStyle.js" as S

// Hover tip: put it inside a control and bind hovered to the control's mouse area. After a short wait a small
// bubble with text appears under the control (above it near the bottom of the window), over everything else.
Item {
    id: tp
    property string text: ""
    property bool hovered: false
    property Item target: parent
    width: 0; height: 0
    Timer { id: wait; interval: 500; onTriggered: bubble.place() }
    onHoveredChanged: { if (hovered && text !== "") wait.restart(); else { wait.stop(); bubble.visible = false } }
    TextMetrics { id: tm; font.pixelSize: S.fs; text: tp.text }
    Rectangle {
        id: bubble
        parent: tp.Window.contentItem
        visible: false
        z: 10000
        width: Math.min(300, tm.width + 2) + 20
        height: tt.implicitHeight + 14
        radius: 5
        color: "#2B3139"; border.color: S.line
        function place() {
            if (!tp.target || !parent) return
            var p = tp.target.mapToItem(parent, 0, 0), W = parent.width, H = parent.height
            var bx = Math.max(6, Math.min(W - width - 6, p.x + tp.target.width / 2 - width / 2))
            var by = p.y + tp.target.height + 6
            if (by + height > H - 6) by = p.y - height - 6
            x = bx; y = Math.max(6, by)
            visible = true
        }
        Text { id: tt; x: 10; y: 7; width: parent.width - 20; wrapMode: Text.WordWrap; text: tp.text; color: S.text; font.pixelSize: S.fs }
    }
}
