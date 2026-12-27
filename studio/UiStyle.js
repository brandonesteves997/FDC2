// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// FDC2 Studio look (S2; S3: more contrast). A desktop design-tool style, separate from the car's iDrive menus.
// Plugin trial: flat panels and buttons (the theme on the canvas is the only colour in the window), a three-step
// type scale, a 4 px spacing scale and one control height. Every Studio file takes its values from here.
var bg = "#0D1015"
var panel = "#171B22"
var panelTop = panel            // panels are flat now; kept so older code still finds a value
var panelBottom = panel
var panel2 = "#1F252F"
var row = "#28303C"
var hover = "#35404F"
var line = "#3C4757"
var text = "#F2F5F8"
var dim = "#B7C0CC"
var faint = "#8E99A9"           // trial: 4.6:1 on a row (was 3.9:1)
var accent = "#4C9AFF"
var accentHi = "#7DB6FF"
var accentDim = "#1F3E68"
var warn = "#F5B83D"
var danger = "#FF8A80"          // trial: lighter than the blue accent, so red and blue differ in brightness too (was #F0645A)
var ok = "#3DDC84"
var tipBg = "#2B3139"           // hover-tip bubble
var black = "#000000"           // the head-unit screen's own backdrop
var white = "#FFFFFF"           // knobs and handles
var canvas = "#090C11"          // the canvas backdrop (flat)
var canvasTop = canvas
var canvasBottom = canvas
var guide = "#FF2FD0"           // alignment guides on the canvas
var radius = 6
var tips = null                // the one hover-tip bubble (TipBubble.qml)
var lastTip = 0                 // when a hover tip last closed: the next one then comes at once (UiTip.qml)

// type: three sizes, one step apart you can see
var fsSmall = 12     // hints, notes, values
var fs = 14          // body text, controls
var fsLarge = 18     // panel titles
var fsHead = 13      // section headings: sentence case, bold

// spacing: a 4 px base
var sp1 = 4
var sp2 = 8
var sp3 = 12
var sp4 = 16
var sp6 = 24

// heights
var ctrlH = 32       // buttons, fields, drop-downs
var rowH = 36        // list rows, tabs, section heads

// S3e: the one button look for the whole Studio: no outline, a soft light fill that brightens on hover and press,
// the accent for the button that is on / the main action, and a red-tinted fill for removing things
var btn = "#1AFFFFFF"
var btnHover = "#2BFFFFFF"
var btnPress = "#40FFFFFF"
var btnDanger = "#24FF8A80"
var btnDangerHover = "#3DFF8A80"

// canvas overlays (tinted versions of the colours above; AARRGGBB)
var zoneLine = "#404C9AFF"      // zone outlines
var zoneText = "#904C9AFF"      // zone names
var selFill = "#1A4C9AFF"       // the selected item's box
var ghostFill = "#14FFFFFF"     // a part being dragged in
var ghostLine = "#B0FFFFFF"
