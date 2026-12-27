// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Edge volume strip (Sound > Edge strip). A thin rail on one screen edge shows the level; touch it, or press a
// steering-wheel volume key, and it opens into a bar with MUTE and SOURCE, then folds away again after a few seconds.
Item {
    id: st
    property bool open: false
    readonly property string pos: Audio.strip
    readonly property bool vert: pos === "left" || pos === "right"
    readonly property real u: Math.max(1, Math.min(parent.width, parent.height))
    readonly property real thick: open ? u * 0.17 : u * 0.03
    readonly property real along: (vert ? parent.height : parent.width) * (open ? 0.62 : 0.42)

    visible: pos !== "off"
    width: vert ? thick : along
    height: vert ? along : thick
    x: pos === "left" ? 0 : (pos === "right" ? parent.width - width : (parent.width - width) / 2)
    y: pos === "bottom" ? parent.height - height : (parent.height - height) / 2
    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    function wake() { open = true; hide.restart() }
    Timer { id: hide; interval: 3500; onTriggered: st.open = false }
    Connections { target: Audio; function onNudged() { st.wake() } }

    // closed: slim level rail
    Rectangle {
        visible: !st.open
        anchors.fill: parent
        radius: Math.min(width, height) * 0.4
        color: Theme.track
        opacity: 0.85
        Rectangle {
            radius: parent.radius
            color: Audio.muted ? Theme.dimText : Theme.accent
            x: st.vert ? 0 : 0
            y: st.vert ? parent.height * (1 - Audio.volume / 100) : 0
            width: st.vert ? parent.width : parent.width * Audio.volume / 100
            height: st.vert ? parent.height * Audio.volume / 100 : parent.height
        }
        MouseArea {                                // generous touch target around the thin rail
            anchors.fill: parent
            anchors.margins: -st.u * 0.03
            onClicked: st.wake()
        }
    }

    // open: panel
    Rectangle {
        visible: st.open
        anchors.fill: parent
        radius: st.u * 0.02
        color: Theme.panel
        border.color: Theme.outline
        border.width: 1

        // upright layout (left / right edge)
        Column {
            visible: st.vert
            anchors { fill: parent; margins: st.u * 0.015 }
            spacing: st.u * 0.012
            ActionButton {
                width: parent.width; height: st.u * 0.07
                label: Audio.sourceName
                onClicked: { Audio.nextSource(); st.wake() }
            }
            VolumeBar {
                width: parent.width * 0.5; height: parent.height - st.u * 0.07 * 2 - parent.spacing * 2
                anchors.horizontalCenter: parent.horizontalCenter
                vertical: true
                value: Audio.volume / 100
                dim: Audio.muted
                onMoved: (v) => { Audio.setVolume(Math.round(v * 100)); hide.restart() }
            }
            ActionButton {
                width: parent.width; height: st.u * 0.07
                label: Audio.muted ? "MUTED" : "MUTE"
                highlight: Audio.muted
                onClicked: { Audio.toggleMute(); st.wake() }
            }
        }
        // flat layout (bottom edge)
        Row {
            visible: !st.vert
            anchors { fill: parent; margins: st.u * 0.015 }
            spacing: st.u * 0.012
            ActionButton {
                width: st.u * 0.2; height: parent.height
                label: Audio.muted ? "MUTED" : "MUTE"
                highlight: Audio.muted
                onClicked: { Audio.toggleMute(); st.wake() }
            }
            VolumeBar {
                width: parent.width - st.u * 0.2 * 2 - parent.spacing * 2; height: parent.height * 0.7
                anchors.verticalCenter: parent.verticalCenter
                value: Audio.volume / 100
                dim: Audio.muted
                onMoved: (v) => { Audio.setVolume(Math.round(v * 100)); hide.restart() }
            }
            ActionButton {
                width: st.u * 0.2; height: parent.height
                label: Audio.sourceName
                onClicked: { Audio.nextSource(); st.wake() }
            }
        }
    }
}
