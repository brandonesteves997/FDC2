// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
// The Model editor's words: what a part can follow, what it can do, and ready-made set-ups. What it means to the drawing: ZcBehaviour.js evalDoes

// u: its unit, lo .. hi: its usual range, step; way: goes both ways (left and right)
var follows = [
    { k: "speed", n: "Road speed", u: "mph", lo: 0, hi: 120, step: 5 }, { k: "rpm", n: "Engine revs", u: "rpm", lo: 0, hi: 7000, step: 250 }, { k: "throttle", n: "Accelerator", u: "%", lo: 0, hi: 100, step: 5 },
    { k: "brake", n: "Braking" }, { k: "steer", n: "Steering", way: true }, { k: "lean", n: "Leaning in bends", way: true }, { k: "yaw", n: "Turning into bends", way: true }, { k: "pitch", n: "Speeding up and slowing down", way: true },
    { k: "running", n: "Engine running" }, { k: "lights", n: "Headlights" }, { k: "highbeam", n: "High beam" }, { k: "fog", n: "Fog light" }, { k: "left", n: "Left indicator" }, { k: "right", n: "Right indicator" }, { k: "reverse", n: "Reverse gear" },
    { k: "handbrake", n: "Handbrake" }, { k: "roof", n: "Folding roof" }, { k: "doors", n: "Any door open" }, { k: "doorleft", n: "Left door" }, { k: "doorright", n: "Right door" }, { k: "locked", n: "Car locked" },
    { k: "coolant", n: "Engine temperature", u: "°C", lo: 40, hi: 120, step: 5 }, { k: "oil", n: "Oil temperature", u: "°C", lo: 40, hi: 140, step: 5 }, { k: "fuel", n: "Fuel level", u: "%", lo: 0, hi: 100, step: 5 },
    { k: "boost", n: "Boost pressure", u: "bar", lo: 0, hi: 1.5, step: 0.1 }, { k: "parking", n: "Parking sensors" }, { k: "sport", n: "Sport mode" }, { k: "cruise", n: "Cruise control" }, { k: "dsc", n: "DSC working" }, { k: "dscoff", n: "DSC off" }, { k: "night", n: "Night (dash lights on)" } ]
// std: what a new one starts as; lo .. hi, step, u: its Amount slider; axis: the choice of ways; aname: what the amount is called
var turnWays = [{ k: "0", n: "Forwards and back" }, { k: "1", n: "Left and right" }, { k: "2", n: "Side to side" }]
var does = [
    { k: "turn", n: "Turns", tip: "Turns as far as the value goes, and back again", std: { axis: 0, amount: 30 }, aname: "How far", lo: -180, hi: 180, step: 1, u: "°", axis: turnWays },
    { k: "swing", n: "Swings", tip: "Goes back and forth, further as the value rises", std: { axis: 0, amount: 30, rate: 1.5 }, aname: "How far", lo: 0, hi: 120, step: 1, u: "°", axis: turnWays },
    { k: "spin", n: "Spins", tip: "Keeps turning, faster as the value rises", std: { axis: 2, amount: 4 }, aname: "Turns a second", lo: -30, hi: 30, step: 0.5, u: "", axis: [{ k: "0", n: "Like a wheel" }, { k: "1", n: "Like a top" }, { k: "2", n: "Like a propeller" }] },
    { k: "move", n: "Moves", tip: "Slides as the value rises, and back again", std: { axis: 1, amount: 0.2 }, aname: "How far", lo: -2, hi: 2, step: 0.02, u: "m", axis: [{ k: "0", n: "Sideways" }, { k: "1", n: "Up" }, { k: "2", n: "Forwards" }] },
    { k: "grow", n: "Grows", tip: "Gets bigger as the value rises", std: { axis: 3, base: 1, amount: 1.5 }, aname: "Size at full", lo: 0, hi: 4, step: 0.05, u: "×", axis: [{ k: "3", n: "All round" }, { k: "2", n: "Longer" }, { k: "1", n: "Taller" }, { k: "0", n: "Wider" }] },
    { k: "glow", n: "Lights up", tip: "Glows in its own colour", std: { amount: 1 }, aname: "How bright", lo: 0, hi: 2, step: 0.05, u: "×" },
    { k: "colour", n: "Changes colour", tip: "Fades to another colour as the value rises", std: { colour: "#FF3B30" } },
    { k: "show", n: "Appears", tip: "Only there past half way", std: {} },
    { k: "hide", n: "Disappears", tip: "Gone past half way", std: {} } ]
function follow(k) { return follows.filter(function (f) { return f.k === k })[0] || follows[0] }
function act(k) { return does.filter(function (d) { return d.k === k })[0] || does[0] }
function fresh(k, f) { var d = act(k), o = { follow: f || "speed" }; o["do"] = d.k; for (var x in d.std) o[x] = d.std[x]; return o }
function sentence(d) { return act(d["do"]).n + " with " + follow(d.follow).n.toLowerCase() }

