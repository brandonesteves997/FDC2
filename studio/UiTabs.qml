// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// Tabs across the top of a panel. tabs = [{ k, n, tip }]
Rectangle {
    id: tb
    property var tabs: []
    property string current: ""
    signal picked(string k)
    width: parent ? parent.width : 300
    height: 40
    color: S.panel
    // S3v: each tab as wide as its name needs (a long one like "Move and size" no longer runs into its neighbours);
    // when the panel is narrow a name wraps onto two lines
    FontMetrics { id: fm; font.pixelSize: S.fs }
    function need(n) { return fm.advanceWidth(n) + 18 }
    readonly property real total: { var t = 0; for (var i = 0; i < tabs.length; ++i) t += need(tabs[i].n); return Math.max(1, t) }
    function goTo(j) {                       // the arrow keys: the next tab opens and has the keys
        if (tabs.length === 0) return
        j = (j + tabs.length) % tabs.length
        picked(tabs[j].k)
        Qt.callLater(function () { var it = rep.itemAt(j); if (it) it.keyItem.forceActiveFocus() })
    }
    Row {
        anchors.fill: parent; spacing: 2
        Repeater {
            id: rep
            model: tb.tabs
            Rectangle {
                id: tab
                required property var modelData
                required property int index
                property alias keyItem: tkey
                readonly property bool on: tb.current === modelData.k
                width: (tb.width - 2 * (tb.tabs.length - 1)) * tb.need(modelData.n) / tb.total; height: tb.height
                color: on ? S.accentDim : (tm.containsMouse ? S.hover : S.panel2)
                Text { anchors.centerIn: parent; width: parent.width - 6; horizontalAlignment: Text.AlignHCenter
                       wrapMode: Text.WordWrap; maximumLineCount: 2; lineHeight: 0.9
                       text: tab.modelData.n; color: tab.on ? S.text : S.dim; font.pixelSize: S.fs }      // no bold: the names stay put when the tab changes
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: tab.on ? 3 : 1; color: tab.on ? S.accent : S.line }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: tb.picked(tab.modelData.k) }
                UiKey { id: tkey; roving: true; stop: tab.on; onGo: (by) => tb.goTo(tab.index + by); onEdge: (by) => tb.goTo(by < 0 ? 0 : tb.tabs.length - 1); name: tab.modelData.n; role: Accessible.PageTab; radius: 0; onPress: tb.picked(tab.modelData.k) }
                UiTip { text: tab.modelData.tip || ""; hovered: tm.containsMouse }
            }
        }
    }
}
