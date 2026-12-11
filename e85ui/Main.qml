import QtQuick
import QtQuick.Window

// Head unit window. The screen itself is HeadUnitScreen.qml (shared with the Theme Studio canvas).
Window {
    id: huWindow
    visible: true
    title: "E85 Head Unit"
    // E85_PROFILE=<id> or E85_SCREEN=WxH picks the shape of the real screen; the window shrinks to fit the monitor but keeps the aspect ratio
    readonly property real simK: SimW > 0 ? Math.min(1, Screen.width * 0.95 / SimW, Screen.height * 0.88 / SimH) : 1
    width: SimW > 0 ? Math.round(SimW * simK) : Screen.width * 0.6
    height: SimH > 0 ? Math.round(SimH * simK) : Screen.height * 0.4
    color: Theme.bg

    HeadUnitScreen {
        anchors.fill: parent
    }
}
