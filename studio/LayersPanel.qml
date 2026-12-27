// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// The right panel's Layers tab: every item on the screen, the front one first. A click selects one (Shift+click several), the
// arrows or a drag move it in front of or behind the others. It used to be a strip under the canvas.
Item {
    id: lp
    property var insp                               // the panel it is in (Inspector.qml)
    readonly property var order: {
        var l = Studio.hasDoc && Layouts.freeWidgets !== null ? Layouts.currentShapes() : [], a = []
        for (var i = 0; i < l.length; ++i) if (l[i].id !== "viewport") a.push({ o: l[i], n: i })
        a.sort(function (x, y) { return ((y.o.z || 0) - (x.o.z || 0)) || (x.n - y.n) })
        return a.map(function (e) { return e.o })
    }
    readonly property real rowH: 60
    property int held: -1                           // the row being dragged, and where it would go
    property int into: -1
    function step(id, by) { insp.pickLayer(id, false); Layouts.moveLayer(id, by) }
    function put(from, to) {                        // one drag is one Undo
        if (from < 0 || to < 0 || from === to) return
        var id = order[from].id, mark = Studio.undoMark()
        insp.pickLayer(id, false)
        for (var i = 0; i < Math.abs(from - to); ++i) Layouts.moveLayer(id, to < from ? 1 : -1)
        Studio.undoJoin(mark)
    }
    function goTo(i) {
        if (order.length === 0) return
        i = Math.max(0, Math.min(order.length - 1, i))
        insp.pickLayer(order[i].id, false)
        list.positionViewAtIndex(i, ListView.Contain)
        var it = list.itemAtIndex(i); if (it) it.keyItem.forceActiveFocus()
    }

    Item {
        id: cap
        x: 12; width: parent.width - 24; height: 40
        Text { id: capT; anchors.verticalCenter: parent.verticalCenter; color: S.dim; font.pixelSize: S.fs
               text: lp.order.length === 0 ? "No items yet" : lp.order.length + (lp.order.length === 1 ? " item" : " items, front first") }
        UiInfo { anchors.left: capT.right; anchors.leftMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter; tip: H.tip("layers") }
    }
    Column {
        visible: lp.order.length === 0
        x: 12; y: cap.height; width: parent.width - 24; spacing: S.sp3
        Text { width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fs; text: "Whatever you put on the screen is listed here, so you can choose what goes in front." }
        UiButton { label: "Add a part"; primary: true; tip: H.tip("parts"); onClicked: lp.insp.partsAsked() }
    }
    ListView {
        id: list
        interactive: false                          // scroll with the wheel or the edge bar, like every other list
        UiScrollBar { target: list }
        x: 0; y: cap.height; width: parent.width; height: parent.height - y
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: lp.order.length                      // a number, so the list keeps its place when a layer moves
        delegate: Item {
            id: row
            required property int index
            property alias keyItem: rk
            readonly property var o: lp.order[index] || ({})
            readonly property int num: lp.order.length - index
            readonly property bool main: lp.insp.itemId === o.id
            readonly property bool sel: main || lp.insp.selIds.indexOf(o.id) >= 0
            width: list.width; height: lp.rowH
            Rectangle {
                id: card
                x: 12; width: parent.width - 24; height: parent.height - S.sp1; radius: S.radius
                color: row.sel ? S.accentDim : rm.containsMouse ? S.hover : S.row
                border.color: row.sel ? S.accent : S.line; border.width: row.main ? 2 : 1
                opacity: lp.held === row.index ? 0.55 : 1
                Text { id: numT; x: S.sp2; width: 22; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter
                       text: row.num; color: S.dim; font.pixelSize: S.fs; font.bold: true }
                Rectangle {                          // where it is on the screen
                    id: mini
                    x: numT.x + numT.width + S.sp2; anchors.verticalCenter: parent.verticalCenter
                    width: 60; height: Math.max(17, Math.min(40, width / Math.max(0.5, lp.insp.screenAspect))); color: S.black; border.color: S.line; clip: true
                    Rectangle {
                        x: Math.max(0, row.o.x || 0) * mini.width; y: Math.max(0, row.o.y || 0) * mini.height
                        width: Math.max(3, Math.min(1, row.o.w || 0) * mini.width); height: Math.max(3, Math.min(1, row.o.h || 0) * mini.height)
                        color: row.sel ? S.accent : S.dim
                    }
                }
                Column {
                    x: mini.x + mini.width + S.sp3; width: tools.x - x - S.sp2; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                    Text { width: parent.width; elide: Text.ElideRight; text: row.o.id ? M.itemName(row.o) : ""; color: S.text; font.pixelSize: S.fs; font.bold: true }
                    Text { width: parent.width; elide: Text.ElideRight; color: S.dim; font.pixelSize: S.fsSmall
                           text: row.o.id ? M.zoneOf(row.o, lp.insp.screenAspect) : "" }
                }
                MouseArea {
                    id: rm
                    anchors.fill: parent; hoverEnabled: true
                    property real py: 0
                    property bool went: false
                    onPressed: (m) => { py = m.y; went = false }
                    onPositionChanged: (m) => {
                        if (!pressed) return
                        if (!went && Math.abs(m.y - py) < 8) return
                        went = true; lp.held = row.index
                        var y = mapToItem(list, 0, m.y).y                 // near an end the list moves along
                        if (y < 20) list.contentY = Math.max(0, list.contentY - 12)
                        else if (y > list.height - 20) list.contentY = Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + 12)
                        lp.into = Math.max(0, Math.min(lp.order.length - 1, Math.floor((y + list.contentY) / lp.rowH)))
                    }
                    onReleased: { var a = lp.held, b = lp.into; lp.held = -1; lp.into = -1; if (went) lp.put(a, b) }
                    onCanceled: { lp.held = -1; lp.into = -1 }
                    onClicked: (m) => { if (!went) lp.insp.pickLayer(row.o.id, (m.modifiers & Qt.ShiftModifier) !== 0) }
                    onDoubleClicked: lp.insp.panelTab = "design"
                }
                UiKey { id: rk; roving: true; stop: row.main || (lp.insp.itemId === "" && row.index === 0); name: "Layer " + row.num + ", " + (row.o.id ? M.itemName(row.o) : ""); on: row.sel ? "yes" : "no"
                        onPress: lp.insp.pickLayer(row.o.id, false); onGo: (by) => lp.goTo(row.index + by); onEdge: (by) => lp.goTo(by < 0 ? 0 : lp.order.length - 1) }
                UiTip { text: H.tip("layerrow"); hovered: rm.containsMouse && !rm.pressed }
                Row {
                    id: tools
                    anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter; spacing: S.sp1
                    UiButton { icon: "▲"; name: "Bring forward"; width: S.ctrlH; enabled: row.index > 0; tip: H.tip("layerup"); onClicked: lp.step(row.o.id, 1) }
                    UiButton { icon: "▼"; name: "Send back"; width: S.ctrlH; enabled: row.index < lp.order.length - 1; tip: H.tip("layerdown"); onClicked: lp.step(row.o.id, -1) }
                }
            }
            Rectangle {                              // where the dragged one will land
                visible: lp.held >= 0 && lp.into === row.index && lp.into !== lp.held
                x: 12; width: parent.width - 24; height: 3; radius: 1; color: S.accent
                y: lp.into < lp.held ? -1 : parent.height - 3
            }
        }
    }
}
