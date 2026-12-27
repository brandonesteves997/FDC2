// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// Help animations and "where it is" pictures (S2), one per HELP entry (same ids as HelpText.js).
// demo: played by DemoPlayer.qml on a 300 x 170 stage (see its header for the format).
// where: the part of the Studio the tool lives in, lit on the StudioMap picture:
//   top.screen top.car top.mode top.view top.fit top.snap top.zones top.history top.save top.help
//   left.parts left.file left.help left.edge canvas layers right right.tabs right.tools right.edge
//   S3: top.testdrive top.preview top.test td.toolbar td.view td.drives td.controls td.checks right.tester

function scr(extra) {                    // the canvas screen, used by most demos
    var it = { s: { kind: "screen", x: 20, y: 22, w: 260, h: 96 } }
    for (var k in extra) it[k] = extra[k]
    return it
}

var demos = {
    flow: { where: "canvas", demo: {
        items: scr({ p: { kind: "card", x: 8, y: 130, w: 50, h: 30, text: "RPM", col: "#252A31" },
                     g: { kind: "gauge", x: 30, y: 30, w: 60, h: 60, o: 0, value: 0.3 },
                     c: { kind: "cursor", x: 34, y: 146 },
                     l: { kind: "label", x: 200, y: 132, text: "1. add a part", o: 1 } }),
        steps: [ [700, { c: { x: 60, y: 60 }, p: { x: 34, y: 36 } }],
                 [400, { g: { o: 1 }, p: { o: 0 } }],
                 [700, { l: { text: "2. click it" }, c: { click: true }, g: { sel: true } }],
                 [600, { c: { click: false } }],
                 [900, { l: { text: "3. style it" }, g: { style: "bar", col: "#34C759", value: 0.7 } }],
                 [900, { l: { text: "4. Save" }, g: { sel: false } }] ] } },
    panels: { where: "left.edge", demo: {
        items: { lp: { kind: "panel", x: 0, y: 0, w: 80, h: 170, col: "#1A1D22" },
                 cv: { kind: "screen", x: 84, y: 40, w: 150, h: 60 },
                 rp: { kind: "panel", x: 240, y: 0, w: 60, h: 170, col: "#1A1D22" },
                 e: { kind: "vline", x: 80, y: 0, o: 0 },
                 c: { kind: "cursor", x: 120, y: 120 },
                 l: { kind: "label", x: 110, y: 140, text: "drag the edge", o: 0 } },
        steps: [ [600, { c: { x: 81, y: 80 }, e: { o: 1 }, l: { o: 1 } }],
                 [900, { lp: { w: 120 }, cv: { x: 124, w: 112 }, e: { x: 120 }, c: { x: 121 } }],
                 [700, { l: { text: "fold it away", x: 60 }, c: { x: 110, y: 6 } }],
                 [700, { lp: { w: 14 }, cv: { x: 20, w: 214 }, e: { o: 0 }, c: { x: 8, y: 80, click: true } }],
                 [600, { c: { click: false }, l: { text: "click the strip to open" } }] ] } },
    undo: { where: "top.history", demo: {
        items: scr({ a: { kind: "card", x: 40, y: 40, w: 60, h: 40, text: "Speed" },
                     l: { kind: "label", x: 190, y: 132, text: "", o: 0 } }),
        steps: [ [900, { a: { x: 180, y: 60 } }],
                 [600, { l: { text: "Ctrl+Z  Undo", o: 1 } }],
                 [800, { a: { x: 40, y: 40 } }],
                 [600, { l: { text: "Ctrl+Y  Redo" } }],
                 [800, { a: { x: 180, y: 60 } }] ] } },
    save: { where: "top.save", demo: {
        items: { b: { kind: "chip", x: 210, y: 10, w: 70, h: 22, text: "Save", lit: true },
                 n: { kind: "card", x: 40, y: 60, w: 220, h: 40, text: "Name your theme:  _", o: 0, col: "#121418" },
                 c: { kind: "cursor", x: 150, y: 140 },
                 l: { kind: "label", x: 90, y: 130, text: "", o: 0 } },
        steps: [ [700, { c: { x: 240, y: 22 } }],
                 [400, { c: { click: true } }],
                 [600, { c: { click: false }, n: { o: 1 } }],
                 [900, { n: { text: "Name your theme:  Night Run" } }],
                 [900, { n: { o: 0 }, b: { lit: false }, l: { text: "saved to the Library", o: 1 } }] ] } },
    canvas: { where: "canvas", demo: {
        items: scr({ a: { kind: "gauge", x: 40, y: 34, w: 64, h: 64, value: 0.5 },
                     b: { kind: "gauge", x: 180, y: 50, w: 80, h: 36, style: "bar", value: 0.6 },
                     c: { kind: "cursor", x: 150, y: 150 },
                     l: { kind: "label", x: 150, y: 132, text: "", o: 0 } }),
        steps: [ [700, { c: { x: 70, y: 66 } }],
                 [500, { c: { click: true }, a: { sel: true }, l: { text: "click: select", o: 1 } }],
                 [900, { c: { click: false, x: 140, y: 60 }, a: { x: 110, sel: true }, l: { text: "drag: move" } }],
                 [700, { c: { x: 150, y: 104 } }],
                 [500, { c: { click: true }, a: { sel: false }, l: { text: "empty space: deselect" } }],
                 [600, { c: { click: false } }] ] } },
    snap: { where: "bar.snap", demo: {
        items: scr({ a: { kind: "card", x: 40, y: 40, w: 60, h: 40, text: "RPM" },
                     b: { kind: "card", x: 190, y: 30, w: 60, h: 40, text: "Speed" },
                     g: { kind: "hline", x: 0, y: 30, o: 0 },
                     c: { kind: "cursor", x: 70, y: 60 },
                     l: { kind: "label", x: 100, y: 132, text: "Snap on: lines up", o: 1 } }),
        steps: [ [800, { a: { x: 110, y: 36 }, c: { x: 140, y: 56 } }],
                 [400, { a: { y: 30 }, c: { y: 50 }, g: { o: 1 } }],
                 [900, {}],
                 [500, { g: { o: 0 }, l: { text: "Snap off: anywhere" } }],
                 [800, { a: { x: 120, y: 54 }, c: { x: 150, y: 74 } }] ] } },
    zones: { where: "bar.zones", demo: {
        items: scr({ z1: { kind: "zone", x: 24, y: 26, w: 80, h: 20, o: 0 }, z2: { kind: "zone", x: 110, y: 26, w: 80, h: 20, o: 0 },
                     z3: { kind: "zone", x: 196, y: 26, w: 80, h: 20, o: 0 }, z4: { kind: "zone", x: 24, y: 50, w: 50, h: 64, o: 0 },
                     z5: { kind: "zone", x: 226, y: 50, w: 50, h: 64, o: 0 }, z6: { kind: "zone", x: 80, y: 50, w: 140, h: 64, o: 0 },
                     l: { kind: "label", x: 110, y: 132, text: "Zones on", o: 0 } }),
        steps: [ [600, { z1: { o: 1 }, z2: { o: 1 }, z3: { o: 1 }, l: { o: 1 } }],
                 [600, { z4: { o: 1 }, z5: { o: 1 }, z6: { o: 1 } }],
                 [800, { z6: { lit: true }, l: { text: "Centre stage" } }],
                 [800, { z6: { lit: false }, z4: { lit: true }, l: { text: "Left side" } }],
                 [600, { z4: { lit: false } }] ] } },
    layers: { where: "layers", demo: {
        items: scr({ a: { kind: "card", x: 90, y: 40, w: 80, h: 50, text: "Back", col: "#2E5BA8", z: 1 },
                     b: { kind: "card", x: 130, y: 55, w: 80, h: 50, text: "Front", col: "#7A3E9D", z: 2 },
                     l: { kind: "label", x: 100, y: 132, text: "In front", o: 0 } }),
        steps: [ [700, { l: { o: 1 } }],
                 [600, { a: { z: 3 } }],
                 [900, { l: { text: "Behind" } }],
                 [600, { a: { z: 1 } }] ] } },
    fit: { where: "bar.fit", demo: {
        items: { s: { kind: "screen", x: 20, y: 40, w: 260, h: 74 }, l: { kind: "label", x: 120, y: 132, text: "Fit", o: 1 } },
        steps: [ [900, { s: { x: 80, y: 55, w: 140, h: 40 }, l: { text: "Real size" } }],
                 [900, { s: { x: 20, y: 40, w: 260, h: 74 }, l: { text: "Fit" } }] ] } },
    daynight: { where: "bar.view", demo: {
        items: scr({ g: { kind: "gauge", x: 40, y: 32, w: 72, h: 72, value: 0.6, col: "#3D8BFD" },
                     b: { kind: "gauge", x: 150, y: 50, w: 110, h: 36, style: "bar", value: 0.5, col: "#3D8BFD" },
                     l: { kind: "label", x: 130, y: 132, text: "Day", o: 1 } }),
        steps: [ [900, { s: { col: "#000000" }, g: { col: "#FF6B00" }, b: { col: "#FF6B00" }, l: { text: "Night" } }],
                 [900, { s: { col: "#0B1622" }, g: { col: "#3D8BFD" }, b: { col: "#3D8BFD" }, l: { text: "Day" } }] ] } },
    mode: { where: "theme.for", demo: {
        items: scr({ m: { kind: "chip", x: 200, y: 134, w: 80, h: 22, text: "Cluster", lit: false, col: "#8A5A00" },
                     a: { kind: "gauge", x: 40, y: 34, w: 64, h: 64, o: 0, value: 0.4 },
                     b: { kind: "gauge", x: 120, y: 50, w: 70, h: 30, style: "bar", o: 0, value: 0.7 },
                     t: { kind: "text", x: 200, y: 54, text: "! lamps", col: "#F5B83D", o: 0 },
                     l: { kind: "label", x: 20, y: 132, text: "needs speed, fuel, lamps", o: 1 } }),
        steps: [ [700, { a: { o: 1 } }],
                 [700, { b: { o: 1 } }],
                 [700, { t: { o: 1, col: "#34C759" } }],
                 [900, { m: { lit: true }, l: { text: "ready to save" } }] ] } },
    parts: { where: "left.parts", demo: {
        items: { lp: { kind: "panel", x: 0, y: 0, w: 90, h: 170, col: "#1A1D22" },
                 p1: { kind: "gauge", x: 8, y: 14, w: 34, h: 34, value: 0.5 }, p2: { kind: "gauge", x: 48, y: 14, w: 34, h: 34, style: "bar", value: 0.6 },
                 p3: { kind: "gauge", x: 8, y: 54, w: 34, h: 34, style: "digits", value: 0.4 },
                 s: { kind: "screen", x: 100, y: 30, w: 190, h: 100 },
                 n: { kind: "gauge", x: 8, y: 14, w: 34, h: 34, o: 0, value: 0.5 },
                 c: { kind: "cursor", x: 24, y: 30 },
                 l: { kind: "label", x: 140, y: 140, text: "drag onto the screen", o: 1 } },
        steps: [ [300, { n: { o: 1 }, c: { click: true } }],
                 [900, { n: { x: 160, y: 50, w: 60, h: 60 }, c: { x: 190, y: 80, click: false } }],
                 [700, { n: { sel: true }, l: { text: "or just click a card" } }],
                 [600, { n: { o: 0, sel: false } }] ] } },
    search: { where: "left.parts", demo: {
        items: { f: { kind: "card", x: 20, y: 14, w: 260, h: 24, text: "", col: "#121418" },
                 a: { kind: "gauge", x: 20, y: 50, w: 56, h: 56, value: 0.5 }, b: { kind: "gauge", x: 84, y: 50, w: 56, h: 56, style: "bar", value: 0.6 },
                 c2: { kind: "gauge", x: 148, y: 50, w: 56, h: 56, style: "digits", value: 0.3 }, d: { kind: "card", x: 212, y: 50, w: 56, h: 56, text: "Lamps" } },
        steps: [ [500, { f: { text: "r" } }], [400, { f: { text: "rp" } }], [500, { f: { text: "rpm" }, b: { o: 0.15 }, c2: { o: 0.15 }, d: { o: 0.15 } }],
                 [1200, {}], [500, { f: { text: "" }, b: { o: 1 }, c2: { o: 1 }, d: { o: 1 } }] ] } },
    categories: { where: "left.parts", demo: {
        items: { k1: { kind: "chip", x: 14, y: 14, w: 50, h: 18, text: "All", lit: true }, k2: { kind: "chip", x: 70, y: 14, w: 60, h: 18, text: "Gauges" },
                 k3: { kind: "chip", x: 136, y: 14, w: 56, h: 18, text: "Lamps" },
                 a: { kind: "gauge", x: 20, y: 50, w: 56, h: 56, value: 0.5 }, d: { kind: "card", x: 84, y: 50, w: 56, h: 56, text: "Lamps" },
                 e: { kind: "card", x: 148, y: 50, w: 56, h: 56, text: "Clock" } },
        steps: [ [800, { k1: { lit: false }, k2: { lit: true }, d: { o: 0 }, e: { o: 0 } }],
                 [800, { k2: { lit: false }, k3: { lit: true }, a: { o: 0 }, d: { o: 1, x: 20 } }],
                 [800, { k3: { lit: false }, k1: { lit: true }, a: { o: 1 }, d: { x: 84 }, e: { o: 1 } }] ] } },
    tab_layout: { where: "right.tabs", demo: {
        items: { m: { kind: "screen", x: 30, y: 20, w: 240, h: 70 },
                 z1: { kind: "zone", x: 34, y: 24, w: 70, h: 18 }, z2: { kind: "zone", x: 196, y: 24, w: 70, h: 18 }, z3: { kind: "zone", x: 34, y: 46, w: 44, h: 40 },
                 it: { kind: "card", x: 120, y: 50, w: 50, h: 26, col: "#FFFFFF", o: 0.3 },
                 c: { kind: "cursor", x: 150, y: 140 },
                 l: { kind: "label", x: 90, y: 110, text: "hover a zone", o: 1 } },
        steps: [ [700, { c: { x: 60, y: 34 }, z1: { lit: true }, l: { text: "Outer top - left" } }],
                 [400, { c: { click: true } }],
                 [800, { c: { click: false }, it: { x: 34, y: 24, w: 70, h: 18 }, l: { text: "moved and fitted" } }],
                 [800, { z1: { lit: false }, c: { x: 230, y: 34 }, z2: { lit: true }, l: { text: "Outer top - right" } }],
                 [800, { it: { x: 196, y: 24, w: 70, h: 18 }, z2: { lit: false } }] ] } },
    tab_style: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.6 },
                     l: { kind: "label", x: 120, y: 132, text: "Dial", o: 1 } }),
        steps: [ [900, { g: { style: "bar" }, l: { text: "Bar" } }], [900, { g: { style: "digits" }, l: { text: "Digital" } }],
                 [900, { g: { style: "dial" }, l: { text: "Dial" } }] ] } },
    type: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.6 }, c: { kind: "cursor", x: 150, y: 150 },
                     t1: { kind: "chip", x: 30, y: 132, w: 60, h: 20, text: "Dial", lit: true }, t2: { kind: "chip", x: 100, y: 132, w: 60, h: 20, text: "Bar" },
                     l: { kind: "label", x: 180, y: 132, text: "", o: 0 } }),
        steps: [ [600, { c: { x: 130, y: 142 } }],
                 [500, { c: { click: true }, t2: { lit: true }, t1: { lit: false }, g: { style: "bar" }, l: { text: "one click: used", o: 1 } }],
                 [800, { c: { click: false } }] ] } },
    design: { where: "right.tabs", demo: {
        items: { r1: { kind: "card", x: 20, y: 16, w: 160, h: 22, text: "Needle      Line  >" }, r2: { kind: "card", x: 20, y: 42, w: 160, h: 22, text: "Glow        Off  >" },
                 o1: { kind: "chip", x: 20, y: 80, w: 50, h: 20, text: "Line", o: 0 }, o2: { kind: "chip", x: 76, y: 80, w: 50, h: 20, text: "Blade", o: 0 },
                 g: { kind: "gauge", x: 200, y: 20, w: 80, h: 80, value: 0.5 }, c: { kind: "cursor", x: 100, y: 150 } },
        steps: [ [600, { c: { x: 120, y: 27 } }],
                 [500, { c: { click: true }, r1: { o: 0 }, r2: { o: 0 }, o1: { o: 1, lit: true }, o2: { o: 1 } }],
                 [600, { c: { click: false, x: 100, y: 90 } }],
                 [500, { c: { click: true }, o2: { lit: true }, o1: { lit: false }, g: { col: "#FF3B30" } }],
                 [800, { c: { click: false }, r1: { o: 1, text: "Needle      Blade  >" }, r2: { o: 1 }, o1: { o: 0 }, o2: { o: 0 } }] ] } },
    tab_shape: { where: "right.tabs", demo: {
        items: scr({ sh: { kind: "shape", x: 100, y: 34, w: 100, h: 70, shape: "rect" }, l: { kind: "label", x: 120, y: 132, text: "Square", o: 1 } }),
        steps: [ [900, { sh: { shape: "slant" }, l: { text: "Slant" } }], [900, { sh: { shape: "pod" }, l: { text: "Hex pod" } }],
                 [900, { sh: { shape: "diamond" }, l: { text: "Diamond" } }], [900, { sh: { shape: "rect" }, l: { text: "Square" } }] ] } },
    tab_text: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 100, y: 30, w: 100, h: 80, style: "digits", value: 0.5 }, l: { kind: "label", x: 100, y: 132, text: "Value size", o: 1 } }),
        steps: [ [900, { g: { x: 80, y: 24, w: 140, h: 92 } }], [900, { g: { x: 115, y: 40, w: 70, h: 56 } }], [900, { g: { x: 100, y: 30, w: 100, h: 80 } }] ] } },
    tab_colours: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.6 },
                     w1: { kind: "swatch", x: 30, y: 136, w: 18, h: 18, col: "#3D8BFD" }, w2: { kind: "swatch", x: 54, y: 136, w: 18, h: 18, col: "#FF2FD0" },
                     w3: { kind: "swatch", x: 78, y: 136, w: 18, h: 18, col: "#34C759" }, c: { kind: "cursor", x: 150, y: 150 } }),
        steps: [ [600, { c: { x: 62, y: 144 } }], [500, { c: { click: true }, g: { col: "#FF2FD0" } }], [500, { c: { click: false, x: 86 } }],
                 [500, { c: { click: true }, g: { col: "#34C759" } }], [700, { c: { click: false } }] ] } },
    tab_data: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.2 }, l: { kind: "label", x: 100, y: 132, text: "scale 0 - 7200 rpm", o: 1 } }),
        steps: [ [1200, { g: { value: 0.95, col: "#FF3B30" }, l: { text: "danger from 6500" } }], [900, { g: { value: 0.2, col: "#3D8BFD" } }] ] } },
    flip: { where: "right.tools", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.1 }, l: { kind: "label", x: 80, y: 132, text: "left to right", o: 1 } }),
        steps: [ [1000, { g: { value: 0.9 } }], [500, { g: { value: 0.1 } }],
                 [400, { g: { flip: true }, l: { text: "Flip: right to left" } }], [1000, { g: { value: 0.9 } }], [500, { g: { value: 0.1 } }],
                 [400, { g: { flip: false }, l: { text: "left to right" } }] ] } },
    itemtools: { where: "right.tools", demo: {
        items: scr({ a: { kind: "gauge", x: 60, y: 34, w: 64, h: 64, value: 0.5, col: "#FF6B00" },
                     b: { kind: "gauge", x: 60, y: 34, w: 64, h: 64, value: 0.5, col: "#FF6B00", o: 0 },
                     l: { kind: "label", x: 110, y: 132, text: "Duplicate", o: 1 } }),
        steps: [ [300, { b: { o: 1 } }], [800, { b: { x: 170 } }], [900, { l: { text: "Remove" }, b: { o: 0 } }], [400, { b: { x: 60 } }] ] } },
    zonepicker: { where: "right.tabs", demo: null },
    theme_colours: { where: "theme", demo: {
        items: scr({ g: { kind: "gauge", x: 40, y: 32, w: 72, h: 72, value: 0.6, col: "#FF6B00" },
                     b: { kind: "gauge", x: 150, y: 50, w: 110, h: 36, style: "bar", value: 0.5, col: "#FF6B00" },
                     l: { kind: "label", x: 120, y: 132, text: "Ember", o: 1 } }),
        steps: [ [1000, { s: { col: "#0A1A2A" }, g: { col: "#3AA4FF" }, b: { col: "#3AA4FF" }, l: { text: "Glacier" } }],
                 [1000, { s: { col: "#140A1E" }, g: { col: "#FF2FD0" }, b: { col: "#FF2FD0" }, l: { text: "Neon" } }],
                 [1000, { s: { col: "#000000" }, g: { col: "#FF6B00" }, b: { col: "#FF6B00" }, l: { text: "Ember" } }] ] } },
    theme_look: { where: "theme", demo: {
        items: scr({ a: { kind: "card", x: 50, y: 40, w: 80, h: 50, r: 0 }, b: { kind: "card", x: 170, y: 40, w: 80, h: 50, r: 0 },
                     l: { kind: "label", x: 100, y: 132, text: "Corner rounding", o: 1 } }),
        steps: [ [900, { a: { r: 16 }, b: { r: 16 } }], [900, { a: { r: 0 }, b: { r: 0 } }] ] } },
    iconstyle: { where: "theme", demo: {
        items: { i1: { kind: "icon", x: 40, y: 50, w: 44, h: 44, name: "menu", pack: "line" }, i2: { kind: "icon", x: 128, y: 50, w: 44, h: 44, name: "speaker", pack: "line" },
                 i3: { kind: "icon", x: 216, y: 50, w: 44, h: 44, name: "settings", pack: "line" }, l: { kind: "label", x: 110, y: 130, text: "Line", o: 1 } },
        steps: [ [1000, { i1: { pack: "bold" }, i2: { pack: "bold" }, i3: { pack: "bold" }, l: { text: "Bold" } }],
                 [1000, { i1: { pack: "duo" }, i2: { pack: "duo" }, i3: { pack: "duo" }, l: { text: "Two-tone" } }],
                 [1000, { i1: { pack: "line" }, i2: { pack: "line" }, i3: { pack: "line" }, l: { text: "Line" } }] ] } },
    // ---- S3: layout, look and preview tools
    tester: { where: "right.tester", demo: {
        items: scr({ g: { kind: "gauge", x: 100, y: 28, w: 64, h: 64, value: 0.2 }, b: { kind: "chip", x: 20, y: 132, w: 90, h: 22, text: "Test it here" },
                     k: { kind: "card", x: 130, y: 140, w: 150, h: 4, text: "", col: "#3C4757" }, n: { kind: "card", x: 140, y: 136, w: 12, h: 12, text: "", col: "#FFFFFF", o: 0 } }),
        steps: [ [700, { b: { lit: true }, n: { o: 1 } }], [1200, { n: { x: 260 }, g: { value: 0.95, col: "#FF3B30" } }],
                 [1000, { n: { x: 140 }, g: { value: 0.2, col: "#3D8BFD" } }], [500, { b: { lit: false }, n: { o: 0 } }] ] } },
    layout_sliders: { where: "right.tabs", demo: {
        items: scr({ a: { kind: "card", x: 40, y: 40, w: 60, h: 40, text: "RPM" },
                     k: { kind: "card", x: 30, y: 140, w: 240, h: 4, text: "", col: "#3C4757" }, n: { kind: "card", x: 50, y: 136, w: 12, h: 12, text: "", col: "#FFFFFF" } }),
        steps: [ [1200, { n: { x: 200 }, a: { x: 190 } }], [1000, { n: { x: 50 }, a: { x: 40 } }] ] } },
    rotate: { where: "canvas", demo: {
        items: scr({ a: { kind: "card", x: 110, y: 50, w: 80, h: 30, text: "BOOST", sel: true }, c: { kind: "cursor", x: 150, y: 30 },
                     l: { kind: "label", x: 20, y: 132, text: "drag the round arrow", o: 1 } }),
        steps: [ [900, { c: { x: 190, y: 50 }, a: { x: 125, y: 40, w: 50, h: 50 } }], [900, { c: { x: 150, y: 30 }, a: { x: 110, y: 50, w: 80, h: 30 } }] ] } },
    boost: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 100, y: 28, w: 64, h: 64, value: 0.3 }, l: { kind: "label", x: 100, y: 132, text: "0.8 bar", o: 1 } }),
        steps: [ [1000, { l: { text: "11.6 psi" } }], [1000, { g: { value: 0.8 }, l: { text: "1.6 bar" } }], [800, { g: { value: 0.3 }, l: { text: "0.8 bar" } }] ] } },
    warnfx: { where: "right.tabs", demo: {
        items: scr({ g: { kind: "gauge", x: 100, y: 28, w: 64, h: 64, value: 0.95, col: "#FF3B30" }, l: { kind: "label", x: 100, y: 132, text: "Strobe", o: 1 } }),
        steps: [ [120, { g: { o: 0.1 } }], [120, { g: { o: 1 } }], [120, { g: { o: 0.1 } }], [120, { g: { o: 1 } }],
                 [700, { l: { text: "Pulse" }, g: { w: 74, h: 74, x: 95, y: 23 } }], [700, { g: { w: 64, h: 64, x: 100, y: 28 } }] ] } },
    zc_intensity: { where: "right.tabs", demo: {
        items: scr({ a: { kind: "card", x: 110, y: 40, w: 80, h: 40, text: "Z4" }, l: { kind: "label", x: 100, y: 132, text: "50 %", o: 1 } }),
        steps: [ [800, { a: { x: 118 } }], [800, { a: { x: 110 }, l: { text: "200 %" } }], [800, { a: { x: 140 } }], [800, { a: { x: 110 }, l: { text: "50 %" } }] ] } },
    cardfx: { where: "right.tabs", demo: {
        items: scr({ a: { kind: "shape", x: 90, y: 34, w: 120, h: 52, shape: "pod" }, l: { kind: "label", x: 100, y: 132, text: "Plain", o: 1 } }),
        steps: [ [800, { l: { text: "Gradient" } }], [800, { l: { text: "Glass" } }], [800, { l: { text: "Neon edge" } }], [800, { l: { text: "Plain" } }] ] } },
    edge: { where: "right.tabs", demo: {
        items: scr({ a: { kind: "card", x: 70, y: 30, w: 160, h: 60, text: "Maps", col: "#2E343C" }, l: { kind: "label", x: 70, y: 132, text: "Hard", o: 1 } }),
        steps: [ [900, { a: { col: "#262A30" }, l: { text: "Soft" } }], [900, { a: { x: 90, w: 120 }, l: { text: "left and right further in" } }],
                 [900, { a: { x: 70, w: 160, col: "#2E343C" }, l: { text: "Hard" } }] ] } },
    edgefade: { where: "right.tabs", demo: {
        items: scr({ b1: { kind: "card", x: 40, y: 20, w: 40, h: 80, col: "#3D8BFD" }, b2: { kind: "card", x: 220, y: 20, w: 40, h: 80, col: "#E0A030" },
                     a: { kind: "card", x: 70, y: 30, w: 160, h: 60, text: "Gauge", col: "#2E343C" }, l: { kind: "label", x: 70, y: 132, text: "See-through", o: 1 } }),
        steps: [ [900, { a: { o: 0.55 } }], [900, { a: { o: 1, col: "#5A2E6E" }, l: { text: "Colour" } }],
                 [900, { a: { col: "#101114" }, l: { text: "Darken" } }], [900, { a: { col: "#2E343C" }, l: { text: "See-through" } }] ] } },
    glowdir: { where: "right.tabs", demo: {
        items: scr({ a: { kind: "gauge", x: 110, y: 26, w: 80, h: 80, value: 0.5 }, h: { kind: "card", x: 104, y: 20, w: 92, h: 92, r: 46, col: "#00000000", line: "#3D8BFD", o: 0 },
                     l: { kind: "label", x: 100, y: 132, text: "Inside", o: 1 } }),
        steps: [ [900, { h: { o: 1, x: 96, y: 12, w: 108, h: 108, r: 54 }, l: { text: "Outside" } }], [900, { l: { text: "Both" } }],
                 [900, { h: { o: 0, x: 104, y: 20, w: 92, h: 92, r: 46 }, l: { text: "From the centre" } }], [900, { l: { text: "Inside" } }] ] } },
    cardlayers: { where: "right.tabs", demo: {
        items: { r: { kind: "card", x: 60, y: 30, w: 100, h: 60, col: "#8D949E", text: "rim", z: 1 }, w: { kind: "card", x: 100, y: 52, w: 100, h: 60, col: "#FF7A1A", text: "glow", z: 2 },
                 l: { kind: "label", x: 90, y: 134, text: "the glow covers the rim", o: 1 } },
        steps: [ [1000, {}], [500, { w: { z: 0 }, l: { text: "Send back" } }], [1200, { l: { text: "now the rim is on top" } }], [500, { w: { z: 2 }, l: { text: "Bring forward" } }] ] } },
    shapes: { where: "left.parts", demo: {
        items: { a: { kind: "card", x: 20, y: 20, w: 120, h: 70, text: "Shapes" }, s1: { kind: "shape", x: 160, y: 20, w: 60, h: 40, shape: "octagon", o: 0 },
                 s2: { kind: "shape", x: 230, y: 20, w: 60, h: 40, shape: "shield", o: 0 }, s3: { kind: "shape", x: 160, y: 80, w: 60, h: 40, shape: "tab", o: 0 },
                 c: { kind: "cursor", x: 60, y: 120 } },
        steps: [ [700, { c: { x: 80, y: 55 } }], [300, { c: { click: true } }], [700, { c: { click: false }, s1: { o: 1 }, s2: { o: 1 }, s3: { o: 1 } }],
                 [900, { s1: { o: 0 }, s2: { o: 0 }, s3: { o: 0 } }] ] } },
    fullpreview: { where: "top.preview", demo: {
        items: { s: { kind: "screen", x: 60, y: 60, w: 180, h: 52 }, m: { kind: "panel", x: 10, y: 10, w: 70, h: 90, col: "#33445566", o: 0 },
                 l: { kind: "label", x: 100, y: 140, text: "Preview", o: 1 } },
        steps: [ [900, { s: { x: 0, y: 50, w: 300, h: 86 }, m: { o: 1 }, l: { text: "test menu floats on top" } }],
                 [900, { m: { x: 200, y: 20 } }], [900, { s: { x: 60, y: 60, w: 180, h: 52 }, m: { o: 0, x: 10, y: 10 }, l: { text: "Esc closes it" } }] ] } },
    // ---- S3: test drive and checks
    testdrive: { where: "top.testdrive", demo: {
        items: { e: { kind: "chip", x: 20, y: 10, w: 50, h: 20, text: "Edit", lit: true }, t: { kind: "chip", x: 74, y: 10, w: 80, h: 20, text: "Test Drive" },
                 s: { kind: "screen", x: 20, y: 46, w: 190, h: 56 }, g: { kind: "gauge", x: 40, y: 50, w: 48, h: 48, value: 0.15 },
                 p: { kind: "panel", x: 220, y: 40, w: 70, h: 120, col: "#1A1D22", o: 0 },
                 c: { kind: "cursor", x: 150, y: 120 }, l: { kind: "label", x: 20, y: 132, text: "the editor", o: 1 } },
        steps: [ [700, { c: { x: 110, y: 20 } }], [300, { c: { click: true }, t: { lit: true }, e: { lit: false } }],
                 [500, { c: { click: false }, p: { o: 1 }, l: { text: "the car's own screen, simulator beside it" } }],
                 [1200, { g: { value: 0.85 } }], [900, { g: { value: 0.2 } }] ] } },
    test: { where: "top.test", demo: {
        items: scr({ g: { kind: "gauge", x: 40, y: 28, w: 60, h: 60, value: 0.05 }, b: { kind: "gauge", x: 120, y: 40, w: 100, h: 30, style: "bar", value: 0.1 },
                     k: { kind: "chip", x: 230, y: 130, w: 50, h: 22, text: "Test" }, c: { kind: "cursor", x: 150, y: 150 },
                     l: { kind: "label", x: 20, y: 132, text: "", o: 1 } }),
        steps: [ [600, { c: { x: 250, y: 138 } }], [300, { c: { click: true }, k: { lit: true } }],
                 [900, { c: { click: false }, l: { text: "every gauge to the top" }, g: { value: 1 }, b: { value: 1 } }],
                 [900, { g: { value: 0.05 }, b: { value: 0.1 }, l: { text: "lamps, Sport, night, reverse" } }],
                 [900, { s: { col: "#101830" } }], [600, { s: { col: "#000000" }, k: { lit: false }, l: { text: "" } }] ] } },
    td_back: { where: "top.testdrive", demo: {
        items: { b: { kind: "chip", x: 14, y: 12, w: 100, h: 22, text: "Edit" }, r: { kind: "card", x: 60, y: 70, w: 200, h: 26, text: "FIX  Coolant gauge: text too small", col: "#3A2326" },
                 c: { kind: "cursor", x: 200, y: 140 }, l: { kind: "label", x: 60, y: 130, text: "click a FIX line", o: 1 } },
        steps: [ [700, { c: { x: 160, y: 84 } }], [300, { c: { click: true }, r: { sel: true } }],
                 [800, { c: { click: false }, l: { text: "back in the editor, item selected" } }], [700, { r: { sel: false } }] ] } },
    td_view: { where: "td.toolbar", demo: {
        items: { s: { kind: "screen", x: 60, y: 60, w: 180, h: 52 }, l: { kind: "label", x: 60, y: 132, text: "Fit", o: 1 } },
        steps: [ [900, { s: { x: 10, y: 52, w: 280, h: 80 }, l: { text: "Real size" } }],
                 [900, { s: { x: 60, y: 60, w: 180, h: 52 }, l: { text: "Fit" } }] ] } },
    td_preview: { where: "td.toolbar", demo: {
        items: { s: { kind: "screen", x: 30, y: 50, w: 240, h: 69 }, a: { kind: "card", x: 40, y: 60, w: 60, h: 48, text: "RPM" },
                 b: { kind: "card", x: 200, y: 60, w: 60, h: 48, text: "MPH" }, l: { kind: "label", x: 30, y: 135, text: "14 inch, the theme's own", o: 1 } },
        steps: [ [1000, { s: { x: 90, y: 30, w: 120, h: 96 }, a: { x: 96, y: 40, w: 30, h: 66 }, b: { x: 174, y: 40, w: 30, h: 66 }, l: { text: "10 inch: preview only" } }],
                 [1000, { s: { x: 30, y: 50, w: 240, h: 69 }, a: { x: 40, y: 60, w: 60, h: 48 }, b: { x: 200, y: 60, w: 60, h: 48 }, l: { text: "14 inch, the theme's own" } }] ] } },
    td_touch: { where: "td.view", demo: {
        items: scr({ a: { kind: "card", x: 40, y: 40, w: 50, h: 50, text: "", col: "#203A2A", line: "#34C759" },
                     b: { kind: "card", x: 140, y: 60, w: 20, h: 16, text: "7", col: "#3A2326", line: "#F0645A" },
                     l: { kind: "label", x: 20, y: 132, text: "green: big enough", o: 1 } }),
        steps: [ [1000, { l: { text: "red: under 12 mm" }, b: { sel: true } }], [800, { b: { sel: false }, l: { text: "green: big enough" } }] ] } },
    td_quick: { where: "td.toolbar", demo: {
        items: scr({ g: { kind: "gauge", x: 100, y: 28, w: 64, h: 64, value: 0.4, col: "#3D8BFD" },
                     n: { kind: "chip", x: 20, y: 132, w: 56, h: 20, text: "Night" }, p: { kind: "chip", x: 84, y: 132, w: 56, h: 20, text: "Sport" } }),
        steps: [ [800, { n: { lit: true }, s: { col: "#0A0D18" }, g: { col: "#7A5A20" } }],
                 [800, { n: { lit: false }, s: { col: "#000000" }, g: { col: "#3D8BFD" } }],
                 [800, { p: { lit: true }, g: { col: "#FF3B30", value: 0.8 } }], [800, { p: { lit: false }, g: { col: "#3D8BFD", value: 0.4 } }] ] } },
    td_drives: { where: "td.drives", demo: {
        items: { s: { kind: "screen", x: 20, y: 14, w: 260, h: 70 }, g: { kind: "gauge", x: 40, y: 18, w: 60, h: 60, value: 0.1 },
                 t: { kind: "card", x: 20, y: 110, w: 260, h: 4, text: "", col: "#323840" }, k: { kind: "card", x: 20, y: 106, w: 12, h: 12, text: "", col: "#FFFFFF" },
                 l: { kind: "label", x: 20, y: 132, text: "Redline sweep", o: 1 } },
        steps: [ [1400, { k: { x: 140 }, g: { value: 0.95 }, l: { text: "play" } }], [1200, { k: { x: 268 }, g: { value: 0.1 } }],
                 [800, { k: { x: 80 }, g: { value: 0.6 }, l: { text: "drag to scrub" } }], [600, { k: { x: 20 }, g: { value: 0.1 }, l: { text: "Redline sweep" } }] ] } },
    td_controls: { where: "td.controls", demo: {
        items: { p: { kind: "panel", x: 170, y: 0, w: 130, h: 170, col: "#1A1D22" }, k: { kind: "card", x: 180, y: 40, w: 110, h: 4, text: "", col: "#323840" },
                 n: { kind: "card", x: 180, y: 36, w: 12, h: 12, text: "", col: "#FFFFFF" }, s: { kind: "screen", x: 10, y: 40, w: 150, h: 60 },
                 g: { kind: "gauge", x: 20, y: 44, w: 52, h: 52, value: 0.05 }, l: { kind: "label", x: 180, y: 20, text: "Engine speed", o: 1 },
                 c: { kind: "cursor", x: 186, y: 42 } },
        steps: [ [1300, { n: { x: 270 }, c: { x: 276 }, g: { value: 0.9 } }], [1000, { n: { x: 180 }, c: { x: 186 }, g: { value: 0.05 } }] ] } },
    checks: { where: "td.checks", demo: {
        items: { a: { kind: "card", x: 30, y: 20, w: 240, h: 28, text: "FIX  Coolant: 2.1 mm high, under 2.6 mm", col: "#3A2326" },
                 b: { kind: "card", x: 30, y: 56, w: 240, h: 28, text: "WARNING  Night glare 18 %", col: "#3A3123" },
                 c: { kind: "card", x: 30, y: 92, w: 240, h: 28, text: "OK  Warning lamps not covered", col: "#20332A" },
                 l: { kind: "label", x: 30, y: 134, text: "FIX stops Save and Export", o: 1 } },
        steps: [ [1000, { a: { sel: true } }], [800, { a: { sel: false }, b: { sel: true }, l: { text: "WARNING is allowed" } }],
                 [800, { b: { sel: false }, l: { text: "FIX stops Save and Export" } }] ] } },
    newtheme: { where: "left.file", demo: {
        items: { d1: { kind: "card", x: 20, y: 14, w: 120, h: 22, text: "14 inch" }, d2: { kind: "card", x: 20, y: 42, w: 120, h: 22, text: "3840 x 1100" },
                 d3: { kind: "card", x: 20, y: 70, w: 120, h: 22, text: "Ember" }, s: { kind: "screen", x: 160, y: 50, w: 120, h: 34 },
                 l: { kind: "label", x: 160, y: 120, text: "the canvas follows", o: 1 } },
        steps: [ [900, { d1: { text: "10.1 inch" }, d2: { text: "1280 x 800" }, s: { x: 180, y: 30, w: 90, h: 56 } }],
                 [900, { d1: { text: "7 inch" }, d2: { text: "1024 x 600" }, s: { x: 190, y: 38, w: 70, h: 41 } }],
                 [900, { d1: { text: "14 inch" }, d2: { text: "3840 x 1100" }, s: { x: 160, y: 50, w: 120, h: 34 } }] ] } },
    library: { where: "left.file", demo: {
        items: { a: { kind: "card", x: 20, y: 16, w: 180, h: 24, text: "Night Run" }, b: { kind: "card", x: 20, y: 44, w: 180, h: 24, text: "Track Day" },
                 o: { kind: "chip", x: 210, y: 18, w: 70, h: 20, text: "Open", o: 0 }, d: { kind: "chip", x: 210, y: 44, w: 70, h: 20, text: "Duplicate", o: 0 },
                 c: { kind: "cursor", x: 100, y: 120 } },
        steps: [ [600, { c: { x: 100, y: 28 } }], [400, { c: { click: true }, a: { sel: true }, o: { o: 1 }, d: { o: 1 } }],
                 [900, { c: { click: false } }], [600, { a: { sel: false }, o: { o: 0 }, d: { o: 0 } }] ] } },
    screen: { where: "theme.for", demo: {
        items: { s: { kind: "screen", x: 30, y: 60, w: 240, h: 69 }, l: { kind: "label", x: 100, y: 140, text: "14in 3840 x 1100", o: 1 } },
        steps: [ [900, { s: { x: 90, y: 40, w: 120, h: 75 }, l: { text: "10.1in 1280 x 800" } }], [900, { s: { x: 30, y: 60, w: 240, h: 69 }, l: { text: "14in 3840 x 1100" } }] ] } },
    car: { where: "theme.for", demo: {
        items: scr({ g: { kind: "gauge", x: 110, y: 30, w: 80, h: 80, value: 0.1 }, l: { kind: "label", x: 90, y: 132, text: "Z4 E85: redline 6500", o: 1 } }),
        steps: [ [1200, { g: { value: 0.9, col: "#FF3B30" } }], [800, { g: { value: 0.1, col: "#3D8BFD" } }] ] } },
    export: { where: "left.file", demo: {
        items: { f: { kind: "card", x: 30, y: 60, w: 60, h: 40, text: ".fdc2theme" }, u: { kind: "card", x: 210, y: 55, w: 50, h: 50, text: "USB", col: "#2E343C" },
                 l: { kind: "label", x: 100, y: 130, text: "FDC2/themes on the stick", o: 1 } },
        steps: [ [1000, { f: { x: 205, y: 65, w: 60, h: 30, o: 0.8 } }], [600, { f: { o: 0 } }], [300, { f: { x: 30, y: 60, w: 60, h: 40, o: 1 } }] ] } }
}
// the zone picker shares the Layout tab demo
demos.zonepicker = { where: "right.tabs", demo: demos.tab_layout.demo }


