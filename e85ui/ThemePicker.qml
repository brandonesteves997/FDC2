import QtQuick

// Full-screen pop-up list of every theme. Big tiles, swipe up/down to scroll,
// tap a tile to choose it. Opened by the THEME button in the header.
Item {
    id: tp
    readonly property bool editorOn: typeof EditorEnabled !== "undefined" && EditorEnabled === true   // false in the head unit (themes are designed in the Theme Studio)
    signal closed()
    signal editColours()
    property bool forSport: false          // true = choosing the theme Sport mode switches to
    property var items: []
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: u * 0.025

    onVisibleChanged: if (visible) items = forSport ? Theme.sportThemeList() : Theme.themeList()

    // dark veil: taps outside the panel close the picker
    Rectangle { anchors.fill: parent; color: "#B0000000" }
    MouseArea { anchors.fill: parent; onClicked: tp.closed() }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: parent.width * 0.86
        height: parent.height * 0.88
        radius: Math.min(tp.u * 0.03 * Theme.radius, tp.u * 0.1)
        color: Theme.panel
        border.color: Theme.accent
        border.width: 2
        MouseArea { anchors.fill: parent }          // taps on the panel do not close it

        FitText {
            id: title
            x: tp.gap * 1.5; y: tp.gap
            width: parent.width * 0.4
            height: parent.height * 0.08
            font.bold: true
            color: Theme.accent
            text: tp.forSport ? "SPORT THEME" : "CHOOSE A THEME"
        }
        Row {
            anchors { right: parent.right; rightMargin: tp.gap * 1.5 }
            y: tp.gap
            height: title.height
            spacing: tp.gap
            ActionButton {
                visible: !tp.forSport && tp.editorOn
                width: panel.width * 0.26; height: parent.height
                label: "EDIT COLOURS"
                onClicked: tp.editColours()
            }
            ActionButton {
                width: panel.width * 0.18; height: parent.height
                label: "CLOSE"
                highlight: true
                onClicked: tp.closed()
            }
        }

        Flickable {
            id: fl
            x: tp.gap * 1.5
            y: title.y + title.height + tp.gap
            width: parent.width - 3 * tp.gap
            height: parent.height - y - tp.gap * 1.5
            contentWidth: width
            contentHeight: grid.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: grid
                width: fl.width
                spacing: tp.gap
                readonly property int cols: width > tp.u * 1.4 ? 3 : 2
                readonly property real tw: (width - (cols - 1) * spacing) / cols
                Repeater {
                    model: tp.items
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        width: grid.tw
                        height: tp.u * 0.2
                        radius: Math.min(height * 0.2 * Theme.radius, height * 0.5)
                        color: Theme.button
                        border.color: modelData.current ? Theme.accent : Theme.outline
                        border.width: modelData.current ? 4 : 1

                        Row {                       // colour preview: background + accent
                            id: swatches
                            anchors { left: parent.left; leftMargin: tile.height * 0.15; verticalCenter: parent.verticalCenter }
                            spacing: tile.height * 0.06
                            Rectangle { width: tile.height * 0.5; height: width; radius: width * 0.25
                                        color: tile.modelData.bg; border.color: Theme.outline; border.width: 1 }
                            Rectangle { width: tile.height * 0.5; height: width; radius: width * 0.25
                                        color: tile.modelData.accent; border.color: Theme.outline; border.width: 1 }
                        }
                        FitText {
                            anchors { left: swatches.right; leftMargin: tile.height * 0.15
                                      right: parent.right; rightMargin: tile.height * 0.15
                                      verticalCenter: parent.verticalCenter }
                            height: tile.height * 0.3
                            font.bold: true
                            color: Theme.text
                            text: tile.modelData.name + (tile.modelData.saved ? "  (saved)" : "")
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (tp.forSport) Theme.selectSport(tile.modelData.key)
                                else Theme.select(tile.modelData.key)
                                tp.closed()
                            }
                        }
                    }
                }
            }
        }
    }
}