// ready-made: one press sets the part up, everything can still be changed after. at: where it should turn (see pivotAt)
var presets = [
    { k: "fan", n: "Fan or propeller", s: "Spins with the revs", at: "mid", does: [{ follow: "rpm", "do": "spin", axis: 2, amount: 6 }] },
    { k: "wheel", n: "Rolling wheel", s: "Rolls with the speed", at: "mid", does: [{ follow: "speed", "do": "spin", axis: 0, amount: 8 }] },
    { k: "flame", n: "Flame or thruster", s: "Grows and glows with the throttle", at: "front", does: [{ follow: "throttle", "do": "grow", axis: 2, base: 0.15, amount: 1.3 }, { follow: "throttle", "do": "glow", amount: 1.4 }] },
    { k: "brake", n: "Brake light", s: "Lights up when braking", at: "mid", does: [{ follow: "brake", "do": "glow", amount: 1.5 }] },
    { k: "arm", n: "Arm or leg", s: "Swings back and forth as you go faster", at: "top", does: [{ follow: "speed", "do": "swing", axis: 0, amount: 35, rate: 1.6, offset: 0 }] },
    { k: "arm2", n: "The other arm or leg", s: "The same, half a beat behind", at: "top", does: [{ follow: "speed", "do": "swing", axis: 0, amount: 35, rate: 1.6, offset: 0.5 }] },
    { k: "head", n: "Head", s: "Looks into the bend with the steering", at: "bottom", does: [{ follow: "steer", "do": "turn", axis: 1, amount: -35 }] },
    { k: "wing", n: "Rear wing", s: "Rises above 50 mph, tips up under braking", at: "bottom", does: [{ follow: "speed", "do": "move", axis: 1, amount: 0.12, from: 50, to: 70 }, { follow: "brake", "do": "turn", axis: 0, amount: 25 }] },
    { k: "door", n: "Door", s: "Opens with the car's right door", at: "front", does: [{ follow: "doorright", "do": "turn", axis: 1, amount: 60 }] },
    { k: "hot", n: "Hot metal", s: "Turns red as the engine warms", at: "mid", does: [{ follow: "coolant", "do": "colour", colour: "#FF3B10", from: 80, to: 115 }, { follow: "coolant", "do": "glow", amount: 0.8, from: 95, to: 115 }] } ]
// where a part turns: a spot on the box round it (lo, hi)
var spots = [{ k: "mid", n: "Middle" }, { k: "top", n: "Top" }, { k: "bottom", n: "Bottom" }, { k: "front", n: "Front" }, { k: "back", n: "Back" }, { k: "left", n: "Left" }, { k: "right", n: "Right" }]
function pivotAt(z, k) {
    var m = [0, 1, 2].map(function (i) { return (z.lo[i] + z.hi[i]) / 2 })
    if (k === "top") m[1] = z.hi[1]; else if (k === "bottom") m[1] = z.lo[1]; else if (k === "front") m[2] = z.hi[2]; else if (k === "back") m[2] = z.lo[2]; else if (k === "left") m[0] = z.hi[0]; else if (k === "right") m[0] = z.lo[0]
    return m.map(function (x) { return Math.round(x * 1000) / 1000 })
}
var wheels = [{ k: "", n: "No" }, { k: "fl", n: "Front left" }, { k: "fr", n: "Front right" }, { k: "rl", n: "Rear left" }, { k: "rr", n: "Rear right" }]

// the test values as ZCar.qml would give them
var span = { speed: [0, 120], rpm: [0, 7000], throttle: [0, 100], boost: [0, 1.5], coolant: [40, 120], oil: [40, 140], fuel: [0, 100] }
var both = { steer: 1, yaw: 1, lean: 1, pitch: 1 }
function level(raw, name, r) {
    if (both[name]) { var full = r && r.to !== undefined && Number(r.to) !== 0 ? Math.abs(Number(r.to)) : 1; return Math.max(-1, Math.min(1, raw / full)) }
    var u = span[name] || [0, 1], a = r && r.from !== undefined ? Number(r.from) : u[0], b = r && r.to !== undefined ? Number(r.to) : u[1]
    return a === b ? (raw >= b ? 1 : 0) : Math.max(0, Math.min(1, (raw - a) / (b - a)))
}

// a part's name as it reads best: "uarm_l" -> "Upper arm, left" (its real name is not changed)
var short = { uarm: "upper arm", farm: "forearm", thigh: "thigh", shin: "shin", armr: "arm, right", arml: "arm, left", legr: "leg, right", legl: "leg, left", shinr: "shin, right", shinl: "shin, left" }
function nice(n) {
    var w = ("" + n).split(/[_ ]+/).filter(function (x) { return x !== "" }), side = "", t = w[w.length - 1]
    if (w.length > 1 && /^(l|r|left|right)$/i.test(t) && ("" + n).indexOf("_") > 0) { side = /^l/i.test(t) ? ", left" : ", right"; w.pop() }
    var o = w.map(function (x) { return short[x] || x }).join(" ") + side
    return o.charAt(0).toUpperCase() + o.slice(1)
}
