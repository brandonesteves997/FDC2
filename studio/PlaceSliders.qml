import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/E85/ZcSlots.js" as Z

// The placement of one slot of the model widget: where it sits on the widget (across, up, towards you), how it is turned
// and how big it is, all from the widget's centre point (the ground under the middle of the car). It stays where it is put
// on screen while the camera orbits. A repeating item moves as a whole row; for a
// prop, turn and size act on each one about its own foot. Reset goes back to the item's own default (its model.json "place").
// insp is the Inspector; slotKey is model, ground, edging, fx1, fx2, or one side of a prop (prop1_left ...); itemKey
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
            UiSlider {
                required property var modelData
                label: modelData.n; tip: H.tip("zcplace")
                readonly property real now: ps.cur[modelData.k] !== undefined ? ps.cur[modelData.k] : modelData.std
                value: (now - modelData.min) / (modelData.max - modelData.min)
                valueText: (modelData.step < 1 ? now.toFixed(2) : Math.round(now)) + " " + modelData.u
                function at(v) { return Math.round((modelData.min + v * (modelData.max - modelData.min)) / modelData.step) * modelData.step }
                function r2(x) { return Math.round(x * 1000) / 1000 }
                onMoved: (v) => ps.insp.tryProps = { cluster: M.with1(ps.insp.cl(), "zc_" + ps.slotKey + "_" + modelData.k, r2(at(v))) }
                onReleased: (v) => { ps.insp.tryProps = null
                                     var x = r2(at(v))
                                     ps.insp.zcSet1(ps.slotKey + "_" + modelData.k, Math.abs(x - ps.dflt[modelData.k]) < 1e-6 ? "" : x) }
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
