// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// A heading between groups of sections, so a long tab reads as a few short lists.
Item {
    id: uh
    property string text: ""
    property bool shown: true
    visible: shown
    width: parent ? parent.width : 300; height: 34
    Accessible.role: Accessible.Heading; Accessible.name: text
    Text { id: t; x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; text: uh.text; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
    Rectangle { x: t.x + t.width + 10; width: parent.width - x - 10; height: 1; anchors.verticalCenter: t.verticalCenter; color: S.line }
}
