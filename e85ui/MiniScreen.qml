import QtQuick

// A small picture of a whole layout. shapes = list of {type,x,y,w,h,shape} (fractions of the
// screen), hl = optional {x,y,w,h} highlighted spot ("where the widget will go").
Item {
    id: ms
    property var shapes: []
    property var hl: null
    property string hlType: ""
    property string hlShape: ""
    property real aspect: 3.0
    readonly property real sw: Math.max(1, Math.min(width, height * aspect))
    readonly property real sh: sw / aspect

    Item {
        id: scr
        anchors.centerIn: parent
        width: ms.sw; height: ms.sh

        Rectangle {
            anchors.fill: parent
            radius: ms.sh * 0.05
            color: Theme.bg
            border.color: Theme.outline; border.width: 1
        }
        Repeater {
            model: ms.shapes
            delegate: Item {
                required property var modelData
                x: modelData.x * scr.width; y: modelData.y * scr.height
                width: modelData.w * scr.width; height: modelData.h * scr.height
                opacity: ms.hl ? 0.3 : 1.0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                ShapeCard {
                    anchors.fill: parent
                    anchors.margins: 1
                    shape: modelData.shape === "" ? "rect" : modelData.shape
                    fill: Theme.card
                    stroke: Qt.darker(Theme.accent, 1.8)
                }
                MenuIcon {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) * 0.5; height: width
                    name: modelData.type
                    color: Theme.dimText
                    lineW: 2
                }
            }
        }
        // the highlighted spot
        Item {
            id: spot
            visible: ms.hl !== null
            x: ms.hl ? ms.hl.x * scr.width : 0
            y: ms.hl ? ms.hl.y * scr.height : 0
            width: ms.hl ? ms.hl.w * scr.width : 0
            height: ms.hl ? ms.hl.h * scr.height : 0
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            ShapeCard {
                anchors.fill: parent
                shape: ms.hlShape === "" ? "rect" : ms.hlShape
                fill: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                stroke: Theme.accent
                strokeW: 2
            }
            MenuIcon {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.55; height: width
                name: ms.hlType; color: Theme.text; lineW: 2.2
            }
        }
    }
}
