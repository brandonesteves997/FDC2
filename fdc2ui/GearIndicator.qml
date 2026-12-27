// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Gear indicator. The car does not report its gear, so this is ESTIMATED from engine speed and road speed
// (rpm per km/h compared with each gear). N below walking pace, R when reverse is on. The ratio table sits in `ratios`.
WidgetBase {
    id: gi
    // rpm per km/h in gears 1 to 6 (approximate for a 2.5i 6-speed manual on 225/45 R17; tune here if it reads wrong)
    readonly property var ratios: [123, 72.7, 48.5, 36.2, 29.2, 24.2]
    readonly property real kmh: Vehicle.speedMph * 1.609344
    readonly property string gear: {
        if (Vehicle.canStale) return "-"
        if (Vehicle.reverse) return "R"
        if (kmh < 3 || Vehicle.rpm < 500) return "N"
        var k = Vehicle.rpm / kmh, best = 0, bd = 1e9
        for (var i = 0; i < ratios.length; ++i) {
            var d = Math.abs(Math.log(k / ratios[i]))
            if (d < bd) { bd = d; best = i }
        }
        return "" + (best + 1)
    }
    FitText {
        x: 0; y: gi.height * 0.04; width: gi.width; height: gi.height * 0.72
        horizontalAlignment: Text.AlignHCenter
        font.bold: true
        text: gi.gear
        color: gi.gear === "R" ? gi.redZone : gi.dialText
    }
    FitText {
        x: 0; y: gi.height * 0.78; width: gi.width; height: gi.height * 0.16
        horizontalAlignment: Text.AlignHCenter
        text: "GEAR  (estimated)"
        color: gi.dimText
    }
}
