import QtQuick
import "UiStyle.js" as S

Rectangle {
    id: b
    property string label: ""
    property bool primary: false
    property bool danger: false
    property bool active: false
    property string tip: ""
    signal clicked()
    height: 28
    width: Math.max(56, t.implicitWidth + 20)
    radius: S.radius
    color: !enabled ? "transparent" : (primary || active ? (ma.pressed ? S.accentDim : S.accent) : (ma.containsMouse ? S.hover : S.row))
    border.color: danger ? S.danger : S.line
    border.width: primary || active ? 0 : 1
    opacity: enabled ? 1 : 0.4
    Text { id: t; anchors.centerIn: parent; text: b.label; color: b.danger ? S.danger : S.text; font.pixelSize: S.fs }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
    UiTip { text: b.tip; hovered: ma.containsMouse }
}
