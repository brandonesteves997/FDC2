// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H
import "HelpDemos.js" as D
import "HelpSettings.js" as HS

// Help tab (S2): every tool in groups. Click one to read what it is for, how to use it and what it shows.
Rectangle {
    id: hp
    color: S.panel
    property string openId: ""
    property var openGroups: ({})               // S3e: headings are drop-downs, all closed at first
    function groupOpen(g) { return searching || openGroups[g] === true }
    function toggleGroup(g) { var m = {}; for (var k in openGroups) m[k] = openGroups[k]; m[g] = !(m[g] === true); openGroups = m }
    // S3e: every entry sorted under its own group (entries added later sat at the end of the list, so their
    // group's heading showed up again further down)
    property string query: ""                   // the search box: only the tools whose name or words match, every group open
    readonly property bool searching: query.trim() !== ""
    function found(it) { var q = query.trim().toLowerCase().split(/\s+/), t = (it.n + " " + (it.tip || "") + " " + (it.what || "") + " " + HS.of(it.id).join(" ")).toLowerCase(); return q.every(function (w) { return t.indexOf(w) >= 0 }) }
    readonly property var items: {
        var order = {}, a = H.items.filter(function (it) { return H.shown(it) && (!hp.searching || hp.found(it)) }).map(function (it, i) { return { it: it, i: i } })
        for (var g = 0; g < H.groups.length; ++g) order[H.groups[g].k] = g
        a.sort(function (x, y) { var gx = order[x.it.g] !== undefined ? order[x.it.g] : 999, gy = order[y.it.g] !== undefined ? order[y.it.g] : 999
                                 return gx !== gy ? gx - gy : x.i - y.i })
        return a.map(function (e) { return e.it })
    }
    signal showMe(string where)                 // light up the real tool in the Studio
    function show(id) {
        find.text = ""; query = ""
        var h = H.byId(id)
        if (h && !groupOpen(h.g)) toggleGroup(h.g)
        openId = id; goTo.tries = 3; goTo.restart() }
    // the rows open first, then it goes there (twice: the ones above only get their height once they have been in view)
    Timer { id: goTo; property int tries: 0; interval: 30
            onTriggered: { var i = hp.items.findIndex(function (x) { return x.id === hp.openId }); list.forceLayout(); if (i >= 0) list.positionViewAtIndex(i, ListView.Beginning)
                           if (--tries > 0) restart() } }

    Text { id: head; x: 12; y: 12; text: "Help"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true }
    Text { x: 12; y: 30; width: parent.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Hover any button for a short tip. Click a tool below for the full explanation." }
    UiField { id: find; x: 12; y: 64; width: parent.width - 24; placeholder: "Search the help: tilt, colours, export…"; tip: "Finds a tool by its name or by what it does."; onEdited: hp.query = text }
    Text { visible: hp.items.length === 0; x: 12; y: list.y + 6; width: parent.width - 24; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs; text: "Nothing matches \"" + hp.query + "\"." }
    ListView {
        interactive: false                  // S3e: scroll with the wheel or the edge bar, not by dragging
        UiScrollBar { target: list }
        id: list
        x: 0; y: find.y + find.height + 8; width: parent.width; height: parent.height - y
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: hp.items
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            readonly property bool open: hp.openId === modelData.id
            readonly property bool firstOfGroup: index === 0 || hp.items[index - 1].g !== modelData.g
            width: list.width
            Item {                                  // group: click to open or close it
                visible: entry.firstOfGroup
                width: parent.width; height: 40 + S.sp2
                UiFoldRow { x: 12; width: parent.width - 24; open: hp.groupOpen(entry.modelData.g)
                            label: (function () { for (var i = 0; i < H.groups.length; ++i) if (H.groups[i].k === entry.modelData.g) return H.groups[i].n; return "" })()
                            value: "" + hp.items.filter(function (i) { return i.g === entry.modelData.g }).length
                            onPressed: hp.toggleGroup(entry.modelData.g) }
            }
            Rectangle {
                visible: hp.groupOpen(entry.modelData.g)
                x: 20; width: parent.width - 32; height: 34; radius: S.radius
                color: entry.open ? S.panel2 : (em.containsMouse ? S.hover : "transparent")
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight; text: entry.modelData.n
                       color: S.text; font.pixelSize: S.fs; font.bold: entry.open }
                Text { anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: parent.verticalCenter; text: entry.open ? "▴" : "▾"; color: S.dim; font.pixelSize: S.fs }
                MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hp.openId = entry.open ? "" : entry.modelData.id }
                UiKey { name: entry.modelData.n; on: entry.open ? "yes" : "no"; onPress: hp.openId = entry.open ? "" : entry.modelData.id }
            }
            Loader {                                // the words and pictures of an entry are only made while it is open
                x: 20; width: parent.width - 32; visible: active
                active: entry.open && hp.groupOpen(entry.modelData.g)
                sourceComponent: Component { Rectangle {
                    height: body.height + 16; radius: S.radius; color: S.panel2
                Column {
                    id: body
                    x: 16; y: 4; width: parent.width - 28; spacing: S.sp2
                    // see it work: a short looping animation
                    Column {
                        visible: entry.open && D.demoFor(entry.modelData.id) !== null
                        width: parent.width; spacing: S.sp1
                        Text { text: "See it work"; color: S.accent; font.pixelSize: S.fsSmall; font.bold: true }
                        DemoPlayer {
                            width: parent.width; height: width * 170 / 300
                            demo: entry.open ? D.demoFor(entry.modelData.id) : null
                        }
                    }
                    Repeater {
                        model: [ { t: "What it is for", v: entry.modelData.what }, { t: "How to use it", v: entry.modelData.how }, { t: "What it shows", v: entry.modelData.shows } ]
                        Column {
                            required property var modelData
                            width: parent.width; spacing: 2
                            Text { text: parent.modelData.t; color: S.accent; font.pixelSize: S.fsSmall; font.bold: true }
                            Text { width: parent.width; wrapMode: Text.WordWrap; text: parent.modelData.v; color: S.text; font.pixelSize: S.fs; lineHeight: 1.15 }
                        }
                    }
                    // every setting it covers, by the name on the screen (HelpSettings.js is made from the Studio's own pages)
                    Column {
                        readonly property var names: HS.of(entry.modelData.id)
                        visible: names.length > 1
                        width: parent.width; spacing: 2
                        Text { text: "Its settings"; color: S.accent; font.pixelSize: S.fsSmall; font.bold: true }
                        Text { width: parent.width; wrapMode: Text.WordWrap; text: parent.names.join(", "); color: S.text; font.pixelSize: S.fs; lineHeight: 1.15 }
                    }
                    // where it is: the Studio in miniature with the tool lit, and a button that lights the real one
                    Column {
                        visible: entry.open && D.whereFor(entry.modelData.id, entry.modelData.g) !== ""
                        width: parent.width; spacing: S.sp1
                        Text { text: "Where it is"; color: S.accent; font.pixelSize: S.fsSmall; font.bold: true }
                        StudioMap { width: parent.width; height: width * 150 / 300; area: entry.open ? D.whereFor(entry.modelData.id, entry.modelData.g) : "" }
                        UiButton { label: "Show me"; tip: H.tip("showme")
                                   onClicked: hp.showMe(D.whereFor(entry.modelData.id, entry.modelData.g)) }
                    }
                }
            } }
            }
        }
    }
}
