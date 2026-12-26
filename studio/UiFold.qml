import QtQuick
import "UiStyle.js" as S

// A group inside a section: a lighter row than the section's own; open, its settings sit behind a guide line.
Item {
    id: fd
    property string label: ""
    property string value: ""                // what is picked now, shown on the row
    property string tip: ""
    property bool open: false
    default property alias content: body.data
    width: parent ? parent.width : 280
    height: hd.height + (open ? body.height + S.sp3 : 0)
    UiFoldRow { id: hd; kind: "sub"; label: fd.label; value: fd.value; tip: fd.tip; open: fd.open; onPressed: { fd.open = !fd.open; if (fd.open) hd.reveal(fd) } }
    Rectangle { visible: fd.open; x: 10; y: hd.height + S.sp2; width: 2; height: body.height; radius: 1; color: S.accent }
    Column {
        id: body
        visible: fd.open
        x: 22; y: hd.height + S.sp2; width: parent.width - x
        spacing: S.sp3
    }
}
