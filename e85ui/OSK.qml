import QtQuick

// On-screen keyboard for naming a style. The ONLY thing in the head unit that covers the
// screen; it is docked at the bottom. Set text, then listen for accepted() / cancelled().
Item {
    id: kb
    property string text: ""
    property string title: "Name your style"
    property bool shift: true                  // first letter is a capital
    readonly property int maxLen: 24
    signal accepted()
    signal cancelled()

    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real kbW: Math.min(width * 0.94, height * 2.0)
    readonly property real kbH: Math.min(height * 0.84, kbW * 0.44)
    readonly property real gap: kbH * 0.016
    readonly property real kw: (kbW - 2 * pad - 9 * gap) / 10
    readonly property real pad: kbH * 0.03
    readonly property real kh: (kbH - 2 * pad - 5 * gap - titleH - boxH) / 5
    readonly property real titleH: kbH * 0.07
    readonly property real boxH: kbH * 0.12

    readonly property var rows: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", { t: "del", l: "DEL", w: 1 }],
        [{ t: "shift", l: "SHIFT", w: 1 }, "z", "x", "c", "v", "b", "n", "m", "-", "."],
        [{ t: "cancel", l: "CANCEL", w: 3 }, { t: "space", l: "SPACE", w: 5 }, { t: "ok", l: "SAVE", w: 2 }]
    ]

    function press(key) {
        if (typeof key === "string") {
            if (text.length >= maxLen) return
            text += shift ? key.toUpperCase() : key
            shift = false
        } else if (key.t === "del") {
            text = text.slice(0, -1)
            if (text.length === 0) shift = true
        } else if (key.t === "shift") {
            shift = !shift
        } else if (key.t === "space") {
            if (text.length > 0 && text.length < maxLen && text.charAt(text.length - 1) !== " ") {
                text += " "
                shift = true
            }
        } else if (key.t === "cancel") {
            cancelled()
        } else if (key.t === "ok") {
            if (text.trim().length > 0) accepted()
        }
    }

    onVisibleChanged: if (visible) shift = (text.length === 0)

    Rectangle {                                // dims the screen and blocks taps behind the keyboard
        anchors.fill: parent
        color: "#000000"
        opacity: 0.55
        MouseArea { anchors.fill: parent }
    }

    Rectangle {
        id: panel
        width: kb.kbW; height: kb.kbH
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: kb.u * 0.02
        color: Theme.panel
        border.color: Theme.accent; border.width: 2
        MouseArea { anchors.fill: parent }

        FitText {
            x: kb.pad; y: kb.pad * 0.6
            width: parent.width - 2 * kb.pad; height: kb.titleH
            font.bold: true
            color: Theme.accent
            text: kb.title.toUpperCase()
        }
        Item {
            id: box
            x: kb.pad; y: kb.pad * 0.6 + kb.titleH + kb.gap
            width: parent.width - 2 * kb.pad; height: kb.boxH
            ShapeCard { anchors.fill: parent; shape: "notch"; fill: Theme.bg; stroke: Theme.accent; strokeW: 1.5 }
            FitText {
                anchors.fill: parent; anchors.margins: parent.height * 0.18
                font.bold: true
                color: Theme.text
                text: kb.text + "|"
            }
        }
        Column {
            x: kb.pad; y: box.y + box.height + kb.gap
            spacing: kb.gap
            Repeater {
                model: kb.rows
                delegate: Row {
                    id: rowItem
                    readonly property var keys: modelData
                    spacing: kb.gap
                    Repeater {
                        model: rowItem.keys
                        delegate: ActionButton {
                            required property var modelData
                            readonly property bool special: typeof modelData !== "string"
                            readonly property int units: special ? modelData.w : 1
                            width: kb.kw * units + kb.gap * (units - 1)
                            height: kb.kh
                            label: special ? modelData.l : (kb.shift ? modelData.toUpperCase() : modelData)
                            highlight: special && ((modelData.t === "shift" && kb.shift) || modelData.t === "ok")
                            danger: special && modelData.t === "cancel"
                            onClicked: kb.press(modelData)
                        }
                    }
                }
            }
        }
    }
}
