import QtQuick
import "UiStyle.js" as S

// label ............ [ o] switch
Item {
    id: sw
    property string label: ""
    property string hint: ""
    property bool checked: false
    property string tip: ""
    signal toggled(bool on)
    width: parent ? parent.width : 280
    height: hint !== "" ? 40 : 28
    Column {
        anchors.left: parent.left; anchors.right: knob.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
        Text { width: parent.width; elide: Text.ElideRight; text: sw.label; color: S.text; font.pixelSize: S.fs }
        Text { visible: sw.hint !== ""; width: parent.width; elide: Text.ElideRight; text: sw.hint; color: S.faint; font.pixelSize: S.fsSmall }
    }
    Rectangle {
        id: knob
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 18; radius: 9
        color: sw.checked ? S.accent : S.line
        Rectangle { width: 14; height: 14; radius: 7; y: 2; x: sw.checked ? parent.width - 16 : 2; color: "#FFFFFF"
                    Behavior on x { NumberAnimation { duration: 120 } } }
    }
    MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; onClicked: sw.toggled(!sw.checked) }
    UiTip { text: sw.tip; hovered: swm.containsMouse }
}
