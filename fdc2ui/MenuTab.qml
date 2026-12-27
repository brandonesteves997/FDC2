// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "MenuLook.js" as ML
import "Fonts.js" as Fonts

// The theme's own menu button (item type "menu"): its icon and word. Its card, shape, material and colours are the item's, like any
// other item's. The tap is taken by HeadUnitScreen.qml, over everything. cfg.menuPic: draws a small menu instead (the Studio's tiles).
WidgetBase {
    id: w
    readonly property var cl: cfg.cluster || ({})
    readonly property string word: "" + (cl.mb_word || "")
    readonly property string icon: cl.mb_icon || "menu"
    readonly property bool side: word !== "" && icon !== "none" && width > height * 1.7       // room beside it: the word goes there
    readonly property real size: ML.num(cl, "mb_size", 1, 0.5, 1.6)
    readonly property real px: Math.min(height * (side || icon === "none" ? 0.36 : 0.2), width * (side ? 0.6 : 0.9) / Math.max(1, word.length) * 1.5) * size
    readonly property string fam: Theme.fonts[cl.font || ""] || Fonts.family(cl.font || "") || Qt.application.font.family
    function mc(k, d) { return ownColours && cfg.cols && cfg.cols[k] !== undefined ? cfg.cols[k] : d }
    Grid {
        visible: w.cfg.menuPic !== true
        anchors.centerIn: parent
        columns: w.side ? 2 : 1; spacing: w.u * 0.06
        horizontalItemAlignment: Grid.AlignHCenter; verticalItemAlignment: Grid.AlignVCenter
        MenuIcon { visible: w.icon !== "none"; name: w.icon; color: w.textColor; pack: w.cl.mb_pack || "line"; lineW: 2
                   width: w.u * (w.word !== "" && !w.side ? 0.42 : 0.5) * w.size; height: width }
        Text { visible: w.word !== ""; text: w.word; color: w.textColor; font.family: w.fam; font.bold: true; font.pixelSize: Math.max(4, w.px) }
    }
    Item {
        anchors.fill: parent; anchors.margins: w.u * 0.06
        visible: w.cfg.menuPic === true
        Rectangle { anchors.fill: parent; color: w.mc("mnBg", Theme.panel); opacity: ML.num(w.cl, "mn_op", 1, 0.4, 1); border.color: w.mc("mnAccent", Theme.accent); border.width: 1 }
        Column {
            anchors.fill: parent; anchors.margins: parent.width * 0.05
            Repeater {
                model: 3
                Item {
                    required property int index
                    width: parent.width; height: parent.height / 3
                    ShapeCard { visible: w.cl.mn_rows === "cards"; anchors.fill: parent; anchors.margins: parent.height * 0.07; shape: ML.barShape(w.cl); strokeW: 1
                                fill: w.mc("mnBtn", Theme.button); stroke: w.mc("mnLine", Theme.outline) }
                    Rectangle { visible: !w.cl.mn_rows; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: w.mc("mnLine", Theme.outline) }
                    ShapeCard { id: bx; visible: w.cl.mn_rows !== "plain"; x: parent.height * 0.2; anchors.verticalCenter: parent.verticalCenter; width: parent.height * 0.56; height: width; shape: ML.boxShape(w.cl); strokeW: 1
                                fill: parent.index === 0 ? w.mc("mnAccent", Theme.accent) : w.mc("mnBtn", Theme.button); stroke: w.mc("mnLine", Theme.outline) }
                    MenuIcon { anchors.centerIn: bx; width: bx.width * 0.6; height: width; name: ["theme", "widgets", "settings"][parent.index]; pack: w.cl.mn_pack || "line"; lineW: 2
                               color: w.cl.mn_rows !== "plain" && parent.index === 0 ? Theme.onAccent : w.mc("mnText", Theme.text) }
                    Text { x: bx.x + bx.width + parent.height * 0.2; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 2; elide: Text.ElideRight
                           text: ["Themes", "Apps", "Settings"][parent.index]; color: w.mc("mnText", Theme.text); font.family: w.fam
                           font.pixelSize: Math.max(4, parent.height * 0.34 * ML.num(w.cl, "mn_text", 1, 0.8, 1.3)) }
                }
            }
        }
    }
}
