// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H
import "ItemModel.js" as M
import "qrc:/FDC2/ZcSlots.js" as Z

// The Colours tab of the model widget: one model's own colours, a colour for each material it is made of
// (ZcSlots.js "materials"). key is model or a stacked copy of it (model-2 ... model-5); insp is the Inspector.
UiFold {
    id: mcol
    property var insp
    property string key: "model"
    readonly property int depth: Z.depthOf(key)
    readonly property var picked: (insp.zcList(key) || []).find(function (m) { return m.id === mcol.insp.zcGet(mcol.key) }) || null
    readonly property var materials: picked ? Z.materials(picked) : []
    property string openMat: ""                  // the material whose colour picker is open
    function ownColour(m) { return mcol.insp.zcGet(mcol.key + "_col_" + m) }
    function shownColour(m) {                    // what is on screen: its own, else the model's, else the theme's
        var own = ownColour(m.k)
        if (own !== "" && own !== undefined) return own
        var fixed = picked && picked.colours ? picked.colours[m.k] : undefined
        return fixed !== undefined ? fixed : insp.roleColour(m.role)     // the widget's own colour, else the theme's
    }
    readonly property int ownCount: { var n = 0; for (var i = 0; i < materials.length; ++i) if (ownColour(materials[i].k) !== "") ++n; return n }

    visible: materials.length > 0
    open: depth === 1
    label: depth === 1 ? "Model" : ["", "", "Second", "Third", "Fourth", "Fifth"][depth] + " model"
    tip: H.tip("zcmodelcolours")
    value: (Z.name(insp.zcList(key), insp.zcGet(key)) || "Missing") + (ownCount > 0 ? ", " + ownCount + " changed" : "")

    Repeater {
        model: mcol.materials
        Column {
            id: mc
            required property var modelData
            width: parent.width; spacing: S.sp2
            Rectangle {
                width: parent.width; height: 30; radius: S.radius; color: mm.containsMouse ? S.hover : "transparent"
                Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 4
                            color: mcol.shownColour(mc.modelData); border.color: S.line }
                Text { x: 34; anchors.verticalCenter: parent.verticalCenter; text: mc.modelData.n; color: S.text; font.pixelSize: S.fs }
                Text { anchors.right: parent.right; anchors.rightMargin: S.sp2; anchors.verticalCenter: parent.verticalCenter
                       text: mcol.ownColour(mc.modelData.k) !== "" ? "" + mcol.ownColour(mc.modelData.k) : "default"
                       color: S.faint; font.pixelSize: S.fsSmall; font.family: "monospace" }
                MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true
                            onClicked: mcol.openMat = mcol.openMat === mc.modelData.k ? "" : mc.modelData.k }
                UiKey { name: mc.modelData.n; onPress: mm.clicked(null) }
            }
            ColourPicker {
                visible: mcol.openMat === mc.modelData.k
                alphaOn: false
                value: mcol.shownColour(mc.modelData)
                onChanging: (c) => mcol.insp.tryProps = { cluster: M.with1(mcol.insp.cl(), "zc_" + mcol.key + "_col_" + mc.modelData.k, "" + c) }
                onPicked: (c) => { mcol.insp.tryProps = null; mcol.insp.zcSet1(mcol.key + "_col_" + mc.modelData.k, "" + c) }
            }
            UiButton { visible: mcol.openMat === mc.modelData.k && mcol.ownColour(mc.modelData.k) !== ""; tip: H.tip("zcmodelcolours")
                       label: "Use the default colour"; onClicked: mcol.insp.zcSet1(mcol.key + "_col_" + mc.modelData.k, "") }
        }
    }
    UiButton { visible: mcol.ownCount > 0; tip: H.tip("zcmodelcolours"); label: "Reset all colours of this model"
               onClicked: { var o = {}; mcol.materials.forEach(function (m) { o[mcol.key + "_col_" + m.k] = "" }); mcol.insp.zcSet(o) } }
}
