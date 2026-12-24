import QtQuick
import "UiStyle.js" as S

// S3: a drop-down group inside a section: one row with the setting's name and what is chosen now; click it to
// open the choices below, click again to fold them away. Keeps long tile lists out of the way.
Column {
    id: fd
    property string label: ""
    property string value: ""                // what is picked now, shown on the row
    property string tip: ""
    property bool open: false
    default property alias content: body.data
    width: parent ? parent.width : 280
    spacing: S.sp2
    Rectangle {
        width: parent.width; height: S.rowH; radius: S.radius
        color: fm.containsMouse ? S.hover : S.row
        border.color: fd.open ? S.accent : S.line; border.width: fd.open ? 2 : 1
        Text { id: fl; x: 10; anchors.verticalCenter: parent.verticalCenter; text: fd.label; color: S.text; font.pixelSize: S.fs; font.bold: true }
        Text { anchors.right: chev.left; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
               width: parent.width - fl.implicitWidth - 50; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
               text: fd.value; color: S.dim; font.pixelSize: S.fs }
        Text { id: chev; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
               text: fd.open ? "▴" : "▾"; color: S.text; font.pixelSize: S.fs }
        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fd.open = !fd.open }
        UiKey { name: fd.label; on: fd.open ? "yes" : "no"; onPress: fd.open = !fd.open }
        UiTip { text: fd.tip; hovered: fm.containsMouse }
    }
    Column {
        id: body
        visible: fd.open
        width: parent.width
        spacing: S.sp2
    }
}
