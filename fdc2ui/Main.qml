// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window

// Head unit window. The screen itself is HeadUnitScreen.qml (shared with the FDC2 Studio canvas).
Window {
    id: huWindow
    visible: true
    title: "FDC2 OS"
    // Android: the device's Back button would close FDC2 (Qt closes the window when nothing takes Back). FDC2 is the
    // home screen, so it stays open: Back closes what is open on top (HeadUnitScreen.goBack), else goes to the app window.
    onClosing: (close) => {
        if (typeof Apps !== "undefined" && Apps.available) {
            close.accepted = false
            if (huWindow.screen) huWindow.screen.goBack()
        }
    }
    // From Qt 6.12 Back is no close any more: with nothing taking the key, Android puts FDC2 in the background
    Shortcut { sequences: ["Back"]; enabled: typeof Apps !== "undefined" && Apps.available; onActivated: if (huWindow.screen) huWindow.screen.goBack() }
    // FDC2_PROFILE=<id> or FDC2_SCREEN=WxH picks the shape of the real screen; the window shrinks to fit the monitor but keeps the aspect ratio
    readonly property real simK: SimW > 0 ? Math.min(1, Screen.width * 0.95 / SimW, Screen.height * 0.88 / SimH) : 1
    readonly property bool whole: Qt.platform.os === "android"       // the whole screen from the first moment: every resize lays the theme out again
    width: SimW > 0 ? Math.round(SimW * simK) : Screen.width * (whole ? 1 : 0.6)
    height: SimH > 0 ? Math.round(SimH * simK) : Screen.height * (whole ? 1 : 0.4)
    // Android step 2: with a screen shape picked (app window > hold > Screen shape), the cluster keeps that shape and
    // the rest of the screen is black. The desktop always fills the window, as before.
    readonly property real barsAspect: (typeof Apps !== "undefined" && Apps.available && Apps.screenW > 0)
                                       ? Apps.screenW / Apps.screenH : 0
    color: barsAspect > 0 ? "black" : Theme.bg

    // A setup page on an upright phone: Android turns the window, and the theme is turned back so it stays where it was.
    // heldTurn keeps the last turn until the window is landscape again. A screen that is upright by nature has none.
    property int heldTurn: 0
    readonly property int turnNow: typeof Apps !== "undefined" && Apps.available ? Apps.turn : 0
    onTurnNowChanged: if (turnNow !== 0) heldTurn = turnNow
    readonly property bool upright: heldTurn !== 0 && height > width
    onUprightChanged: if (!upright && turnNow === 0) heldTurn = 0

    // The start, in two steps (headunit/main.cpp): first a dim, blurred picture of how this screen looked last time, which is up in no
    // time, then the screen itself, made once at its real size. (It was made at once, at 60% size, and then all over again.)
    property Component screenPart: null
    readonly property Item screen: screenL.item
    property string lastLook: ""                // that picture ("" = none yet)
    readonly property bool ready: screenL.item !== null
    Image {
        id: lookPic
        anchors.fill: parent
        visible: !huWindow.ready && status === Image.Ready
        source: huWindow.ready ? "" : huWindow.lastLook
        cache: false; smooth: true; opacity: 0.45
    }
    Text {
        visible: !huWindow.ready
        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.46
        text: "FDC2"
        color: "#E8ECF2"; font.pixelSize: Math.max(12, parent.height * 0.09); font.bold: true
    }
    Text {
        visible: !huWindow.ready
        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.6
        text: "Starting"
        color: "#9AA4B2"; font.pixelSize: Math.max(10, parent.height * 0.035)
    }

    Loader {
        id: screenL
        anchors.centerIn: parent
        readonly property real availW: huWindow.upright ? parent.height : parent.width
        readonly property real availH: huWindow.upright ? parent.width : parent.height
        width: huWindow.barsAspect > 0 ? Math.min(availW, availH * huWindow.barsAspect) : availW
        height: huWindow.barsAspect > 0 ? width / huWindow.barsAspect : availH
        rotation: huWindow.upright ? (360 - huWindow.heldTurn) % 360 : 0
        sourceComponent: huWindow.screenPart
        onLoaded: { item.windowTurned = Qt.binding(function () { return huWindow.upright }) }
    }
    // the picture for the next start: small enough that no number on it can be read. Once a theme has been up for a while
    readonly property string lookKey: ready ? Layouts.activeKey : ""
    onLookKeyChanged: if (lookKey !== "") lookSoon.restart()
    Timer {
        id: lookSoon
        interval: 12000
        onTriggered: {
            if (!huWindow.ready || huWindow.screen.coverOpen) { restart(); return }
            huWindow.screen.grabToImage(function (r) { r.saveToFile(Config.dataDir + "/last_look.png") }, Qt.size(64, Math.max(8, Math.round(64 * huWindow.screen.height / Math.max(1, huWindow.screen.width)))))
        }
    }
}
