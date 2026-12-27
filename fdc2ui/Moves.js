// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// Movement (fx.mv): something an item does while you drive. { does, by, amt, rev }
var does = [ { k: "", n: "Holds still" }, { k: "spin", n: "Turns round and round" }, { k: "swing", n: "Swings with it" }, { k: "sway", n: "Rocks to and fro" }, { k: "slide", n: "Slides sideways" }, { k: "rise", n: "Moves up" },
             { k: "grow", n: "Grows" }, { k: "beat", n: "Beats" }, { k: "shake", n: "Shakes" }, { k: "fade", n: "Fades in" }, { k: "dim", n: "Fades out" } ]
var by = [ { k: "revs", n: "Revs" }, { k: "speed", n: "Speed" }, { k: "throttle", n: "Throttle" }, { k: "steer", n: "Steering" }, { k: "corner", n: "Cornering" }, { k: "push", n: "Braking and speeding up" },
           { k: "red", n: "Near the red line" }, { k: "music", n: "The music" }, { k: "always", n: "All the time" } ]
var wants = { revs: ["rpm"], red: ["rpm"], speed: ["speed"], throttle: ["throttle"], corner: ["speed"], push: ["speed"] }     // readings it needs (Speeds.js)
var ticks = ["spin", "sway", "beat", "shake"]          // these run a clock; the others only follow the reading
// the ones that go by themselves can also go all the time; the others need something to follow
function byFor(d) { return ticks.indexOf(d) >= 0 ? by : by.filter(function (b) { return b.k !== "always" }) }
function get(l, k) { for (var i = 0; i < l.length; ++i) if (l[i].k === k) return l[i]; return l[0] }
