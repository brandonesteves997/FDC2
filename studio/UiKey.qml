// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// Makes the control it sits in work from the keyboard and for a screen reader: Tab reaches it (with a ring round it),
// Space or Enter presses it. Put one inside every clickable thing, next to its MouseArea:
//   UiKey { name: "Save"; onPress: b.clicked() }
// on: "" = a plain button, else "yes" / "no" for something that is switched or chosen.
// The keys are the ones Radix and shadcn/ui use, so nothing needs learning:
//   steps: a slider or drop-down gets onStep(-1 / 1, big): arrows one step, Shift or Page up / down ten, and onEdge(-1 / 1)
//          for Home and End
//   roving: one of a row of choices (tabs, segments, tiles): Tab stops once, on the one with stop: true, and the arrows,
//          Home and End go along the row (onGo(-1 / 1), onEdge)
Item {
    id: key
    property string name: ""
    property string on: ""
    property int role: on === "" ? Accessible.Button : Accessible.CheckBox
    property bool steps: false
    property bool roving: false
    property bool stop: true
    property bool quiet: false               // no ring: it has the keyboard only while its list is open
    property real radius: S.radius
    signal press()
    signal open()                            // Enter only: what a double-click does
    signal step(int by, bool big)
    signal go(int by)
    signal edge(int by)
    property bool listOpen: false            // a pick list is open: Esc and letters are for it, not for the window's own keys
    signal escKey()
    signal typed(string t)
    Keys.onShortcutOverride: (e) => { if (listOpen && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier))) e.accepted = true }
    anchors.fill: parent
    activeFocusOnTab: enabled && visible && stop
    Accessible.role: role
    Accessible.name: name
    Accessible.checkable: on !== ""
    Accessible.checked: on === "yes"
    Accessible.focusable: true
    Accessible.onPressAction: press()
    Keys.onPressed: (e) => {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return
        var k = e.key
        if (listOpen && k === Qt.Key_Escape) escKey()
        else if (k === Qt.Key_Space) press()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { press(); open() }
        else if (steps && (k === Qt.Key_Left || k === Qt.Key_Down)) step(-1, (e.modifiers & Qt.ShiftModifier) !== 0)
        else if (steps && (k === Qt.Key_Right || k === Qt.Key_Up)) step(1, (e.modifiers & Qt.ShiftModifier) !== 0)
        else if (steps && (k === Qt.Key_PageUp || k === Qt.Key_PageDown)) step(k === Qt.Key_PageUp ? 1 : -1, true)
        else if (roving && (k === Qt.Key_Left || k === Qt.Key_Up)) go(-1)
        else if (roving && (k === Qt.Key_Right || k === Qt.Key_Down)) go(1)
        else if ((steps || roving) && (k === Qt.Key_Home || k === Qt.Key_End)) edge(k === Qt.Key_Home ? -1 : 1)
        else if (listOpen && e.text.length === 1 && e.text > " ") typed(e.text.toLowerCase())
        else return
        e.accepted = true
    }
    onActiveFocusChanged: if (activeFocus) {     // scrolled out of sight: bring it into view
        for (var p = parent; p; p = p.parent)
            if (p.contentY !== undefined && p.contentHeight !== undefined && p.contentItem) {
                var y = key.mapToItem(p.contentItem, 0, 0).y
                if (y < p.contentY) p.contentY = Math.max(0, y - 12)
                else if (y + height > p.contentY + p.height) p.contentY = Math.min(Math.max(0, p.contentHeight - p.height), y + height - p.height + 12)
                break
            }
    }
    Rectangle { visible: key.activeFocus && !key.quiet; anchors.fill: parent; anchors.margins: 1; radius: key.radius; color: "transparent"; border.color: S.white; border.width: 2 }
}
