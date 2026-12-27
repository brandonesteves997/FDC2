// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/FDC2/Materials.js" as Mat

// Any of the materials, your own pictures and texture zips included, for one thing: a rim (Card tab > Rim, Style tab > Material, rim
// and screws) or a gauge's face (Style tab > Face pattern). now: its material's settings; cfgOf(settings) one tile's item; put(settings, live)
// keeps them.
UiFold {
    id: rm
    property var insp
    property var now: ({})
    property var cfgOf: function (o) { return ({}) }
    property var put: function (o, live) {}
    property bool ready: false                  // the section it is in is open
    readonly property var def: Mat.get(now.mat || "")
    property string none: "Plain metal"         // what it is without one
    tip: H.tip("rimmaterial"); label: "Rim material"; value: now.mat_name || (def ? def.n : none)
    UiTiles { tip: rm.tip; columns: 3; lift: true
              options: !(rm.ready && rm.open) ? [] : rm.insp.matTiles(function (p) { return rm.cfgOf(M.withAll({}, p)) }, rm.none)
              current: rm.now.mat_name ? "own:" + rm.now.mat_name : rm.now.mat || ""; onPicked: (k) => { var p = rm.insp.matPick(k); if (p) rm.put(M.withAll({}, p), false) } }
    OwnParts { kind: "materials"; what: "material" }
    component RmSlider: UiSlider {
        property string key: ""
        property real hi: 2
        property real lo: 0
        from: lo * 100; to: hi * 100; stepBy: 1; std: 100; tip: rm.tip
        readonly property real cur: Mat.num(rm.now, key, 1)
        function at(x) { return Math.round((lo + x * (hi - lo)) * 100) / 100 }
        value: (cur - lo) / (hi - lo); valueText: Math.round(cur * 100) + " %"
        onMoved: (x) => rm.put(M.with1(rm.now, key, at(x)), true)
        onReleased: (x) => rm.put(M.with1(rm.now, key, at(x) === 1 ? "" : at(x)), false)
    }
    RmSlider { visible: rm.def !== null && Mat.sized.indexOf(rm.now.mat) >= 0; label: "Pattern size"; key: "mat_g"; lo: 0.2; hi: 4 }
    RmSlider { visible: rm.def !== null && (Mat.deep.indexOf(rm.now.mat) >= 0 || (rm.now.mat === "own" && Theme.pictures[(rm.now.mat_pic || "") + "__n"] !== undefined)); label: "Pattern depth"; key: "mat_b" }
    RmSlider { visible: rm.def !== null; label: "Shine"; key: "mat_s" }
}
