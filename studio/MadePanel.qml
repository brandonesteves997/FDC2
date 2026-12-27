import QtQuick
import FDC2
import "UiStyle.js" as S
import "ItemModel.js" as M
import "HelpText.js" as H
import "qrc:/FDC2/Made.js" as Made
import "qrc:/FDC2/Materials.js" as Mat

// "Made of" for the pieces inside an item (Made.js): the same materials, rims and screws as the Card tab, one piece at a time.
// part: mat | rim | fix (Style tab), size (Move and size tab). The piece being worked on is insp.madePiece, shared by all four.
UiSection {
    id: mp
    property var insp
    property string part: "mat"
    // a drawing (a ring, a bar, numbers) takes a material only: it is left out where rims and screws are chosen
    readonly property var pieces: !insp ? [] : part === "mat" ? insp.madePieces : insp.madeSolid
    readonly property string piece: !insp ? "" : pieces.indexOf(insp.madeNow) >= 0 ? insp.madeNow : pieces[0] || ""
    readonly property bool ink: insp !== null && insp !== undefined && Made.isInk(insp.type, piece)
    readonly property var mo: insp && piece !== "" ? insp.moOf(insp.cl(), piece) : ({})
    readonly property string now: part === "rim" ? mo.rim || "" : part === "fix" ? mo.fix || "" : mo.mat_name ? "own:" + mo.mat_name : mo.mat || ""
    readonly property bool made: (mo.mat || "") !== "" || (mo.rim || "") !== ""
    readonly property bool hollow: Made.hollow.indexOf(piece) >= 0
    readonly property bool small: Made.screwed.indexOf(piece) < 0          // no room for screws
    readonly property var def: Mat.get(mo.mat || "")
    title: ({ mat: "Material of the parts", rim: "Rims on the parts", fix: "Screws on the parts", size: "Rims and screws of the parts" })[part]
    tip: H.tip("madeof")
    canBeOn: part !== "size"
    // what every piece is made of, in short
    note: { if (!insp || !insp.item) return ""
            var a = pieces.filter(function (k) { var o = insp.moOf(insp.cl(), k); return part === "mat" ? (o.mat || "") !== "" : part === "rim" ? (o.rim || "") !== "" : (o.fix || "") !== "" })
            return a.length === 0 ? "None" : a.map(function (k) { return Made.name(k) }).join(", ") }
    function cfgFor(patch) { patch = M.copy(patch); if (hollow && patch.mat) patch.rim = ""; else if (hollow && patch.rim) patch.mat = ""; return insp.cfgWith({ cluster: insp.moWith(insp.bcl(), piece, patch) }) }
    UiSegment { visible: mp.pieces.length > 1 && mp.pieces.length < 4; width: mp.width - 36; options: mp.pieces.map(function (k) { return { k: k, n: Made.name(k) } })
                current: mp.piece; onPicked: (k) => mp.insp.madePiece = k }
    UiDropdown { visible: mp.pieces.length > 3; label: "Which part"; tip: H.tip("madeof"); options: mp.pieces.map(function (k) { return { k: k, n: Made.name(k) } }); current: mp.piece; onPicked: (k) => mp.insp.madePiece = k }
    // ---- material
    UiTiles { visible: mp.part === "mat"; tip: H.tip("madeof"); columns: 3; lift: true
              options: !(mp.part === "mat" && mp.shown && mp.open && mp.piece !== "") ? [] : mp.insp.matTiles(mp.cfgFor, "")
              current: mp.now; onPicked: (k) => { var p = mp.insp.matPick(k); if (p) mp.insp.setMo(mp.piece, p) } }
    OwnParts { visible: mp.part === "mat"; kind: "materials"; what: "material" }
    component MoSlider: UiSlider {
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real d: 0
        property int dec: 2
        from: lo * 100; to: hi * 100; stepBy: Math.max(1, 100 / Math.pow(10, dec)); std: d * 100; tip: H.tip("madeof")
        readonly property real cur: Mat.num(mp.mo, key, d)
        function at(x) { var p = Math.pow(10, dec); return Math.round((lo + x * (hi - lo)) * p) / p }
        value: (cur - lo) / (hi - lo); valueText: Math.round(cur * 100) + " %"
        function one(v) { var o = {}; o[key] = v; return o }
        onMoved: (x) => mp.insp.tryProps = { cluster: mp.insp.moWith(mp.insp.cl(), mp.piece, one(at(x))) }
        onReleased: (x) => { mp.insp.tryProps = null; var v = at(x); mp.insp.setMo(mp.piece, one(Math.abs(v - d) < 0.0001 ? "" : v)) }
    }
    MoSlider { visible: mp.part === "mat" && mp.def !== null && Mat.sized.indexOf(mp.mo.mat) >= 0; label: "Pattern size"; key: "mat_g"; lo: 0.4; hi: 4; d: 1 }
    MoSlider { visible: mp.part === "mat" && mp.def !== null && (Mat.deep.indexOf(mp.mo.mat) >= 0 || (mp.mo.mat === "own" && Theme.pictures[(mp.mo.mat_pic || "") + "__n"] !== undefined)); label: "Pattern depth"; key: "mat_b"; lo: 0; hi: 2; d: 1 }
    MoSlider { visible: mp.part === "mat" && mp.def !== null && mp.ink; label: "Keeps its own colours"; key: "ink"; lo: 0; hi: 1; d: 0.5 }
    MoSlider { visible: mp.part === "mat" && mp.def !== null; label: "Shine"; key: "mat_s"; lo: 0; hi: 2; d: 1 }
    MoSlider { visible: mp.part === "mat" && mp.def !== null; label: "Rounded edge"; key: "mat_edge"; lo: 0; hi: 0.2; d: 0.02; dec: 3 }
    MoSlider { visible: mp.part === "mat" && mp.made && !mp.hollow && !mp.ink; label: "Shadow behind"; key: "drop"; lo: 0; hi: 1.2; d: ["needle", "ball", "hands"].indexOf(mp.piece) >= 0 ? 0.7 : 0 }
    UiSwitch { visible: mp.part === "mat" && mp.def !== null && !mp.hollow && !mp.ink; label: "Pressed in"; hint: "A hollow instead of a raised part"; tip: H.tip("madeof"); checked: mp.mo.mat_sunk === true
               onToggled: (on) => mp.insp.setMo(mp.piece, { mat_sunk: on ? true : "" }) }
    // ---- rim
    UiTiles { visible: mp.part === "rim"; tip: H.tip("madeof"); columns: 3; lift: true
              options: !(mp.part === "rim" && mp.shown && mp.open && mp.piece !== "") ? [] : Mat.rims.map(function (m) { return { k: m.k, n: m.n, cfg: mp.cfgFor({ rim: m.k }) } })
              current: mp.now; onPicked: (k) => mp.insp.setMo(mp.piece, k === "" ? { rim: "", rim_w: "", rim_m: "" } : { rim: k }) }
    MatFold { visible: mp.part === "rim" && (mp.mo.rim || "") !== ""; insp: mp.insp; ready: mp.shown && mp.open && mp.part === "rim"; now: mp.mo.rim_m || ({})
                  cfgOf: function (o) { return mp.cfgFor({ rim_m: Object.keys(o).length ? o : "" }) }
                  put: function (o, live) { var p = { rim_m: Object.keys(o).length ? o : "" }
                      if (live) mp.insp.tryProps = { cluster: mp.insp.moWith(mp.insp.cl(), mp.piece, p) }; else { mp.insp.tryProps = null; mp.insp.setMo(mp.piece, p) } } }
    // ---- screws
    Text { visible: mp.part === "fix" && (mp.small || !mp.made); width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: mp.small ? "This part is too small for screws." : "Give this part a material or a rim first: the screws go into it." }
    UiTiles { visible: mp.part === "fix" && mp.made && !mp.small; tip: H.tip("madeof"); columns: 3; lift: true
              options: !(mp.part === "fix" && mp.made && !mp.small && mp.shown && mp.open) ? [] : Mat.fixes.map(function (m) { return { k: m.k, n: m.n, cfg: mp.cfgFor({ fix: m.k, fix_s: 0.09 }) } })
              current: mp.now; onPicked: (k) => mp.insp.setMo(mp.piece, k === "" ? { fix: "", fix_n: "", fix_s: "", fix_in: "" } : { fix: k }) }
    UiDropdown { visible: mp.part === "fix" && mp.now !== "" && mp.made && !mp.small; tip: H.tip("madeof"); label: "Where the screws go"; options: Mat.plans.map(function (p) { return { k: p.k, n: p.n } }); current: mp.mo.fix_n || ""; onPicked: (k) => mp.insp.setMo(mp.piece, { fix_n: k }) }
    Text { visible: mp.part !== "size" && (mp.part === "fix" ? mp.made && mp.now !== "" : mp.now !== ""); width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall
           text: mp.part === "mat" ? "Its colour: Colours tab > Parts." : "Sizes: Move and size tab > Rims and screws of the parts. Colour: Colours tab > Parts." }
    // ---- sizes
    MoSlider { visible: mp.part === "size" && (mp.mo.rim || "") !== "" || mp.part === "size" && mp.hollow && mp.made; label: mp.hollow ? "Frame width" : "Rim width"; key: "rim_w"; lo: 0.01; hi: 0.4; d: 0.07; dec: 3 }
    MoSlider { visible: mp.part === "size" && (mp.mo.fix || "") !== ""; label: "Screw size"; key: "fix_s"; lo: 0.01; hi: 0.15; d: 0.025; dec: 3 }
    MoSlider { visible: mp.part === "size" && (mp.mo.fix || "") !== ""; label: "Screws in from the edge"; key: "fix_in"; lo: 0.01; hi: 0.4; d: 0.06; dec: 3 }
    Text { visible: mp.part === "size" && (mp.mo.rim || "") === "" && (mp.mo.fix || "") === "" && !(mp.hollow && mp.made); width: parent.width; wrapMode: Text.WordWrap; color: S.faint; font.pixelSize: S.fsSmall; text: "This part has no rim or screws." }
}
