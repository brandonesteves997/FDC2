import QtQuick
import E85
import "UiStyle.js" as S

// S3: a choice shown as pictures. Each option is a small live preview (the real drawing code) with its name under it,
// so you can see what you are picking. options = [{ k, n, cfg }] where cfg is a WidgetHost cfg; or
// [{ k, n, card: { shape, fx } }] for a bare card; or [{ k, n, anim }] for a warning effect.
// Click previews or uses it as the panel decides (picked(k)); current = the one in use, trying = the one previewed.
Item {
    id: tl
    property string label: ""
    property string tip: ""
    property var options: []
    property string current: ""
    property string trying: ""
    property int columns: 3
    property real tileAspect: 0.62            // picture height / width
    signal picked(string k)
    width: parent ? parent.width : 280
    height: (label !== "" ? 22 : 0) + grid.height
    Text { id: tll; visible: tl.label !== ""; text: tl.label; color: S.text; font.pixelSize: S.fs
           MouseArea { id: tlh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
    UiTip { target: tll; text: tl.tip; hovered: tlh.containsMouse }
    Grid {
        id: grid
        y: tl.label !== "" ? 22 : 0
        width: parent.width
        columns: tl.columns; spacing: S.sp2
        Repeater {
            model: tl.options
            Rectangle {
                id: tile
                required property var modelData
                readonly property bool now: modelData.k === tl.current
                readonly property bool tryNow: modelData.k === tl.trying
                width: (grid.width - (tl.columns - 1) * S.sp2) / tl.columns
                height: width * tl.tileAspect + 22
                radius: S.radius
                color: now ? S.accentDim : (tm.containsMouse ? S.hover : S.row)
                border.color: tryNow ? S.warn : (now ? S.accent : S.line); border.width: now || tryNow ? 2 : 1
                Rectangle {
                    x: 4; y: 4; width: parent.width - 8; height: parent.height - 26; radius: 3
                    color: Theme.bg; clip: true
                    Loader {
                        anchors.fill: parent; anchors.margins: S.sp1
                        active: tile.modelData.cfg !== undefined
                        sourceComponent: WidgetHost { cfg: tile.modelData.cfg; enabled: false }
                    }
                    ShapeCard {
                        visible: tile.modelData.card !== undefined
                        anchors.fill: parent; anchors.margins: S.sp2
                        shape: tile.modelData.card ? (tile.modelData.card.shape || "rect") : "rect"
                        fx: tile.modelData.card ? (tile.modelData.card.fx || "") : ""
                        fill: tile.modelData.card && tile.modelData.card.fill ? tile.modelData.card.fill : Theme.card
                        stroke: Theme.accent
                    }
                    // a warning effect, acted out on a little bar
                    Item {
                        id: fxDemo
                        visible: tile.modelData.anim !== undefined
                        anchors.fill: parent
                        readonly property string a: tile.modelData.anim || ""
                        property real o: 1
                        property real sc: 1
                        property real dx: 0
                        property real gl: 0
                        Rectangle {
                            anchors.centerIn: parent; width: parent.width * 0.62 + 8; height: parent.height * 0.42 + 8; radius: 6
                            color: "transparent"; border.color: S.danger; border.width: 3; opacity: fxDemo.gl
                        }
                        Rectangle {
                            anchors.centerIn: parent; anchors.horizontalCenterOffset: fxDemo.dx
                            width: parent.width * 0.62; height: parent.height * 0.42; radius: 4
                            color: S.danger; opacity: fxDemo.o; scale: fxDemo.sc
                        }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "flash"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "o"; to: 0.2; duration: 260 } NumberAnimation { target: fxDemo; property: "o"; to: 1; duration: 260 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "strobe"; loops: Animation.Infinite
                            PropertyAction { target: fxDemo; property: "o"; value: 0.08 } PauseAnimation { duration: 55 }
                            PropertyAction { target: fxDemo; property: "o"; value: 1 } PauseAnimation { duration: 75 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "pulse"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "sc"; to: 1.12; duration: 380 } NumberAnimation { target: fxDemo; property: "sc"; to: 1; duration: 380 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "glow"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "gl"; to: 1; duration: 450 } NumberAnimation { target: fxDemo; property: "gl"; to: 0.1; duration: 450 } }
                        SequentialAnimation { running: fxDemo.visible && fxDemo.a === "shake"; loops: Animation.Infinite
                            NumberAnimation { target: fxDemo; property: "dx"; to: 4; duration: 35 } NumberAnimation { target: fxDemo; property: "dx"; to: -4; duration: 70 }
                            NumberAnimation { target: fxDemo; property: "dx"; to: 0; duration: 35 } PauseAnimation { duration: 140 } }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 19
                    // S3u: a long name shrinks to fit before it is cut short (four "Vertical ladder..." tiles looked the same)
                    width: parent.width - 6; height: 16; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                    text: tile.modelData.n; color: S.text; font.pixelSize: S.fsSmall; font.bold: tile.now
                }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: tl.picked(tile.modelData.k) }
                UiKey { name: tile.modelData.n; on: tile.now ? "yes" : "no"; role: Accessible.RadioButton; onPress: tl.picked(tile.modelData.k) }
                UiTip { text: tile.modelData.h ? (tile.modelData.h === "Standard" ? tile.modelData.n : tile.modelData.h) : tile.modelData.n; hovered: tm.containsMouse }
            }
        }
    }
}
