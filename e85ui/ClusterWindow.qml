import QtQuick
import QtQuick.Window

// Instrument cluster for the SECOND display (behind the wheel). Opened by Main.qml when
// dual display is on and a second screen exists, or as a plain test window from SETTINGS.
// Uses the same theme and the same gauge cards as the main screen; sized as fractions only.
Window {
    id: cw
    signal userClosed()

    readonly property var scr: Qt.application.screens.length > 1 ? Qt.application.screens[1]
                                                                 : Qt.application.screens[0]
    screen: scr
    title: "E85 Instrument Cluster"
    width: scr.width * 0.5
    height: scr.height * 0.35
    color: Theme.bg
    onClosing: cw.userClosed()

    readonly property real u: Math.min(width, height)
    readonly property real gap: u * 0.03
    readonly property real innerW: width - 2 * gap
    readonly property real innerH: height - 2 * gap
    readonly property real sideW: innerW * 0.30
    readonly property real midW: innerW - 2 * sideW - 2 * gap

    Rectangle {
        anchors.fill: parent
        z: -1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.bg }
            GradientStop { position: 1.0; color: Theme.bg2 }
        }
    }

    // left: rev counter
    WidgetHost {
        x: cw.gap; y: cw.gap
        width: cw.sideW; height: cw.innerH
        cfg: ({ type: "rpm", style: "dial" })
    }

    // middle: speed, and the warning lamps underneath
    WidgetHost {
        x: cw.gap + cw.sideW + cw.gap; y: cw.gap
        width: cw.midW; height: cw.innerH * 0.62
        cfg: ({ type: "speed", style: "digital" })
    }
    WidgetHost {
        x: cw.gap + cw.sideW + cw.gap; y: cw.gap + cw.innerH * 0.62 + cw.gap
        width: cw.midW; height: cw.innerH * 0.38 - cw.gap
        cfg: ({ type: "lamps", style: "" })
    }

    // right: engine vitals
    Column {
        x: cw.gap + cw.sideW + cw.gap + cw.midW + cw.gap; y: cw.gap
        width: cw.sideW; height: cw.innerH
        spacing: cw.gap
        readonly property real cellH: (height - 2 * spacing) / 3
        WidgetHost { width: parent.width; height: parent.cellH; cfg: ({ type: "coolant", style: "bar" }) }
        WidgetHost { width: parent.width; height: parent.cellH; cfg: ({ type: "oil", style: "bar" }) }
        WidgetHost { width: parent.width; height: parent.cellH; cfg: ({ type: "fuel", style: "bar" }) }
    }

    // ignition off: dim like the main screen
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: Power.state === "running" ? 0.0 : (Power.state === "countdown" ? 0.8 : 1.0)
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 800 } }
    }
}
