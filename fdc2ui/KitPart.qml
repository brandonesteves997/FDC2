// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// One part of a KitWidget (kw), in its place.
Item {
    property var kw: null
    property string part: ""
    readonly property var r: kw ? kw.rectOf(part) : [0, 0, 1, 1]
    property bool on: kw !== null && kw.has(part)
    visible: on
    x: r[0] * (kw ? kw.width : 0); y: r[1] * (kw ? kw.height : 0); width: r[2] * (kw ? kw.width : 0); height: r[3] * (kw ? kw.height : 0)
}
