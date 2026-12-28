// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// How the menu looks (item type "menu": the theme's own menu button, and the menu it opens). SideMenu.qml, MenuRow.qml, MenuTab.qml
// and the Studio all read it here. cluster:
//   the button   mb_icon: "" (three lines) | widgets | home | settings | none     mb_word   mb_size   mb_pack
//   the menu     mn_from: "" (left) | right | bottom     mn_rows: "" (lines) | cards | plain     mn_shape: "" (cut corners) | soft |
//                rect2 | round     mn_w  mn_text  mn_op  mn_dim  mn_pack  font
// its colours (cols): text (the button), mnBg, mnBtn, mnText, mnDim, mnAccent, mnLine
// Two items can open the menu: a Buttons item with the button "Menu" among its own (key amenu: a full set, a single button, or inside a sub
// menu), or in older themes an item of type "menu". The menu's look is kept in the first of them (owner).
function opens(o) {
    if (!o) return false
    if (o.type === "menu") return true
    var cl = o.cluster || {}
    if (o.type !== "controls" || cl.tray === true) return false
    return cl.variant === "single" ? cl.button === "amenu" : !!cl.buttons && cl.buttons.length > 0 && Array.prototype.indexOf.call(cl.buttons, "amenu") >= 0
}
function alone(o) { return opens(o) && o.type === "controls" && (o.cluster || {}).variant === "single" }       // that button and nothing else
function owner(list) {
    var f = null
    for (var i = 0; list && i < list.length; ++i) { if (list[i].type === "menu") return list[i]; if (f === null && opens(list[i])) f = list[i] }
    return f
}
function num(c, k, d, lo, hi) { var v = c[k]; return v === undefined || v === "" || !isFinite(Number(v)) ? d : Math.max(lo, Math.min(hi, Number(v))) }
// the shape of icon boxes and choice buttons
function boxShape(c) { return c.mn_shape === "round" ? "oval" : c.mn_shape || "notch" }
function barShape(c) { return c.mn_shape === "round" ? "pill" : c.mn_shape || "notch" }
