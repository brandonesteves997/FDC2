import QtQuick

// Third column of the side menu for ONE colour of ONE item.
// Top to bottom: what the colour is used for, a live preview, was / now, four sliders
// (colour, richness, bright, see-thru), and two buttons that are always visible at the bottom:
// HEX CODE and USE THEME COLOUR. The menu owns the data: this item only emits
// picked(role, "#rrggbb" or "#aarrggbb") / reset(role) / closed().
Item {
    id: ic
    property real mu: 400                   // the side menu's size unit
    property bool openRight: true           // third column goes right (menu on the left) or left
    property real farOffset: 0              // width of the menu list, skipped when opening left
    property bool beside: true              // false = no room: the column covers the preview instead

    property string role: ""                // "" = closed
    property string title: ""
    property string desc: ""                // what this colour is used for
    property color value: "#ffffff"         // colour being used now
    property color was: "#ffffff"           // colour when the column opened
    property bool changed: false            // differs from the current theme's colour
    property var pcfg: ({})                 // widget settings for the preview
    property real pasp: 1                   // preview shape (w / h)
    signal picked(string role, string hex)
    signal reset(string role)
    signal closed()

    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: mu * 0.016
    readonly property real rowH: mu * 0.095
    readonly property real lineH: mu * 0.115
    readonly property color solid: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 1)

    property real hue: 0
    property real sat: 1
    property real val: 1
    property real alp: 1
    property bool hexOpen: false
    property string hex: ""
    property bool inPush: false

    function two(x) { return ("0" + Math.round(x * 255).toString(16)).slice(-2) }
    function hexOf(c) { return (two(c.r) + two(c.g) + two(c.b)).toUpperCase() }
    function load() {
        hexOpen = false
        var c = ic.value
        hue = Math.max(0, c.hsvHue); sat = c.hsvSaturation; val = c.hsvValue; alp = c.a
    }
    // while a finger drags a slider only this column redraws; the menu is told at most ~10 times a second
    property real touchT: 0
    function push() { touchT = Date.now(); if (!sendTimer.running) sendTimer.start() }
    function sendNow() {
        inPush = true
        var c = Qt.hsva(hue, sat, val, alp)
        ic.picked(ic.role, "#" + (alp < 0.995 ? two(alp) : "") + hexOf(c))
        inPush = false
    }
    Timer { id: sendTimer; interval: 100; onTriggered: ic.sendNow() }
    function key(k) {
        if (k === "DEL") hex = hex.slice(0, -1)
        else if (k === "OK") {
            if (hex.length !== 6) return
            var c = Qt.rgba(parseInt(hex.slice(0, 2), 16) / 255, parseInt(hex.slice(2, 4), 16) / 255,
                            parseInt(hex.slice(4, 6), 16) / 255, 1)
            hue = Math.max(0, c.hsvHue); sat = c.hsvSaturation; val = c.hsvValue
            sendNow()
            hexOpen = false
        } else if (hex.length < 6) hex += k
    }
    onRoleChanged: { sendTimer.stop(); load() }
    // a reset (or any change not made by the sliders) puts the sliders back on the shown colour
    onValueChanged: if (!inPush && Date.now() - touchT > 700) load()

    visible: role !== ""
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 250 } }

    Item {
        id: third
        width: ic.width; height: ic.height
        x: !ic.beside ? 0 : (ic.openRight ? ic.width + 2 : -ic.farOffset - ic.width - 2)
        transform: Translate {
            x: ic.visible ? 0 : (ic.openRight ? -ic.u * 0.1 : ic.u * 0.1)
            Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        }

        Rectangle {                              // panel back (same flat design as the menu)
            anchors.fill: parent
            color: ic.solid
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.outline; opacity: 0.6 }
        }
        MouseArea { anchors.fill: parent }

        Item {                                   // header: colour name + close
            id: hd
            width: parent.width; height: ic.lineH * 0.85
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.accent; opacity: 0.7 }
            FitText {
                x: ic.gap * 1.5; width: parent.width - x - parent.height; height: parent.height * 0.46
                anchors.verticalCenter: parent.verticalCenter
                font.bold: true; color: Theme.accent; text: ic.title.toUpperCase()
            }
            Item {
                anchors.right: parent.right; width: parent.height; height: parent.height
                MenuIcon { anchors.centerIn: parent; width: parent.height * 0.36; height: width; name: "close"; color: Theme.text; lineW: 2.4 }
                MouseArea { anchors.fill: parent; onClicked: ic.closed() }
            }
        }

        // ---- the two buttons stay at the bottom, always visible
        Row {
            id: btns
            x: ic.gap; width: parent.width - 2 * ic.gap
            height: ic.rowH * 0.95
            y: parent.height - height - ic.gap
            spacing: ic.gap
            ActionButton {
                width: (parent.width - parent.spacing) / 2; height: parent.height
                label: ic.hexOpen ? "SLIDERS" : "HEX CODE"
                onClicked: { if (ic.hexOpen) ic.hexOpen = false; else { ic.hex = ""; ic.hexOpen = true } }
            }
            ActionButton {
                width: (parent.width - parent.spacing) / 2; height: parent.height
                enabled: ic.changed
                label: "USE THEME COLOUR"
                onClicked: ic.reset(ic.role)
            }
        }

        // ---- everything above the buttons (scrolls only if the screen is very small)
        Flickable {
            id: fl
            x: 0; y: hd.height
            width: parent.width; height: btns.y - ic.gap - y
            contentWidth: width; contentHeight: body.height + ic.gap
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: body
                x: ic.gap; y: ic.gap
                width: fl.width - 2 * ic.gap
                spacing: ic.gap * 0.8

                Text {                           // what it colours
                    width: parent.width
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: Math.max(10, ic.mu * 0.032)
                    color: Theme.text
                    text: ic.desc
                }

                Rectangle {                      // live preview of the item with the new colour
                    width: parent.width; height: ic.mu * 0.2
                    color: Theme.bg; border.color: Theme.outline; border.width: 1
                    clip: true
                    Loader {
                        anchors.fill: parent; anchors.margins: parent.height * 0.08
                        active: ic.visible
                        sourceComponent: Item {
                            WidgetHost {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height * ic.pasp)
                                height: width / ic.pasp
                                cfg: ic.pcfg
                            }
                        }
                    }
                }

                Row {                            // was / now
                    width: parent.width; height: ic.rowH * 0.6
                    spacing: ic.gap
                    readonly property real sw: (width - spacing) / 2
                    Item {
                        width: parent.sw; height: parent.height
                        Rectangle { id: wasSw; width: parent.height; height: width; radius: width * 0.2; color: ic.was
                                    border.color: Theme.outline; border.width: 1 }
                        FitText { x: wasSw.width + ic.gap * 0.6; width: parent.width - x; height: parent.height * 0.5
                                  anchors.verticalCenter: parent.verticalCenter; color: Theme.dimText
                                  text: "WAS  #" + ic.hexOf(ic.was) }
                    }
                    Item {
                        width: parent.sw; height: parent.height
                        Rectangle { id: nowSw; width: parent.height; height: width; radius: width * 0.2; color: Qt.hsva(ic.hue, ic.sat, ic.val, ic.alp)
                                    border.color: Theme.accent; border.width: 2 }
                        FitText { x: nowSw.width + ic.gap * 0.6; width: parent.width - x; height: parent.height * 0.5
                                  anchors.verticalCenter: parent.verticalCenter; color: Theme.text; font.bold: true
                                  text: "NOW  #" + ic.hexOf(Qt.hsva(ic.hue, ic.sat, ic.val, 1)) }
                    }
                }

                // a slider with its name on the left, so four of them fit above the buttons
                component SRow: Row {
                    id: r
                    property string label: ""
                    property real value: 0
                    property bool hue: false
                    property color c0: "black"
                    property color c1: "white"
                    signal moved(real v)
                    width: parent.width; height: ic.rowH * 0.78
                    spacing: ic.gap
                    FitText { width: parent.width * 0.27; height: parent.height * 0.4; anchors.verticalCenter: parent.verticalCenter
                              color: Theme.dimText; text: r.label }
                    TouchSlider { width: parent.width * 0.73 - r.spacing; height: parent.height; value: r.value; hue: r.hue; c0: r.c0; c1: r.c1
                                  onMoved: (v) => r.moved(v) }
                }

                Column {                         // sliders
                    visible: !ic.hexOpen
                    width: parent.width
                    spacing: ic.gap * 0.6
                    SRow { label: "COLOUR"; hue: true; value: ic.hue; onMoved: (v) => { ic.hue = v; ic.push() } }
                    SRow { label: "RICHNESS"; value: ic.sat; c0: Qt.hsva(ic.hue, 0, ic.val, 1); c1: Qt.hsva(ic.hue, 1, ic.val, 1)
                           onMoved: (v) => { ic.sat = v; ic.push() } }
                    SRow { label: "BRIGHT"; value: ic.val; c0: "#000000"; c1: Qt.hsva(ic.hue, ic.sat, 1, 1)
                           onMoved: (v) => { ic.val = v; ic.push() } }
                    SRow { label: "SEE-THRU"; value: ic.alp; c0: Qt.hsva(ic.hue, ic.sat, ic.val, 0); c1: Qt.hsva(ic.hue, ic.sat, ic.val, 1)
                           onMoved: (v) => { ic.alp = v; ic.push() } }
                }

                Column {                         // hex keypad
                    visible: ic.hexOpen
                    width: parent.width
                    spacing: ic.gap
                    FitText { width: parent.width; height: ic.rowH * 0.8; horizontalAlignment: Text.AlignHCenter
                              font.bold: true; color: Theme.text; text: "#" + (ic.hex + "______").slice(0, 6) }
                    Grid {
                        id: pad
                        width: parent.width
                        columns: 6
                        spacing: ic.gap
                        Repeater {
                            model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "A", "B", "C", "D", "E", "F", "DEL", "OK"]
                            delegate: ActionButton {
                                required property string modelData
                                width: (pad.width - 5 * pad.spacing) / 6; height: ic.rowH * 0.9
                                label: modelData
                                highlight: modelData === "OK" && ic.hex.length === 6
                                onClicked: ic.key(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
