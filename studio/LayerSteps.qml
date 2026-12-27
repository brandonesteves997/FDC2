// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// S3k: a part's layer inside its gauge: where it is now, and Bring forward / Send back (one step each press,
// past the next part that is switched on). insp is the Inspector.
Column {
    id: ls
    property var insp
    property string part: ""
    property bool card: false                // a layer of the card, not of the gauge
    property string label: "Layer"
    width: parent ? parent.width : 280
    spacing: S.sp1
    readonly property string where: insp && insp.item ? (card ? insp.cardLayerNote(part) : insp.layerNote(part)) : ""
    readonly property string ink: insp && insp.item ? insp.inkFor(part, card) : ""       // its colour in the Colours tab
    Text { text: ls.label + (ls.where !== "" ? ", " + ls.where : ""); color: S.text; font.pixelSize: S.fs }
    Flow {
        width: parent.width; spacing: S.sp2
        UiButton { icon: "\u25B2"; label: "Bring forward"; tip: H.tip(ls.card ? "cardlayers" : "partlayer"); enabled: ls.where !== "On top"; onClicked: ls.card ? ls.insp.cardLayerMove(ls.part, 1) : ls.insp.layerMove(ls.part, 1) }
        UiButton { icon: "\u25BC"; label: "Send back"; tip: H.tip(ls.card ? "cardlayers" : "partlayer"); enabled: ls.where !== "At the back"; onClicked: ls.card ? ls.insp.cardLayerMove(ls.part, -1) : ls.insp.layerMove(ls.part, -1) }
        UiButton { visible: ls.ink !== ""; label: "Colour"; dot: ls.ink !== "" ? "" + ls.insp.roleColour(ls.ink) : ""; tip: H.tip("fxcolours"); onClicked: ls.insp.showRole(ls.ink) }
    }
}
