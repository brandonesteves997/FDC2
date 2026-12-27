// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// How the menu looks (item type "menu": the theme's own menu button, and the menu it opens). SideMenu.qml, MenuRow.qml, MenuTab.qml
// and the Studio all read it here. cluster:
//   the button   mb_icon: "" (three lines) | widgets | home | settings | none     mb_word   mb_size   mb_pack
//   the menu     mn_from: "" (left) | right | bottom     mn_rows: "" (lines) | cards | plain     mn_shape: "" (cut corners) | soft |
//                rect2 | round     mn_w  mn_text  mn_op  mn_dim  mn_pack  font
// its colours (cols): text (the button), mnBg, mnBtn, mnText, mnDim, mnAccent, mnLine
function num(c, k, d, lo, hi) { var v = c[k]; return v === undefined || v === "" || !isFinite(Number(v)) ? d : Math.max(lo, Math.min(hi, Number(v))) }
// the shape of icon boxes and choice buttons
function boxShape(c) { return c.mn_shape === "round" ? "oval" : c.mn_shape || "notch" }
function barShape(c) { return c.mn_shape === "round" ? "pill" : c.mn_shape || "notch" }
