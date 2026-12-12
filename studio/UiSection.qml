import QtQuick
import "UiStyle.js" as S

// A collapsible group in the settings panel. Hidden entirely when it has nothing to show (shown: false).
Column {
    id: sec
    property string title: ""
    property bool open: true
    property bool shown: true
    property string note: ""                 // small text right of the title
    property string tip: ""                  // (i) beside the title
    default property alias content: body.data
    visible: shown
    width: parent ? parent.width : 300
    spacing: 0
    Rectangle {
        width: parent.width; height: 34
        color: hm.containsMouse ? S.hover : "transparent"
        Rectangle { x: 0; y: 8; width: 3; height: parent.height - 16; radius: 1.5; color: sec.open ? S.accent : S.line }
        Text { id: titleText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: (sec.open ? "▾  " : "▸  ") + sec.title.toUpperCase()
               color: sec.open ? S.text : S.dim; font.pixelSize: S.fsHead; font.bold: true; font.letterSpacing: 0.8 }
        Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
               text: sec.note; color: S.faint; font.pixelSize: S.fsSmall }
        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; onClicked: sec.open = !sec.open }
        UiInfo { visible: sec.tip !== ""; x: titleText.x + titleText.implicitWidth + 8; anchors.verticalCenter: parent.verticalCenter; tip: sec.tip }
    }
    Column {
        id: body
        visible: sec.open
        x: 12; width: parent.width - 24
        spacing: 8
        bottomPadding: 12
    }
    Rectangle { width: parent.width; height: 1; color: S.line }
}
