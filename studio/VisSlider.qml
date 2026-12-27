// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "qrc:/FDC2/VisDefaults.js" as VD

// S3v: one of the music visualiser's number settings (cfg.cluster vz_<key>; the Volume widget's with pre, getv and stdv) as a slider with - and + buttons.
// The canvas follows the slider while it is dragged; letting go saves it. At its standard value the key is removed,
// so the standard can change with the style.
Row {
    id: vs
    property var panel
    property string key: ""
    property string label: ""
    property real lo: 0
    property real hi: 1
    property real st: 0.01
    property var fmt: function (v) { return v.toFixed(2) }
    property string tip: ""
    property string pre: "vz_"
    property var getv: function (c, k) { return VD.get(c, k) }
    property var stdv: function (c, k) { return VD.standard(c, k) }
    spacing: S.sp1
    readonly property real now: Number(getv(panel.cl(), key))
    function save(x) {
        x = Math.round(Math.max(lo, Math.min(hi, x)) / st) * st
        x = Math.round(x * 1000) / 1000
        var c = M.copy(panel.cl())
        if (Math.abs(x - Number(stdv(c, key))) < st / 2) delete c[pre + key]
        else c[pre + key] = x
        panel.put({ cluster: c })
    }
    function at(x) { return Math.round((lo + x * (hi - lo)) / st) * st }
    UiSlider { readonly property real mul: M.shownMul(vs.fmt); from: vs.lo * mul; to: vs.hi * mul; stepBy: vs.st * mul; std: Number(vs.stdv(vs.panel.cl(), vs.key)) * mul;
        width: parent.width
        label: vs.label; tip: vs.tip
        value: (vs.now - vs.lo) / (vs.hi - vs.lo)
        valueText: vs.fmt(vs.now)
        onMoved: (x) => vs.panel.tryProps = { cluster: M.with1(vs.panel.cl(), vs.pre + vs.key, vs.at(x)) }
        onReleased: (x) => { vs.panel.tryProps = null; vs.save(vs.at(x)) }
    }
}