// plugin trial: "where it is" pictures for the new Help entries (no animation yet)
demos["help"] = { where: "top.help" }
demos["showme"] = { where: "left.help" }
demos["openleft"] = { where: "left.edge" }
demos["openright"] = { where: "right.edge" }
demos["themename"] = { where: "top.name" }
demos["redo"] = { where: "top.history" }
demos["tab_theme"] = { where: "theme" }
demos["themefor"] = { where: "theme.for" }
demos["tab_design"] = { where: "right" }
demos["layerrow"] = { where: "layers" }
demos["layerup"] = { where: "layers" }
demos["layerdown"] = { where: "layers" }
demos["plainnums"] = { where: "right.tabs" }
demos["toolsfold"] = { where: "right.tools" }
demos["previewsize"] = { where: "right.tester" }
demos["matpattern"] = { where: "right.tabs" }
demos["fxcolours"] = { where: "right.tabs" }
demos["fuelfilter"] = { where: "left.parts" }
demos["files"] = { where: "left.file" }
demos["back"] = { where: "left.file" }
demos["details"] = { where: "left.file" }
demos["saveas"] = { where: "left.file" }
demos["autosave"] = { where: "left.file" }
demos["newprofile"] = { where: "left.file" }
demos["layerorder"] = { where: "layers" }
demos["nudge"] = { where: "right" }
demos["exactpos"] = { where: "right" }
demos["zonesdrag"] = { where: "right" }
demos["zonebig"] = { where: "right" }
demos["closeitem"] = { where: "right.tools" }
demos["tab_layout"] = { where: "right.tabs" }
demos["duplicate"] = { where: "right.tools" }
demos["copylook"] = { where: "right.tools" }
demos["lookall"] = { where: "right.tools" }
demos["resetitem"] = { where: "right.tools" }
demos["remove"] = { where: "right.tools" }
demos["shapepos"] = { where: "right" }
demos["resetdesign"] = { where: "right" }
demos["fxswitch"] = { where: "right" }
demos["patternamt"] = { where: "right" }
demos["keys"] = { where: "canvas" }
demos["contentsize"] = { where: "right" }
demos["cornerround"] = { where: "right" }
demos["shapesmooth"] = { where: "right" }
demos["ptsonscreen"] = { where: "canvas" }
demos["customshape"] = { where: "right" }
demos["colourshift"] = { where: "right" }
demos["pictureitem"] = { where: "right" }
demos["lineitem"] = { where: "right" }
demos["gaugepics"] = { where: "right" }
demos["diallayout"] = { where: "right" }
demos["segments"] = { where: "right" }
demos["horizon"] = { where: "right" }
demos["gradient"] = { where: "right" }
demos["patsize"] = { where: "right" }
demos["picplace"] = { where: "right" }
demos["addfile"] = { where: "left" }
demos["fxlayer"] = { where: "right" }
demos["partsfolder"] = { where: "left" }
demos["stepbar"] = { where: "right" }
demos["normallimits"] = { where: "right" }
demos["lampsitem"] = { where: "right" }
demos["controlsitem"] = { where: "right" }
demos["textitem"] = { where: "right" }
demos["cardbehind"] = { where: "right" }
demos["cardmatch"] = { where: "right" }
demos["owncolours"] = { where: "right" }
demos["colourset"] = { where: "theme" }
demos["colourslots"] = { where: "theme" }
demos["hexcode"] = { where: "right" }
demos["fadecolour"] = { where: "right" }
demos["fadeany"] = { where: "right" }
demos["td_sim"] = { where: "td.controls" }
demos["td_reset"] = { where: "td.controls" }
demos["td_play"] = { where: "td.drives" }
demos["td_rate"] = { where: "td.drives" }
demos["td_gear"] = { where: "td.controls" }
demos["td_ign"] = { where: "td.controls" }
demos["td_top"] = { where: "td.controls" }
demos["td_value"] = { where: "td.controls" }
demos["td_flag"] = { where: "td.controls" }
demos["td_wheel"] = { where: "td.controls" }
demos["td_carplay"] = { where: "td.controls" }
demos["td_result"] = { where: "td.checks" }
demos["fp_menu"] = { where: "top.preview" }
demos["fp_fold"] = { where: "top.preview" }
demos["fp_close"] = { where: "top.preview" }
function demoFor(id) { var d = demos[id]; return d && d.demo ? d.demo : null }
// an entry without a place of its own is where its group is
var groupWhere = { start: "", canvas: "canvas", parts: "left.parts", settings: "right.tabs", theme: "right.tabs", testdrive: "top.testdrive", files: "left.file", models: "left.file", items: "right.tabs" }
function whereFor(id, group) { var d = demos[id]; return d && d.where ? d.where : (groupWhere[group] || "") }

