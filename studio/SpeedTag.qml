// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "qrc:/FDC2/Speeds.js" as Speeds

// How quickly a part reads the car: three bars, like a phone's signal, and the word. speed: fast | medium | slow | "".
Row {
    id: st
    property string speed: ""
    readonly property int n: 3 - Speeds.SPEEDS.indexOf(speed)
    readonly property color tone: Speeds.COLOURS[speed] || S.dim
    visible: speed !== ""
    spacing: S.sp1
    Row {
        anchors.bottom: parent.bottom; anchors.bottomMargin: 3
        spacing: 2
        Repeater {
            model: 3
            Rectangle { required property int index
                        width: 3; height: 4 + index * 3; radius: 1; anchors.bottom: parent ? parent.bottom : undefined
                        color: index < st.n ? st.tone : S.line }
        }
    }
    Text { text: Speeds.NAMES[st.speed] || ""; color: st.tone; font.pixelSize: S.fsSmall; font.bold: true }
}
