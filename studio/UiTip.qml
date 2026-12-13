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
    // S3g: the tip only comes up when the mouse has really stayed on the control for half a second. A second,
    // independent hover check (a HoverHandler on the control itself) guards against a mouse area that still says
    // "hovered" after the mouse has already moved on, which made tips pop up for things only passed over.
    HoverHandler { id: hh; parent: tp.target; onHoveredChanged: { if (!hovered) tp.hide(); else if (tp.hovered && tp.text !== "") wait.restart() } }
    Timer { id: wait; interval: 550; onTriggered: { if (tp.hovered && hh.hovered && tp.visible) bubble.place() } }
    onHoveredChanged: { if (hovered && hh.hovered && text !== "") wait.restart(); else if (!hovered) hide() }
    // S3g: a tip never lingers: it goes when the mouse leaves, when its control is hidden, rebuilt or removed,
    // when the window loses focus, and in any case after a few seconds
    function hide() { wait.stop(); later.stop(); bubble.visible = false }
    Timer { id: later; interval: 4000; onTriggered: tp.hide() }
    onVisibleChanged: if (!visible) hide()
    onTextChanged: if (text === "") hide()
    Component.onDestruction: hide()
    Connections { target: tp.Window.window; function onActiveChanged() { if (tp.Window.window && !tp.Window.window.active) tp.hide() } }
    TextMetrics { id: tm; font.pixelSize: S.fs; text: tp.text }
    Rectangle {
        id: bubble
        parent: tp.Window.contentItem
        visible: false
        z: 10000
        width: Math.min(300, tm.width + 2) + 20
        height: tt.implicitHeight + 14
        radius: 5
        color: S.tipBg; border.color: S.line
        function place() {
            if (!tp.target || !parent) return
            var p = tp.target.mapToItem(parent, 0, 0), W = parent.width, H = parent.height
            var bx = Math.max(6, Math.min(W - width - 6, p.x + tp.target.width / 2 - width / 2))
            var by = p.y + tp.target.height + 6
            if (by + height > H - 6) by = p.y - height - 6
            x = bx; y = Math.max(6, by)
            visible = true
            later.restart()
        }
        Text { id: tt; x: 10; y: 7; width: parent.width - 20; wrapMode: Text.WordWrap; text: tp.text; color: S.text; font.pixelSize: S.fs }
    }
}
