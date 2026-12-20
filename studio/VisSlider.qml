import QtQuick
import "UiStyle.js" as S
import "ItemModel.js" as M
import "qrc:/E85/VisDefaults.js" as VD

// S3v: one of the music visualiser's number settings (cfg.cluster vz_<key>) as a slider with - and + buttons.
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
    spacing: S.sp1
    readonly property real now: Number(VD.get(panel.cl(), key))
    function save(x) {
        x = Math.round(Math.max(lo, Math.min(hi, x)) / st) * st
        x = Math.round(x * 1000) / 1000
        var c = M.copy(panel.cl())
        if (Math.abs(x - Number(VD.standard(c, key))) < st / 2) delete c["vz_" + key]
        else c["vz_" + key] = x
        panel.put({ cluster: c })
    }
    function at(x) { return Math.round((lo + x * (hi - lo)) / st) * st }
    UiSlider {
        width: parent.width - 2 * (S.ctrlH + S.sp1)
        label: vs.label; tip: vs.tip
        value: (vs.now - vs.lo) / (vs.hi - vs.lo)
        valueText: vs.fmt(vs.now)
        onMoved: (x) => vs.panel.tryProps = { cluster: M.with1(vs.panel.cl(), "vz_" + vs.key, vs.at(x)) }
        onReleased: (x) => { vs.panel.tryProps = null; vs.save(vs.at(x)) }
    }
    UiButton { anchors.bottom: parent.bottom; width: S.ctrlH; icon: "\u2212"; tip: "One step less"; onClicked: vs.save(vs.now - vs.st) }
    UiButton { anchors.bottom: parent.bottom; width: S.ctrlH; icon: "+"; tip: "One step more"; onClicked: vs.save(vs.now + vs.st) }
}