// S3g: the card's own settings (Card tab)
demos["cardglow"] = { where: "right.tabs" }
demos["cardstart"] = { where: "right.tabs" }
demos["cardpattern"] = { where: "right.tabs" }
demos["cardscreen"] = { where: "right.tabs" }
demos["cardsheen"] = { where: "right.tabs" }
demos["cardglass"] = { where: "right.tabs" }
demos["cardshade"] = { where: "right.tabs" }
demos["cardsweep"] = { where: "right.tabs" }
demos["cardtilt"] = { where: "right.tabs" }
demos["tiltmatch"] = { where: "right.tabs" }

// S3g: the car pages (File > Car)
demos["caradd"] = { where: "left.file" }
demos["caredit"] = { where: "left.file" }
demos["carlist"] = { where: "left.file" }

// S3h: the model widget's scene (Style tab)
demos["zcmodel"] = { where: "right.tabs" }
demos["zclook"] = { where: "right.tabs" }
demos["zcground"] = { where: "right.tabs" }
demos["zcedging"] = { where: "right.tabs" }
demos["zcprop"] = { where: "right.tabs" }
demos["zcside"] = { where: "right.tabs" }
demos["zcspacing"] = { where: "right.tabs" }
demos["zceffects"] = { where: "right.tabs" }

