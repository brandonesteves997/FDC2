// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Made.js" as Made
import "Materials.js" as Mat

// A drawing inside an item (a ring, a bar, the numbers) made of a material (Made.js > ink). The drawing gives the shape, and its
// light and dark: lit and unlit, warnings and a colour sweep go on working. Nothing is made for an item that does not use it.
Loader {
    id: mi
    property var cfg: ({})
    property string piece: ""
    property Item mask: null
    readonly property var o: Made.of(cfg, piece)
    readonly property color colour: { var c = (cfg.palette || "") !== "" && cfg.cols ? cfg.cols["mo_" + piece] : undefined, d = o ? Mat.get(o.mat || "") : null
                                      return c !== undefined ? c : o && o.mat_col ? o.mat_col : d ? d.col : "#FFFFFF" }
    active: o !== null && (o.mat || "") !== "" && mask !== null && Config.shaderMask && width > 3 && height > 3
    enabled: false
    sourceComponent: Component { MaterialCard { mask: mi.mask; fx: mi.o || ({}); col: mi.colour; ink: true; inkCol: Mat.num(mi.o || ({}), "ink", 0.5) } }
}
