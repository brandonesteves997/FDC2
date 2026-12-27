// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The Studio's own selection of fonts (Style tab > Lettering). They are in the Studio only (studio/fonts): the one that is picked is put
// into the theme, like a font of your own, so the app needs none of them. f: the family, file: in studio/fonts.
var kinds = [ { k: "clear", n: "Clear" }, { k: "race", n: "Racing" }, { k: "digital", n: "Digital" }, { k: "retro", n: "Retro" }, { k: "fancy", n: "Fancy" }, { k: "own", n: "Yours" } ]
var basic = { "": "clear", race: "race", tech: "digital", wide: "digital", classic: "fancy", engraved: "fancy" }         // the six that FDC2 itself has (Fonts.js)
var list = [
    { file: "BebasNeue-Regular", n: "Tall", f: "Bebas Neue", g: "clear" },
    { file: "Rajdhani-Bold", n: "Slim", f: "Rajdhani", g: "clear" },
    { file: "Aldrich-Regular", n: "Square", f: "Aldrich", g: "clear" },
    { file: "Electrolize-Regular", n: "Smooth", f: "Electrolize", g: "clear" },
    { file: "Anton-Regular", n: "Poster", f: "Anton", g: "clear" },
    { file: "RussoOne-Regular", n: "Motorsport", f: "Russo One", g: "race" },
    { file: "RacingSansOne-Regular", n: "Leaning", f: "Racing Sans One", g: "race" },
    { file: "FasterOne-Regular", n: "Speed streaks", f: "Faster One", g: "race" },
    { file: "BlackOpsOne-Regular", n: "Stencil", f: "Black Ops One", g: "race" },
    { file: "Bungee-Regular", n: "Street sign", f: "Bungee", g: "race" },
    { file: "Quantico-Bold", n: "Cockpit", f: "Quantico", g: "digital" },
    { file: "Audiowide-Regular", n: "Soundwave", f: "Audiowide", g: "digital" },
    { file: "ZenDots-Regular", n: "Space", f: "Zen Dots", g: "digital" },
    { file: "ShareTechMono-Regular", n: "Terminal", f: "Share Tech Mono", g: "digital" },
    { file: "VT323-Regular", n: "Old screen", f: "VT323", g: "digital" },
    { file: "PressStart2P-Regular", n: "Arcade", f: "Press Start 2P", g: "digital" },
    { file: "Righteous-Regular", n: "Diner", f: "Righteous", g: "retro" },
    { file: "Monoton-Regular", n: "Neon tubes", f: "Monoton", g: "retro" },
    { file: "Bangers-Regular", n: "Comic", f: "Bangers", g: "retro" },
    { file: "Lobster-Regular", n: "Script", f: "Lobster", g: "fancy" },
    { file: "Playball-Regular", n: "Chrome script", f: "Playball", g: "fancy" },
    { file: "UnifrakturCook-Bold", n: "Gothic", f: "UnifrakturCook", g: "fancy" } ]
function key(o) { return "own_" + o.file.toLowerCase().replace("-", "_") }                   // as the theme names it
function find(now) { for (var i = 0; i < list.length; ++i) if (key(list[i]) === now) return list[i]; return null }
function kindOf(now) { var o = find(now); return o ? o.g : now.indexOf("own_") === 0 ? "own" : basic[now] || "clear" }