// S3k
function lights(n, lit, cols) {                  // a row of shift lights: the first lit ones in their colours
    var o = {}
    for (var i = 0; i < n; ++i) o["s" + i] = { col: i < lit ? cols(i / n) : "#2A2E35" }
    return o
}
function shcol(f) { return f < 0.6 ? "#33DD66" : (f < 0.85 ? "#FFB020" : "#FF3030") }
demos["shiftlights"] = { where: "right", demo: (function () {
    var items = scr({ l: { kind: "label", x: 90, y: 132, text: "revs rising", o: 1 } })
    for (var i = 0; i < 10; ++i) items["s" + i] = { kind: "swatch", x: 44 + i * 22, y: 60, w: 16, h: 16, col: "#2A2E35", r: 8 }
    var steps = []
    for (var k = 1; k <= 10; ++k) steps.push([220, lights(10, k, shcol)])
    var red = {}; for (var j = 0; j < 10; ++j) red["s" + j] = { col: "#FF2A1A" }
    red.l = { text: "shift point: they flash" }
    var off = lights(10, 0, shcol); off.l = { text: "shift point: they flash" }
    steps.push([300, red], [200, off], [300, red], [200, off], [300, red])
    var back = lights(10, 0, shcol); back.l = { text: "revs rising" }
    steps.push([600, back])
    return { items: items, steps: steps }
})() }
demos["shiftfill"] = { where: "right", demo: (function () {
    var items = scr({ l: { kind: "label", x: 90, y: 132, text: "from both ends", o: 1 } })
    for (var i = 0; i < 10; ++i) items["s" + i] = { kind: "swatch", x: 44 + i * 22, y: 60, w: 16, h: 16, col: "#2A2E35", r: 8 }
    var steps = []
    for (var k = 1; k <= 5; ++k) { var o = {}
        for (var q = 0; q < 10; ++q) { var st = Math.min(q, 9 - q); o["s" + q] = { col: st < k ? shcol(st / 5) : "#2A2E35" } }
        steps.push([300, o]) }
    var z = {}; for (var m = 0; m < 10; ++m) z["s" + m] = { col: "#2A2E35" }
    steps.push([700, z])
    return { items: items, steps: steps }
})() }
demos["shiftcolours"] = { where: "right" }
demos["shiftflash"] = { where: "right" }
demos["barup"] = { where: "right", demo: {
    items: scr({ a: { kind: "gauge", style: "bar", x: 70, y: 40, w: 160, h: 60, value: 0.6 }, l: { kind: "label", x: 100, y: 132, text: "lying down", o: 1 } }),
    steps: [ [900, { a: { value: 0.85 } }], [500, { a: { x: 120, y: 26, w: 60, h: 90, value: 0.3 }, l: { text: "Upright" } }], [900, { a: { value: 0.85 } }],
             [500, { a: { x: 70, y: 40, w: 160, h: 60, value: 0.6 }, l: { text: "lying down" } }] ] } }
