// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The lettering an item can use (cluster.font). The files are in fonts/, loaded by appfont.h; "" = the standard one.
var list = [ { k: "", n: "Standard", f: "" }, { k: "race", n: "Race", f: "Saira ExtraCondensed ExtraBold" }, { k: "tech", n: "Tech", f: "Chakra Petch SemiBold" },
             { k: "wide", n: "Wide", f: "Michroma" }, { k: "classic", n: "Classic", f: "Bodoni Moda" }, { k: "engraved", n: "Engraved", f: "Cinzel" } ]
function family(k) { if (("" + k).indexOf("fam:") === 0) return k.slice(4)         // the Studio's pictures of lettering that is not in the theme yet
                       for (var i = 0; i < list.length; ++i) if (list[i].k === k) return list[i].f; return "" }
// the lettering of the item a piece of text sits in: the nearest parent that names one
function of(it) { for (var p = it; p; p = p.parent) if (p.itemFont !== undefined) return p.itemFont; return "" }
