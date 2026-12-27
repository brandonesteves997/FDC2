// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The layers of a card, bottom to top. fx.corder keeps the order once it has been changed (Card tab > Layers in this card); until
// then a card is drawn as it always was. The card itself stays at the back; "content" is what the item draws on its card.
var parts = ["card", "rim", "pic", "pat", "tex", "fin", "vig", "glass", "glow", "shim", "content"]
var names = { card: "Card", rim: "Rim and screws", pic: "Picture", pat: "Pattern", tex: "Screen effect", fin: "Sheen", vig: "Edge shading", glass: "Glass reflection", glow: "Glow",
              shim: "Moving light sweep", content: "What is on the card" }
// the setting each one is switched on by, and the settings it is drawn from (ShapeCard.layers)
var keys = { pic: "cardpic", pat: "cpat", tex: "ctex", fin: "cfin", vig: "cvig", glass: "cglass", glow: "cglow", shim: "cshim" }
var draws = { pat: ["pat", "pscale", "pamt"], tex: ["tex"], fin: ["fin"], vig: ["vig", "vigamt"], glass: ["glass"], glow: ["glow", "glowdir"], shim: ["shim"], pic: [] }
function custom(fx) { return !!fx && fx.corder !== undefined && fx.corder !== null && fx.corder.length > 0 }
function order(fx) {
    if (!custom(fx)) return parts.slice()
    var out = ["card"]
    for (var i = 0; i < fx.corder.length; ++i) { var p = "" + fx.corder[i]; if (parts.indexOf(p) > 0 && out.indexOf(p) < 0) out.push(p) }
    parts.forEach(function (p) {                              // one it does not list goes back to its usual place
        if (out.indexOf(p) >= 0) return
        var at = out.length
        for (var j = parts.indexOf(p) + 1; j < parts.length; ++j) { var k = out.indexOf(parts[j]); if (k >= 0) { at = k; break } }
        out.splice(at, 0, p)
    })
    return out
}
// the ones this card has now, bottom first. empty: the item is only a card, with nothing on it
function active(fx, empty) {
    fx = fx || {}
    return order(fx).filter(function (p) {
        if (p === "card") return true
        if (p === "content") return !empty
        if (p === "rim") return (fx.rim || "") !== "" || fx.frame === true || ((fx.mat || "") !== "" && ((fx.fix || "") !== "" || fx.seam === true))
        return !!fx[keys[p]]
    })
}
// what is drawn one at a time once the order was changed: under the content, or over it
function split(fx, over) {
    if (!custom(fx)) return []
    var a = active(fx, false), at = a.indexOf("content")
    return a.filter(function (p, i) { return p !== "card" && p !== "content" && (over ? i > at : i < at) && !(p === "rim" && i === 1) })      // a rim right on its card is part of it
}
function layersFor(all, p) { var o = {}; (draws[p] || []).forEach(function (k) { o[k] = all[k] }); return o }
// the order with p one step nearer the front (1) or the back (-1), past the next one this card has. null: it is there already
function move(fx, p, dir, act) {
    var o = order(fx), i = o.indexOf(p); if (i < 1) return null
    var j = i + dir
    while (j > 0 && j < o.length && act.indexOf(o[j]) < 0) j += dir
    if (j < 1 || j >= o.length) return null
    var x = o[j]; o.splice(i, 1); o.splice(o.indexOf(x) + (dir > 0 ? 1 : 0), 0, p)
    return o.join() === parts.join() ? [] : o
}
