import QtQuick

// Android app, S3v: the All apps menu. A screen over the cluster with every app on the device, big touch tiles in
// the theme's colours. Opened by the theme's All apps button (Buttons item, key "alist"), and to pick a favourite
// app button's app (tap its plus, or hold it and Change). Tap an app: it opens in the theme's app window, or full
// screen when the theme has none (Apps.openInBox). Works with or without an app window in the theme.
Item {
    id: am
    property real u: Math.min(width, height)
    property bool menuOpen: false
    property bool open: false
    property string favFor: ""             // an app button tray's id while picking its favourite
    property int favSlot: 0
    property string filter: ""             // the first letter tapped ("" = all)

    readonly property var all: typeof Apps !== "undefined" ? Apps.apps : []
    readonly property var letters: {
        var out = []
        for (var i = 0; i < all.length; ++i) { var c = ("" + (all[i].label || "?")).charAt(0).toUpperCase(); if (out.indexOf(c) < 0) out.push(c) }
        return out
    }
    readonly property var shown: filter === "" ? all : all.filter(function (a) { return ("" + (a.label || "")).charAt(0).toUpperCase() === am.filter })

    visible: open && !menuOpen
    function show(itemId, slot) {
        favFor = itemId || ""; favSlot = slot || 0; filter = ""
        if (typeof Apps !== "undefined" && all.length === 0) Apps.refresh()
        open = true
    }
    function close() { open = false; favFor = "" }
    function pick(app) {
        if (favFor !== "") Apps.setFavourite(favFor, favSlot, app)
        else Apps.openInBox(app)
        close()
    }

    Connections {
        target: typeof Apps !== "undefined" ? Apps : null
        function onAppsMenuRequested() { am.show("", 0) }
        function onFavouritePickRequested(itemId, slot) { am.show(itemId, slot) }
    }

    MouseArea { anchors.fill: parent; onClicked: am.close() }          // a tap outside the panel closes it
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.7 }

    Item {
        id: panel
        anchors.centerIn: parent
        width: parent.width * 0.86; height: parent.height * 0.86
        MouseArea { anchors.fill: parent }                              // taps on the panel stay in it
        ShapeCard { anchors.fill: parent; shape: "notch"; adjSize: 0.4; fill: Theme.bg; stroke: Theme.accent; strokeW: 1.6 }

        Text {
            id: head
            x: am.u * 0.05; y: am.u * 0.04
            width: parent.width - x - closeBtn.width - am.u * 0.06
            font.pixelSize: am.u * 0.06; font.bold: true
            color: Theme.accent
            elide: Text.ElideRight
            text: am.favFor !== "" ? "Pick this button's app" : "All apps"
        }
        ActionButton {
            id: closeBtn
            anchors.right: parent.right; anchors.rightMargin: am.u * 0.04
            y: am.u * 0.03
            width: am.u * 0.26; height: Math.max(48, am.u * 0.09)
            label: "Close"
            onClicked: am.close()
        }
        // the first letters, to jump through a long list without a keyboard
        Flickable {
            id: abc
            x: am.u * 0.05; anchors.top: head.bottom; anchors.topMargin: am.u * 0.03
            width: parent.width - 2 * x; height: am.letters.length > 8 ? Math.max(48, am.u * 0.085) : 0
            visible: height > 0
            contentWidth: abcRow.width; clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: abcRow
                spacing: am.u * 0.012
                Repeater {
                    model: [""].concat(am.letters)
                    Rectangle {
                        required property string modelData
                        width: Math.max(48, modelData === "" ? am.u * 0.14 : am.u * 0.085); height: Math.max(48, am.u * 0.075); radius: height * 0.2
                        color: am.filter === modelData ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                        Text { anchors.centerIn: parent; text: parent.modelData === "" ? "All" : parent.modelData
                               font.pixelSize: Math.max(15, am.u * 0.035); font.bold: true
                               color: am.filter === parent.modelData ? Theme.onAccent : Theme.text }
                        MouseArea { anchors.fill: parent; onClicked: am.filter = parent.modelData }
                    }
                }
            }
        }
        GridView {
            id: grid
            x: am.u * 0.04
            anchors.top: abc.visible ? abc.bottom : head.bottom; anchors.topMargin: am.u * 0.03
            anchors.bottom: parent.bottom; anchors.bottomMargin: am.u * 0.04
            width: parent.width - 2 * x
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int cols: Math.max(3, Math.floor(width / (am.u * 0.22)))
            cellWidth: width / cols
            cellHeight: cellWidth * 1.05
            model: am.shown
            delegate: Item {
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                Accessible.role: Accessible.Button; Accessible.name: modelData.label || modelData.pkg || ""; Accessible.onPressAction: am.pick(modelData)
                Rectangle {
                    anchors.fill: parent; anchors.margins: am.u * 0.008; radius: am.u * 0.02
                    color: tileMa.pressed ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                }
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.08
                    width: parent.width * 0.5; height: width
                    source: modelData.icon ? "file://" + modelData.icon : ""
                    sourceSize.width: 128; sourceSize.height: 128
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.66
                    width: parent.width * 0.92
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(13, am.u * 0.032)
                    color: Theme.text
                    text: modelData.label || modelData.pkg || ""
                }
                MouseArea { id: tileMa; anchors.fill: parent; onClicked: am.pick(modelData) }
            }
        }
        Text {
            anchors.centerIn: grid
            visible: am.all.length === 0
            width: grid.width * 0.8; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Math.max(15, am.u * 0.04); color: Theme.dimText
            text: "Looking for the apps on this device…"
        }
    }
}