demos["partlayer"] = { where: "right", demo: {
    items: scr({ p: { kind: "card", x: 90, y: 40, w: 90, h: 50, col: "#3A2466", text: "pattern" },
                 t: { kind: "card", x: 120, y: 56, w: 90, h: 50, col: "#FF7A1A", text: "text" },
                 l: { kind: "label", x: 96, y: 132, text: "text on top", o: 1 } }),
    steps: [ [900, {}], [500, { t: { x: 150 }, l: { text: "Send back" } }], [500, { t: { col: "#5A3A1A" } }], [700, { l: { text: "Bring forward" } }], [500, { t: { col: "#FF7A1A", x: 120 }, l: { text: "text on top" } }] ] } }
demos["btnsetup"] = { where: "right" }
demos["multisel"] = { where: "canvas", demo: {
    items: scr({ a: { kind: "card", x: 50, y: 50, w: 50, h: 36, col: "#3D8BFD", text: "A" }, b: { kind: "card", x: 120, y: 50, w: 50, h: 36, col: "#3D8BFD", text: "B" },
                 c: { kind: "cursor", x: 70, y: 70 }, l: { kind: "label", x: 100, y: 132, text: "click A", o: 1 } }),
    steps: [ [600, { c: { click: true } }], [300, { c: { click: false } }], [700, { c: { x: 140 }, l: { text: "Shift+click B" } }], [300, { c: { click: true } }],
             [800, { a: { x: 90 }, b: { x: 160 }, c: { x: 180 }, l: { text: "move both" } }], [500, { c: { click: false } }],
             [700, { a: { x: 50 }, b: { x: 120 }, c: { x: 70 }, l: { text: "click A" } }] ] } }
