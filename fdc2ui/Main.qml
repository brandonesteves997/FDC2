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
            screen.goBack()
        }
    }
    // From Qt 6.12 Back is no close any more: with nothing taking the key, Android puts FDC2 in the background
    Shortcut { sequences: ["Back"]; enabled: typeof Apps !== "undefined" && Apps.available; onActivated: screen.goBack() }
    // FDC2_PROFILE=<id> or FDC2_SCREEN=WxH picks the shape of the real screen; the window shrinks to fit the monitor but keeps the aspect ratio
    readonly property real simK: SimW > 0 ? Math.min(1, Screen.width * 0.95 / SimW, Screen.height * 0.88 / SimH) : 1
    width: SimW > 0 ? Math.round(SimW * simK) : Screen.width * 0.6
    height: SimH > 0 ? Math.round(SimH * simK) : Screen.height * 0.4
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

    HeadUnitScreen {
        id: screen
        anchors.centerIn: parent
        readonly property real availW: huWindow.upright ? parent.height : parent.width
        readonly property real availH: huWindow.upright ? parent.width : parent.height
        width: huWindow.barsAspect > 0 ? Math.min(availW, availH * huWindow.barsAspect) : availW
        height: huWindow.barsAspect > 0 ? width / huWindow.barsAspect : availH
        rotation: huWindow.upright ? (360 - huWindow.heldTurn) % 360 : 0
        windowTurned: huWindow.upright
    }
}
