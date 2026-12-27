// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// Where the sun is, from the device's clock: for the Model widget's lighting (sun by day, moon by night).
// No location is used: the longitude comes from the device's time zone (its standard offset, so summer time does not
// move noon) and the latitude is taken as 51° north (the UK and much of Europe; a few degrees either way barely shows).
// Returns { el: degrees above the horizon, az: degrees from south, + = west }.

function at(date, hourOverride) {
    var d = new Date(date.getTime())
    if (hourOverride !== undefined && hourOverride >= 0) {              // the Studio's "Time of day"
        d.setHours(Math.floor(hourOverride), Math.round((hourOverride % 1) * 60), 0, 0)
    }
    var jan = new Date(d.getFullYear(), 0, 1).getTimezoneOffset(), jul = new Date(d.getFullYear(), 6, 1).getTimezoneOffset()
    var stdOffsetH = -Math.max(jan, jul) / 60                           // hours ahead of UTC without summer time
    var lon = stdOffsetH * 15, lat = 51 * Math.PI / 180
    var start = new Date(d.getFullYear(), 0, 0)
    var day = Math.floor((d - start) / 86400000)
    var decl = -23.44 * Math.cos(2 * Math.PI / 365 * (day + 10)) * Math.PI / 180
    var utcH = d.getUTCHours() + d.getUTCMinutes() / 60
    var solarH = utcH + lon / 15
    var ha = (solarH - 12) * 15 * Math.PI / 180
    var el = Math.asin(Math.sin(lat) * Math.sin(decl) + Math.cos(lat) * Math.cos(decl) * Math.cos(ha))
    var az = Math.atan2(Math.sin(ha), Math.cos(ha) * Math.sin(lat) - Math.tan(decl) * Math.cos(lat))
    return { el: el * 180 / Math.PI, az: az * 180 / Math.PI }
}

// 0 at night .. 1 in full day, with a soft change through twilight (sun 6° below to 8° above the horizon)
function dayAmount(el) { return Math.max(0, Math.min(1, (el + 6) / 14)) }