demos["zoom"] = { where: "canvas" }
demos["spacing"] = { where: "canvas", demo: {
    items: scr({ a: { kind: "card", x: 40, y: 50, w: 40, h: 36, text: "1" }, b: { kind: "card", x: 100, y: 50, w: 40, h: 36, text: "2" },
                 c: { kind: "card", x: 200, y: 50, w: 40, h: 36, text: "3" }, l: { kind: "label", x: 100, y: 132, text: "drag 3", o: 1 } }),
    steps: [ [900, { c: { x: 160 }, l: { text: "20 px  =  20 px (pink): snaps" } }], [900, {}], [600, { c: { x: 200 }, l: { text: "drag 3" } }] ] } }
demos["readspeed"] = { where: "right.tabs" }
demos["material"] = { where: "right" }
demos["cardrim"] = { where: "right" }
demos["cardfix"] = { where: "right" }
demos["cardlight"] = { where: "right" }
demos["zc_fixed"] = { where: "right" }
demos["zc_bend"] = { where: "right" }
demos["zc_wander"] = { where: "right" }
demos["madeof"] = { where: "right" }
demos["movement"] = { where: "right" }
demos["ownparts"] = { where: "right" }
demos["scene"] = { where: "right" }
demos["cog"] = { where: "right" }
demos["words"] = { where: "right" }
demos["menubutton"] = { where: "right" }
demos["menulook"] = { where: "right" }
demos["lettering"] = { where: "right" }

