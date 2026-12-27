// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A touch button in the OEM look: notched corners, accent edge when highlighted.
// label, optional highlight / danger, emits clicked().
Item {
    id: btn
    property string label: ""
    property bool highlight: false
    property bool danger: false
    signal clicked()
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) clicked()

    opacity: enabled ? 1.0 : 0.35

    ShapeCard {
        anchors.fill: parent
        shape: "notch"
        fill: ma.pressed ? Qt.darker(Theme.accent, 1.3) : (btn.highlight ? Theme.accent : Theme.button)
        stroke: btn.danger ? Theme.error : (btn.highlight ? Qt.lighter(Theme.accent, 1.35) : Theme.outline)
        strokeW: btn.highlight || btn.danger ? 1.6 : 1
    }
    FitText {
        anchors.fill: parent
        anchors.leftMargin: parent.height * 0.2; anchors.rightMargin: parent.height * 0.2      // one text size for every button of a height;
        anchors.topMargin: parent.height * 0.27; anchors.bottomMargin: anchors.topMargin         // only a long label goes smaller
        horizontalAlignment: Text.AlignHCenter
        font.bold: true
        text: btn.label
        color: (ma.pressed || btn.highlight) ? Theme.onAccent
               : (btn.danger ? Theme.error : Theme.text)
    }
    MouseArea { id: ma; anchors.fill: parent; onClicked: btn.clicked() }
}
