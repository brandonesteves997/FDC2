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
    Text { x: 0; y: 0; text: sl.label; color: S.text; font.pixelSize: S.fs; width: parent.width * 0.6; elide: Text.ElideRight }
    Rectangle { anchors.right: parent.right; y: -1; visible: sl.valueText !== ""; height: 20; width: vt.implicitWidth + 12; radius: 10; color: S.row
                Text { id: vt; anchors.centerIn: parent; text: sl.valueText; color: S.text; font.pixelSize: S.fsSmall + 1 } }
    Item {
        id: track
        x: 10; y: 22; width: parent.width - 20; height: 26
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: parent.width + 20; height: 10; radius: 5; color: S.bg; border.color: S.line }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -10; width: sl.shown * parent.width + 10; height: 10; radius: 5
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: S.accentDim } GradientStop { position: 1; color: S.accent } } }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: sl.shown * (parent.width) - 11
                    width: dragMa.pressed ? 26 : 22; height: width; radius: width / 2; color: "#FFFFFF"; border.color: S.accent; border.width: 3 }
        MouseArea {
            id: dragMa
            anchors.fill: parent; anchors.topMargin: -8; anchors.bottomMargin: -8; anchors.leftMargin: -12; anchors.rightMargin: -12
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function at(mx) { return Math.max(0, Math.min(1, mx / track.width)) }
            onPressed: (mouse) => { sl.dragV = at(mouse.x); sl.moved(sl.dragV) }
            onPositionChanged: (mouse) => { if (pressed) { var v = at(mouse.x); if (Math.abs(v - sl.dragV) > 0.0005) { sl.dragV = v; sl.moved(v) } } }
            onReleased: (mouse) => { sl.dragV = at(mouse.x); sl.released(sl.dragV) }
        }
    }
}
