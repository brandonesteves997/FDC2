// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// The tick in the corner of the tile that is in use.
Rectangle {
    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: -4
    width: 18; height: 18; radius: 9; color: S.accent; z: 2
    Text { anchors.centerIn: parent; text: "✓"; color: S.bg; font.pixelSize: 12; font.bold: true }
}
