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
    HoverHandler { id: hh; parent: tp.target; onHoveredChanged: { if (!hovered) { tp.since = 0; tp.hide() } else if (tp.hovered && tp.text !== "") tp.begin() } }
    // a click means the control is known: its tip goes, and stays away until the mouse comes back
    property real since: 0
    Connections { target: Studio; enabled: bubble.visible; function onPointerDown() { tp.hide() } }
    // once one tip has been up, the next control's comes straight away
    function begin() { if (since === 0) since = Date.now(); if (Studio.lastPress() >= since - 400) return; wait.interval = Date.now() - S.lastTip < 400 ? 30 : 550; wait.restart() }
    // "... Key: F" or "... (Ctrl+Z)" at the end shows as a key cap
    readonly property var cap: text.match(/^([\s\S]*?)\s*(?:Key: ([^.]+)\.?|\(((?:Ctrl|Shift|Alt)\+[^)]+)\)\.?)\s*$/)
    Timer { id: wait; interval: 550; onTriggered: { if (tp.hovered && hh.hovered && tp.visible && Studio.lastPress() < tp.since - 400) bubble.place() } }
    onHoveredChanged: { if (hovered && hh.hovered && text !== "") begin(); else if (!hovered) hide() }
    // S3g: a tip never lingers: it goes when the mouse leaves, when its control is hidden, rebuilt or removed,
    // when the window loses focus, and in any case after a few seconds
    function hide() { wait.stop(); later.stop(); if (bubble.visible) { S.lastTip = Date.now(); bubble.visible = false } }
    Timer { id: later; interval: Math.max(4000, tp.text.length * 55);        // long enough to read a long one
            onTriggered: tp.hide() }
    onVisibleChanged: if (!visible) hide()
    onTextChanged: if (text === "") hide()
    Component.onDestruction: hide()
    Connections { target: tp.Window.window; function onActiveChanged() { if (tp.Window.window && !tp.Window.window.active) tp.hide() } }
    TextMetrics { id: tm; font.pixelSize: S.fs; text: tp.cap ? tp.cap[1] : tp.text }
    Rectangle {
        id: bubble
        parent: tp.Window.contentItem
        visible: false
        z: 10000
        width: Math.min(300, tm.width + 2) + 20 + capBox.room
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
        Rectangle {
            id: capBox
            readonly property real room: tp.cap !== null ? width + 8 : 0
            visible: tp.cap !== null
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
            width: capT.implicitWidth + 12; height: 20; radius: 4; color: S.bg; border.color: S.line
            Text { id: capT; anchors.centerIn: parent; text: tp.cap ? (tp.cap[2] || tp.cap[3] || "") : ""; color: S.dim; font.pixelSize: S.fsSmall }
        }
        Text { id: tt; x: 10; y: 7; width: parent.width - 20 - capBox.room; wrapMode: Text.WordWrap; text: tp.cap ? tp.cap[1] : tp.text; color: S.text; font.pixelSize: S.fs }
    }
}
