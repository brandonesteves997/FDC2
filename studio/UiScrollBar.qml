// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// S3e: how every Studio panel scrolls. Panels no longer drag-scroll with the mouse (dragging a slider knob or a
// shape point up and down used to move the whole panel too). They scroll with the mouse wheel or touchpad, or by
// dragging this bar, which only shows while the pointer is near the panel's edge (or while it is being dragged).
// Put one inside any Flickable / ListView / GridView:  UiScrollBar { target: myList }   (and give that view
// interactive: false). It sits on the view itself, not on its content, so it stays in place while the content moves.
Item {
    id: sb
    property Flickable target: null
    property bool horizontal: false
    // the height of what is on the page. Given this, the page does not jump when something near its end is folded away or taken
    // out: the room it left stays until the page is scrolled up
    property real natural: -1
    function fit() { if (natural < 0 || !target) return
                     var end = target.contentY + target.height
                     target.contentHeight = natural < end && natural > target.contentY + 40 ? end : natural }
    function settle() { if (natural >= 0 && target) target.contentHeight = natural }      // something else is shown: no room kept
    onNaturalChanged: fit()
    Component.onCompleted: fit()
    Connections { target: sb.natural >= 0 ? sb.target : null; function onContentYChanged() { sb.fit() } function onHeightChanged() { sb.fit() } }
    parent: target
    anchors.fill: parent
    z: 1000

    readonly property real viewLen: target ? (horizontal ? target.width : target.height) : 0
    readonly property real contentLen: target ? (horizontal ? target.contentWidth : target.contentHeight) : 0
    readonly property real pos: target ? (horizontal ? target.contentX - target.originX : target.contentY - target.originY) : 0
    readonly property bool needed: contentLen > viewLen + 1
    readonly property real maxPos: Math.max(0, contentLen - viewLen)

    function scrollTo(p) {
        if (!target) return
        var v = Math.max(0, Math.min(maxPos, p))
        if (horizontal) target.contentX = v + target.originX
        else target.contentY = v + target.originY
    }

    // the wheel is caught behind the view's content, so a list inside the panel (an open drop-down) scrolls first
    Item {
        parent: sb.target
        anchors.fill: parent
        z: -1
        WheelHandler {
        target: null
        enabled: sb.needed                  // a list that fits leaves the wheel to the page it is in
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (ev) => {
            var d = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ev.angleDelta.y / 2
            if (sb.horizontal) {
                var dx = ev.pixelDelta.x !== 0 ? ev.pixelDelta.x : ev.angleDelta.x / 2
                if (Math.abs(dx) > Math.abs(d)) d = dx
            }
            sb.scrollTo(sb.pos - d)
        }
        }
    }

    // the strip along the edge: pointing at it shows the bar; press and drag it to scroll
    MouseArea {
        id: edge
        hoverEnabled: true
        width: sb.horizontal ? parent.width : 10
        height: sb.horizontal ? 10 : parent.height
        x: sb.horizontal ? 0 : parent.width - width
        y: sb.horizontal ? parent.height - height : 0
        enabled: sb.needed
        property real grabAt: 0
        property real pos0: 0
        onPressed: (m) => {
            var at = sb.horizontal ? m.x : m.y
            var t0 = sb.horizontal ? thumb.x : thumb.y, tl = sb.horizontal ? thumb.width : thumb.height
            if (at < t0 || at > t0 + tl)                       // a click beside the thumb jumps there
                sb.scrollTo((at - tl / 2) / Math.max(1, sb.viewLen - tl) * sb.maxPos)
            grabAt = at; pos0 = sb.pos
        }
        onPositionChanged: (m) => {
            if (!pressed) return
            var at = sb.horizontal ? m.x : m.y
            var tl = sb.horizontal ? thumb.width : thumb.height
            sb.scrollTo(pos0 + (at - grabAt) / Math.max(1, sb.viewLen - tl) * sb.maxPos)
        }
    }
    Rectangle {
        id: thumb
        visible: sb.needed && (edge.containsMouse || edge.pressed)
        readonly property real len: Math.max(28, sb.viewLen * sb.viewLen / Math.max(1, sb.contentLen))
        readonly property real at: sb.maxPos > 0 ? sb.pos / sb.maxPos * (sb.viewLen - len) : 0
        width: sb.horizontal ? len : 6
        height: sb.horizontal ? 6 : len
        x: sb.horizontal ? at : parent.width - width - 2
        y: sb.horizontal ? parent.height - height - 2 : at
        radius: 3
        color: edge.pressed ? S.accent : S.dim
        opacity: 0.8
    }
}