// the Model editor: opened from the File tab
demos["modeleditor"] = { where: "left.file", demo: {
    items: { ls: { kind: "panel", x: 0, y: 0, w: 62, h: 170, col: "#1A1D22" }, rp: { kind: "panel", x: 236, y: 0, w: 64, h: 170, col: "#1A1D22" },
             m1: { kind: "card", x: 8, y: 14, w: 46, h: 26, text: "Robot" }, m2: { kind: "card", x: 8, y: 46, w: 46, h: 26, text: "Car" },
             b: { kind: "card", x: 128, y: 44, w: 40, h: 58, col: "#5B6673", text: "body" }, h: { kind: "card", x: 138, y: 20, w: 20, h: 20, col: "#5B6673" },
             a: { kind: "card", x: 172, y: 46, w: 14, h: 48, col: "#5B6673", text: "" }, r: { kind: "card", x: 242, y: 30, w: 52, h: 26, text: "Arm", o: 0 },
             c: { kind: "cursor", x: 90, y: 110 }, l: { kind: "label", x: 76, y: 134, text: "1. open a model", o: 1 } },
    steps: [ [700, { c: { x: 34, y: 28 } }], [300, { c: { click: true }, m1: { sel: true } }], [700, { c: { click: false, x: 180, y: 70 }, l: { text: "2. click a part" } }],
             [300, { c: { click: true }, a: { sel: true, col: "#3D8BFD" }, r: { o: 1 } }], [800, { c: { click: false, x: 268, y: 44 }, l: { text: "3. say what it does" } }],
             [300, { c: { click: true }, r: { sel: true } }], [400, { c: { click: false }, a: { y: 36 }, l: { text: "4. try it" } }], [400, { a: { y: 52 } }], [400, { a: { y: 36 } }], [400, { a: { y: 46 } }] ] } }
