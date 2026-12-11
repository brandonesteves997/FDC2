import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H
import "HelpDemos.js" as D

// HELP tab (S2): every tool in groups. Click one to read what it is for, how to use it and what it shows.
Rectangle {
    id: hp
    color: S.panel
    property string openId: "flow"
    property var openGroups: ({ start: true })  // headings are drop-downs; Getting started is open at first
    function groupOpen(g) { return openGroups[g] === true }
    function toggleGroup(g) { var m = {}; for (var k in openGroups) m[k] = openGroups[k]; m[g] = !(m[g] === true); openGroups = m }
    signal showMe(string where)                 // light up the real tool in the Studio
    function show(id) {
        var h = H.byId(id)
        if (h && !groupOpen(h.g)) toggleGroup(h.g)
        openId = id; for (var i = 0; i < list.count; ++i) if (H.items[i].id === id) list.positionViewAtIndex(i, ListView.Beginning) }

    Text { id: head; x: 12; y: 12; text: "HELP"; color: S.dim; font.pixelSize: S.fsHead; font.bold: true; font.letterSpacing: 0.8 }
    Text { x: 12; y: 30; width: parent.width - 24; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Hover any button for a short tip. Click a tool below for the full explanation." }
    ListView {
        id: list
        x: 0; y: 62; width: parent.width; height: parent.height - 62
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: H.items
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            readonly property bool open: hp.openId === modelData.id
            readonly property bool firstOfGroup: index === 0 || H.items[index - 1].g !== modelData.g
            width: list.width
            Rectangle {                             // group heading: click to open or close the group
                visible: entry.firstOfGroup
                width: parent.width; height: 36
                color: gm.containsMouse ? S.hover : S.panel
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter
                       text: (hp.groupOpen(entry.modelData.g) ? "▾  " : "▸  ") + (function () { for (var i = 0; i < H.groups.length; ++i) if (H.groups[i].k === entry.modelData.g) return H.groups[i].n.toUpperCase(); return "" })()
                       color: S.dim; font.pixelSize: S.fsHead; font.bold: true; font.letterSpacing: 0.6 }
                Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                       text: H.items.filter(function (i) { return i.g === entry.modelData.g }).length; color: S.faint; font.pixelSize: S.fsSmall }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: S.line }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; onClicked: hp.toggleGroup(entry.modelData.g) }
            }
            Rectangle {
                visible: hp.groupOpen(entry.modelData.g)
                width: parent.width; height: 34
                color: entry.open ? S.panel2 : (em.containsMouse ? S.hover : "transparent")
                Text { x: 24; anchors.verticalCenter: parent.verticalCenter; text: (entry.open ? "▾  " : "▸  ") + entry.modelData.n
                       color: S.text; font.pixelSize: S.fs; font.bold: entry.open }
                MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; onClicked: hp.openId = entry.open ? "" : entry.modelData.id }
            }
            Rectangle {
                visible: entry.open && hp.groupOpen(entry.modelData.g)
                width: parent.width; height: body.height + 16; color: S.panel2
                Column {
                    id: body
                    x: 16; y: 4; width: parent.width - 28; spacing: 8
                    // see it work: a short looping animation
                    Column {
                        visible: entry.open && D.demoFor(entry.modelData.id) !== null
                        width: parent.width; spacing: 3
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
                    // where it is: the Studio in miniature with the tool lit, and a button that lights the real one
                    Column {
                        visible: entry.open && D.whereFor(entry.modelData.id) !== ""
                        width: parent.width; spacing: 3
                        Text { text: "Where it is"; color: S.accent; font.pixelSize: S.fsSmall; font.bold: true }
                        StudioMap { width: parent.width; height: width * 150 / 300; area: entry.open ? D.whereFor(entry.modelData.id) : "" }
                        UiButton { label: "Show me"; tip: "Lights up this tool in the Studio for a few seconds"
                                   onClicked: hp.showMe(D.whereFor(entry.modelData.id)) }
                    }
                }
            }
            Rectangle { visible: hp.groupOpen(entry.modelData.g); width: parent.width; height: 1; color: S.line; opacity: 0.5 }
        }
    }
}
