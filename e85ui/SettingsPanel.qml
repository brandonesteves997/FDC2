import QtQuick

// Touch settings: speed unit, reverse camera, screen rotation, dual display.
// Every button saves straight away. Rotation / dual display only take effect
// after APPLY & RESTART DISPLAY (the head unit restarts itself on the image).
Item {
    id: sp
    signal closed()
    signal pickSportTheme()
    signal clusterTest(bool on)
    property bool clusterTestOn: false
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: u * 0.025
    readonly property real rowH: panel.height * 0.1

    Rectangle { anchors.fill: parent; color: "#B0000000" }
    MouseArea { anchors.fill: parent; onClicked: sp.closed() }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: parent.width * 0.86
        height: parent.height * 0.88
        radius: Math.min(sp.u * 0.03 * Theme.radius, sp.u * 0.1)
        color: Theme.panel
        border.color: Theme.accent
        border.width: 2
        MouseArea { anchors.fill: parent }

        FitText {
            id: title
            x: sp.gap * 1.5; y: sp.gap
            width: parent.width * 0.6
            height: parent.height * 0.08
            font.bold: true
            color: Theme.accent
            text: "SETTINGS"
        }
        ActionButton {
            anchors { right: parent.right; rightMargin: sp.gap * 1.5 }
            y: sp.gap
            width: parent.width * 0.22
            height: title.height
            label: "CLOSE"
            highlight: true
            onClicked: sp.closed()
        }

        Flickable {
            id: fl
            x: sp.gap * 1.5
            y: title.y + title.height + sp.gap
            width: parent.width - 3 * sp.gap
            height: parent.height - y - sp.gap * 1.5
            contentWidth: width
            contentHeight: col.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: col
                width: fl.width
                spacing: sp.gap

                // one setting = a label on the left, big buttons on the right
                component SettingRow: Item {
                    id: row
                    property string label: ""
                    default property alias buttons: btnRow.data
                    width: col.width
                    height: sp.rowH
                    FitText {
                        width: parent.width * 0.38
                        height: parent.height * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        text: row.label
                    }
                    Row {
                        id: btnRow
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        height: parent.height
                        spacing: sp.gap
                    }
                }

                SettingRow {
                    label: "SPEED UNIT"
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "MPH"
                                   highlight: Config.speedUnit === "mph"; onClicked: Config.setSpeedUnit("mph") }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "KM/H"
                                   highlight: Config.speedUnit === "kmh"; onClicked: Config.setSpeedUnit("kmh") }
                }
                SettingRow {
                    label: "REVERSE CAMERA"
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "ON"
                                   highlight: Config.reverseCameraEnabled; onClicked: Config.setReverseCamera(true) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "OFF"
                                   highlight: !Config.reverseCameraEnabled; onClicked: Config.setReverseCamera(false) }
                }
                // ---- Sport mode: what happens when the car's Sport flag comes on ----
                SettingRow {
                    label: "SPORT MODE THEME"
                    ActionButton { width: sp.rowH * 2.6; height: sp.rowH; label: "SWITCH THEME"
                                   highlight: Config.sportThemeMode === "theme"; onClicked: Config.setSportThemeMode("theme") }
                    ActionButton { width: sp.rowH * 2.6; height: sp.rowH; label: "DARKEN MINE"
                                   highlight: Config.sportThemeMode === "darken"; onClicked: Config.setSportThemeMode("darken") }
                    ActionButton { width: sp.rowH * 1.6; height: sp.rowH; label: "OFF"
                                   highlight: Config.sportThemeMode === "off"; onClicked: Config.setSportThemeMode("off") }
                }
                SettingRow {
                    visible: Config.sportThemeMode === "theme"
                    label: "SPORT THEME IS"
                    ActionButton { width: sp.rowH * 6.8; height: sp.rowH
                                   label: Theme.themeName(Config.sportThemeKey) + "   (TAP TO CHANGE)"
                                   onClicked: sp.pickSportTheme() }
                }
                SettingRow {
                    visible: Config.sportThemeMode === "darken"
                    label: "HOW DARK"
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "SLIGHT"
                                   highlight: Config.sportDarkenLevel === 1; onClicked: Config.setSportDarkenLevel(1) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "MEDIUM"
                                   highlight: Config.sportDarkenLevel === 2; onClicked: Config.setSportDarkenLevel(2) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "STRONG"
                                   highlight: Config.sportDarkenLevel === 3; onClicked: Config.setSportDarkenLevel(3) }
                }
                SettingRow {
                    label: "SPORT LAYOUT"
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "SWITCH"
                                   highlight: Config.sportLayoutEnabled; onClicked: Config.setSportLayoutEnabled(true) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "KEEP MINE"
                                   highlight: !Config.sportLayoutEnabled; onClicked: Config.setSportLayoutEnabled(false) }
                }
                SettingRow {
                    label: "SCREEN ROTATION"
                    Repeater {
                        model: [0, 90, 180, 270]
                        delegate: ActionButton {
                            required property int modelData
                            width: sp.rowH * 1.5; height: sp.rowH
                            label: modelData + "°"
                            highlight: Config.screenRotation === modelData
                            onClicked: Config.setScreenRotation(modelData)
                        }
                    }
                }
                SettingRow {
                    label: "DUAL DISPLAY"
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "ON"
                                   highlight: Config.dualDisplay; onClicked: Config.setDualDisplay(true) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "OFF"
                                   highlight: !Config.dualDisplay; onClicked: Config.setDualDisplay(false) }
                }

                FitText {
                    visible: Config.dualDisplay && Qt.application.screens.length < 2
                    width: col.width
                    height: sp.rowH * 0.5
                    color: Theme.dimText
                    text: "Only one screen found - the cluster appears when a second screen is connected."
                }
                SettingRow {
                    label: "CLUSTER TEST"
                    ActionButton { width: sp.rowH * 2.6; height: sp.rowH; label: "SHOW WINDOW"
                                   highlight: sp.clusterTestOn; onClicked: sp.clusterTest(true) }
                    ActionButton { width: sp.rowH * 2.2; height: sp.rowH; label: "HIDE"
                                   highlight: !sp.clusterTestOn; onClicked: sp.clusterTest(false) }
                }

                FitText {
                    width: col.width
                    height: sp.rowH * 0.5
                    color: Config.displayDirty ? Theme.accent : Theme.dimText
                    text: Config.displayDirty
                          ? "Rotation / dual display changed - tap APPLY to restart the display."
                          : "Rotation and dual display take effect after a display restart."
                }
                ActionButton {
                    width: col.width
                    height: sp.rowH * 1.2
                    label: "APPLY & RESTART DISPLAY"
                    highlight: Config.displayDirty
                    enabled: Config.displayDirty
                    onClicked: Qt.callLater(function() { Config.applyDisplayAndRestart() })
                }
            }
        }
    }
}
