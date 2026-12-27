// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// S3m: OBD-II fault codes. The engine light's stored codes (Vehicle.dtcs, read by the OBD adapter every minute and
// as soon as the light comes on), each with its standard meaning. Tap to read them again now. Clearing turns the
// engine light off, so it takes a press and hold (2 seconds) and then a tap on CONFIRM.
// Colours: accent = the codes, dialText = heading, dimText = meanings and hints, redZone = engine light on.
WidgetBase {
    id: fc
    readonly property var codes: Vehicle.dtcs || []
    readonly property bool live: Vehicle.avail.dtc === true && typeof Obd !== "undefined" && Obd.connected
    property bool asking: false              // the hold has been done: CONFIRM / CANCEL showing
    readonly property real row: Math.max(10, height * 0.17)

    FitText {
        x: 0; y: 0; width: fc.width; height: fc.row
        horizontalAlignment: Text.AlignHCenter
        font.bold: true
        text: fc.codes.length === 0 ? "NO FAULT CODES" : (fc.codes.length + (fc.codes.length === 1 ? " FAULT CODE" : " FAULT CODES"))
        color: fc.codes.length ? fc.redZone : fc.dialText
    }
    Column {
        y: fc.row * 1.15
        width: fc.width
        visible: !fc.asking
        Repeater {
            model: fc.codes.slice(0, Math.max(1, Math.floor((fc.height - fc.row * 2.4) / (fc.row * 0.95))))
            Row {
                width: fc.width
                height: fc.row * 0.95
                spacing: fc.width * 0.03
                FitText {
                    width: fc.width * 0.24; height: parent.height
                    font.bold: true
                    text: modelData.code
                    color: fc.accent
                }
                FitText {
                    width: fc.width * 0.73; height: parent.height * 0.8
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.text
                    color: fc.dimText
                }
            }
        }
    }
    FitText {
        x: 0; y: fc.height - fc.row; width: fc.width; height: fc.row * 0.8
        horizontalAlignment: Text.AlignHCenter
        visible: !fc.asking
        text: !fc.live ? "--" : (fc.codes.length ? "TAP TO READ AGAIN  ·  HOLD TO CLEAR" : "TAP TO READ AGAIN")
        color: fc.dimText
    }
    // clearing: confirm first
    Row {
        visible: fc.asking
        anchors.centerIn: parent
        spacing: fc.width * 0.06
        Rectangle {
            width: fc.width * 0.4; height: fc.row * 1.6; radius: height * 0.2
            color: "transparent"; border.color: fc.redZone; border.width: Math.max(1, height * 0.05)
            FitText { anchors.fill: parent; anchors.margins: parent.height * 0.2; horizontalAlignment: Text.AlignHCenter; text: "CLEAR CODES"; color: fc.redZone; font.bold: true }
            MouseArea { anchors.fill: parent; onClicked: { fc.asking = false; if (typeof Obd !== "undefined") Obd.clearCodes() } }
        }
        Rectangle {
            width: fc.width * 0.4; height: fc.row * 1.6; radius: height * 0.2
            color: "transparent"; border.color: fc.dimText; border.width: Math.max(1, height * 0.05)
            FitText { anchors.fill: parent; anchors.margins: parent.height * 0.2; horizontalAlignment: Text.AlignHCenter; text: "CANCEL"; color: fc.dimText }
            MouseArea { anchors.fill: parent; onClicked: fc.asking = false }
        }
    }
    Timer { interval: 8000; running: fc.asking; onTriggered: fc.asking = false }
    MouseArea {
        anchors.fill: parent
        enabled: !fc.asking && fc.live
        pressAndHoldInterval: 2000
        onClicked: Obd.readCodes()
        onPressAndHold: if (fc.codes.length) fc.asking = true
    }
}
