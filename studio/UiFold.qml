import QtQuick
import "UiStyle.js" as S

// A drop-down group inside a section: the shared row (UiFoldRow); click it to open the choices below, again to fold them.
Column {
    id: fd
    property string label: ""
    property string value: ""                // what is picked now, shown on the row
    property string tip: ""
    property bool open: false
    default property alias content: body.data
    width: parent ? parent.width : 280
    spacing: S.sp2
    UiFoldRow { label: fd.label; value: fd.value; tip: fd.tip; open: fd.open; onPressed: fd.open = !fd.open }
    Column {
        id: body
        visible: fd.open
        width: parent.width
        spacing: S.sp2
    }
}
