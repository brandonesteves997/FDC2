import QtQuick
import "UiStyle.js" as S

// label            value text
// [=======o------------]
// value is 0..1. moved(v) while dragging, released(v) when let go.
Item {
    id: sl
    property string label: ""
    property string valueText: ""
    property real value: 0
    property string tip: ""
    signal moved(real v)
    signal released(real v)
    width: parent ? parent.width : 280
    height: 50
    // S3b: while dragging, the knob follows the mouse at once (it no longer waits for the setting to come back),
    // and the scrolling panel cannot take the drag away
    property real dragV: 0
    readonly property bool dragging: dragMa.pressed
    readonly property real shown: dragging ? dragV : Math.max(0, Math.min(1, value))
    MouseArea { id: slh; x: 0; y: 0; width: parent.width; height: 20; hoverEnabled: true; acceptedButtons: Qt.NoButton }
    UiTip { text: sl.tip; hovered: slh.containsMouse }
    UiKey {
        name: sl.label + (sl.valueText !== "" ? ", " + sl.valueText : ""); role: Accessible.Slider; steps: true; anchors.topMargin: 18
        onStep: (by, fine) => { var v = Math.max(0, Math.min(1, sl.shown + by * (fine ? 0.002 : 0.01))); sl.moved(v); sl.released(v) }
    }
    Text { x: 0; y: 0; text: sl.label; color: S.text; font.pixelSize: S.fs; width: parent.width * 0.6; elide: Text.ElideRight }
    Rectangle { anchors.right: parent.right; y: -1; visible: sl.valueText !== ""; height: 20; width: vt.implicitWidth + 12; radius: 10; color: S.row
                Text { id: vt; anchors.centerIn: parent; text: sl.valueText; color: S.text; font.pixelSize: S.fsSmall } }
    Item {
        id: track
        x: 10; y: 22; width: parent.width - 20; height: 26
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: parent.width + 20; height: 10; radius: 5; color: S.bg; border.color: S.line }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: sl.shown * parent.width + 10; height: 10; radius: 5
                    color: S.accent }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: sl.shown * (parent.width) - 11
                    width: dragMa.pressed ? 26 : 22; height: width; radius: width / 2; color: S.white; border.color: S.accent; border.width: 3 }
        MouseArea {
            id: dragMa
            anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8; anchors.leftMargin: -12; anchors.rightMargin: -12
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            // S3u: calmer sliders. Grabbing the knob no longer makes it jump to the pointer: it moves by how far you
            // drag (a tap on the track still goes there). Hold Shift for fine moves (a fifth of the speed).
            // Ctrl + mouse wheel steps it 1 % (Ctrl + Shift: 0.2 %); the wheel alone scrolls the panel as normal.
            property real lastX: 0
            function at(mx) { return Math.max(0, Math.min(1, (mx - 12) / track.width)) }      // 12: the grab margin
            onPressed: (mouse) => {
                var knobX = sl.shown * track.width + 12
                sl.dragV = Math.abs(mouse.x - knobX) <= 16 ? sl.shown : at(mouse.x)     // on the knob: stay put
                lastX = mouse.x
                sl.moved(sl.dragV)
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return
                var fine = (mouse.modifiers & Qt.ShiftModifier) ? 0.2 : 1
                var v = Math.max(0, Math.min(1, sl.dragV + (mouse.x - lastX) / track.width * fine))
                lastX = mouse.x
                if (Math.abs(v - sl.dragV) > 0.0002) { sl.dragV = v; sl.moved(v) }
            }
            onReleased: sl.released(sl.dragV)
            onWheel: (wheel) => {
                if (!(wheel.modifiers & Qt.ControlModifier)) { wheel.accepted = false; return }
                var stepV = (wheel.modifiers & Qt.ShiftModifier) ? 0.002 : 0.01
                var d = (wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x) > 0 ? stepV : -stepV
                var v = Math.max(0, Math.min(1, sl.shown + d))
                sl.moved(v); sl.released(v)
            }
        }
    }
}
