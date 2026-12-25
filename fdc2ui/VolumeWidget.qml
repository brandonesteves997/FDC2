import QtQuick

// Volume widget: level bar you drag, MUTE and SOURCE buttons. Lies flat in a wide cell,
// stands upright in a tall one. Drives Audio (ALSA volume, steering-wheel keys also move it).
WidgetBase {
    id: w
    readonly property bool flat: width >= height * 1.25
    // button size; S3u: also kept small enough that the buttons and number fit across (they ran out of a box that was
    // not very wide) and, upright, down the box with room left for the bar
    readonly property real bh: flat ? Math.min(height * 0.6, width / 7.2) : Math.min(width * 0.9, height / 3.4)

    // ---- flat: [MUTE] [=====bar=====] 40%  [SOURCE]
    Item {
        visible: w.flat
        anchors.fill: parent
        ActionButton {
            id: muteF
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: w.bh * 1.5; height: w.bh
            label: Audio.muted ? "MUTED" : "MUTE"
            highlight: Audio.muted
            onClicked: Audio.toggleMute()
        }
        VolumeBar {
            anchors { left: muteF.right; right: pctF.left; verticalCenter: parent.verticalCenter
                      leftMargin: w.height * 0.12; rightMargin: w.height * 0.12 }
            height: w.bh
            value: Audio.volume / 100
            dim: Audio.muted
            fillColor: w.accent; trackColor: w.dimColor
            onMoved: (v) => Audio.setVolume(Math.round(v * 100))
        }
        FitText {
            id: pctF
            anchors { right: srcF.left; verticalCenter: parent.verticalCenter; rightMargin: w.height * 0.12 }
            width: w.bh * 1.1; height: w.bh * 0.8
            horizontalAlignment: Text.AlignHCenter
            font.bold: true
            text: Audio.muted ? "--" : Audio.volume
            color: w.dialText
        }
        ActionButton {
            id: srcF
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: w.bh * 2.2; height: w.bh
            label: Audio.sourceName
            onClicked: Audio.nextSource()
        }
    }

    // ---- upright: number / bar / MUTE / SOURCE
    Item {
        visible: !w.flat
        anchors.fill: parent
        FitText {
            id: pctV
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: w.bh * 0.7
            horizontalAlignment: Text.AlignHCenter
            font.bold: true
            text: Audio.muted ? "--" : Audio.volume
            color: w.dialText
        }
        ActionButton {
            id: srcV
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: w.bh * 0.7
            label: Audio.sourceName
            onClicked: Audio.nextSource()
        }
        ActionButton {
            id: muteV
            anchors { left: parent.left; right: parent.right; bottom: srcV.top; bottomMargin: w.width * 0.06 }
            height: w.bh * 0.7
            label: Audio.muted ? "MUTED" : "MUTE"
            highlight: Audio.muted
            onClicked: Audio.toggleMute()
        }
        VolumeBar {
            anchors { horizontalCenter: parent.horizontalCenter; top: pctV.bottom; bottom: muteV.top
                      topMargin: w.width * 0.06; bottomMargin: w.width * 0.06 }
            width: Math.min(parent.width * 0.6, w.bh)
            vertical: true
            value: Audio.volume / 100
            dim: Audio.muted
            fillColor: w.accent; trackColor: w.dimColor
            onMoved: (v) => Audio.setVolume(Math.round(v * 100))
        }
    }
}
