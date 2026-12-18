import QtQuick
import QtQuick.Window

// Head unit window. The screen itself is HeadUnitScreen.qml (shared with the FDC2 Studio canvas).
Window {
    id: huWindow
    visible: true
    title: "FDC2 OS"
    // Android: the device's Back button would close FDC2 (Qt closes the window when nothing takes Back). FDC2 is the
    // home screen, so it stays open: Back goes to the app in the app window instead (or closes its app list).
    onClosing: (close) => {
        if (typeof Apps !== "undefined" && Apps.available) {
            close.accepted = false
            Apps.navigate("back")
        }
    }
    // E85_PROFILE=<id> or E85_SCREEN=WxH picks the shape of the real screen; the window shrinks to fit the monitor but keeps the aspect ratio
    readonly property real simK: SimW > 0 ? Math.min(1, Screen.width * 0.95 / SimW, Screen.height * 0.88 / SimH) : 1
    width: SimW > 0 ? Math.round(SimW * simK) : Screen.width * 0.6
    height: SimH > 0 ? Math.round(SimH * simK) : Screen.height * 0.4
    // Android step 2: with a screen shape picked (CarPlay box > hold > Screen shape), the cluster keeps that shape and
    // the rest of the screen is black. The desktop always fills the window, as before.
    readonly property real barsAspect: (typeof Apps !== "undefined" && Apps.available && Apps.screenW > 0)
                                       ? Apps.screenW / Apps.screenH : 0
    color: barsAspect > 0 ? "black" : Theme.bg

    HeadUnitScreen {
        anchors.centerIn: parent
        width: huWindow.barsAspect > 0 ? Math.min(parent.width, parent.height * huWindow.barsAspect) : parent.width
        height: huWindow.barsAspect > 0 ? width / huWindow.barsAspect : parent.height
    }
}
