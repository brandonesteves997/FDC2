import QtQuick

// Shown in the centre viewport while Edit Layout mode is on.
Item {
    id: ep
    property var edit: null            // edit controller owned by Main.qml
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: u * 0.025

    Rectangle {
        anchors.fill: parent
        radius: Math.min(ep.u * 0.03 * Theme.radius, ep.u * 0.1)
        color: Theme.panel
        border.color: Theme.accent
        border.width: 2
    }

    Column {
        anchors.fill: parent
        anchors.margins: ep.gap * 1.5
        spacing: ep.gap

        FitText {
            width: parent.width
            height: ep.height * 0.09
            font.bold: true
            color: Theme.accent
            text: "EDIT LAYOUT:  " + Layouts.activeName + (Layouts.dirty ? "   (unsaved changes)" : "")
        }
        FitText {
            width: parent.width
            height: ep.height * 0.055
            color: Theme.dimText
            text: "Tap a card to change what is in it. Tap an empty area to add a widget there."
        }

        Flow {
            width: parent.width
            spacing: ep.gap
            readonly property real bw: (width - 2 * spacing) / 3
            readonly property real bh: ep.height * 0.1
            ActionButton { width: parent.bw; height: parent.bh; label: "SAVE & EXIT"; highlight: true
                           onClicked: Qt.callLater(function() { Layouts.saveAndExit() }) }
            ActionButton { width: parent.bw; height: parent.bh; label: "SAVE AS NEW"
                           onClicked: Qt.callLater(function() { Layouts.saveAsNew() }) }
            ActionButton { width: parent.bw; height: parent.bh; label: "CANCEL"
                           onClicked: Qt.callLater(function() { Layouts.cancelEdit() }) }
            ActionButton { width: parent.bw; height: parent.bh
                           label: Layouts.isBuiltin ? "RESET DEFAULT" : "DELETE PRESET"
                           danger: !Layouts.isBuiltin
                           onClicked: Qt.callLater(function() {
                               if (Layouts.isBuiltin) Layouts.resetToDefault(); else Layouts.deletePreset()
                           }) }
            ActionButton { width: parent.bw; height: parent.bh; label: "WINGS NARROWER"
                           onClicked: Layouts.adjustWings(-0.02) }
            ActionButton { width: parent.bw; height: parent.bh; label: "WINGS WIDER"
                           onClicked: Layouts.adjustWings(0.02) }
        }

        FitText {
            width: parent.width
            height: ep.height * 0.055
            color: Theme.text
            text: "ADD A WIDGET TO:"
        }

        Flow {
            visible: Layouts.stage === "free"
            width: parent.width
            spacing: ep.gap
            ActionButton { width: parent.width; height: ep.height * 0.1; label: "ADD A WIDGET IN FREE SPACE"
                           onClicked: ep.edit.pickRegion("free") }
        }
        Flow {
            visible: Layouts.stage !== "free"
            width: parent.width
            spacing: ep.gap
            readonly property real bw: (width - 3 * spacing) / 4
            ActionButton { width: parent.bw; height: ep.height * 0.1; label: "TOP STRIP"
                           onClicked: ep.edit.pickRegion("top") }
            ActionButton { width: parent.bw; height: ep.height * 0.1; label: "LEFT WING"
                           onClicked: ep.edit.pickRegion("left") }
            ActionButton { width: parent.bw; height: ep.height * 0.1; label: "RIGHT WING"
                           onClicked: ep.edit.pickRegion("right") }
            ActionButton { width: parent.bw; height: ep.height * 0.1; label: "BOTTOM STRIP"
                           onClicked: ep.edit.pickRegion("bottom") }
        }
    }
}
