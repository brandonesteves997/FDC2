import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/E85/ZcSlots.js" as Z

// The settings of one item in the model widget's scene: key is model, ground, edging, prop1, prop2, fx1 or fx2, or a
// stacked copy of one of them (ground-2 ... ground-5). The last switch adds the next copy, up to 5 in all.
// insp is the Inspector.
Column {
    id: sc
    property var insp
    property string key: ""
    readonly property string baseKey: Z.baseOf(key)
    readonly property int depth: Z.depthOf(key)
    readonly property var slot: Z.slot(key)
    readonly property bool isModel: baseKey === "model"
    readonly property bool isProp: slot !== null && slot.sides === true
    // the first copy of a slot has its own on / off switch; the model is always on; a stacked copy is on while it exists
    readonly property bool isOn: isModel ? insp.zcGet("model_on") === true : (depth > 1 || insp.zcGet(key + "_on") === true)
    readonly property var picked: (insp.zcList(key) || []).find(function (m) { return m.id === sc.insp.zcGet(sc.key) }) || null
    // an effect that scrolls repeats along the road; one that sweeps or stands still is a single copy
    readonly property bool repeating: slot.kind !== "fx" || (picked !== null && picked.motion !== undefined && picked.motion.type === "scroll")
    readonly property bool repeatOn: !isProp || (insp.zcGet(key + "_repeat") !== "" ? insp.zcGet(key + "_repeat") === true : !(picked && picked.repeat === false))
    readonly property var ordinals: ["first", "second", "third", "fourth", "fifth"]
    width: parent ? parent.width : 280
    spacing: S.sp2

    Text {                                       // a stacked copy says which one it is
        visible: sc.depth > 1
        topPadding: S.sp2
        text: sc.slot.n + ": " + sc.ordinals[sc.depth - 1] + " one"
        color: S.accent; font.pixelSize: S.fsHead; font.bold: true
    }
    UiSwitch { visible: sc.depth === 1; label: Z.slotName(sc.slot)
               hint: sc.isModel ? (checked ? "On" : "Off: only the props and effects show") : (checked ? "On: pick it below" : "Off"); tip: H.tip("zc" + sc.slot.kind)
               checked: sc.isOn; onToggled: (on) => sc.insp.zcSet1(sc.key + "_on", on) }
    UiDropdown { visible: sc.isOn; tip: H.tip("zc" + sc.slot.kind); label: sc.slot.n; width: sc.width
                 options: sc.isOn ? sc.insp.zcOptions(sc.key) : []
                 current: sc.insp.zcGet(sc.key); onPicked: (k) => sc.insp.zcPick(sc.key, k) }
    UiChoice { visible: sc.isOn; tip: H.tip("zclook"); label: "Look"; options: Z.looks
               current: sc.insp.zcGet(sc.key + "_look"); onPicked: (k) => sc.insp.zcSet1(sc.key + "_look", k) }
    UiChoice { visible: sc.isOn && sc.slot.side === true; tip: H.tip("zcside"); label: "Side"; options: Z.sideList
               current: sc.insp.zcGet(sc.key + "_side"); onPicked: (k) => sc.insp.zcSet1(sc.key + "_side", k === "both" ? "" : k) }
    UiSwitch { visible: sc.isOn && sc.isProp; label: "Repeat along the road"; tip: H.tip("zcrepeat")
               hint: checked ? "Copies that move with your speed" : "One, standing still"
               checked: sc.repeatOn; onToggled: (on) => sc.insp.zcSet1(sc.key + "_repeat", on) }
    UiSlider {
        visible: sc.isOn && sc.slot.spacing === true && sc.repeating && sc.repeatOn
        label: sc.slot.kind === "fx" ? "Repeat every" : "Gap between copies"; tip: H.tip("zcspacing")
        readonly property var it: sc.picked
        readonly property real cur: sc.insp.zcGet(sc.key + "_spacing") !== "" ? Number(sc.insp.zcGet(sc.key + "_spacing"))
                                    : (it && it.spacing !== undefined ? Number(it.spacing) : (it && it.length !== undefined && sc.slot.kind === "fx" ? Number(it.length) : 10))
        value: (cur - 1) / 29; valueText: cur.toFixed(1) + " m"
        function at(v) { return Math.round((1 + v * 29) * 2) / 2 }
        onMoved: (v) => sc.insp.tryProps = { cluster: M.with1(sc.insp.cl(), "zc_" + sc.key + "_spacing", at(v)) }
        onReleased: (v) => { sc.insp.tryProps = null; sc.insp.zcSet1(sc.key + "_spacing", at(v)) }
    }
    UiSwitch { visible: sc.isOn && sc.isProp; label: "Left side of the road"; tip: H.tip("zcside")
               checked: sc.insp.zcGet(sc.key + "_left") === true; onToggled: (on) => sc.insp.zcSet1(sc.key + "_left", on) }
    PlaceSliders { visible: sc.isOn && sc.isProp && sc.insp.zcGet(sc.key + "_left") === true; insp: sc.insp
                   slotKey: sc.key + "_left"; itemKey: sc.key; title: "Left side: position and size" }
    UiSwitch { visible: sc.isOn && sc.isProp; label: "Right side of the road"; tip: H.tip("zcside")
               checked: sc.insp.zcGet(sc.key + "_right") === true; onToggled: (on) => sc.insp.zcSet1(sc.key + "_right", on) }
    PlaceSliders { visible: sc.isOn && sc.isProp && sc.insp.zcGet(sc.key + "_right") === true; insp: sc.insp
                   slotKey: sc.key + "_right"; itemKey: sc.key; title: "Right side: position and size" }
    PlaceSliders { visible: sc.isOn && !sc.isProp; insp: sc.insp; slotKey: sc.key }
    Text {                                       // the model's own colours are picked in the Colours tab
        visible: sc.isModel && sc.picked !== null; width: sc.width; wrapMode: Text.WordWrap
        text: "Its colours are in the Colours tab."; color: S.faint; font.pixelSize: S.fsSmall
    }
    UiSwitch {                                   // adds the next copy; it shows up as its own set of settings just below
        visible: sc.isOn && sc.depth < Z.maxStack
        label: "Add a " + sc.ordinals[sc.depth] + " one"; tip: H.tip("zcstack")
        hint: checked ? "On: its settings are below" : "Off"
        checked: sc.insp.zcGet(sc.key + "_more") === true
        onToggled: (on) => sc.insp.zcSet1(sc.key + "_more", on ? true : "")
    }
}
