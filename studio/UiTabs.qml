import QtQuick
import "UiStyle.js" as S

// Tabs across the top of a panel. tabs = [{ k, n, tip }]
Rectangle {
    id: tb
    property var tabs: []
    property string current: ""
    signal picked(string k)
    width: parent ? parent.width : 300
    height: S.rowH
    color: S.panel
    Row {
        anchors.fill: parent
        Repeater {
            model: tb.tabs
            Rectangle {
                id: tab
                required property var modelData
                readonly property bool on: tb.current === modelData.k
                width: tb.width / Math.max(1, tb.tabs.length); height: tb.height
                color: on ? S.panel2 : (tm.containsMouse ? S.hover : "transparent")
                Text { anchors.centerIn: parent; text: tab.modelData.n; color: tab.on ? S.text : S.dim; font.pixelSize: S.fs; font.bold: tab.on }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: tab.on ? 3 : 1; color: tab.on ? S.accent : S.line }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: tb.picked(tab.modelData.k) }
                UiTip { text: tab.modelData.tip || ""; hovered: tm.containsMouse }
            }
        }
    }
}
