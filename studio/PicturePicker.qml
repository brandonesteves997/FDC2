// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// S3g: pick a picture (from the pictures folder, or anywhere on the computer) and place it: size, across,
// down, turn and see-through. Used for a card's picture (Card tab) and the screen's background picture
// (theme Colours). place = { s, x, y, r, a }; sliders send placing(place) while dragging (preview only)
// and placed(place) on letting go.
Column {
    id: pp
    property string label: "Picture"
    property string name: ""                   // the picture in use ("" = none)
    property var place: ({})
    signal chosen(string file)                 // a picture file to use
    signal cleared()
    signal placing(var place)
    signal placed(var place)
    // S3v: the picture list can be left out (chooser: false) and the sliders limited to some of them (keys), so the
    // Move tab shows its size and place while the Card tab keeps the picture and its strength
    property bool chooser: true
    property var keys: ["s", "x", "y", "r", "a"]
    spacing: S.sp1

    function v(k, d) { var n = Number(place ? place[k] : undefined); return place && place[k] !== undefined && place[k] !== "" && isFinite(n) ? n : d }
    function withV(k, val) { var p = JSON.parse(JSON.stringify(place || {})); if (val === "" || val === null) delete p[k]; else p[k] = val; return p }

    UiDropdown {
        visible: pp.chooser
        width: pp.width; label: pp.label; tip: H.tip("picplace")
        options: [{ k: "", n: pp.name !== "" ? "In use: " + pp.name : "None" }, { k: "@add", n: "Add from your computer…" }]
                 .concat(pp.name !== "" ? [{ k: "@clear", n: "Remove it" }] : [],
                         (Studio.assets.pictures || []).map(function (p) { return { k: p.file, n: p.name } }))
        current: ""
        onPicked: (k) => {
            if (k === "@add") k = Studio.addFromComputer("pictures")
            if (k === "") return
            if (k === "@clear") { pp.cleared(); return }
            pp.chosen(k)
        }
    }
    Repeater {
        model: pp.name !== "" ? [{ k: "s", n: "Size", lo: 0.2, hi: 3, d: 1, f: function (v) { return Math.round(v * 100) + " %" } },
                                 { k: "x", n: "Left / right", lo: -0.5, hi: 0.5, d: 0, f: function (v) { return Math.round(v * 100) + " %" } },
                                 { k: "y", n: "Up / down", lo: -0.5, hi: 0.5, d: 0, f: function (v) { return Math.round(v * 100) + " %" } },
                                 { k: "r", n: "Rotation", lo: -180, hi: 180, d: 0, f: function (v) { return Math.round(v) + "°" } },
                                 { k: "a", n: "Strength", lo: 0.05, hi: 1, d: 1, f: function (v) { return Math.round(v * 100) + " %" } }]
                                 .filter(function (o) { return pp.keys.indexOf(o.k) >= 0 }) : []
        UiSlider {
            required property var modelData
            width: pp.width; label: modelData.n; tip: H.tip("picplace")
            readonly property real cur: pp.v(modelData.k, modelData.d)
            value: (cur - modelData.lo) / (modelData.hi - modelData.lo); valueText: modelData.f(cur)
            function at(x) { var r = modelData.lo + x * (modelData.hi - modelData.lo); return modelData.k === "r" ? Math.round(r) : Math.round(r * 100) / 100 }
            onMoved: (x) => pp.placing(pp.withV(modelData.k, at(x)))
            onReleased: (x) => { var a = at(x); pp.placed(pp.withV(modelData.k, Math.abs(a - modelData.d) < 0.011 ? "" : a)) }
        }
    }
    UiButton {
        visible: pp.name !== "" && Object.keys(pp.place || {}).filter(function (k) { return pp.keys.indexOf(k) >= 0 }).length > 0
        label: "Put it back as it was"; tip: H.tip("picplace")
        onClicked: { var p = JSON.parse(JSON.stringify(pp.place || {})); pp.keys.forEach(function (k) { delete p[k] }); pp.placed(p) }    // only its own sliders
    }
}
