import QtQuick
import "UiStyle.js" as S

// A drop-down: shows the current choice; click it to open the list underneath, click a row to pick.
// options = [{ k, n, c1?, c2? }]  (c1 / c2: optional colour swatches)
Column {
    id: dd
    property string label: ""
    property var options: []
    property string current: ""
    property bool open: false
    property int maxRows: 12               // S3g: long enough to show a whole list
    property string tip: ""
    signal picked(string k)
    width: parent ? parent.width : 280
    spacing: S.sp1
    function nameOf(k) { for (var i = 0; i < options.length; ++i) if (options[i].k === k) return options[i]; return null }

    Text { visible: dd.label !== ""; text: dd.label; color: S.text; font.pixelSize: S.fs }
    Rectangle {
        width: parent.width; height: S.ctrlH; radius: S.radius
        color: bm.containsMouse ? S.hover : S.bg; border.color: dd.open ? S.accent : S.line
        Row {
            x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
            Rectangle { visible: dd.nameOf(dd.current) !== null && (dd.nameOf(dd.current).c1 || "") !== ""; width: 14; height: 14; radius: 3
                        anchors.verticalCenter: parent.verticalCenter; color: dd.nameOf(dd.current) ? (dd.nameOf(dd.current).c1 || "transparent") : "transparent" }
            Rectangle { visible: dd.nameOf(dd.current) !== null && (dd.nameOf(dd.current).c2 || "") !== ""; width: 14; height: 14; radius: 3
                        anchors.verticalCenter: parent.verticalCenter; color: dd.nameOf(dd.current) ? (dd.nameOf(dd.current).c2 || "transparent") : "transparent" }
            Text { text: dd.nameOf(dd.current) ? dd.nameOf(dd.current).n : "Choose…"; color: S.text; font.pixelSize: S.fs
                   width: dd.width - 48; elide: Text.ElideRight }
        }
        Text { anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter
               text: dd.open ? "▴" : "▾"; color: S.dim; font.pixelSize: S.fs }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: dd.open = !dd.open }
        UiKey {
            name: dd.label + (dd.nameOf(dd.current) ? ", " + dd.nameOf(dd.current).n : ""); role: Accessible.ComboBox; steps: true
            onPress: dd.open = !dd.open
            onStep: (by) => { for (var i = 0; i < dd.options.length; ++i) if (dd.options[i].k === dd.current) break
                              var j = i >= dd.options.length ? 0 : i - by; if (j >= 0 && j < dd.options.length) dd.picked(dd.options[j].k) }
        }
        UiTip { text: dd.tip; hovered: bm.containsMouse && !dd.open }
    }
    Rectangle {
        visible: dd.open
        width: parent.width; height: Math.min(dd.options.length, dd.maxRows) * 32 + 4; radius: S.radius
        color: S.panel2; border.color: S.line
        ListView {
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: lv }
            id: lv
            anchors.fill: parent; anchors.margins: 2
            clip: true; boundsBehavior: Flickable.StopAtBounds
            model: dd.options
            delegate: Rectangle {
                required property var modelData
                width: lv.width; height: 32; radius: 4
                color: modelData.k === dd.current ? S.accentDim : (rm.containsMouse ? S.hover : "transparent")
                Row {
                    x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
                    Rectangle { visible: (parent.parent.modelData.c1 || "") !== ""; width: 14; height: 14; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.c1 || "transparent" }
                    Rectangle { visible: (parent.parent.modelData.c2 || "") !== ""; width: 14; height: 14; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.c2 || "transparent" }
                    Text { text: parent.parent.modelData.n; color: S.text; font.pixelSize: S.fs }
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: { dd.open = false; dd.picked(parent.modelData.k) } }
            }
            Component.onCompleted: { for (var i = 0; i < dd.options.length; ++i) if (dd.options[i].k === dd.current) positionViewAtIndex(i, ListView.Center) }
        }
    }
}
