// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2Code

// A widget someone wrote (codewidget.h) on the screen, or a plain word about why it is not showing.
WidgetBase {
    id: cw
    property bool live: false                   // on the car's screen itself
    readonly property var cl: cfg.cluster || ({})
    readonly property string wid: cl.wid || ""
    readonly property var about: { var s = CodeWidgets.stamp; return CodeWidgets.info(wid) }
    readonly property var sets: { var o = {}; for (var k in cl) if (k.indexOf("cw_") === 0) o[k.slice(3)] = cl[k]; return o }
    CodeWidget {
        id: view
        anchors.fill: parent
        wid: cw.wid
        settings: cw.sets
        look: ({ accent: cw.accent, needle: cw.needle, numbers: cw.dialText, text: cw.textColor, dimText: cw.dimText, track: cw.dimColor,
                 danger: cw.redZone, warning: cw.warningZone, night: Theme.night, still: Config.reduceMotion })
    }
    // Not showing: a theme on the road just leaves it out (the permission is in Setup and permissions); in the Studio its name
    // marks the place, and a widget with a mistake in it says what is wrong
    Column {
        visible: view.state !== "ok" && !cw.live
        anchors.centerIn: parent; width: parent.width * 0.9; spacing: cw.u * 0.03
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.bold: true
               font.pixelSize: Math.max(8, Math.min(22, cw.u * 0.1)); color: cw.textColor; text: cw.about.name || cw.wid || "Widget" }
        Text { visible: text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
               font.pixelSize: Math.max(7, Math.min(16, cw.u * 0.07)); color: cw.dimText
               text: view.state === "blocked" ? "Off" : view.state === "missing" ? "Not in your widgets folder" : view.problem }
    }
}
