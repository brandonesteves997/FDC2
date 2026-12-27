// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Where you are in a set-up: a bar per step, filled up to the one showing. The same in every set-up card.
// names: a word under each bar; without them it says "Step 2 of 4".
Column {
    id: sb
    property real u: 400
    property int count: names.length
    property int now: 1                          // 1 .. count
    property var names: []
    readonly property real gap: u * 0.02
    spacing: u * 0.008
    Accessible.role: Accessible.StaticText
    Accessible.name: "Step " + now + " of " + count
    Row {
        spacing: sb.gap
        Repeater {
            model: sb.count
            Column {
                id: seg
                required property int index
                readonly property bool on: index === sb.now - 1
                width: (sb.width - (sb.count - 1) * sb.gap) / Math.max(1, sb.count)
                spacing: sb.spacing
                Rectangle { width: parent.width; height: Math.max(3, sb.u * 0.008); radius: height / 2; color: seg.index < sb.now ? Theme.accent : Theme.outline }
                Text { visible: sb.names.length > 0; width: parent.width; elide: Text.ElideRight; font.pixelSize: Math.max(13, sb.u * 0.03); font.bold: seg.on
                       color: seg.on ? Theme.text : Theme.dimText; text: sb.names[seg.index] || "" }
            }
        }
    }
    Text { visible: sb.names.length === 0; font.pixelSize: Math.max(13, sb.u * 0.03); color: Theme.dimText; text: "Step " + sb.now + " of " + sb.count }
}
