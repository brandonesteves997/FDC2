import QtQuick

// Always-visible header: layout preset buttons on the left, THEME button and
// bus health on the right.
Item {
    id: bar
    readonly property bool editorOn: typeof EditorEnabled !== "undefined" && EditorEnabled === true   // false in the head unit (themes are designed in the Theme Studio)
    signal themeClicked()
    signal settingsClicked()
    signal installerRequested()             // Settings held for 5 seconds: hidden installer page
    readonly property real chipR: Math.min(0.5, 0.3 * Theme.radius)    // corner radius as a fraction of chip height

    // ---- preset buttons ----
    Row {
        id: presetRow
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        height: parent.height
        spacing: bar.height * 0.2
        Repeater {
            model: Layouts.presets
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool active: modelData.key === Layouts.activeKey
                height: bar.height
                width: label.implicitWidth + bar.height * 0.9
                radius: height * bar.chipR
                opacity: Layouts.editing ? 0.35 : 1.0
                color: active ? Theme.accent : Theme.button
                border.color: active ? Theme.accent : Theme.outline
                border.width: 1
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: chip.modelData.name
                    font.pixelSize: bar.height * 0.45
                    font.bold: chip.active
                    color: chip.active ? Theme.onAccent : Theme.text
                }
                MouseArea { anchors.fill: parent; enabled: !Layouts.editing && !Theme.editing; onClicked: Layouts.select(chip.modelData.key) }
            }
        }
        Rectangle {                                   // EDIT LAYOUT button (Theme Studio only)
            visible: bar.editorOn
            height: bar.height
            width: editLabel.implicitWidth + bar.height * 0.9
            radius: height * bar.chipR
            color: Layouts.editing ? Theme.accent : Theme.button
            border.color: Theme.text
            border.width: 1
            Text {
                id: editLabel
                anchors.centerIn: parent
                text: Layouts.editing ? "EDITING" : "EDIT LAYOUT"
                font.pixelSize: bar.height * 0.42
                font.bold: true
                color: Layouts.editing ? Theme.onAccent : Theme.text
            }
            MouseArea { anchors.fill: parent; enabled: !Layouts.editing && !Theme.editing; onClicked: Layouts.startEdit() }
        }
    }

    // ---- THEME button, bus health + Sport tag ----
    Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: bar.height * 0.4
        Rectangle {                                   // THEME button: tap = next theme
            anchors.verticalCenter: parent.verticalCenter
            height: bar.height
            width: themeLabel.implicitWidth + bar.height * 0.9
            radius: height * bar.chipR
            color: Theme.button
            border.color: Theme.accent
            border.width: 2
            Text {
                id: themeLabel
                anchors.centerIn: parent
                text: "THEME: " + Theme.choiceName
                font.pixelSize: bar.height * 0.42
                font.bold: true
                color: Theme.text
            }
            MouseArea { anchors.fill: parent; onClicked: bar.themeClicked() }
        }
        Rectangle {                                   // SETTINGS button
            anchors.verticalCenter: parent.verticalCenter
            height: bar.height
            width: setLabel.implicitWidth + bar.height * 0.9
            radius: height * bar.chipR
            color: Theme.button
            border.color: Theme.outline
            border.width: 1
            opacity: Layouts.editing ? 0.35 : 1.0
            Text {
                id: setLabel
                anchors.centerIn: parent
                text: "SETTINGS"
                font.pixelSize: bar.height * 0.42
                font.bold: true
                color: Theme.text
            }
            MouseArea { id: setMa; anchors.fill: parent; enabled: !Layouts.editing && !Theme.editing
                        property bool held: false
                        onPressed: { held = false; setHold.restart() }
                        onReleased: setHold.stop()
                        onCanceled: setHold.stop()
                        onClicked: { if (held) { held = false; return } bar.settingsClicked() }
                        Timer { id: setHold; interval: 5000; onTriggered: { setMa.held = true; bar.installerRequested() } } }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Layouts.sportAuto || Theme.sportActive
            font.pixelSize: bar.height * 0.45
            font.bold: true
            color: "#FF2A2A"
            text: "SPORT"
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: bar.height * 0.42
            color: Vehicle.canStale ? Theme.error : Theme.good
            text: Vehicle.canStale
                  ? (Vehicle.canInterface === "" ? "NO CAN" : "CAN OFFLINE")
                  : "CAN OK"
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: bar.height * 0.42
            color: Vehicle.ibusStale ? Theme.error : Theme.good
            text: Vehicle.ibusStale
                  ? (Vehicle.ibusInterface === "" ? "NO I-BUS" : "I-BUS OFFLINE")
                  : "I-BUS OK"
        }
    }
}
