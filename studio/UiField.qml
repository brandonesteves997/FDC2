import QtQuick
import "UiStyle.js" as S

// a small labelled text box; done() on Enter or leaving the box
Item {
    id: f
    property string label: ""
    property alias text: input.text
    property string placeholder: ""
    property string suffix: ""
    property bool numeric: false
    property real labelW: 0                  // > 0: label on the left
    signal done()
    width: parent ? parent.width : 280
    height: labelW > 0 ? 28 : 46
    Text { visible: f.label !== ""; y: f.labelW > 0 ? 6 : 0; text: f.label; color: f.labelW > 0 ? S.dim : S.text; font.pixelSize: S.fs }
    Rectangle {
        x: f.labelW; y: f.labelW > 0 ? 0 : 18
        width: parent.width - f.labelW; height: 28; radius: S.radius
        color: S.bg; border.color: input.activeFocus ? S.accent : S.line
        TextInput {
            id: input
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8 + sfx.implicitWidth
            verticalAlignment: TextInput.AlignVCenter
            color: S.text; font.pixelSize: S.fs; clip: true; selectByMouse: true
            validator: f.numeric ? numVal : null
            onAccepted: { f.done(); focus = false }
            onActiveFocusChanged: if (!activeFocus) f.done()
        }
        Text { id: sfx; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
               text: f.suffix; color: S.faint; font.pixelSize: S.fs }
        Text { visible: input.text === "" && !input.activeFocus; x: 8; anchors.verticalCenter: parent.verticalCenter
               text: f.placeholder; color: S.faint; font.pixelSize: S.fs }
        RegularExpressionValidator { id: numVal; regularExpression: /^-?[0-9]*\.?[0-9]*$/ }
    }
}
