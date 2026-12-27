// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// plugin trial: one shared segmented control (it was written twice, as StudioMain's Segment and Test Drive's Seg).
// A few options side by side, one lit: [ Day | Night ]. options = [{ k, n }]. warnKey lights one option amber.
Row {
    id: seg
    property var options: []
    property string current: ""
    property string warnKey: ""
    property string tip: ""
    signal picked(string k)
    spacing: 2
    opacity: enabled ? 1 : 0.4
    function goTo(j) {
        if (options.length === 0) return
        j = (j + options.length) % options.length
        picked(options[j].k)
        Qt.callLater(function () { var it = rep.itemAt(j); if (it) it.keyItem.forceActiveFocus() })
    }
    readonly property bool any: options.some(function (o) { return o.k === current })
    Repeater {
        id: rep
        model: seg.options
        Rectangle {
            id: sb
            required property var modelData
            required property int index
            property alias keyItem: skey
            readonly property bool on: seg.current === modelData.k
            readonly property bool warnOn: seg.warnKey === modelData.k
            height: S.ctrlH; width: Math.max(S.ctrlH, sbt.implicitWidth + S.sp4 + S.sp1)
            radius: S.radius
            color: warnOn ? S.warn : (on ? S.accent : (sbm.pressed ? S.btnPress : (sbm.containsMouse ? S.btnHover : S.btn)))   // S3e: the button look
            Text { id: sbt; anchors.centerIn: parent; text: sb.modelData.n; color: sb.warnOn || sb.on ? S.bg : S.text; font.pixelSize: S.fs; font.bold: sb.on }
            MouseArea { id: sbm; anchors.fill: parent; hoverEnabled: true; enabled: seg.enabled; onClicked: seg.picked(sb.modelData.k) }
            UiKey { id: skey; roving: true; stop: sb.on || (!seg.any && sb.index === 0); onGo: (by) => seg.goTo(sb.index + by); onEdge: (by) => seg.goTo(by < 0 ? 0 : seg.options.length - 1); enabled: seg.enabled; name: sb.modelData.n; on: sb.on ? "yes" : "no"; role: Accessible.RadioButton; onPress: seg.picked(sb.modelData.k) }
            UiTip { text: seg.tip; hovered: sbm.containsMouse }
        }
    }
}
