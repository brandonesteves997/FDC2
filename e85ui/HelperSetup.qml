import QtQuick

// Android app: the first-time prompt for "apps inside the app window". Shown over the cluster (not in the menus)
// when the theme has an app window and FDC2 has never been paired with Wireless debugging. It walks through the
// one-time pairing, follows it while it happens, and closes itself once FDC2's helper runs.
// "Not now" hides it until FDC2 next opens; "Don't ask again" for good (Menu > App window still has everything).
Item {
    id: hs
    property real u: Math.min(width, height)
    property bool menuOpen: false              // the side menu is showing: stay out of its way
    property string phase: "ask"               // ask | steps | done
    property bool dismissed: false             // Not now (until FDC2 opens again)
    property string note: ""                   // why the last tap did not go ahead

    readonly property bool wanted: typeof Apps !== "undefined" && Apps.available && !dismissed
                                   && (phase !== "ask" || (Apps.inlineState === "need-pair" && !Apps.helperPromptOff))
    visible: wanted && !menuOpen

    // follow the pairing while the prompt shows (the app window checks only every few seconds)
    Timer {
        interval: 1500; repeat: true; running: hs.visible
        onTriggered: Apps.updateInline()
    }
    Connections {
        target: typeof Apps !== "undefined" ? Apps : null
        function onInlineChanged() {
            if (hs.phase === "steps" && Apps.inlineState === "ready") { hs.phase = "done"; doneTimer.restart() }
        }
    }
    Timer { id: doneTimer; interval: 3000; onTriggered: hs.dismissed = true }

    function pair() {
        var e = Apps.pairHelper()
        note = e
        if (e === "") phase = "steps"
    }

    MouseArea { anchors.fill: parent }          // the cluster behind waits
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.6 }

    Item {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.86, hs.u * 1.5)
        height: col.height + hs.u * 0.1
        ShapeCard {
            anchors.fill: parent
            shape: "notch"
            fill: Theme.bg
            stroke: Theme.accent
            strokeW: 1.6
        }
        Column {
            id: col
            x: hs.u * 0.05; y: hs.u * 0.05
            width: parent.width - 2 * x
            spacing: hs.u * 0.03

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.bold: true; font.pixelSize: hs.u * 0.06
                color: Theme.accent
                text: hs.phase === "done" ? "All set"
                      : hs.phase === "steps" ? "Pair FDC2 with Wireless debugging"
                      : "Show apps inside the app window?"
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: hs.u * 0.04
                lineHeight: 1.15
                color: Theme.text
                text: hs.phase === "done"
                      ? "Apps now open inside the theme's app window. FDC2 starts its helper by itself from now on, "
                        + "whenever it opens or Wi-Fi connects."
                      : hs.phase === "steps"
                      ? "1. Developer options must be on (Settings > About > tap Build number 7 times).\n"
                        + "2. In Developer options, turn on Wireless debugging.\n"
                        + "3. Tap Pair device with pairing code.\n"
                        + "4. Pull down the notifications. In FDC2's, tap Enter code and type the 6 digits.\n"
                        + "Then press Home to come back here."
                      : "FDC2 can show Maps, Spotify and your other apps inside the theme's app window, at exactly "
                        + "its size, with the cluster around them. It needs a one-time pairing with Android's Wireless "
                        + "debugging (no other apps, no root). Wi-Fi must be connected."
            }
            Text {                                   // what is happening, or why it did not go ahead
                width: parent.width
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: hs.u * 0.038; font.bold: true
                color: hs.note !== "" ? "#FF6B6B" : Theme.dimText
                text: hs.note !== "" ? hs.note : (hs.phase === "steps" ? Apps.helperStatus : "")
            }
            Row {
                spacing: hs.u * 0.025
                visible: hs.phase !== "done"
                readonly property real bh: hs.u * 0.1
                readonly property real bw: (col.width - 2 * spacing) / 3
                ActionButton {
                    width: parent.bw; height: parent.bh; highlight: true
                    label: hs.phase === "steps" ? "OPEN SETTINGS" : (hs.note !== "" ? "TRY AGAIN" : "SET UP NOW")
                    onClicked: hs.pair()
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    label: hs.phase === "steps" ? "CLOSE" : "NOT NOW"
                    onClicked: hs.dismissed = true
                }
                ActionButton {
                    width: parent.bw; height: parent.bh
                    visible: hs.phase === "ask"
                    label: "DON'T ASK AGAIN"
                    onClicked: { Apps.helperPromptOff = true; hs.dismissed = true }
                }
            }
        }
    }
}
