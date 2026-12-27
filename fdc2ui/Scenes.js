// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The moving scenes (item type "scene"): each is drawn live by shaders/scene_<k>.frag, from three colours. No pictures.
// a sky, b glow, c lights = its usual colours; eye = how far down the horizon sits
var list = [
    { k: "city",   n: "Neon city",       a: "#5B3BD6", b: "#FF4FA3", c: "#28E0FF", eye: 0.50, h: "Flying down a wet street between lit towers" },
    { k: "tunnel", n: "Road tunnel",     a: "#8FA6C8", b: "#FF8A2A", c: "#FFF1D0", eye: 0.52, h: "A tiled tunnel with rings of lamps" },
    { k: "road",   n: "Night road",      a: "#3A5A9A", b: "#E07A4A", c: "#FFD9A0", eye: 0.50, h: "An open road in your headlights, under the moon" },
    { k: "grid",   n: "Eighties grid",   a: "#5A2BD8", b: "#FF3F8E", c: "#20D8FF", eye: 0.56, h: "A striped sun, wire mountains and a glowing grid" },
    { k: "space",  n: "Deep space",      a: "#4A5BD8", b: "#D8506A", c: "#5FC8FF", eye: 0.50, h: "A ringed planet and a nebula, stars drifting by" },
    { k: "warp",   n: "Hyperspace",      a: "#3A4FE0", b: "#8A5CFF", c: "#7FE0FF", eye: 0.50, h: "Stars drawn out into streaks" },
    { k: "aurora", n: "Northern lights", a: "#2A4A8A", b: "#8A4DFF", c: "#38F0A0", eye: 0.62, h: "Curtains of light over mountains and water" } ]
function get(k) { for (var i = 0; i < list.length; ++i) if (list[i].k === k) return list[i]; return list[0] }
