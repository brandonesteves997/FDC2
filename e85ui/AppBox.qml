import QtQuick
import QtQuick.Window

// What the CarPlay widget shows on Android: the app window. Pick an app (Maps, Spotify ...) and it runs inside this
// box at exactly its size (AppWindow.java and FDC2's helper). Until the helper is set up, tapping the box opens the
// setup wizard (HelperSetup.qml); FDC2 never uses floating windows. Hold the box to pick a different app.
// The app last used comes back on its own once the helper runs.
// Used by CarPlayPanel.qml only when Apps.available (the Android build); the desktop keeps the CarPlay placeholder.
Item {
    id: ab
    property Item box: parent              // the widget whose box the app window covers
    property real u: Math.max(1, Math.min(width, height))
    property color accent: "#5E5CE6"
    property bool picking: !Apps.boxApp.pkg
    property bool restored: false          // the app last used has been brought back once
    property bool live: true               // false = a preview in a menu: shows the box, opens nothing
    readonly property color ink: "#C8CCD2"
    readonly property color dim: "#7C828C"

    // The box in screen pixels. For a turned widget, the middle corner values give a rectangle that stays inside it.
    function screenRect() {
        var dpr = Screen.devicePixelRatio
        var pts = [box.mapToItem(null, 0, 0), box.mapToItem(null, box.width, 0),
                   box.mapToItem(null, 0, box.height), box.mapToItem(null, box.width, box.height)]
        var xs = pts.map(function (p) { return p.x }).sort(function (a, b) { return a - b })
        var ys = pts.map(function (p) { return p.y }).sort(function (a, b) { return a - b })
        var l = xs[1], r = xs[2], t = ys[1], b = ys[2]
        if (r - l < 10) { l = xs[0]; r = xs[3] }
        if (b - t < 10) { t = ys[0]; b = ys[3] }
        return { x: Math.round(l * dpr), y: Math.round(t * dpr), w: Math.round((r - l) * dpr), h: Math.round((b - t) * dpr) }
    }
    function openApp(app) {
        if (!live) return
        Apps.updateInline()                  // inside the window if FDC2's helper runs now, else the setup wizard
        if (inside) restored = true          // else it comes back by itself once the helper runs
        var r = screenRect()
        Apps.setBoxRect(r.x, r.y, r.w, r.h)
        if (Apps.open(app, r.x, r.y, r.w, r.h))
            picking = false
    }
    function startPicking() {
        Apps.refresh()
        picking = true
    }

    Component.onCompleted: if (live) { Apps.refresh(); Apps.updateInline(); Apps.attachBox(true) }   // the apps; the helper's state
    Component.onDestruction: if (live) Apps.attachBox(false)
    // Apps inside the window (FDC2's helper): checked every few seconds, so a helper started meanwhile is noticed
    readonly property bool inside: Apps.inlineState === "ready"
    Timer { interval: 3000; running: ab.live; repeat: true; onTriggered: Apps.updateInline() }
    // the app's picture covers this box; hidden while the menu is open or the app list is showing
    readonly property bool pictureShown: live && !picking && !Apps.menuOpen
    onPictureShownChanged: Apps.setInlineVisible(pictureShown)
    Connections {
        target: Apps
        function onPickRequested() { if (ab.live) ab.startPicking() }
        // the theme's Android buttons (Controls.qml): Back, Home (this window's app list), Recent (the app before)
        function onNavRequested(what) {
            if (!ab.live) return
            if (what === "home") ab.startPicking()
            else if (what === "recent") { if (Apps.prevApp.pkg) ab.openApp(Apps.prevApp) }
            else if (what === "back") {
                if (ab.picking) { if (Apps.boxApp.pkg) ab.picking = false }
                else Apps.sendBack()
            }
        }
    }
    // keep Apps told where the box is, so Settings > Bluetooth can open in it too
    function reportRect() { if (live) { var r = screenRect(); Apps.setBoxRect(r.x, r.y, r.w, r.h) } }
    onWidthChanged: rectTimer.restart()
    onHeightChanged: rectTimer.restart()
    Timer { id: rectTimer; interval: 400; running: true; onTriggered: ab.reportRect() }
    // the app last used comes back by itself once the screen has settled and the helper runs
    Timer {
        interval: 2500; running: ab.live && ab.inside && !ab.restored && !!Apps.boxApp.pkg; repeat: false
        onTriggered: ab.openApp(Apps.boxApp)
    }

    Rectangle {
        anchors.fill: parent
        radius: ab.u * 0.07
        color: Theme.carplayFrame
        border.color: Qt.darker(ab.accent, 2.2)
        border.width: 1
    }

    // ---- the app in the box: shown behind its window, and whenever the window is closed or hidden ----
    Item {
        anchors.fill: parent
        visible: !ab.picking
        Image {
            id: bigIcon
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -ab.u * 0.08
            width: ab.u * 0.32; height: width
            source: Apps.boxApp.icon ? "file://" + Apps.boxApp.icon : ""
            sourceSize.width: 128; sourceSize.height: 128
            fillMode: Image.PreserveAspectFit
        }
        Text {
            anchors.top: bigIcon.bottom; anchors.topMargin: ab.u * 0.04
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.9
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: ab.u * 0.07; font.bold: true
            color: ab.ink
            text: Apps.boxApp.label || ""
        }
        Text {
            anchors.bottom: parent.bottom; anchors.bottomMargin: ab.u * 0.05
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.9
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: ab.u * 0.045
            color: (Apps.lastError !== "" || Apps.inlineError !== "") ? "#FF6B6B" : ab.dim
            text: Apps.inlineError !== "" ? Apps.inlineError
                  : Apps.lastError !== "" ? "Could not open it: " + Apps.lastError
                  : ab.inside ? "Tap to show  ·  hold to change app"
                  : Apps.inlineState === "starting" ? "Starting the app window ..."
                  : Apps.inlineState === "off" ? "Waiting for Wi-Fi to start the app window  ·  tap for help"
                  : Apps.inlineState === "old-android" ? "Apps inside this window need Android 10 or newer"
                  : Apps.inlineState === "pc-only" ? "Android 10: start FDC2's helper from a computer (Menu > App window)"
                  : "Tap to set up the app window"
        }
        MouseArea {
            anchors.fill: parent
            onClicked: ab.inside ? ab.openApp(Apps.boxApp) : Apps.requestSetup()
            onPressAndHold: ab.startPicking()
        }
    }

    // ---- picking an app ----
    Item {
        anchors.fill: parent
        anchors.margins: ab.u * 0.04
        visible: ab.picking
        Text {
            id: head
            width: parent.width
            font.pixelSize: ab.u * 0.065; font.bold: true
            color: ab.ink
            elide: Text.ElideRight
            text: "Choose an app for this window"
        }
        GridView {
            id: grid
            anchors.top: head.bottom; anchors.topMargin: ab.u * 0.03
            anchors.bottom: foot.top; anchors.bottomMargin: ab.u * 0.02
            width: parent.width
            clip: true
            readonly property int cols: Math.max(2, Math.floor(width / (ab.u * 0.26)))
            cellWidth: width / cols
            cellHeight: cellWidth * 1.15
            model: Apps.apps
            delegate: Item {
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                Image {
                    id: ic
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.06
                    width: parent.width * 0.58; height: width
                    source: modelData.icon ? "file://" + modelData.icon : ""
                    sourceSize.width: 128; sourceSize.height: 128
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Text {
                    anchors.top: ic.bottom; anchors.topMargin: parent.height * 0.04
                    width: parent.width * 0.94
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(10, ab.u * 0.042)
                    color: ab.ink
                    text: modelData.label
                }
                MouseArea { anchors.fill: parent; onClicked: ab.openApp(modelData) }
            }
        }
        Text {
            anchors.centerIn: grid
            visible: grid.count === 0
            font.pixelSize: ab.u * 0.05
            color: ab.dim
            text: "Looking for apps ..."
        }
        // bottom row: Back (once an app has been chosen). The screen shape is in the main menu: Screen size.
        Item {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: Apps.boxApp.pkg ? ab.u * 0.1 : 0
            Rectangle {
                visible: !!Apps.boxApp.pkg
                anchors.right: parent.right
                width: parent.width * 0.3; height: parent.height
                radius: height * 0.3
                color: "#1C2027"
                Text { anchors.centerIn: parent; font.pixelSize: ab.u * 0.042; color: ab.ink; text: "Back" }
                MouseArea { anchors.fill: parent; onClicked: ab.picking = false }
            }
        }
    }
}
