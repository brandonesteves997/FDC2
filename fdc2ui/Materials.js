// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// What a card can be made of (fx.mat). Everything is drawn by shaders/material.frag; nothing here is a picture.
// id = the number the shader knows it by; col = its usual colour; g = pattern size (1 = the card's usual), b = pattern depth, s = shine
var list = [
    { k: "paint",    n: "Satin paint",     id: 0,  col: "#2A2F38", g: 1,    b: 1,   s: 0.6 },
    { k: "brushed",  n: "Brushed metal",   id: 1,  col: "#9AA2AD", g: 1,    b: 1,   s: 0.7 },
    { k: "spun",     n: "Spun metal",      id: 2,  col: "#A7ADB6", g: 1,    b: 1,   s: 0.8 },
    { k: "polished", n: "Polished metal",  id: 3,  col: "#C9CED6", g: 1,    b: 1,   s: 0.8 },
    { k: "hammered", n: "Hammered metal",  id: 6,  col: "#B08A5A", g: 1,    b: 1,   s: 0.6 },
    { k: "knurled",  n: "Knurled metal",   id: 7,  col: "#8D949E", g: 1,    b: 1,   s: 0.7 },
    { k: "carbon",   n: "Carbon fibre",    id: 4,  col: "#4A4F58", g: 1,    b: 1,   s: 0.8 },
    { k: "leather",  n: "Leather",         id: 5,  col: "#2B2320", g: 1,    b: 1,   s: 0.5 },
    { k: "engraved", n: "Engraved dial",   id: 8,  col: "#1D4FA8", g: 1,    b: 1,   s: 0.8 },
    { k: "sunray",   n: "Sunray dial",     id: 9,  col: "#17406F", g: 1,    b: 1,   s: 0.8 },
    { k: "wood",     n: "Wood",            id: 10, col: "#7A4524", g: 1,    b: 1,   s: 0.8 },
    { k: "marble",   n: "Marble",          id: 13, col: "#23282B", g: 1,    b: 1,   s: 0.9 },
    { k: "plating",  n: "Armour plating",  id: 12, col: "#4B5563", g: 1,    b: 1,   s: 0.5 },
    { k: "punched",  n: "Punched sheet",   id: 14, col: "#6B727C", g: 1,    b: 1,   s: 0.6 },
    { k: "glass",    n: "Smoked glass",    id: 11, col: "#141C26", g: 1,    b: 1,   s: 0.9 },
    { k: "own",      n: "Your picture",    id: 15, col: "#FFFFFF", g: 1,    b: 1,   s: 0.6, own: true } ]        // a picture that repeats (mat_pic: its name in the theme)
// the ones that come with FDC2 (your own are added from the materials folder)
function built() { return list.filter(function (m) { return !m.own }) }
var rims = [ { k: "", n: "No rim", id: 0 }, { k: "round", n: "Round", id: 0 }, { k: "flat", n: "Flat", id: 1 }, { k: "step", n: "Stepped", id: 2 }, { k: "coin", n: "Coin edge", id: 3 }, { k: "rope", n: "Rope", id: 4 } ]
var fixes = [ { k: "", n: "None", id: 0 }, { k: "slot", n: "Slotted", id: 1 }, { k: "hex", n: "Hex", id: 2 }, { k: "cross", n: "Cross", id: 3 }, { k: "rivet", n: "Rivet", id: 4 } ]
var plans = [ { k: "", n: "Corners", id: 0 }, { k: "mid", n: "Corners and middles", id: 1 }, { k: "r4", n: "4 round the edge", id: 4 }, { k: "r6", n: "6 round the edge", id: 6 }, { k: "r8", n: "8 round the edge", id: 8 }, { k: "r12", n: "12 round the edge", id: 12 } ]
// materials whose pattern has a size, and a depth (the others would have a slider that does nothing)
var sized = ["brushed", "hammered", "knurled", "carbon", "leather", "engraved", "wood", "marble", "plating", "punched", "own"]
var deep = ["brushed", "spun", "hammered", "knurled", "carbon", "leather", "engraved", "sunray", "plating", "marble"]
function find(a, k) { for (var i = 0; i < a.length; ++i) if (a[i].k === k) return a[i]; return null }
function get(k) { return find(list, k) }
// the usual colour of a rim: its material's, when it has one of its own (rim_m)
function rimCol(o) { var r = o && o.rim_m && o.rim_m.mat ? o.rim_m : null; return r ? r.mat_col || get(r.mat).col : "#C9CED6" }
function num(o, k, d) { return o && o[k] !== undefined && o[k] !== null && o[k] !== "" && isFinite(Number(o[k])) ? Number(o[k]) : d }
// drawn with the older card effects where the graphics driver has no shaders
function plainFx(k) { return ({ carbon: "carbon", glass: "glass", paint: "gradient" })[k] || "bevel" }
