import QtQuick
import "UiStyle.js" as S

// A group in the settings panel: a drop-down row (UiFoldRow) with its settings under it. Hidden when it has nothing to
// show (shown: false). A tab's main group starts open (open: true).
Column {
    id: sec
    property string title: ""
    property bool open: false            // starts closed, except a tab's main group
    property bool shown: true
    property string note: ""                 // small text right of the title
    property string tip: ""                  // (i) beside the title
    default property alias content: body.data
    visible: shown
    width: parent ? parent.width : 300
    spacing: 0
    Item {
        width: parent.width; height: S.rowH + S.sp1
        UiFoldRow { x: 8; width: parent.width - 16; label: sec.title; value: sec.note; tip: sec.tip; open: sec.open; onPressed: sec.open = !sec.open }
    }
    Column {
        id: body
        visible: sec.open
        x: 12; width: parent.width - 24
        spacing: S.sp2
        topPadding: S.sp1
        bottomPadding: S.sp3
    }
}
