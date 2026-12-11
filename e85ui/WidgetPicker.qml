import QtQuick

// "What goes here?" - opens when you tap a card or an empty area in Edit Layout mode.
//   tapped a card        -> pick a widget to CHANGE it, or switch to ADD BESIDE (adds a new
//                           widget next to it), or REMOVE it
//   tapped an empty area -> pick a widget to ADD there
Item {
    id: wp
    property var edit: null            // edit controller owned by Main.qml
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: u * 0.025
    readonly property bool onCard: edit !== null && edit.pId !== ""
    readonly property bool adding: !onCard || (edit !== null && edit.pAdd)
    readonly property var regionNames: ({ top: "TOP STRIP", left: "LEFT WING", right: "RIGHT WING", bottom: "BOTTOM STRIP", free: "FREE SPACE" })
    readonly property string where: edit ? (regionNames[edit.pRegion] || "") : ""
    readonly property var palette: [
        { t: "rpm", n: "RPM" }, { t: "speed", n: "SPEED" }, { t: "coolant", n: "COOLANT" },
        { t: "oil", n: "OIL" }, { t: "fuel", n: "FUEL" }, { t: "volt", n: "BATTERY" },
        { t: "throttle", n: "THROTTLE" }, { t: "clock", n: "CLOCK" }, { t: "obc", n: "TRIP INFO" },
        { t: "lamps", n: "LAMPS" }, { t: "roof", n: "ROOF/WINDOWS" }, { t: "zcar", n: "Z4 WIREFRAME" }, { t: "carplay", n: "CARPLAY" }, { t: "volume", n: "VOLUME" }, { t: "gforce", n: "G-FORCE" }, { t: "laptimer", n: "LAP TIMER" }, { t: "gear", n: "GEAR" }
    ]

    function choose(t) {
        var id = edit.pId, r = edit.pRegion, add = wp.adding
        Qt.callLater(function() {
            if (id === "")
                Layouts.addWidgetAt(t, r, "")
            else if (add)
                Layouts.addWidgetAt(t, r, id)
            else
                Layouts.setWidgetType(id, t)
            edit.close()
        })
    }

    Rectangle {
        anchors.fill: parent
        radius: Math.min(wp.u * 0.03 * Theme.radius, wp.u * 0.1)
        color: Theme.panel
        border.color: Theme.accent
        border.width: 2
    }

    Column {
        anchors.fill: parent
        anchors.margins: wp.gap * 1.5
        spacing: wp.gap

        FitText {
            width: parent.width
            height: wp.height * 0.09
            font.bold: true
            color: Theme.accent
            text: !wp.onCard ? "ADD TO THE " + wp.where + ":"
                  : (wp.adding ? "ADD A NEW WIDGET NEXT TO THIS ONE (" + wp.where + "):"
                               : "WHAT GOES IN THIS CARD?  (" + wp.where + ")")
        }

        Flow {
            width: parent.width
            spacing: wp.gap
            readonly property real bw: (width - 3 * spacing) / 4
            Repeater {
                model: wp.palette
                delegate: ActionButton {
                    required property var modelData
                    width: parent.bw
                    height: wp.height * 0.12
                    label: modelData.n
                    highlight: wp.onCard && !wp.adding && modelData.t === wp.edit.pType
                    onClicked: wp.choose(modelData.t)
                }
            }
        }

        Flow {
            width: parent.width
            spacing: wp.gap
            readonly property real bw: (width - 2 * spacing) / 3
            readonly property real bh: wp.height * 0.1
            ActionButton {
                visible: wp.onCard
                width: parent.bw; height: parent.bh
                label: wp.adding ? "MODE: ADD BESIDE" : "MODE: CHANGE THIS"
                onClicked: wp.edit.pAdd = !wp.edit.pAdd
            }
            ActionButton {
                visible: wp.onCard
                width: parent.bw; height: parent.bh
                label: "REMOVE THIS"
                danger: true
                onClicked: {
                    var id = wp.edit.pId
                    wp.edit.close()
                    Qt.callLater(function() { Layouts.removeWidget(id) })
                }
            }
            ActionButton {
                width: parent.bw; height: parent.bh
                label: "CLOSE"
                onClicked: wp.edit.close()
            }
        }
    }
}
