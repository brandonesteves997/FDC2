import QtQuick
import "UiStyle.js" as S

// (i): hover it for a short note on the tool or area next to it
Rectangle {
    id: info
    property string tip: ""
    width: 16; height: 16; radius: 8
    color: im.containsMouse ? S.accent : "transparent"
    border.color: im.containsMouse ? S.accent : S.faint; border.width: 1
    Text { anchors.centerIn: parent; text: "i"; color: im.containsMouse ? S.white : S.dim; font.pixelSize: S.fsSmall; font.bold: true; font.italic: true }
    MouseArea { id: im; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true }
    UiTip { text: info.tip; hovered: im.containsMouse }
}
