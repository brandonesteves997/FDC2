import QtQuick
import "UiStyle.js" as S

// A row of options to pick one from: [ Off | Hard | Soft ]. options = [{ k, n }]
Item {
    id: ch
    property string label: ""
    property var options: []
    property string current: ""
    property string tip: ""
    signal picked(string k)
    width: parent ? parent.width : 280
    height: (label !== "" ? 22 : 0) + flow.height
    Text { id: chl; visible: ch.label !== ""; text: ch.label; color: S.text; font.pixelSize: S.fs
           MouseArea { id: chh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
    UiTip { target: chl; text: ch.tip; hovered: chh.containsMouse }
    Flow {
        id: flow
        y: ch.label !== "" ? 22 : 0
        width: parent.width
        spacing: S.sp1
        Repeater {
            model: ch.options
            Rectangle {
                required property var modelData
                readonly property bool on: modelData.k === ch.current
                height: S.ctrlH; width: lt.implicitWidth + 22; radius: S.radius
                color: on ? S.accent : (cm.pressed ? S.btnPress : (cm.containsMouse ? S.btnHover : S.btn))     // S3e: the button look
                Text { id: lt; anchors.centerIn: parent; text: parent.modelData.n; color: parent.on ? S.bg : S.text; font.pixelSize: S.fs; font.bold: parent.on }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: ch.picked(parent.modelData.k) }
                UiKey { name: parent.modelData.n; on: parent.on ? "yes" : "no"; role: Accessible.RadioButton; onPress: ch.picked(parent.modelData.k) }
            }
        }
    }
}
