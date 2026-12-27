// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The warning lamps' grid (TellTales.qml): the rows and columns that give n lamps the biggest size in a w x h box.
// fw, fh: each look's room round a lamp (a tile, a halo, a bar underneath) as a share of the lamp; gap between lamps.
// Kept out of TellTales.qml on purpose: Qt 6.12's QML compiler (qmlcachegen) crashes compiling this loop inside a
// binding there (QQmlJSLookupSignaturesRecorder), which stopped the Android build.
function fit(n, w, h, fw, fh, gap) {
    var best = { s: 4, cols: n, rows: 1 }
    for (var r = 1; r <= n; ++r) {
        var c = Math.ceil(n / r)
        if (r > 1 && Math.ceil(n / (r - 1)) === c) continue
        var sz = Math.min(w * 0.96 / (c * fw + (c - 1) * gap), h * 0.92 / (r * fh + (r - 1) * gap))
        if (sz > best.s) best = { s: sz, cols: c, rows: r }
    }
    return best
}
// all in one line: across, or down
function straight(n, w, h, fw, fh, gap, down) {
    var c = down ? 1 : n, r = down ? n : 1
    return { s: Math.max(4, Math.min(w * 0.96 / (c * fw + (c - 1) * gap), h * 0.92 / (r * fh + (r - 1) * gap))), cols: c, rows: r }
}
