import QtQuick
import QtQuick.Window

// Theme Studio, phase S0: an empty shell. The canvas, screen picker and editing tools arrive in S1 and S2.
Window {
    id: win
    visible: true
    width: 1280
    height: 800
    title: "E85 Theme Studio"
    color: "#0B0E13"

    Column {
        anchors.centerIn: parent
        spacing: 18
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "E85 Theme Studio"
            color: "#E6EDF3"
            font.pixelSize: 40
            font.bold: true
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Phase S0 shell. The canvas and screen picker arrive in phase S1."
            color: "#8B98A8"
            font.pixelSize: 18
        }
        Text {
            // proves the shared library is linked: reads the theme the head unit would show
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Shared library connected. Current theme: " + Layouts.activeName
            color: "#4C9AFF"
            font.pixelSize: 18
        }
    }
}
