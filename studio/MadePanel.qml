// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/FDC2/Made.js" as Made
import "qrc:/FDC2/Materials.js" as Mat

// What the pieces inside an item are made of (Made.js): choose the part once, and its material, rim and screws are all under it.
// part: all (Style tab), size (Move and size tab: widths and sizes only). The piece being worked on is insp.madePiece, shared by both.
// A piece that is only an outline (a ring, a frame) has one material and one rim shape: with a shape the material is kept as the
// rim's (rim_m), without one as the ring's own (mat). That is only how it is saved; here it is one choice.
UiSection {
    id: mp
    property var insp
    property string part: "all"
    readonly property bool sizes: part === "size"
    function sized(k) { var o = insp.moOf(insp.cl(), k); return (o.rim || "") !== "" || (o.fix || "") !== "" || (Made.hollow.indexOf(k) >= 0 && (o.mat || "") !== "") }
    readonly property var pieces: !insp ? [] : sizes ? insp.madePieces.filter(sized) : insp.madePieces
    readonly property string piece: !insp ? "" : pieces.indexOf(insp.madeNow) >= 0 ? insp.madeNow : pieces[0] || ""
    readonly property bool ink: insp !== null && insp !== undefined && Made.isInk(insp.type, piece)      // a drawing takes a material only
    readonly property var mo: insp && piece !== "" ? insp.moOf(insp.cl(), piece) : ({})
    readonly property bool hollow: Made.hollow.indexOf(piece) >= 0
    readonly property string rim: hollow && (mo.mat || "") !== "" ? "" : mo.rim || ""
    readonly property bool asRim: hollow && rim !== ""                     // its material is kept as the rim's
    readonly property var matO: asRim ? mo.rim_m || ({}) : mo
    readonly property bool made: (mo.mat || "") !== "" || rim !== ""
    readonly property var def: Mat.get(matO.mat || "")
    // the rim of a dial is the ring round it: a part of its own, so the face has none (one it already has can still be changed)
    readonly property bool canRim: !ink && !(piece === "dface" && pieces.indexOf("bezel") >= 0 && rim === "")
    readonly property bool canFix: Made.screwed.indexOf(piece) >= 0
    readonly property bool live: shown && open && piece !== "" && !sizes
    title: sizes ? "Rims and screws of the parts" : "Material, rim and screws"
    tip: H.tip("madeof")
    canBeOn: !sizes
    note: { if (!insp || !insp.item) return ""
            var a = pieces.filter(function (k) { return insp.moOf(insp.cl(), k).mat || insp.moOf(insp.cl(), k).rim })
            return a.length === 0 ? "None" : a.map(function (k) { return Made.name(k) }).join(", ") }
    // what a piece is made of, in short, beside its name in the list
    function said(k) {
        var o = insp.moOf(insp.cl(), k), m = o.mat ? o : o.rim_m && Made.hollow.indexOf(k) >= 0 ? o.rim_m : ({}), d = Mat.get(m.mat || "")
        return m.mat_name || (d ? d.n : o.rim ? M.nameIn(Mat.rims, o.rim, "") : "")
    }
    readonly property var parts: pieces.map(function (k) { var w = mp.said(k); return { k: k, n: Made.name(k) + (w !== "" && !mp.sizes && k !== mp.piece ? " (" + w + ")" : "") } })
    // a material, or a rim shape, as this piece keeps it
    function matPatch(m) { return asRim ? { rim_m: m.mat ? M.withAll({}, m) : "" } : m }
    function rimPatch(k) {
        if (hollow && k !== "" && mo.mat) { var r = {}; for (var x in insp.noMat) if (mo[x] !== undefined && mo[x] !== "") r[x] = mo[x]; return { rim: k, rim_m: r } }
        if (asRim && k === "") { var f = M.copy(insp.noMat), g = mo.rim_m || ({}); for (var y in g) f[y] = g[y]; f.rim = ""; f.rim_m = ""; if (!g.mat) f.rim_w = ""; return f }
        return k === "" ? { rim: "", rim_w: "", rim_m: "" } : { rim: k }
    }
    function cfgFor(patch) {
        patch = M.copy(patch); if (hollow && patch.mat) patch.rim = ""; else if (hollow && patch.rim) for (var x in insp.noMat) patch[x] = ""
        return insp.cfgWith({ cluster: insp.moWith(insp.bcl(), piece, patch) })
    }
    UiSegment { visible: mp.pieces.length > 1 && mp.pieces.length < 4; width: mp.width - 36; options: mp.pieces.map(function (k) { return { k: k, n: Made.name(k) } })
                tip: H.tip("madeof"); current: mp.piece; onPicked: (k) => mp.insp.madePiece = k }
    UiDropdown { visible: mp.pieces.length > 3; label: "Which part"; tip: H.tip("madeof"); options: mp.parts; current: mp.piece; onPicked: (k) => mp.insp.madePiece = k }
    component MoSlider: UiSlider {
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real d: 0
        property int dec: 2
        property bool ofMat: false              // a setting of the material itself
        from: lo * 100; to: hi * 100; stepBy: Math.max(1, 100 / Math.pow(10, dec)); std: d * 100; tip: H.tip("madeof")
        readonly property real cur: Mat.num(ofMat ? mp.matO : mp.mo, key, d)
        function at(x) { var p = Math.pow(10, dec); return Math.round((lo + x * (hi - lo)) * p) / p }
        value: (cur - lo) / (hi - lo); valueText: Math.round(cur * 100) + " %"
        function one(v) { if (ofMat && mp.asRim) return { rim_m: M.with1(mp.mo.rim_m || ({}), key, v) }; var o = {}; o[key] = v; return o }
        onMoved: (x) => mp.insp.tryProps = { cluster: mp.insp.moWith(mp.insp.cl(), mp.piece, one(at(x))) }
        onReleased: (x) => { mp.insp.tryProps = null; var v = at(x); mp.insp.setMo(mp.piece, one(Math.abs(v - d) < 0.0001 ? "" : v)) }
    }
    // ---- material
    UiFold {
        id: fMat
        visible: !mp.sizes; open: true; label: "Material"; tip: H.tip("madeof"); value: mp.matO.mat_name || (mp.def ? mp.def.n : mp.asRim ? "Plain metal" : "None")
        UiTiles { tip: H.tip("madeof"); columns: 3; lift: true
                  options: !(mp.live && fMat.open) ? [] : mp.insp.matTiles(function (p) { return mp.cfgFor(mp.matPatch(p)) }, mp.asRim ? "Plain metal" : "")
                  current: mp.matO.mat_name ? "own:" + mp.matO.mat_name : mp.matO.mat || ""; onPicked: (k) => { var p = mp.insp.matPick(k); if (p) mp.insp.setMo(mp.piece, mp.matPatch(p)) } }
        OwnParts { kind: "materials"; what: "material" }
        MoSlider { ofMat: true; visible: mp.def !== null && Mat.sized.indexOf(mp.matO.mat) >= 0; label: "Pattern size"; key: "mat_g"; lo: mp.asRim ? 0.2 : 0.4; hi: 4; d: 1 }
        MoSlider { ofMat: true; visible: mp.def !== null && (Mat.deep.indexOf(mp.matO.mat) >= 0 || (mp.matO.mat === "own" && Theme.pictures[(mp.matO.mat_pic || "") + "__n"] !== undefined)); label: "Pattern depth"; key: "mat_b"; lo: 0; hi: 2; d: 1 }
        MoSlider { visible: mp.def !== null && mp.ink; label: "Keeps its own colours"; key: "ink"; lo: 0; hi: 1; d: 0.5 }
        MoSlider { ofMat: true; visible: mp.def !== null; label: "Shine"; key: "mat_s"; lo: 0; hi: 2; d: 1 }
        MoSlider { visible: mp.def !== null && !mp.asRim; label: "Rounded edge"; key: "mat_edge"; lo: 0; hi: 0.2; d: 0.02; dec: 3 }
        UiSwitch { visible: mp.def !== null && !mp.hollow && !mp.ink; label: "Pressed in"; hint: "A hollow instead of a raised part"; tip: H.tip("madeof"); checked: mp.mo.mat_sunk === true
                   onToggled: (on) => mp.insp.setMo(mp.piece, { mat_sunk: on ? true : "" }) }
        MoSlider { visible: mp.made && !mp.hollow && !mp.ink; label: "Shadow behind"; key: "drop"; lo: 0; hi: 1.2; d: ["needle", "ball", "hands"].indexOf(mp.piece) >= 0 ? 0.7 : 0 }
    }
    Text { visible: !mp.sizes && mp.insp !== null && mp.insp !== undefined && mp.insp.numsOnMat && ["scale", "strip"].indexOf(mp.piece) >= 0; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "The scale's numbers stay plain so they can be read: Style tab > Lettering." }
    // ---- rim
    UiFold {
        id: fRim
        visible: !mp.sizes && mp.canRim; label: mp.hollow ? "Rim shape" : "Rim"; tip: H.tip("madeof")
        value: mp.rim !== "" ? M.nameIn(Mat.rims, mp.rim, "") : mp.hollow && mp.made ? "Plain band" : "None"
        UiTiles { tip: H.tip("madeof"); columns: 3; lift: true
                  options: !(mp.live && fRim.open && mp.canRim) ? [] : Mat.rims.map(function (m) { return { k: m.k, n: m.k === "" && mp.hollow && (mp.matO.mat || "") !== "" ? "Plain band" : m.n, cfg: mp.cfgFor(mp.rimPatch(m.k)) } })
                  current: mp.rim; onPicked: (k) => { if (k !== mp.rim) mp.insp.setMo(mp.piece, mp.rimPatch(k)) } }
        // a solid part and its rim can be made of different things; a ring has the one material above
        MatFold { visible: !mp.hollow && mp.rim !== ""; insp: mp.insp; ready: mp.live && fRim.open && !mp.hollow; now: mp.mo.rim_m || ({})
                  cfgOf: function (o) { return mp.cfgFor({ rim_m: Object.keys(o).length ? o : "" }) }
                  put: function (o, live) { var p = { rim_m: Object.keys(o).length ? o : "" }
                      if (live) mp.insp.tryProps = { cluster: mp.insp.moWith(mp.insp.cl(), mp.piece, p) }; else { mp.insp.tryProps = null; mp.insp.setMo(mp.piece, p) } } }
    }
    // ---- screws
    UiFold {
        id: fFix
        visible: !mp.sizes && mp.canFix; label: "Screws"; tip: H.tip("madeof"); value: mp.made && mp.mo.fix ? M.nameIn(Mat.fixes, mp.mo.fix, "") : "None"
        Text { visible: !mp.made; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: mp.canRim ? "Give this part a material or a rim first: the screws go into it." : "Give this part a material first: the screws go into it." }
        UiTiles { visible: mp.made; tip: H.tip("madeof"); columns: 3; lift: true
                  options: !(mp.live && fFix.open && mp.canFix && mp.made) ? [] : Mat.fixes.map(function (m) { return { k: m.k, n: m.n, cfg: mp.cfgFor({ fix: m.k, fix_s: 0.09 }) } })
                  current: mp.mo.fix || ""; onPicked: (k) => mp.insp.setMo(mp.piece, k === "" ? { fix: "", fix_n: "", fix_s: "", fix_in: "" } : { fix: k }) }
        UiDropdown { visible: mp.made && (mp.mo.fix || "") !== ""; tip: H.tip("madeof"); label: "Where the screws go"; options: Mat.plans.map(function (p) { return { k: p.k, n: p.n } }); current: mp.mo.fix_n || ""; onPicked: (k) => mp.insp.setMo(mp.piece, { fix_n: k }) }
    }
    Text { visible: !mp.sizes && mp.made; width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: "Colours: Colours tab > Parts." + (mp.sized(mp.piece) ? " Widths and sizes: Move and size tab > Rims and screws of the parts." : "") }
    // ---- sizes
    MoSlider { visible: mp.sizes && (mp.rim !== "" || mp.hollow && mp.made); label: mp.hollow ? "Frame width" : "Rim width"; key: "rim_w"; lo: 0.01; hi: 0.4; d: 0.07; dec: 3 }
    MoSlider { visible: mp.sizes && (mp.mo.fix || "") !== ""; label: "Screw size"; key: "fix_s"; lo: 0.01; hi: 0.15; d: 0.025; dec: 3 }
    MoSlider { visible: mp.sizes && (mp.mo.fix || "") !== ""; label: "Screws in from the edge"; key: "fix_in"; lo: 0.01; hi: 0.4; d: 0.06; dec: 3 }
}
