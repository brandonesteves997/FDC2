// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H

// Style tab > Near the red line: what happens as the reading comes up to its red line (Gauge.qml > rlLevel). All off by default.
UiSection {
    id: lp
    property var insp
    readonly property var cl: insp && insp.item ? insp.cl() : ({})
    canBeOn: true; title: "Near the red line"; tip: H.tip("nearred")
    readonly property var keys: ["rl_edge", "rl_tint", "rl_zone", "rl_pop", "rl_chime", "rl_trail"]
    readonly property int n: keys.filter(function (k) { return cl[k] === true }).length
    readonly property bool any: n > 0
    readonly property bool red: insp && insp.item ? Number(M.limVal(insp.item, "red", insp.limUnit)) > Number(M.limVal(insp.item, "min", insp.limUnit)) : false
    readonly property bool figs: insp && insp.item ? insp.item.style === "digital" && ["seven", "tiles", "roll"].indexOf(cl.digv || "") >= 0 : false
    readonly property string comp: insp && insp.item && insp.gauge ? M.gaugeComp(insp.item) : ""
    note: any ? n + " on" : "Off"
    component RlSlider: VisSlider { panel: lp.insp; width: parent.width; pre: "rl_"; tip: H.tip("nearred")
        readonly property var std_: ({ early: 0, build: 0.15, hold: 0, popsz: 0.25, wide: 0.12 })
        getv: function (c, k) { var v = c["rl_" + k]; return v === undefined || v === "" ? std_[k] : v }
        stdv: function (c, k) { return std_[k] } }
    function pc(v) { return Math.round(v * 100) + " %" }
    Text { width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: lp.red ? "These build up as the reading reaches its red line (Data tab > Danger starts at)." : "This gauge has no red line, so these build up to the end of its scale. Set one in the Data tab > Danger starts at." }
    UiSwitch { tip: H.tip("nearred"); label: "Screen edge glow"; hint: "Light comes in from the edges of the whole screen"; checked: lp.cl.rl_edge === true; onToggled: (v) => lp.insp.setCl("rl_edge", v ? true : "") }
    RlSlider { visible: lp.cl.rl_edge === true; key: "wide"; label: "How far it comes in"; lo: 0.04; hi: 0.4; st: 0.01; fmt: lp.pc }
    UiSwitch { visible: lp.cl.rl_edge === true; tip: H.tip("nearred"); label: "Slow pulse at the limit"; hint: "About twice a second"; checked: lp.cl.rl_pulse === true; onToggled: (v) => lp.insp.setCl("rl_pulse", v ? true : "") }
    UiSwitch { tip: H.tip("nearred"); label: "Background tint"; hint: "The whole screen takes on the colour"; checked: lp.cl.rl_tint === true; onToggled: (v) => lp.insp.setCl("rl_tint", v ? true : "") }
    UiSwitch { visible: lp.red && ["text", "textCaps", "textRule", "digital", "digSplit", "digBox", "digGhost", "spark", "minimal", "shiftStrip", "artDial", "artShape"].indexOf(lp.comp) < 0
               tip: H.tip("nearred"); label: "Red part lights up"; hint: "Dark until the reading gets near"; checked: lp.cl.rl_zone === true; onToggled: (v) => lp.insp.setCl("rl_zone", v ? true : "") }
    UiSwitch { visible: lp.insp && lp.insp.item && !lp.figs && lp.insp.item.style !== "shift" && lp.insp.txt().val !== false
               tip: H.tip("nearred"); label: "Number grows"; hint: "And turns to the danger colour"; checked: lp.cl.rl_pop === true; onToggled: (v) => lp.insp.setCl("rl_pop", v ? true : "") }
    RlSlider { visible: lp.cl.rl_pop === true && !lp.figs; key: "popsz"; label: "How much bigger"; lo: 0.05; hi: 0.8; st: 0.05; fmt: function (v) { return "+ " + Math.round(v * 100) + " %" } }
    UiSwitch { visible: (lp.cl.trail || "off") !== "off" && lp.comp === "dial"
               tip: H.tip("nearred"); label: "Needle trail only near it"; checked: lp.cl.rl_trail === true; onToggled: (v) => lp.insp.setCl("rl_trail", v ? true : "") }
    UiSwitch { tip: H.tip("limitchime"); label: "Chime at the limit"; hint: "One sound each time it is reached"; checked: lp.cl.rl_chime === true; onToggled: (v) => lp.insp.setCl("rl_chime", v ? true : "") }
    UiChoice { visible: lp.cl.rl_chime === true; tip: H.tip("limitchime"); label: "Sound"; options: [{ k: "", n: "High" }, { k: "limit2", n: "Double" }, { k: "limitlow", n: "Low" }]
               current: lp.cl.rl_tone || ""; onPicked: (k) => { lp.insp.setCl("rl_tone", k); Audio.chime(k || "limit") } }
    UiButton { visible: lp.cl.rl_chime === true; label: "Hear it"; tip: H.tip("limitchime"); onClicked: Audio.chime(lp.cl.rl_tone || "limit") }
    Text { visible: lp.any; text: "When"; color: S.dim; font.pixelSize: S.fsSmall; font.bold: true; topPadding: S.sp1 }
    RlSlider { visible: lp.any; key: "early"; label: "Full before the red line by"; lo: 0; hi: 0.3; st: 0.01; fmt: function (v) { return v < 0.005 ? "Right on it" : Math.round(v * 100) + " % of the scale" } }
    RlSlider { visible: lp.any; key: "build"; label: "Builds up over"; lo: 0.01; hi: 0.5; st: 0.01; fmt: function (v) { return v < 0.015 ? "At once" : Math.round(v * 100) + " % of the scale" } }
    RlSlider { visible: lp.any; key: "hold"; label: "Stays on afterwards"; lo: 0; hi: 5; st: 0.5; fmt: function (v) { return v < 0.25 ? "No" : v.toFixed(1) + " s" } }
    Text { visible: lp.any; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "The preview runs up to the red line and back while this is open. Test Drive shows it on the whole screen." + (lp.cl.rl_edge === true || lp.cl.rl_tint === true ? " The glow colour is in the Colours tab > Warnings." : "") }
}
