import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/E85/ZcSlots.js" as Z

// The placement of one slot of the model widget: where it sits on the widget (across, up, towards you), how it is turned
// and how big it is, all from the widget's centre point (the ground under the middle of the car). It stays where it is put
// on screen while the camera orbits. A repeating item moves as a whole row; for a
// prop, turn and size act on each one about its own foot. Reset goes back to the item's own default (its model.json "place").
// insp is the Inspector; slotKey is scene (everything at once), model, ground, edging, fx1, fx2, or one side of a
// prop (prop1_left ...); itemKey
// is the slot the item is picked in.
Column {
    id: ps
    property var insp
    property string slotKey: ""
    property string itemKey: slotKey
    property string title: "Position and size"
    width: parent ? parent.width : 280
    spacing: S.sp2
    readonly property var it: insp ? (insp.zcList(itemKey) || []).find(function (m) { return m.id === insp.zcGet(itemKey) }) || null : null
    readonly property var cur: insp ? Z.place(insp.cl(), ({}), slotKey, it) : ({})
    readonly property var dflt: Z.place(({}), ({}), slotKey, it)
    readonly property bool moved: insp ? Z.placed(insp.cl(), ({}), slotKey) : false
    UiFold {
        label: ps.title
        value: ps.moved ? "Moved" : "Standard"
        tip: H.tip("zcplace")
        Repeater {
            model: Z.placeKeys
            Row {
                id: prow
                required property var modelData
                width: parent ? parent.width : 280
                spacing: S.sp1
                readonly property real now: ps.cur[modelData.k] !== undefined ? ps.cur[modelData.k] : modelData.std
                function r2(x) { return Math.round(x * 1000) / 1000 }
                function save(x) { x = r2(Math.max(modelData.min, Math.min(modelData.max, x)))
                                   ps.insp.zcSet1(ps.slotKey + "_" + modelData.k, Math.abs(x - ps.dflt[modelData.k]) < 1e-6 ? "" : x) }
                UiSlider {
                    width: parent.width - 2 * (S.ctrlH + S.sp1)
                    label: prow.modelData.n; tip: H.tip("zcplace")
                    value: (prow.now - prow.modelData.min) / (prow.modelData.max - prow.modelData.min)
                    valueText: (prow.modelData.step < 1 ? prow.now.toFixed(2) : Math.round(prow.now)) + " " + prow.modelData.u
                    function at(v) { return Math.round((prow.modelData.min + v * (prow.modelData.max - prow.modelData.min)) / prow.modelData.step) * prow.modelData.step }
                    onMoved: (v) => ps.insp.tryProps = { cluster: M.with1(ps.insp.cl(), "zc_" + ps.slotKey + "_" + prow.modelData.k, prow.r2(at(v))) }
                    onReleased: (v) => { ps.insp.tryProps = null; prow.save(at(v)) }
                }
                // S3u: exact small steps (0.05 m, 1 degree, 0.05 x), for when dragging is too coarse
                UiButton { anchors.bottom: parent.bottom; width: S.ctrlH; icon: "\u2212"; tip: "One step less"; onClicked: prow.save(prow.now - prow.modelData.step) }
                UiButton { anchors.bottom: parent.bottom; width: S.ctrlH; icon: "+"; tip: "One step more"; onClicked: prow.save(prow.now + prow.modelData.step) }
            }
        }
        UiButton {
            visible: ps.moved
            label: "Reset to default"; tip: H.tip("zcplace")
            onClicked: {
                var o = {}
                Z.placeKeys.forEach(function (p) { o[ps.slotKey + "_" + p.k] = "" })
                ps.insp.zcSet(o)
            }
        }
    }
}
