import QtQuick
import "UiStyle.js" as S

// A row of options to pick one from: [ Off | Hard | Soft ]. options = [{ k, n }]
Item {
    id: ch
    property string label: ""
    property var options: []
    property string current: ""
    property string tip: ""
    property string info: ""                 // a longer note, behind an (i) beside the name
    signal picked(string k)
    width: parent ? parent.width : 280
    height: (label !== "" ? 22 : 0) + flow.height
    Text { id: chl; visible: ch.label !== ""; text: ch.label; color: S.text; font.pixelSize: S.fs
           MouseArea { id: chh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
    UiInfo { visible: ch.info !== ""; x: chl.width + S.sp2; anchors.verticalCenter: chl.verticalCenter; tip: ch.info }
    UiTip { target: chl; text: ch.tip; hovered: chh.containsMouse }
    // the arrow keys move along the choices; Space or Enter picks one
    function goTo(j) { if (options.length === 0) return; var it = rep.itemAt((j + options.length) % options.length); if (it) it.keyItem.forceActiveFocus() }
    readonly property bool any: options.some(function (o) { return o.k === current })
    Flow {
        id: flow
        y: ch.label !== "" ? 22 : 0
        width: parent.width
        spacing: 2
        Repeater {
            id: rep
            model: ch.options
            Rectangle {
                id: cell
                required property var modelData
                required property int index
                property alias keyItem: ckey
                readonly property bool on: modelData.k === ch.current
                height: S.ctrlH; width: Math.max(S.ctrlH, lt.implicitWidth + S.sp4 + S.sp1); radius: S.radius
                color: on ? S.accent : (cm.pressed ? S.btnPress : (cm.containsMouse ? S.btnHover : S.btn))     // S3e: the button look
                Text { id: lt; anchors.centerIn: parent; text: parent.modelData.n; color: parent.on ? S.bg : S.text; font.pixelSize: S.fs; font.bold: parent.on }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: ch.picked(parent.modelData.k) }
                UiKey { id: ckey; roving: true; stop: cell.on || (!ch.any && cell.index === 0); onGo: (by) => ch.goTo(cell.index + by); onEdge: (by) => ch.goTo(by < 0 ? 0 : -1); name: parent.modelData.n; on: parent.on ? "yes" : "no"; role: Accessible.RadioButton; onPress: ch.picked(parent.modelData.k) }
            }
        }
    }
}
