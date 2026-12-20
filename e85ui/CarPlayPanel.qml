import QtQuick

// CarPlay / Android Auto widget. For now this is the placeholder screen (Phase 5 puts the
// real video stream from the Carlinkit box here). It can be placed in any layout, any shape.
WidgetBase {
    id: cp
    readonly property var apps: [
        { n: "nav", c: "#2FA85A" }, { n: "music", c: "#F2314C" }, { n: "phone", c: "#34C759" },
        { n: "msg", c: "#30B0C7" }, { n: "clock", c: "#FF9F0A" }, { n: "carplay", c: "#5E5CE6" },
        { n: "camera", c: "#8E8E93" }, { n: "settings", c: "#636366" }
    ]
    readonly property int cols: width > height * 1.35 ? 4 : 2
    readonly property int rows: Math.ceil(apps.length / cols)
    property string now: Qt.formatTime(new Date(), "hh:mm")
    Timer { interval: 10000; running: true; repeat: true; onTriggered: cp.now = Qt.formatTime(new Date(), "hh:mm") }

    // Android step 2: the box is a window for other apps (AppBox.qml). Everywhere else: the CarPlay placeholder below.
    // live = on the screen itself (not a preview in a menu): only that one opens apps
    property bool live: false
    readonly property bool appBox: typeof Apps !== "undefined" && Apps.available
    Loader {
        anchors.fill: parent
        active: cp.appBox
        sourceComponent: Component { AppBox { box: cp; u: cp.u; accent: cp.accent; live: cp.live } }
    }
    Item {
        anchors.fill: parent
        visible: !cp.appBox
        Rectangle {
            anchors.fill: parent
            radius: cp.u * 0.07
            color: Theme.carplayFrame
            border.color: Qt.darker(cp.accent, 2.2)
            border.width: 1
        }
        Text {                                              // S3u: in from the edge, so a slanted card does not cut it off
            x: Math.max(cp.u * 0.06, cp.width * 0.14); y: cp.u * 0.035
            font.pixelSize: cp.u * 0.06; font.bold: true
            color: "#C8CCD2"; text: cp.now
        }
        Item {                                              // not connected: pulsing icon + message
            visible: !Projection.connected
            x: cp.u * 0.05; y: cp.u * 0.14
            width: cp.width - 2 * cp.u * 0.05
            height: cp.height - cp.u * 0.14 - cp.u * 0.15
            MenuIcon {
                id: waitIcon
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.4; height: width
                name: "carplay"; color: cp.accent; lineW: 2
                SequentialAnimation on opacity {
                    running: !Projection.connected && cp.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.25; duration: Projection.state === "connecting" ? 450 : 1200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: Projection.state === "connecting" ? 450 : 1200; easing.type: Easing.InOutSine }
                }
            }
        }
        Item {
            id: area
            visible: Projection.connected
            x: cp.u * 0.05; y: cp.u * 0.14
            width: cp.width - 2 * cp.u * 0.05
            height: cp.height - cp.u * 0.14 - cp.u * 0.15
            readonly property real cell: Math.min(width / cp.cols, height / cp.rows)
            Grid {
                anchors.centerIn: parent
                columns: cp.cols
                Repeater {
                    model: cp.apps
                    delegate: Item {
                        required property var modelData
                        width: area.cell; height: area.cell
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.74; height: width
                            radius: width * 0.24
                            color: modelData.c
                            MenuIcon {
                                anchors.centerIn: parent
                                width: parent.width * 0.56; height: width
                                name: modelData.n; color: "#FFFFFF"; lineW: 2
                            }
                        }
                    }
                }
            }
        }
        FitText {
            x: Math.max(cp.u * 0.05, cp.width * 0.14); width: cp.width - 2 * x
            y: cp.height - cp.u * 0.13; height: cp.u * 0.07
            horizontalAlignment: Text.AlignHCenter
            color: "#7C828C"
            text: Projection.connected ? Projection.kindName + "  -  " + Projection.phoneName
                  : (Projection.state === "connecting" ? "Connecting to " + Projection.phoneName + " ..."
                     : "CarPlay / Android Auto  -  waiting for phone")
        }
    }
}
