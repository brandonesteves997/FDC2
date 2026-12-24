import QtQuick
import "UiStyle.js" as S

// A collapsible group in the settings panel. Hidden entirely when it has nothing to show (shown: false).
Column {
    id: sec
    property string title: ""
    property bool open: false            // S3e: every section starts closed; click its title to open it
    property bool shown: true
    property bool flat: false                // S3e: a tab's only group: a plain heading, always open (its own folds still fold)
    property string note: ""                 // small text right of the title
    property string tip: ""                  // (i) beside the title
    default property alias content: body.data
    visible: shown
    width: parent ? parent.width : 300
    spacing: 0
    Rectangle {
        width: parent.width; height: S.rowH
        color: hm.containsMouse && !sec.flat ? S.hover : "transparent"
        Rectangle { visible: !sec.flat; x: 0; y: 8; width: 3; height: parent.height - 16; radius: 1.5; color: sec.open ? S.accent : S.line }
        Text { id: titleText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: (sec.flat ? "" : (sec.open ? "▾  " : "▸  ")) + sec.title
               color: sec.open || sec.flat ? S.text : S.dim; font.pixelSize: S.fsHead; font.bold: true }
        Text { anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
               text: sec.note; color: S.faint; font.pixelSize: S.fsSmall }
        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: !sec.flat; enabled: !sec.flat; onClicked: sec.open = !sec.open }
        UiKey { visible: !sec.flat; name: sec.title; on: sec.open ? "yes" : "no"; radius: 0; onPress: sec.open = !sec.open }
        UiInfo { visible: sec.tip !== ""; x: titleText.x + titleText.implicitWidth + 8; anchors.verticalCenter: parent.verticalCenter; tip: sec.tip }
    }
    Column {
        id: body
        visible: sec.open || sec.flat
        x: 12; width: parent.width - 24
        spacing: S.sp2
        bottomPadding: S.sp3
    }
    Rectangle { width: parent.width; height: 1; color: S.line }
}
