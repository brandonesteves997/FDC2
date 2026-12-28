// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// A pick list: a dark field with its name and the current choice; click it to open the list underneath, click a line to
// pick. With cfgFor the list is pictures instead of names (see UiChoice).
// options = [{ k, n, c1?, c2? }]  (c1 / c2: optional colour swatches)
Column {
    id: dd
    property string label: ""
    property var options: []
    property string current: ""
    property bool open: false
    property int maxRows: 12               // S3g: long enough to show a whole list
    property string tip: ""
    signal picked(string k)
    width: parent ? parent.width : 280
    spacing: 2
    property var cfgFor: null
    // keyboard, as Radix's Select: Space, Enter or an arrow opens it on the current choice; the arrows, Home, End and typing
    // the first letters move; Space or Enter picks; Esc closes and changes nothing
    property int at: -1
    property string typed: ""
    Timer { id: typedEnd; interval: 700; onTriggered: dd.typed = "" }
    function openKeys() { open = true; moveTo(options.findIndex(function (o) { return o.k === current })) }
    function moveTo(i) { at = Math.max(0, Math.min(options.length - 1, i)); lv.positionViewAtIndex(at, ListView.Contain) }
    // opened with the mouse: typing the first letters works too, and the keyboard goes back to the canvas when it closes
    property bool byMouse: false
    function press() {
        if (open) { open = false; return }
        byMouse = true; open = true
        head.key.forceActiveFocus()
        at = options.findIndex(function (o) { return o.k === current })
    }
    // opened low down in a panel: the panel moves up far enough to show the list (but never its name off the top)
    function reveal() {
        var f = parent; while (f && (f.contentY === undefined || f.contentHeight === undefined)) f = f.parent
        if (!f || !open) return
        var y = mapToItem(f.contentItem, 0, 0).y
        f.contentY = Math.max(f.contentY, Math.max(0, Math.min(y - 8, y + height + 12 - f.height, f.contentHeight - f.height)))
    }
    Timer { id: revealIn; interval: 60; onTriggered: dd.reveal() }
    onOpenChanged: if (open) revealIn.restart(); else { at = -1; if (byMouse) { byMouse = false; head.key.focus = false } }
    function nameOf(k) { for (var i = 0; i < options.length; ++i) if (options[i].k === k) return options[i]; return null }

    UiFoldRow {
        id: head
        kind: "pick"
        readonly property var now: dd.nameOf(dd.current)
        label: dd.label !== "" ? dd.label : (now ? now.n : "Choose…"); value: dd.label !== "" ? (now ? now.n : "Choose…") : ""
        lead: swatches.width > 0 ? swatches.width + S.sp2 : 0
        role: Accessible.ComboBox; open: dd.open
        onPressed: byKey ? enterKey() : dd.press()
        function enterKey() {
            if (!dd.open) { dd.openKeys(); return }
            var o = dd.at >= 0 ? dd.options[dd.at] : null
            dd.open = false
            if (o && o.k !== dd.current) dd.picked(o.k)
        }
        Row { id: swatches; x: head.valueX - width - S.sp2; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp1
              Repeater { model: head.now ? [head.now.c1 || "", head.now.c2 || ""].filter(function (c) { return c !== "" }) : []
                         Rectangle { required property string modelData; width: 14; height: 14; radius: 3; color: modelData } } }
        UiTip { text: dd.tip; hovered: head.hovered && !dd.open }
    }
    Binding { target: head.key; property: "steps"; value: true }
    Binding { target: head.key; property: "quiet"; value: dd.byMouse }
    Binding { target: head.key; property: "listOpen"; value: dd.open }
    Connections {
        target: head.key
        function onStep(by, big) { if (!dd.open) dd.openKeys(); else dd.moveTo(dd.at - by * (big ? 8 : 1)) }
        function onEdge(by) { if (dd.open) dd.moveTo(by < 0 ? 0 : dd.options.length - 1) }
        function onEscKey() { dd.open = false }
        function onTyped(t) {
            dd.typed += t; typedEnd.restart()
            var i = dd.options.findIndex(function (o) { return ("" + o.n).toLowerCase().indexOf(dd.typed) === 0 })
            if (i >= 0) { dd.moveTo(i); lv.positionViewAtIndex(i, ListView.Beginning) }
        }
        function onActiveFocusChanged() { if (!head.key.activeFocus && dd.at >= 0) dd.open = false }
    }
    Rectangle {
        visible: dd.open && dd.cfgFor === null
        width: parent.width; height: Math.min(dd.options.length, dd.maxRows) * 32 + 4; radius: S.radius
        color: S.bg; border.color: S.accent
        ListView {
            interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
            UiScrollBar { target: lv }
            id: lv
            anchors.fill: parent; anchors.margins: 2
            clip: true; boundsBehavior: Flickable.StopAtBounds
            model: dd.options
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: lv.width; height: 32; radius: S.radius
                border.color: S.white; border.width: index === dd.at ? 2 : 0
                color: modelData.k === dd.current ? S.accentDim : (rm.containsMouse ? S.hover : "transparent")
                Row {
                    x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp2
                    Rectangle { visible: (parent.parent.modelData.c1 || "") !== ""; width: 14; height: 14; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.c1 || "transparent" }
                    Rectangle { visible: (parent.parent.modelData.c2 || "") !== ""; width: 14; height: 14; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.c2 || "transparent" }
                    Text { text: parent.parent.modelData.n; color: S.text; font.pixelSize: S.fs; width: lv.width - 48 - x; elide: Text.ElideRight }
                }
                Text {                       // not by its colour alone
                    visible: parent.modelData.k === dd.current
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "✓"; color: S.text; font.pixelSize: S.fs
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: { dd.open = false; dd.picked(parent.modelData.k) } }
            }
            Component.onCompleted: { for (var i = 0; i < dd.options.length; ++i) if (dd.options[i].k === dd.current) positionViewAtIndex(i, ListView.Center) }
        }
    }
    Rectangle {
        visible: dd.open && dd.cfgFor !== null
        width: parent.width; height: pt.height + S.sp4; radius: S.radius; color: S.bg; border.color: S.accent
        Loader {
            id: pt; x: S.sp2; y: S.sp2; width: parent.width - S.sp4
            active: dd.open && dd.cfgFor !== null; source: "UiTiles.qml"          // by name, as UiChoice does
            onLoaded: {
                item.columns = Qt.binding(function () { return dd.options.length > 4 || dd.options.length === 3 ? 3 : 2 })
                item.options = Qt.binding(function () { return dd.options.map(function (o) { return Object.assign({ k: o.k, n: o.n }, dd.cfgFor(o.k)) }) })
                item.current = Qt.binding(function () { return dd.current })
                item.picked.connect(function (k) { Qt.callLater(function () { dd.open = false; if (k !== dd.current) dd.picked(k) }) })
            }
        }
    }
}
