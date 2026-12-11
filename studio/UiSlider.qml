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
    height: 42
    MouseArea { id: slh; x: 0; y: 0; width: parent.width; height: 20; hoverEnabled: true; acceptedButtons: Qt.NoButton }
    UiTip { text: sl.tip; hovered: slh.containsMouse }
    Text { x: 0; y: 0; text: sl.label; color: S.text; font.pixelSize: S.fs; width: parent.width * 0.6; elide: Text.ElideRight }
    Text { anchors.right: parent.right; y: 0; text: sl.valueText; color: S.dim; font.pixelSize: S.fs }
    Item {
        id: track
        x: 0; y: 22; width: parent.width; height: 18
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: S.line }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, Math.min(1, sl.value)) * parent.width; height: 4; radius: 2; color: S.accent }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: Math.max(0, Math.min(1, sl.value)) * (parent.width) - 7
                    width: 14; height: 14; radius: 7; color: "#FFFFFF"; border.color: S.accent; border.width: 2 }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            function at(mx) { return Math.max(0, Math.min(1, mx / track.width)) }
            onPressed: (mouse) => sl.moved(at(mouse.x))
            onPositionChanged: (mouse) => { if (pressed) sl.moved(at(mouse.x)) }
            onReleased: (mouse) => sl.released(at(mouse.x))
        }
    }
}
