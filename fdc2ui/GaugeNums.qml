// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// The numbers of a gauge's scale on their own, over a drawing that is made of a material: they keep their plain colour, so they can
// be read (Gauge.qml > numText keeps them for this instead of drawing them). Only made while there are any.
Canvas {
    id: gn
    property var g: null
    readonly property var list: g ? g.numList : []
    visible: list.length > 0
    enabled: false
    onListChanged: requestPaint()
    onVisibleChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var c = getContext("2d"); c.reset()
        list.forEach(function (n) { c.save(); g.numDraw(c, n.x, n.y, n.t, n.o); c.restore() })
    }
}
