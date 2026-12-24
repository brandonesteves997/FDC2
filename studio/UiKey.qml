import QtQuick
import "UiStyle.js" as S

// Makes the control it sits in work from the keyboard and for a screen reader: Tab reaches it (with a ring round it),
// Space or Enter presses it. Put one inside every clickable thing, next to its MouseArea:
//   UiKey { name: "Save"; onPress: b.clicked() }
// on: "" = a plain button, else "yes" / "no" for something that is switched or chosen. A slider uses onStep(-1 / 1).
Item {
    id: key
    property string name: ""
    property string on: ""
    property int role: on === "" ? Accessible.Button : Accessible.CheckBox
    property bool steps: false
    property real radius: S.radius
    signal press()
    signal open()                            // Enter only: what a double-click does
    signal step(int by, bool fine)
    anchors.fill: parent
    activeFocusOnTab: enabled && visible
    Accessible.role: role
    Accessible.name: name
    Accessible.checkable: on !== ""
    Accessible.checked: on === "yes"
    Accessible.focusable: true
    Accessible.onPressAction: press()
    Keys.onPressed: (e) => {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return
        var k = e.key
        if (k === Qt.Key_Space) press()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { press(); open() }
        else if (steps && (k === Qt.Key_Left || k === Qt.Key_Down)) step(-1, (e.modifiers & Qt.ShiftModifier) !== 0)
        else if (steps && (k === Qt.Key_Right || k === Qt.Key_Up)) step(1, (e.modifiers & Qt.ShiftModifier) !== 0)
        else return
        e.accepted = true
    }
    onActiveFocusChanged: if (activeFocus) {     // scrolled out of sight: bring it into view
        for (var p = parent; p; p = p.parent)
            if (p.contentY !== undefined && p.contentHeight !== undefined && p.contentItem) {
                var y = key.mapToItem(p.contentItem, 0, 0).y
                if (y < p.contentY) p.contentY = Math.max(0, y - 12)
                else if (y + height > p.contentY + p.height) p.contentY = Math.min(Math.max(0, p.contentHeight - p.height), y + height - p.height + 12)
                break
            }
    }
    Rectangle { visible: key.activeFocus; anchors.fill: parent; anchors.margins: 1; radius: key.radius; color: "transparent"; border.color: S.white; border.width: 2 }
}