demos["me_parent"] = { where: "left.file", demo: {
    items: { u: { kind: "card", x: 110, y: 34, w: 24, h: 46, col: "#3D8BFD", text: "arm" }, h: { kind: "card", x: 108, y: 84, w: 28, h: 22, col: "#FF7A1A", text: "hand" },
             l: { kind: "label", x: 84, y: 134, text: "not fixed: the hand stays", o: 1 } },
    steps: [ [800, { u: { x: 160 } }], [800, { u: { x: 110 } }], [300, { l: { text: "fixed to the arm: it goes along" } }], [800, { u: { x: 160 }, h: { x: 158 } }], [800, { u: { x: 110 }, h: { x: 108 } }] ] } }
demos["texturezip"] = { where: "right", demo: {
    items: { z: { kind: "card", x: 16, y: 56, w: 56, h: 40, col: "#6B5A2A", text: "wood.zip" }, f: { kind: "card", x: 116, y: 40, w: 70, h: 70, col: "#252A31", text: "materials" },
             k: { kind: "card", x: 214, y: 44, w: 70, h: 62, col: "#252A31", text: "card" }, l: { kind: "label", x: 84, y: 134, text: "drop the zip in", o: 1 } },
    steps: [ [900, { z: { x: 123, y: 55 } }], [500, { l: { text: "click its picture" }, z: { sel: true } }], [800, { k: { col: "#8A5A33", sel: true }, l: { text: "bumps, shine and all" } }], [900, {}] ] } }
