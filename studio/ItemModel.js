// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
.pragma library
.import "qrc:/FDC2/ZcSlots.js" as Z
.import "qrc:/FDC2/VolDefaults.js" as VL
.import "qrc:/FDC2/PlayerDefaults.js" as PL
.import "qrc:/FDC2/PartKit.js" as Kit
.import "qrc:/FDC2/Materials.js" as Mat
.import "qrc:/FDC2/Scenes.js" as Scenes
.import "qrc:/FDC2/Cogs.js" as Cogs
.import "qrc:/FDC2/Made.js" as Made
.import "qrc:/FDC2/MenuLook.js" as ML
// FDC2 Studio item model (S2): what can be placed, which settings each item has, and the rules that keep
// every option relevant to the item being edited. Pure functions over an item's settings
// ({ type, style, cluster, lim, txt, shape, ... } as LayoutManager.currentShapes() returns them), so the
// Studio's panels never show an option that changes nothing.
// The rules mirror the shared library's drawing code (Gauge.qml) and the in-car editor they replace.

// ------------------------------------------------------------------ what can be placed
var names = { rpm: "RPM", speed: "Speed", coolant: "Coolant", oil: "Oil", fuel: "Fuel", volt: "Battery", throttle: "Throttle",
              clock: "Clock", obc: "Trip info", lamps: "Lamps", roof: "Roof and windows", zcar: "Model", custom: "Widget", carplay: "App window",
              volume: "Volume", music: "Music player", gforce: "G-force", visual: "Visualiser", laptimer: "Lap timer", gear: "Gear", controls: "Controls",
              scene: "Moving scene", cog: "Cog wheel", label: "Words", menu: "Menu button",
              boost: "Boost", shape: "Shape", camera: "Camera",
              iat: "Intake air", maf: "Airflow", baro: "Outside pressure", load: "Engine load", timing: "Ignition timing",
              runtime: "Run time", stft: "Short fuel trim", ltft: "Long fuel trim", o2: "O2 sensor", fuelp: "Fuel pressure",
              dtc: "Fault codes",
              fuelrate: "Fuel rate", lambdacmd: "Lambda target", lambda: "Lambda", pedal: "Accelerator pedal",
              torque: "Engine torque", milkm: "Distance, light on", cat: "Catalyst temp", egt: "Exhaust temp",
              dpfp: "DPF pressure", dpft: "DPF temp", rail: "Rail pressure", egr: "EGR", boostcmd: "Boost target" }

// S3m: OBD-II readings (any car, through an OBD adapter); the CAN bus does not give these
var obdGaugeTypes = ["iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp",
                     "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd"]      // S3n: EOBD extras
// readings only one kind of engine has: the spark and the petrol fuel system, or the diesel soot filter
var petrolOnly = ["timing", "stft", "ltft", "o2", "fuelp"], dieselOnly = ["dpfp", "dpft"]
function onFuel(p, f) { return (f === "d" ? petrolOnly : dieselOnly).indexOf(p.type) < 0 }
var dieselTypes = ["dpfp", "dpft", "egr", "boostcmd"]
var gaugeTypes = ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle", "boost"].concat(obdGaugeTypes)
function isGauge(t) { return gaugeTypes.indexOf(t) >= 0 }
var singleTypes = ["carplay"]           // S3v: every other item can be on the screen more than once, each with its own settings

// The Parts page: one drop-down for each kind of thing a part shows, and one switch for where the car data comes from
var partGroupList = [
    { k: "engine", n: "Engine",            h: "Revs, throttle, load, airflow, battery" },
    { k: "trip",   n: "Speed and trip",    h: "Speed, gear, clock, trip, lap times" },
    { k: "fuel",   n: "Fuel",              h: "Level, use, trims, lambda" },
    { k: "temp",   n: "Temperatures",      h: "Coolant, oil, intake, exhaust" },
    { k: "press",  n: "Pressures",         h: "Boost, fuel, rail, outside air" },
    { k: "lamps",  n: "Lamps and faults",  h: "Warning lamps, indicators, fault codes" },
    { k: "mine",   n: "Your gauges",       h: "Gauges you saved" },
    { k: "widgets", n: "Widgets",          h: "3D model, moving scene, cog, G-force, yours" },
    { k: "media",  n: "Media and controls", h: "App window, music, volume, buttons, menu" },
    { k: "shapes", n: "Shapes and lines",  h: "Cards, panels, frames, words" },
    { k: "pictures", n: "Pictures",        h: "From your pictures folder" } ]
var groupOfType = {
    rpm: "engine", throttle: "engine", pedal: "engine", load: "engine", torque: "engine", timing: "engine", maf: "engine", volt: "engine", runtime: "engine", egr: "engine",
    speed: "trip", gear: "trip", obc: "trip", clock: "trip", laptimer: "trip", milkm: "trip",
    fuel: "fuel", fuelrate: "fuel", stft: "fuel", ltft: "fuel", o2: "fuel", lambda: "fuel", lambdacmd: "fuel",
    coolant: "temp", oil: "temp", iat: "temp", cat: "temp", egt: "temp", dpft: "temp",
    boost: "press", boostcmd: "press", fuelp: "press", rail: "press", baro: "press", dpfp: "press",
    lamps: "lamps", dtc: "lamps", zcar: "widgets", gforce: "widgets", visual: "widgets", scene: "widgets", cog: "widgets", label: "shapes", custom: "widgets", camera: "media",
    carplay: "media", volume: "media", music: "media", controls: "media", menu: "media", shape: "shapes", line: "shapes", picture: "pictures" }
// how a gauge looks when it is first added (and in its thumbnail): each reading starts with a face that suits it, so no
// two in a group look the same. Everything can be changed in the Style tab.
var stockLook = {
    speed: ["dial", { dialv: "arc" }], coolant: ["bar", {}], oil: ["dial", { dialv: "twin" }], fuel: ["bar", { barv: "blocks" }],
    volt: ["digital", {}], throttle: ["bar", { barv: "slant" }], pedal: ["bar", { barv: "ramp" }], load: ["dial", { dialv: "arc" }],
    torque: ["dial", { dialv: "wing" }], timing: ["dial", { dialv: "step" }], maf: ["spark", {}], egr: ["minimal", {}],
    fuelrate: ["dial", { dialv: "arc" }], stft: ["bar", { barv: "line" }], ltft: ["minimal", {}], o2: ["spark", {}],
    lambda: ["dial", {}], lambdacmd: ["digital", {}], iat: ["minimal", {}], cat: ["bar", { barv: "ramp" }], egt: ["dial", {}],
    dpft: ["digital", {}], boost: ["dial", { dialv: "wing" }], boostcmd: ["dial", { dialv: "arc" }], fuelp: ["bar", { barv: "blocks" }],
    rail: ["dial", {}], baro: ["digital", {}], dpfp: ["bar", { barv: "line" }] }

// every card in the parts gallery: what it adds (type + starting settings) and the words search matches
var parts = [
    { id: "rpm", type: "rpm", cat: "gauges", n: "RPM", h: "Engine speed", kw: "rev tacho tachometer engine" },
    { id: "speed", type: "speed", cat: "gauges", n: "Speed", h: "Road speed", kw: "speedo speedometer mph kmh" },
    { id: "coolant", type: "coolant", cat: "gauges", n: "Coolant", h: "Coolant temperature", kw: "water temp temperature" },
    { id: "oil", type: "oil", cat: "gauges", n: "Oil", h: "Oil temperature", kw: "oil temp temperature" },
    { id: "fuel", type: "fuel", cat: "gauges", n: "Fuel", h: "Fuel level", kw: "petrol tank" },
    { id: "volt", type: "volt", cat: "gauges", n: "Battery", h: "Battery voltage", kw: "volt voltage" },
    { id: "throttle", type: "throttle", cat: "gauges", n: "Throttle", h: "Throttle position", kw: "pedal accelerator" },
    { id: "shiftlights", type: "rpm", style: "shift", cat: "gauges", n: "Shift lights", h: "A strip of shift lights driven by the rpm", kw: "shift light lights leds strip rev limiter f1 race",
      cluster: { shift: "leds" }, txt: { val: false, lab: false } },          // S3k
    { id: "boost", type: "boost", cat: "gauges", n: "Boost", h: "Boost or vacuum (add-on sensor), psi or bar", kw: "turbo supercharger boost vacuum psi bar pressure manifold" },
    // S3m: OBD-II readings: the same gauge styles as every other gauge
    { id: "iat", type: "iat", cat: "gauges", n: "Intake air", h: "Intake air temperature (OBD)", kw: "obd intake air temperature iat" },
    { id: "maf", type: "maf", cat: "gauges", n: "Airflow", h: "Airflow sensor, grams a second (OBD)", kw: "obd maf airflow mass air flow" },
    { id: "baro", type: "baro", cat: "gauges", n: "Outside pressure", h: "Outside air pressure (OBD)", kw: "obd barometric pressure baro altitude" },
    { id: "load", type: "load", cat: "gauges", n: "Engine load", h: "How hard the engine is working (OBD)", kw: "obd engine load" },
    { id: "timing", type: "timing", cat: "gauges", n: "Ignition timing", h: "Spark advance, degrees (OBD)", kw: "obd ignition timing advance spark" },
    { id: "runtime", type: "runtime", cat: "gauges", n: "Run time", h: "Minutes since the engine started (OBD)", kw: "obd run time engine running minutes", style: "digital" },
    { id: "stft", type: "stft", cat: "gauges", n: "Short fuel trim", h: "Short-term fuel trim, bank 1 (OBD)", kw: "obd fuel trim stft short term lean rich" },
    { id: "ltft", type: "ltft", cat: "gauges", n: "Long fuel trim", h: "Long-term fuel trim, bank 1 (OBD)", kw: "obd fuel trim ltft long term lean rich" },
    { id: "o2", type: "o2", cat: "gauges", n: "O2 sensor", h: "First O2 sensor voltage (OBD)", kw: "obd o2 oxygen lambda sensor" },
    { id: "fuelp", type: "fuelp", cat: "gauges", n: "Fuel pressure", h: "Fuel pressure, kPa (OBD)", kw: "obd fuel pressure rail" },
    // S3n: the European-standard (EOBD) extras
    { id: "fuelrate", type: "fuelrate", cat: "gauges", n: "Fuel rate", h: "Fuel used, litres an hour (OBD)", kw: "obd eobd fuel rate consumption litres hour" },
    { id: "lambdacmd", type: "lambdacmd", cat: "gauges", n: "Lambda target", h: "The air-fuel mixture the engine aims for (OBD)", kw: "obd eobd lambda commanded equivalence afr air fuel target" },
    { id: "lambda", type: "lambda", cat: "gauges", n: "Lambda", h: "Wideband O2 sensor, air-fuel mixture (OBD)", kw: "obd eobd lambda wideband afr air fuel ratio" },
    { id: "pedal", type: "pedal", cat: "gauges", n: "Accelerator pedal", h: "How far the pedal is pressed (OBD)", kw: "obd eobd accelerator pedal position" },
    { id: "torque", type: "torque", cat: "gauges", n: "Engine torque", h: "Torque, % of the engine's most (OBD)", kw: "obd eobd torque engine" },
    { id: "milkm", type: "milkm", cat: "gauges", n: "Distance, light on", h: "Driven with the engine light on (OBD)", kw: "obd eobd distance mil engine light", style: "digital" },
    { id: "cat", type: "cat", cat: "gauges", n: "Catalyst temp", h: "Catalytic converter temperature (OBD)", kw: "obd eobd catalyst catalytic converter temperature" },
    { id: "egt", type: "egt", cat: "gauges", n: "Exhaust temp", h: "Exhaust gas temperature (OBD)", kw: "obd eobd egt exhaust gas temperature" },
    { id: "dpfp", type: "dpfp", cat: "gauges", n: "DPF pressure", h: "Diesel particulate filter pressure: rises as soot builds up (OBD)", kw: "obd eobd diesel dpf soot particulate filter pressure" },
    { id: "dpft", type: "dpft", cat: "gauges", n: "DPF temp", h: "Diesel particulate filter temperature (OBD)", kw: "obd eobd diesel dpf particulate filter temperature regen" },
    { id: "rail", type: "rail", cat: "gauges", n: "Rail pressure", h: "Fuel rail pressure, bar (OBD)", kw: "obd eobd diesel rail pressure common direct injection" },
    { id: "egr", type: "egr", cat: "gauges", n: "EGR", h: "Exhaust gas recirculation, % open (OBD)", kw: "obd eobd diesel egr exhaust gas recirculation" },
    { id: "boostcmd", type: "boostcmd", cat: "gauges", n: "Boost target", h: "The boost the engine asks the turbo for (OBD)", kw: "obd eobd diesel turbo boost target commanded" },
    { id: "dtc", type: "dtc", cat: "info", n: "Fault codes", h: "Engine light codes with their meaning; tap to read, hold to clear (OBD)", kw: "obd fault codes dtc engine light check engine mil diagnostic" },
    { id: "lmp_all", type: "lamps", cat: "lamps", n: "All lamps", h: "Every lamp in one row", kw: "warning tell tale telltale", cluster: { group: "all", look: "oem", show: "always" } },
    { id: "lmp_signals", type: "lamps", cat: "lamps", n: "Indicator lamps", h: "Left, hazard, right", kw: "turn signal indicator hazard", cluster: { group: "signals", look: "oem", show: "always" } },
    { id: "lmp_lights", type: "lamps", cat: "lamps", n: "Light lamps", h: "Low beam, high beam, fog", kw: "headlight beam fog", cluster: { group: "lights", look: "oem", show: "always" } },
    { id: "lmp_warn", type: "lamps", cat: "lamps", n: "Warning lamps", h: "Handbrake, brake, engine, DSC", kw: "warning engine brake dsc", cluster: { group: "warn", look: "oem", show: "always" } },
    { id: "lmp_status", type: "lamps", cat: "lamps", n: "Status lamps", h: "Sport, cruise, doors, lock, reverse", kw: "sport cruise door lock reverse", cluster: { group: "status", look: "oem", show: "always" } },
    { id: "lmp_one", type: "lamps", cat: "lamps", n: "Single lamp", h: "One lamp of your choice", kw: "one lamp", cluster: { group: "one", lamp: "left", look: "oem", show: "always" } },
    { id: "zcar", type: "zcar", cat: "car", n: "Model", h: "A 3D model (the Ronin as standard) driving along a road, reacting to the car", cluster: { zc_model: "folder:ronin" }, kw: "widget car ronin 3d model scene road wireframe hologram fdc2" },
    { id: "gforce", type: "gforce", cat: "car", n: "G-force", h: "G-force circle (estimated)", kw: "widget g meter g-meter cornering" },
    { id: "visual", type: "visual", cat: "car", n: "Music visualiser", h: "Moves with the music: bars, lines, a terrain or a sphere, flat or in 3D", kw: "widget music audio sound visualiser visualizer spectrum equaliser equalizer bars wave terrain sphere" },
    { id: "scene", type: "scene", cat: "widgets", n: "Moving scene", h: "A city, tunnel, night road, deep space and more that moves with your speed; goes behind everything", kw: "widget background scene moving animated city neon tunnel road space stars warp aurora northern lights grid rain live wallpaper",
      cluster: { sc: "city" } },
    { id: "cog", type: "cog", cat: "widgets", n: "Cog wheel", h: "A metal cog, turbine, brake disc or watch balance that turns with the engine", kw: "widget cog gear wheel teeth clockwork watch steampunk turbine fan brake disc balance mechanical spin",
      cluster: { cg_style: "spoke" } },
    { id: "clock", type: "clock", cat: "info", n: "Clock", h: "Time and date", kw: "time date" },
    { id: "obc", type: "obc", cat: "info", n: "Trip info", h: "Distance, time, average, fuel used and range", kw: "trip computer obc range mpg" },
    { id: "laptimer", type: "laptimer", cat: "info", n: "Lap timer", h: "Tap start and stop, double tap resets", kw: "lap timer stopwatch track" },
    { id: "gear", type: "gear", cat: "info", n: "Gear", h: "The gear you are in, worked out from revs and speed", kw: "gear indicator" },
    { id: "carplay", type: "carplay", cat: "media", n: "App window", h: "Where the device's apps show: Maps, music, anything", kw: "app window apps screen phone maps carplay android auto media" },
    { id: "music", type: "music", cat: "media", n: "Music player", h: "What is playing: cover, song, scrub bar, play, pause and skip, in nine styles you can take apart",
      kw: "music player song track album cover art spotify play pause skip next previous scrub seek vinyl record cassette tape now playing media" },
    { id: "volume", type: "volume", cat: "media", n: "Volume", h: "The volume as a bar, slider, blocks, knob, ring and more, with mute and - and + if you want them", kw: "sound audio volume mute knob slider ring loud" },
    { id: "camera", type: "camera", cat: "media", n: "Reverse camera", h: "The rear camera picture, in seven styles", kw: "camera reverse rear parking video" },
    // S3o: one Buttons part: any buttons (roof, windows, volume, brightness, climate, camera, Android, apps), any mix
    { id: "ctl_buttons", type: "controls", cat: "controls", n: "Buttons", h: "A tray of buttons: roof, windows, volume, climate, camera, Android, apps, FDC2's menu ... pick them in Style",
      kw: "menu button hamburger settings side panel sheet drawer buttons button tray controls roof window volume mute brightness climate fan ac camera android back home recent full screen apps favourites launcher",
      cluster: { group: "android", variant: "full", look: "oem", buttons: ["aback", "ahome", "afull"] } },
    // S3v: the apps tray: every app on the device, in the theme's button look. Always showing in its own space, or
    // one button that opens it out like a sub menu (Style tab > Apps tray > Opens from a button)
    { id: "ctl_allapps", type: "controls", cat: "controls", n: "Apps tray", h: "Every app on the device in your button look: a grid, or one button that opens it (Style tab)",
      kw: "apps all apps tray drawer launcher grid list android menu button",
      cluster: { group: "android", variant: "full", look: "glass", tray: true, at_mode: "grid" } }
]
// S3: plain shapes (a card on its own, no gauge in it), one card each in the Shapes group
var shapeParts = []
// S3g: a Line item (start and end points, thickness, colour, glow) sits with the shapes
var lineParts = [
    { id: "label", type: "label", cat: "shapes", n: "Words", h: "Your own words: a heading, a name plate, letters round a dial", kw: "text words label title heading name plate sign letters engraved neon curved",
      cluster: { lb_text: "FDC2" } },
    { id: "line_h", type: "line", cat: "shapes", n: "Line", h: "A straight line: horizon, bracket, frame", kw: "line rule horizon bracket frame stroke",
      cluster: { x0: 0, y0: 0.5, x1: 1, y1: 0.5, lw: 4, col: "accent", glow: "off" } },
    { id: "line_glow", type: "line", cat: "shapes", n: "Glowing line", h: "A line with a soft glow", kw: "line neon glow horizon laser",
      cluster: { x0: 0, y0: 0.5, x1: 1, y1: 0.5, lw: 4, col: "accent", glow: "soft" } } ]
// widgets people made: saved ones (Studio.savedWidgets) and code ones (CodeWidgets.list)
function madeParts(saved, code, q, gauges) {
    var out = []
    ;(saved || []).forEach(function (w) { if ((w.gauge === true) === (gauges === true)) out.push({ id: "saved_" + w.file, type: "saved", cat: gauges ? "gauges" : "widgets", n: w.name, h: gauges ? "Your own gauge" : w.count === 1 ? "Saved widget" : "Saved widget, " + w.count + " parts",
                                                      kw: "widget saved own mine " + w.name, file: w.file, url: w.url, aspect: w.aspect }) })
    // ones a theme brought are only for that theme
    ;(gauges ? [] : code || []).forEach(function (w) { if (w.brought !== true) out.push({ id: "code_" + w.id, type: "custom", cat: "widgets", n: w.name, h: w.problem !== "" ? w.problem : (w.about || "Code widget"),
                                                     kw: "widget code own mine custom " + w.name, dir: w.dir, bad: w.problem !== "", cluster: { wid: w.id } }) })
    return out.filter(function (p) { return partMatches(p, "all", q) })
}
// S3g: one card for each picture in the pictures folder (pics: Studio.assets.pictures)
function pictureParts(pics, q) {
    var out = []
    for (var i = 0; i < (pics || []).length; ++i) {
        var p = { id: "pic_" + pics[i].name, type: "picture", cat: "pictures", n: pics[i].name, h: "From your pictures folder",
                  kw: "picture image logo " + pics[i].name, file: pics[i].file, url: pics[i].url }
        if (partMatches(p, "all", q)) out.push(p)
    }
    return out
}
function buildShapeParts() {
    for (var i = 0; i < shapeList.length; ++i) {
        var k = shapeList[i].k === "" ? "rect" : shapeList[i].k
        if (shapeList[i].k === "") continue
        shapeParts.push({ id: "shp_" + k, type: "shape", cat: "shapes", n: shapeList[i].n, h: "A plain shape", kw: "shape card panel block background " + shapeList[i].n, shape: k })
    }
}
// the parts of one group that match the search and the filter; group "" = every group (a search)
function galleryParts(group, flt, q, pics, saved, code, speedOf) {
    var out = [], i, all = parts.concat(lineParts, shapeParts)
    for (i = 0; i < all.length; ++i)
        if ((group === "" || groupOfType[all[i].type] === group) && partMatches(all[i], flt, q)) out.push(all[i])
    if (group === "widgets" || (group === "" && q !== "")) out = out.concat(madeParts(saved, code, q))
    if (group === "mine" || (group === "" && q !== "")) out = out.concat(madeParts(saved, [], q, true))
    if (group === "pictures" || (group === "" && q !== "")) out = out.concat(pictureParts(pics, q))
    return out.filter(function (p) { return partSpeedOk(speedOf(p), flt) })
}
// S3m: which car data source can drive a part: CAN bus (the Z4's own buses) and OBD-II ("yes", "maybe" = only if
// the car gives that reading, "" = no). The CAN bus and OBD groups show what works on each.
var canOnlyTypes = ["roof"]
var obdMaybe = ["oil", "fuel", "boost", "iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp",
                "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd"]
function onCan(p) { return obdGaugeTypes.indexOf(p.type) < 0 && p.type !== "dtc" }
function onObd(p) {
    var t = p.type, c = p.cluster || ({})
    if (canOnlyTypes.indexOf(t) >= 0) return ""
    if (t === "lamps") return c.group === "one" ? "maybe" : ""              // only the engine light comes over OBD
    if (t === "controls") return ["roof", "window", "climate"].indexOf(c.group) >= 0 ? "" : "yes"
    if (obdMaybe.indexOf(t) >= 0) return "maybe"
    return "yes"
}
// S3n: the tag by an item's name in the Inspector: which car data can drive it ("" = needs no car data)
function sourceTag(o) {
    if (!o || ["shape", "picture", "line", "label", "carplay", "volume", "music", "visual", "clock", "laptimer", "camera", "menu"].indexOf(o.type) >= 0) return ""
    if (o.type === "controls" && ["android", "apps", "camera", "media"].indexOf((o.cluster || {}).group) >= 0) return ""
    var c = onCan(o), d = onObd(o)
    return c && d !== "" ? "OBD/CAN" : (c ? "CAN BUS" : (d !== "" ? "OBD" : ""))
}
function sourceTip(o) {
    var t = sourceTag(o), d = o ? onObd(o) : ""
    if (t === "CAN BUS") return "Works with the Z4's CAN bus only: on an OBD-II adapter it greys out."
    if (t === "OBD") return "Works with an OBD-II adapter only: on the CAN bus it greys out."
    if (t === "OBD/CAN") return d === "maybe" ? (o.type === "lamps" ? "Works with the CAN bus; on OBD-II only the engine lamp works."
                                                : "Works with the CAN bus, and with OBD-II if the car gives this reading.")
                                              : "Works with both the CAN bus and an OBD-II adapter."
    return ""
}
function sourceNote(p, cat, fuel) {
    if (fuel && !onFuel(p, fuel)) return fuel === "d" ? "Petrol cars only" : "Diesel cars only"
    if (cat === "obd" && dieselTypes.indexOf(p.type) >= 0) return "Some diesels only"
    if (cat === "obd" && onObd(p) === "maybe") return p.type === "lamps" ? "Engine lamp only" : "If your car has it"
    return ""
}
// flt: what the Parts filter has on: { obd, can, petrol, diesel, fast, medium, slow } (nothing on = everything); sp: the part's read speed
function partSpeedOk(sp, flt) { return !(flt.fast || flt.medium || flt.slow) || flt[sp] === true }
function partMatches(p, flt, q) {
    var plain = p.cat === "widgets" || p.cat === "shapes" || p.cat === "pictures"                 // needs no car data: always there
    if ((flt.can || flt.obd) && !plain && !((flt.can && onCan(p)) || (flt.obd && onObd(p) !== ""))) return false
    if ((flt.petrol || flt.diesel) && !((flt.petrol && onFuel(p, "p")) || (flt.diesel && onFuel(p, "d")))) return false
    if (q === "") return true
    var s = (p.n + " " + p.h + " " + p.kw + " " + p.cat).toLowerCase()
    var words = q.toLowerCase().split(/\s+/)
    for (var i = 0; i < words.length; ++i) if (words[i] !== "" && s.indexOf(words[i]) < 0) return false
    return true
}

// the starting look of a newly placed item (what the in-car editor gave a new item)
function newItemProps(p) {
    var t = p.type
    if (t === "shape") return { type: t, style: "", bare: false, shape: p.shape || "rect", clip: false, fade: 0, cluster: ({}), fx: { card: "gradient" } }
    if (t === "menu") return { type: t, style: "", bare: false, shape: "notch", clip: false, fade: 0, cluster: ({}) }
    if (t === "picture" || t === "line" || t === "scene" || t === "cog" || t === "label") return { type: t, style: "", bare: true, shape: "", clip: false, fade: 0, cluster: p.cluster ? copy(p.cluster) : ({}) }   // S3g
    var bare = ["carplay", "obc", "roof", "controls", "camera"].indexOf(t) < 0
    var o = { type: t, style: p.style ? p.style : ((t === "rpm" || t === "speed") ? "dial" : "bar"), bare: bare, shape: bare || t === "camera" || t === "controls" ? "" : (t === "carplay" ? "rect" : "slant"),
              clip: t === "carplay" || t === "camera", fade: 0, cluster: p.cluster ? copy(p.cluster) : ({}) }
    if (!p.style && stockLook[t]) {
        o.style = stockLook[t][0]
        for (var k in stockLook[t][1]) o.cluster[k] = stockLook[t][1][k]
    }
    if (Kit.has(t) && t !== "music") { o.cluster[Kit.pre(t) + "style"] = Kit.styles(t)[0].key; o.bare = true; o.shape = ""; o.clip = false }
    if (p.txt) o.txt = copy(p.txt)                     // S3k: e.g. the shift light strip starts without its numbers
    if (t === "rpm") o.lim = { even: true }            // numbered in whole thousands
    return o
}
// where a new item goes when it is added with a click (fractions of the stage), by the screen's shape
function defaultRect(t, aspect, id) {
    var z = zones(aspect), pick
    function zi(g, n) { for (var i = 0; i < z.length; ++i) if (z[i].g === g && z[i].n === n) return z[i]; return z[0] }
    if (Kit.has(t)) {      // the shape its first style is drawn for, a sensible size
        var ka = Kit.styles(t)[0].aspect, mw = ({ music: 0.38, clock: 0.24, obc: 0.24, gear: 0.1, laptimer: 0.28, dtc: 0.3, camera: 0.34 })[t], mh = Math.min(0.9, mw * aspect / ka)
        mw = mh * ka / aspect
        return { x: 0.5 - mw / 2, y: Math.max(0.02, Math.min(0.98 - mh, 0.62 - mh / 2)), w: mw, h: mh }
    }      // the shape its first style is drawn for
    if (t === "zcar" || t === "carplay" || t === "custom") pick = zi("Centre", "Centre stage")
    else if (t === "scene") return { x: 0, y: 0, w: 1, h: 1 }                  // behind everything, edge to edge
    else if (t === "cog") return { x: 0.5 - 0.18 / aspect, y: 0.32, w: 0.36 / aspect, h: 0.36 }
    else if (t === "menu") return { x: 0, y: 0, w: 0.12 / aspect, h: 0.12 }
    else if (t === "label") return { x: 0.39, y: 0.44, w: 0.22, h: 0.12 }
    else if (t === "shape" || t === "picture") pick = zi("Inner top", "Middle")
    else if (t === "line") { var lz = zi("Inner top", "Middle"); return { x: lz.x, y: lz.y + lz.h * 0.4, w: lz.w, h: Math.max(0.02, lz.h * 0.2) } }   // S3g
    else if (t === "camera") pick = zi("Right side", "Top")
    else if (t === "lamps" || t === "volume") pick = zi("Outer bottom", "Middle")
    else if (t === "controls") { pick = zi("Right side", "Bottom"); if (id === "ctl_buttons") { var bh = pick.w * aspect / 3.1; return { x: pick.x, y: pick.y + pick.h - bh, w: pick.w, h: bh } } }   // three in a row
    else if (t === "clock" || t === "obc") pick = zi("Left side", "Bottom")
    else pick = zi("Left side", "Top")
    return { x: pick.x, y: pick.y, w: Math.max(0.06, pick.w), h: Math.max(0.06, pick.h) }
}

// a clicked part goes to its usual place; when something is there already, to the nearest place with the least in the way
function freeSpot(r, items) {
    if (r.w * r.h > 0.9) return r
    var there = items.filter(function (o) { return o.id !== "viewport" && o.w * o.h < 0.55 && o.type !== "shape" && o.type !== "picture" && o.type !== "line" && o.type !== "scene" })
    function over(x, y) { var s = 0; there.forEach(function (o) { var w = Math.min(x + r.w, o.x + o.w) - Math.max(x, o.x), h = Math.min(y + r.h, o.y + o.h) - Math.max(y, o.y); if (w > 0.002 && h > 0.002) s += w * h }); return s }
    var best = { x: r.x, y: r.y }, bs = over(r.x, r.y) / (r.w * r.h)
    if (bs < 0.02) return r
    for (var i = 0; i <= 24; ++i) for (var j = 0; j <= 18; ++j) {
        var x = 0.01 + i / 24 * Math.max(0, 0.98 - r.w), y = 0.01 + j / 18 * Math.max(0, 0.98 - r.h)
        var s = over(x, y) / (r.w * r.h) * 3 + (Math.abs(x - r.x) + Math.abs(y - r.y)) * 0.25
        if (s < bs * 3 - 1e-6 && (best.s === undefined || s < best.s)) best = { x: x, y: y, s: s }
    }
    return { x: best.x, y: best.y, w: r.w, h: r.h }
}

// the layout zones (spec: inner / outer top and bottom, middle, left and right), worked out from the screen shape
function zones(A) {
    A = Math.max(1.2, A)
    var sw = Math.max(0.14, Math.min(0.26, 0.8 / A)), m = 0.01, g = 0.006, z = []
    var cx0 = m + sw + 0.01, cw = 1 - 2 * cx0
    function row3(grp, y, h, x0, w) {
        var t = w / 3, nm = ["Left", "Middle", "Right"]
        for (var i = 0; i < 3; ++i) z.push({ g: grp, n: nm[i], x: x0 + i * t + g / 2, y: y, w: t - g, h: h })
    }
    function col(grp, x) {
        var t = 0.98 / 3, nm = ["Top", "Middle", "Bottom"]
        for (var i = 0; i < 3; ++i) z.push({ g: grp, n: nm[i], x: x, y: 0.01 + i * t + g / 2, w: sw, h: t - g })
        z.push({ g: grp, n: "Full height", x: x, y: 0.01, w: sw, h: 0.98 })
    }
    row3("Outer top", 0.01, 0.17, m, 1 - 2 * m)
    row3("Inner top", 0.20, 0.19, cx0, cw)
    col("Left side", m)
    col("Right side", 1 - m - sw)
    z.push({ g: "Centre", n: "Centre stage", x: cx0, y: 0.20, w: cw, h: 0.60 })
    z.push({ g: "Centre", n: "Whole screen", x: 0, y: 0, w: 1, h: 1 })
    row3("Inner bottom", 0.61, 0.19, cx0, cw)
    row3("Outer bottom", 0.82, 0.17, m, 1 - 2 * m)
    return z
}
function zoneOf(o, aspect) {
    var zs = zones(aspect), best = "", ba = 0
    if (o.w * o.h > 0.6) return "Whole screen"
    for (var j = 0; j < zs.length; ++j) if (zs[j].n === "Centre stage" || zs[j].n === "Full height") {        // most of one big zone, and mostly in it
        var b = zs[j], bw = Math.min(o.x + o.w, b.x + b.w) - Math.max(o.x, b.x), bh = Math.min(o.y + o.h, b.y + b.h) - Math.max(o.y, b.y)
        if (bw > 0 && bh > 0 && bw * bh > 0.55 * b.w * b.h && bw * bh > 0.6 * o.w * o.h) return b.n === "Centre stage" ? "Centre" : b.g
    }
    for (var i = 0; i < zs.length; ++i) {
        var z = zs[i]
        if (z.n === "Whole screen" || z.n === "Full height" || z.n === "Centre stage") continue
        var w = Math.min(o.x + o.w, z.x + z.w) - Math.max(o.x, z.x), h = Math.min(o.y + o.h, z.y + z.h) - Math.max(o.y, z.y)
        if (w > 0 && h > 0 && w * h > ba) { ba = w * h; best = z.g + " " + z.n.toLowerCase() }
    }
    return best === "" ? "Centre" : best
}

function copy(o) { var m = {}; for (var k in o) m[k] = o[k]; return m }
function with1(o, k, v) { var m = copy(o || {}); if (v === undefined || v === "") delete m[k]; else m[k] = v; return m }

// ------------------------------------------------------------------ item names
var lmpGroups = [ { k: "all", n: "All lamps" }, { k: "signals", n: "Indicators" }, { k: "lights", n: "Lights" }, { k: "warn", n: "Warnings" }, { k: "status", n: "Status" }, { k: "one", n: "Single lamp" } ]
var lmpLamps = [ { k: "left", n: "Left indicator" }, { k: "right", n: "Right indicator" }, { k: "hazard", n: "Hazard" }, { k: "beam", n: "Low beam" },
                 { k: "high", n: "High beam" }, { k: "fog", n: "Fog light" }, { k: "hand", n: "Handbrake" }, { k: "brake", n: "Brake" },
                 { k: "engine", n: "Engine" }, { k: "dsc", n: "DSC active" }, { k: "dscoff", n: "DSC off" }, { k: "sport", n: "Sport" },
                 { k: "cruise", n: "Cruise control" }, { k: "doorR", n: "Door driver" }, { k: "doorL", n: "Door passenger" },
                 { k: "lock", n: "Locked" }, { k: "rev", n: "Reverse" } ]
// S3g: the lamps in their lists (the same groups the car uses), for picking a Single lamp
var lmpLists = [ { k: "signals", n: "Indicators", lamps: ["left", "hazard", "right"] },
                 { k: "lights", n: "Lights", lamps: ["beam", "high", "fog"] },
                 { k: "warn", n: "Warnings", lamps: ["hand", "brake", "engine", "dsc", "dscoff"] },
                 { k: "status", n: "Status", lamps: ["sport", "cruise", "doorR", "doorL", "lock", "rev"] } ]
function lampListOf(lamp) { for (var i = 0; i < lmpLists.length; ++i) if (lmpLists[i].lamps.indexOf(lamp) >= 0) return lmpLists[i].k; return "signals" }
var lmpLooks = [ { k: "oem", n: "OEM", h: "Symbols, faint until lit" }, { k: "glow", n: "Glow", h: "A soft halo when lit" }, { k: "lens", n: "Glass lens", h: "Round coloured glass" }, { k: "ring", n: "Ringed", h: "A thin ring round each" },
                 { k: "flat", n: "Solid tile", h: "Fills with the lamp's colour" }, { k: "plate", n: "One plate", h: "A dark plate behind them all" },
                 { k: "chip", n: "Tile", h: "A tile that fills when lit" }, { k: "led", n: "LED bar", h: "A small bar under the symbol" } ]
var lmpShows = [ { k: "always", n: "Always visible", h: "Dim when off" }, { k: "lit", n: "Only when lit", h: "Hidden until on" } ]
var ctlGroups = [ { k: "roof", n: "Roof" }, { k: "window", n: "Windows" }, { k: "volume", n: "Volume" }, { k: "bright", n: "Brightness" }, { k: "climate", n: "Climate" },
                  { k: "camera", n: "Camera" }, { k: "android", n: "Android" }, { k: "apps", n: "App buttons" } ]
// S3n: what an app button tray shows
var appShows = [ { k: "last", n: "Last apps", h: "The apps opened last, the one showing first" },
                 { k: "fav", n: "Favourites", h: "Each button keeps the app you pick on the device (tap its plus)" } ]
var ctlVariants = [ { k: "full", n: "Full set", h: "Every button of the set" }, { k: "single", n: "Single button", h: "One button for the main action" },
                    { k: "menu", n: "Sub menu", h: "One button that opens the full set" } ]
// S3g: the buttons each set has, for "Single button" (the first is the set's main action)
var ctlButtons = {
    roof: [ { k: "rtoggle", n: "Open / close" }, { k: "ropen", n: "Open" }, { k: "rclose", n: "Close" } ],
    window: [ { k: "wtoggle", n: "Both windows up / down" }, { k: "wdu", n: "Driver up" }, { k: "wdd", n: "Driver down" }, { k: "wpu", n: "Passenger up" }, { k: "wpd", n: "Passenger down" } ],
    volume: [ { k: "vvol", n: "Volume" }, { k: "vmute", n: "Mute" }, { k: "vsrc", n: "Source" } ],
    bright: [ { k: "bri", n: "Brightness" }, { k: "bday", n: "Day" }, { k: "bnight", n: "Night" } ],
    climate: [ { k: "ctemp", n: "Temperature" }, { k: "cfan", n: "Fan" }, { k: "cac", n: "A/C" }, { k: "crecirc", n: "Recirculation" }, { k: "cdef", n: "Defrost" } ],
    camera: [ { k: "cam", n: "Rear camera" } ],
    // Android app: the first is the Single button's default
    android: [ { k: "aback", n: "Back" }, { k: "ahome", n: "Home (app list)" }, { k: "arecent", n: "Recent (the app before)" }, { k: "aexit", n: "Exit to head unit" },
               { k: "afull", n: "Full screen app" }, { k: "alist", n: "All apps (a menu of every app)" } ],
    apps: [ { k: "app1", n: "The first app" } ] }
// S3k: every button there is, by set, for the Button setup list (a set's own buttons are its full set)
var ctlFull = { roof: ["ropen", "rclose"], window: ["wdu", "wdd", "wpu", "wpd"], volume: ["vmute", "vvol", "vsrc"], bright: ["bday", "bri", "bnight"],
                climate: ["ctemp", "cfan", "cac", "crecirc", "cdef"], camera: ["cam"], android: ["aback", "ahome", "arecent", "aexit"],
                apps: ["app1", "app2", "app3", "app4"] }
function ctlAllButtons() {
    var out = [ { k: "amenu", n: "Menu: open FDC2's menu" } ]
    ctlGroups.forEach(function (g) { if (g.k !== "apps") (ctlButtons[g.k] || []).forEach(function (b) { out.push({ k: b.k, n: g.n + ": " + b.n }) }) })
    for (var i = 1; i <= 8; ++i) out.push({ k: "app" + i, n: "Apps: app " + i })
    return out
}
function ctlButtonsNow(cl) {
    cl = cl || {}
    if (cl.buttons && cl.buttons.length) return cl.buttons.slice()
    if ((cl.group || "roof") === "apps") { var a = []; for (var i = 1; i <= Math.max(1, Math.min(8, Number(cl.appCount || 4))); ++i) a.push("app" + i); return a }
    return (ctlFull[cl.group || "roof"] || []).slice()
}
// how a button set's icons are drawn (fdc2ui/MenuIcon.qml): five weights of the same shapes
var iconStyles = [ { k: "", n: "Line", h: "Even, rounded lines (standard)" }, { k: "fine", n: "Fine", h: "Thin lines, for big buttons" },
                   { k: "bold", n: "Bold", h: "Thick lines, easiest to see at a glance" }, { k: "sharp", n: "Sharp", h: "Square ends and corners" },
                   { k: "duo", n: "Two-tone", h: "Lines with a soft fill" } ]
var ctlLooks = [ { k: "oem", n: "OEM", h: "Notched buttons, slider beside" }, { k: "glass", n: "Round glass", h: "Round buttons grow into a slider" },
                 { k: "key", n: "Pressed key", h: "A real key that goes in" }, { k: "flat", n: "Flat colour", h: "A solid block, no edge" },
                 { k: "pill", n: "Flat pill", h: "Flat pills, slider beside" }, { k: "retro", n: "Retro hardware", h: "Chunky buttons grow into a fader" },
                 { k: "neon", n: "Neon outline", h: "A glowing outline in the accent colour" }, { k: "minimal", n: "Minimal", h: "Icon and text only, lit when pressed" },
                 { k: "tile", n: "Tiles", h: "Any card shape, with a bar when on" } ]
// S3o: how a tray lays out its buttons, and how a sub menu opens
var ctlLayouts = [ { k: "grid", n: "Grid" }, { k: "row", n: "Single row" }, { k: "column", n: "Single column" },
                   { k: "arc", n: "Arc" }, { k: "dock", n: "Dock (grows when touched)" } ]
// S3p: effects for a whole tray of buttons, drawn on each button
var btnGlows = [ { k: "off", n: "Off" }, { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" } ]
var btnGlass = [ { k: "off", n: "Off" }, { k: "top", n: "Top shine" }, { k: "diagonal", n: "Diagonal" } ]
var btnFinishes = [ { k: "flat", n: "Flat" }, { k: "satin", n: "Satin" }, { k: "gloss", n: "Gloss" }, { k: "brushed", n: "Brushed metal" } ]
var btnRims = [ { k: "none", n: "None" }, { k: "thin", n: "Thin" }, { k: "chrome", n: "Chrome" }, { k: "double", n: "Double" } ]
var btnTilts = [ { k: "off", n: "Off" }, { k: "slight", n: "Slight" }, { k: "strong", n: "Strong" } ]
var btnStarts = [ { k: "none", n: "None" }, { k: "cascade", n: "Rise one by one" }, { k: "pop", n: "Pop one by one" }, { k: "fade", n: "Fade one by one" } ]
var ctlAnims = [ { k: "pop", n: "Pop" }, { k: "fade", n: "Fade" }, { k: "slide", n: "Slide out" }, { k: "fan", n: "Fan out" },
                 { k: "spring", n: "Spring" }, { k: "drop", n: "Drop" }, { k: "spin", n: "Spin" }, { k: "zoom", n: "Zoom" },
                 { k: "ripple", n: "Ripple" }, { k: "flip", n: "Flip" } ]
var ctlAnimHints = [ { k: "pop", n: "Grows out of the menu button." }, { k: "fade", n: "Fades in where it stands." },
                     { k: "slide", n: "Slides out from the menu button's side." }, { k: "fan", n: "Flies out one after another." },
                     { k: "spring", n: "Shoots out and springs back into place." }, { k: "drop", n: "Drops in from above and bounces, one after another." },
                     { k: "spin", n: "Spins out of the menu button." }, { k: "zoom", n: "Shrinks into place from big." },
                     { k: "ripple", n: "Appears outwards from the menu button, nearest first." }, { k: "flip", n: "Each button flips round, one after another." } ]
// S3q: how a sub menu lays out when open
var ctlMenuLayouts = [ { k: "line", n: "Line", h: "A row or column beside the button" }, { k: "grid", n: "Grid", h: "A small block of buttons" },
                       { k: "ring", n: "Ring", h: "All round the menu button" }, { k: "arc", n: "Arc", h: "A half circle out to the side" },
                       { k: "list", n: "List", h: "Wide buttons with their names" } ]
// S3k: an item's whole look for Copy look: everything but where it is, what it shows and its turn
function lookOf(o) {
    if (!o) return null
    var fx = copy(o.fx || {}); delete fx.rot
    var l = { type: o.type, style: o.style || "", cluster: copy(o.cluster || {}), txt: copy(o.txt || {}), palette: o.palette || "", cols: copy(o.cols || {}),
              bare: o.bare === true, shape: o.shape || "", shapeadj: copy(o.shapeadj || {}), clip: o.clip === true, fade: o.fade || 0, fx: fx, w: o.w, h: o.h }
    if (o.lim && o.lim.inv2 !== undefined) l.inv2 = o.lim.inv2
    if (o.lim && o.lim.inv !== undefined) l.inv = o.lim.inv        // which way it runs is part of the look; its scale is not
    return l
}
function lookFits(l, o) { return !!l && !!o && (l.type === o.type || (isGauge(l.type) && isGauge(o.type))) }
// the changes that put look l on item o; withSize: also its size, keeping o's middle where it is
function lookPut(l, o, withSize) {
    var p = { cluster: copy(l.cluster), txt: copy(l.txt), palette: l.palette, cols: copy(l.cols), bare: l.bare, shape: l.shape,
              shapeadj: copy(l.shapeadj), clip: l.clip, fade: l.fade }
    delete p.cluster.read; if (o.cluster && o.cluster.read) p.cluster.read = o.cluster.read        // how often it reads is not a look
    var fx = copy(l.fx); if (o.fx && o.fx.rot) fx.rot = o.fx.rot; p.fx = fx
    if (l.style !== "" && (l.style !== "shift" || o.type === "rpm")) p.style = l.style
    if (l.inv !== undefined) p.lim = with1(o.lim || {}, "inv", l.inv === true ? true : "")
    if (l.inv2 !== undefined) p.lim = with1(p.lim || o.lim || {}, "inv2", l.inv2 === true ? true : "")
    if (withSize) {
        var cx = o.x + o.w / 2, cy = o.y + o.h / 2, w = Math.min(1, l.w), h = Math.min(1, l.h)
        p.w = w; p.h = h; p.x = Math.max(0, Math.min(1 - w, cx - w / 2)); p.y = Math.max(0, Math.min(1 - h, cy - h / 2))
    }
    return p
}
function nameIn(list, k, d) { for (var i = 0; i < list.length; ++i) if (list[i].k === k) return list[i].n; return d }

function itemName(o) {
    if (!o) return ""
    var cl = o.cluster || {}
    if (o.type === "controls" && cl.tray === true) return cl.at_mode === "button" ? "Apps button" : "Apps tray"     // S3v
    if (o.type === "controls" && cl.buttons && cl.buttons.length) return "Buttons"      // S3o: a tray of its own buttons
    if (o.type === "controls" && cl.tray !== true && cl.buttons && cl.buttons.length === 1) return nameIn(ctlAllButtons(), cl.buttons[0], "One") + " button"
    if (o.type === "controls") return (cl.group === "camera" ? "Camera button" : cl.group === "android" ? "Android buttons"
                                       : ((cl.group || "roof") === "apps" ? "App buttons" : nameIn(ctlGroups, cl.group || "roof", "Roof") + " controls"))
    if (Kit.has(o.type) && Kit.only(o.type, cl) !== "") return Kit.only(o.type, cl) === "back" ? (o.type === "music" ? "Player" : Kit.def(o.type).name) + " background" : Kit.partName(o.type, Kit.only(o.type, cl))
    if (cl.only) { var whole = o.type === "volume" ? "Volume" : o.type === "gforce" ? "G-force" : names[o.type] || "Gauge"
                   return whole + ({ body: isGauge(o.type) ? " gauge" : " circle", value: " number", label: " label", level: " bar", num: " number", mute: ": mute", minus: ": quieter", plus: ": louder", src: ": source" }[cl.only] || "") }
    if (o.type === "shape") return nameIn(shapeList, o.shape || "", "Shape") + " shape"
    if (o.type === "picture") return "Picture" + (cl.pic ? ": " + cl.pic : "")       // S3g
    if (o.type === "line") return "Line"
    if (o.type === "scene") return "Scene: " + (cl.sc === "own" ? (cl.sc_own || {}).name || "Your own" : Scenes.get(cl.sc || "city").n)
    if (o.type === "cog") return Cogs.get(cl.cg_style || "spoke").n + (["Balance wheel", "Turbine", "Brake disc", "Ring gear"].indexOf(Cogs.get(cl.cg_style || "spoke").n) >= 0 ? "" : " cog")
    if (o.type === "menu") return "Menu button"
    if (o.type === "label") return "Words: " + (cl.lb_text || "Label")
    if (o.type === "custom" && cl.wid) return ("" + cl.wid).charAt(0).toUpperCase() + ("" + cl.wid).slice(1)
    if (o.type === "lamps") {
        var g = cl.group || "all"
        if (g === "one") return nameIn(lmpLamps, cl.lamp || "left", "Lamp")
        return g === "all" ? "All lamps" : nameIn(lmpGroups, g, "") + " lamps"
    }
    return names[o.type] || o.type
}

// ------------------------------------------------------------------ gauge type and design parts
var styleKeys = ["dial", "bar", "digital", "text", "arc", "segments", "vbar", "spark", "minimal"]
// the gauge types offered: each sets a drawing style and (for dials) a dial shape
var typeList = [
    { n: "Dial", s: "dial", dv: "" }, { n: "Wing", s: "dial", dv: "wing" }, { n: "Open arc", s: "dial", dv: "arc" },
    { n: "Twin arcs", s: "dial", dv: "twin" }, { n: "Angled path", s: "dial", dv: "step" },
    { n: "Drawn shape", s: "dial", dv: "path" },          // a line of your own (cluster.gp, PathShape.js)
    { n: "Bar", s: "bar", dv: "" },          // S3k: one Bar (its shapes include LED blocks; Upright turns it on its end)
    { n: "Graph", s: "spark", dv: "" }, { n: "Minimal", s: "minimal", dv: "" },
    { n: "Digital", s: "digital", dv: "" }, { n: "Text", s: "text", dv: "" },
    { n: "Shift lights", s: "shift", dv: "", rpm: true } ]          // S3k: RPM only: a strip of shift lights
// S3k: the Bar's shape and whether it stands upright (older themes' upright bar and segments are the Bar too)
function isBarStyle(o) { return ["bar", "vbar", "segments"].indexOf((o && o.style) || "") >= 0 }
var barStyles = ["flat", "ramp", "blocks", "line", "slant", "hex", "tube", "tacho", "chev", "dots", "therm", "pointer", "centre", "fins", "pills", "fade", "rail"]
function barShapeOf(o) { var st = (o && o.style) || "", b = ((o && o.cluster) || {}).barv || "flat"
                         return st === "segments" ? "blocks" : (barStyles.indexOf(b) >= 0 ? b : "flat") }
// a gauge along a line of your own, and today's shapes that can become one
function isPath(o) { return !!o && (o.style || "dial") === "dial" && (o.cluster || {}).dialv === "path" && !(o.cluster || {}).art }
function canShape(o) { return !!o && isGauge(o.type) && !isPath(o) && ["dial", "arc", "bar", "vbar", "segments"].indexOf(o.style || "dial") >= 0 }
function barUp(o) { return ((o && o.style) || "") === "vbar" || (isBarStyle(o) && ((o.cluster || {}).barup === true)) }
// the settings for turning the bar upright or lying it down (an older upright bar / segments becomes the Bar)
function withBarUp(o, up) { var cl = copy(o.cluster || {}), st = o.style || "bar"
                            if (st === "segments") cl.barv = "blocks"
                            if (up) cl.barup = true; else delete cl.barup
                            return { style: "bar", cluster: cl } }
// S3k: the colours each shape artwork comes in (its face and lit part can each be any of them)
var artPalettes = [ { k: "bmw", n: "Blue to red" }, { k: "ice", n: "Ice blue" }, { k: "fire", n: "Orange to red" }, { k: "neon", n: "Cyan to violet" } ]
// the scale numbers' standard colour (as Gauge.qml's artNumCols)
function artNumDefault(c) { var a = (c && c.art) || "", f = (c && c.art_face) || ""
                            if (a.indexOf("_") > 0) return "#F4F6FA"
                            var t = { retro: "#8FF0DF", jdm: "#F4F4F4", cockpit: "#F2F2F4", curved: "#ECECF0", future: "#B4ECFA", race: "#E8F4EE", headunit: "#F5E6CC", classic: "#1E1E1E" }
                            return t[f !== "" && f !== "off" ? f : a] || "#EEEEEE" }
function artPartsChanged(c) { return ["art_face", "art_arc", "art_needle", "art_nums", "art_numsz", "art_numr"].some(function (k) { return c && c[k] !== undefined && c[k] !== "" }) }
function artShapeOf(k) {
    if (k.indexOf("wing_") === 0) return "wing"
    if (k.indexOf("prog_") === 0 || k.indexOf("dots_") === 0 || k.indexOf("arcbar_") === 0) return "arc"
    if (k.indexOf("vbar_") === 0) return "bar"
    if (k.indexOf("step_") === 0) return "step"
    return "round"
}
function typeIndex(o) {
    var st = o.style || "dial", cl = o.cluster || {}, i
    if (st === "dial") {
        var ctx = cl.dialv || (cl.art ? artShapeOf(cl.art) : "round")
        for (i = 0; i < typeList.length; ++i) if (typeList[i].s === "dial" && typeList[i].dv === (ctx === "round" ? "" : ctx)) return i
        return 0
    }
    if (st === "arc") return 2
    if (st === "vbar" || st === "segments") st = "bar"          // S3k: older themes' upright bar and segments are the Bar
    for (i = 0; i < typeList.length; ++i) if (typeList[i].s === st) return i
    return 0
}
// settings after choosing gauge type i (artwork belongs to one type, so it is dropped)
function withType(o, i) {
    var t = typeList[i], cl = copy(o.cluster || {})
    delete cl.art
    if (t.s !== "bar") delete cl.barup
    // the Shift lights type switches the lights on; they go again with it, or every type tried after it would keep them
    if (t.s === "shift" && (!cl.shift || cl.shift === "off")) { cl.shift = "leds"; cl.shiftby = "type" }
    else if (t.s !== "shift" && cl.shiftby === "type") { delete cl.shift; delete cl.shiftby }
    if (t.dv === "") delete cl.dialv; else cl.dialv = t.dv
    if (t.dv === "wing" && typeIndex(o) !== i) cl.wingdir = "ltr"        // the rpm wing used to run right to left; ones made before keep it
    return { style: t.s, cluster: cl }
}
// which renderer Gauge.qml draws for these settings
function renderer(o) {
    if (o.type === "gforce") return "gforce"
    var st = o.style || "dial", cl = o.cluster || {}, art = cl.art || "", d = cl.dialv || "round"
    if (st === "dial") {
        if (art.indexOf("step_") === 0) return "step"
        if (art.indexOf("_") > 0) return "artShape"
        if (art !== "" && d === "round") return "artDial"
        return d === "round" ? "dial" : d
    }
    if ((st === "bar" || st === "vbar") && art.indexOf("vbar_") === 0) return "artShape"      // S3u: the ladder artwork
    if (st === "bar" || st === "vbar" || st === "segments") return barShapeOf(o) === "flat" ? "barflat" : "bar"
    return "s_" + st
}
function isDialRenderer(r) { return ["dial", "artDial", "artShape", "wing", "arc", "twin", "step", "path"].indexOf(r) >= 0 }
// only the design parts that visibly change the gauge being edited
function relevant(o, cat) {
    var caps = {
        gforce: ["gdesign"],
        dial: ["dialv", "art", "dialf", "needle", "scale", "glow", "startup", "bg", "texture", "depth", "bezel"],
        artDial: ["dialv", "art", "glow", "startup", "bg", "texture"],
        artShape: ["dialv", "art", "glow", "startup", "bg", "texture"],
        wing: ["dialv", "art", "wingv", "glow", "startup", "bg", "texture"],
        arc: ["dialv", "art", "arcv", "glow", "startup", "bg", "texture"],
        twin: ["dialv", "art", "twinv", "glow", "startup", "bg", "texture"],
        step: ["dialv", "art", "glow", "startup", "bg", "texture", "depth"],
        path: ["dialv", "pathv", "glow", "startup", "bg", "texture", "depth"],
        barflat: ["barv", "barmarks", "bartrack", "depth"],
        bar: ["barv", "depth"],
        s_digital: ["digv"], s_text: ["textv"],
        s_arc: ["arcv", "depth"], s_minimal: ["minv", "depth"], s_spark: ["graphv", "depth"], s_shift: ["shift"] }
    var cl = o.cluster || {}
    if (cat === "shiftside" || cat === "shiftqty") return relevant(o, "shift") && !!cl.shift && cl.shift !== "off"
    if (cat === "bglayer") return relevant(o, "bg") && !!cl.bg && cl.bg !== "plain"
    var r = renderer(o), list = (caps[r] || ["depth"]).slice()
    if (isDialRenderer(r)) list = list.concat(["glass", "vignette", "shimmer"])     // S3v: 3D tilt is the item's own (Card tab)
    // S3g: every other gauge type gets the same effects, each cut to the gauge's own shape (bar, upright bar ...)
    else if (r !== "gforce" && r !== "s_shift") list = list.concat(["glow", "startup", "bg", "texture", "glass", "vignette", "shimmer", "depth"]).filter(function (x, i, a) { return a.indexOf(x) === i })
    if (r === "dial") list.push("trail")
    if (["dial", "wing", "arc", "twin", "step", "path", "bar", "barflat", "s_arc"].indexOf(r) >= 0) list.push("peak")       // the highest value, held: on every gauge with a scale
    if ((isDialRenderer(r) || r === "barflat" || r === "bar" || r === "s_arc") && o.type === "rpm") list.push("shift")
    // only what changes something on this gauge: bare figures have no surface to finish or run scan lines over
    if (cat === "depth" && ["s_digital", "s_text", "s_minimal", "s_spark"].indexOf(r) >= 0) return false
    if (cat === "texture" && (r === "s_minimal" || (r === "s_digital" && ["boxed", "ghost", "frame", "stripe"].indexOf(cl.digv || "") < 0)
                              || (r === "s_text" && ["rule", "pill", "bracket", "box", "tag", "stripe"].indexOf(cl.textv || "") < 0))) return false
    if (cat === "needle" && cl.dialf === "marker") return false
    return list.indexOf(cat) >= 0
}
// the gauge is drawn in pieces (blocks, dots ...): their number and gap can be set. The open arc always can be.
function inPieces(o) {
    var c = gaugeComp(o), cl = o.cluster || {}, P = ["blocks", "ticks", "dots", "chev", "hexes", "fins", "pills"]
    if (c === "seg" || c === "arc") return true
    return P.indexOf(({ wing: cl.wingv, twin: cl.twinv, path: cl.pathv })[c] || "") >= 0 || (c === "step" && ["ticks", "chev", "hexes", "fins", "pills"].indexOf(cl.stepbar || "") >= 0)
}
// the standard choice of each part (what you get when nothing is picked)
// S3e: the angled path's style: how its bar is built
var stepBars = [ { key: "solid", label: "Solid", family: "" }, { key: "blocks", label: "Blocks", family: "" }, { key: "slits", label: "Slits", family: "" },
                 { key: "slant", label: "Slanted slits", family: "" }, { key: "ticks", label: "Fine ticks", family: "" }, { key: "taper", label: "Tapered", family: "" },
                 { key: "line", label: "Line and marker", family: "" }, { key: "dots", label: "Dots", family: "" }, { key: "chev", label: "Chevrons", family: "" },
                 { key: "dbl", label: "Double line", family: "" }, { key: "outline", label: "Outlined", family: "" }, { key: "hexes", label: "Hexagons", family: "" },
                 { key: "fins", label: "Fins", family: "" }, { key: "pills", label: "Capsules", family: "" }, { key: "fade", label: "Fading band", family: "" }, { key: "rail", label: "Twin rails", family: "" } ]
var partDefault = { pathv: "round", stepbar: "solid", dialf: "full", wingv: "solid", arcv: "solid", twinv: "solid", graphv: "line", minv: "under", dialv: "round", barv: "flat", barmarks: "none", bartrack: "filled", digv: "plain", textv: "plain",
                    gdesign: "rings", needle: "line", scale: "ticks", glow: "off", startup: "off", bg: "plain",
                    texture: "none", depth: "flat", bezel: "none", bglayer: "std", glass: "off", vignette: "off", shimmer: "off",
                    tilt: "off", trail: "off", peak: "off", shift: "off", shiftside: "outer", shiftqty: "many" }
function partValue(o, cat) { var cl = (o && o.cluster) || {}; return cl[cat] || partDefault[cat] || "" }   // S3i: no item selected -> the standard part
// the design-part groups shown for an item, each with its options in style families (standard first)
function partGroups(o, catalogue, families) {
    var out = [], i, j
    for (i = 0; i < catalogue.length; ++i) {
        var c = catalogue[i]
        if (!relevant(o, c.key) || c.key === "art" || c.key === "dialv") continue
        var opts = [], def = partDefault[c.key] || ""
        for (j = 0; j < c.items.length; ++j) if (c.items[j].key === def) opts.push({ key: c.items[j].key, label: c.items[j].label, family: "" })
        for (var f = 0; f < families.length; ++f)
            for (j = 0; j < c.items.length; ++j)
                if (c.items[j].family === families[f].key && c.items[j].key !== def)
                    opts.push({ key: c.items[j].key, label: c.items[j].label, family: families[f].label })
        for (j = 0; j < c.items.length; ++j) {             // anything without a family
            var known = false
            for (var q = 0; q < opts.length; ++q) if (opts[q].key === c.items[j].key) known = true
            if (!known) opts.push({ key: c.items[j].key, label: c.items[j].label, family: "" })
        }
        out.push({ key: c.key, label: c.label, options: opts })
    }
    return out
}
// artwork that exists for the gauge type being edited
function artFor(o, catalogue) {
    var t = typeList[typeIndex(o)], ctx = t.dv === "" ? "round" : t.dv, out = []
    if (t.s === "bar") ctx = "bar"                          // S3u: the vertical ladder artworks belong to the Bar
    else if ((o.style || "dial") !== "dial") return out
    for (var i = 0; i < catalogue.length; ++i) if (catalogue[i].key === "art")
        for (var j = 0; j < catalogue[i].items.length; ++j)
            if (artShapeOf(catalogue[i].items[j].key) === ctx) out.push(catalogue[i].items[j])
    return out
}
// a ready-made design's parts decide which style it is drawn in
function styleForDesign(parts) {
    if (parts.barv) return "bar"
    if (parts.digv) return "digital"
    if (parts.textv) return "text"
    return "dial"
}
function bgFitText(o) {
    var r = renderer(o), f = (o.cluster || {}).bgfit || "inside", n
    if (r === "step") n = ["Under the line", "Above the line"]
    else if (r === "wing") n = ["Under the wing", "Above the wing"]
    else if (r === "arc" || r === "twin") n = ["Inside the arc", "Outside the arc"]
    else if (r === "path") n = ["Inside the shape", "Outside the shape"]
    else if (r === "dial" || r === "artDial") n = ["Inside the rim", "Outside the rim"]
    else n = ["Inside the edge", "Outside the edge"]
    return [{ k: "inside", n: n[0] }, { k: "outside", n: n[1] }, { k: "fill", n: "Whole item" }]
}
function invertRelevant(o) { return isGauge(o.type) && ["dial", "bar", "arc", "segments", "vbar", "minimal", "shift"].indexOf(o.style || "dial") >= 0 }

// what Flip across and Flip over turn round on an item: the gauge itself, a line, a picture or scene, or the card's outline ("" = nothing would change)
var evenX = ["", "rect", "podv", "pod", "cap", "cup", "diamond", "oval", "octagon", "chamfer", "trapup", "trapdown", "triangle", "shield", "ticket", "pill", "soft"]
var evenY = ["", "rect", "podv", "pod", "diamond", "oval", "octagon", "chamfer", "ticket", "pill", "soft", "chevr", "chevl", "halfl", "halfr", "vcutr", "vcutl"]
function flipWhat(o, vertical) {
    if (!o) return ""
    if (isGauge(o.type) && invertRelevant(o)) return "gauge"
    if (o.type === "line") return "line"
    if (o.type === "picture" || o.type === "scene") return "content"
    if (o.bare === true) return ""
    var a = o.shapeadj || {}
    if (a.pts && a.pts.length >= 6 && (o.shape || "") !== "") return "points"
    if ((vertical ? evenY : evenX).indexOf(o.shape || "") < 0) return "card"
    // a point that was moved along its edge is no longer the same both ways up
    return vertical && ((a.tip !== undefined && Math.abs(a.tip - 0.5) > 0.01) || (a.ts || 0) > 0.01 || (a.te !== undefined && a.te < 0.99)) && ["pod", "chevr", "chevl", "vcutr", "vcutl"].indexOf(o.shape) >= 0 ? "card" : ""
}
// ------------------------------------------------------------------ limits
var limTab = {
    rpm:      { min: 0,  max: 7200, red: 6500, shift: -1, low: -1, lo: 0, hi: 12000, st: 100, unit: "rpm" },
    speed:    { min: 0,  max: 160,  red: -1,   low: -1,   lo: 0,  hi: 250,   st: 5,   unit: "mph" },
    coolant:  { min: 40, max: 130,  red: 115,  low: -1,   lo: 0,  hi: 200,   st: 5,   unit: "°C" },
    oil:      { min: 40, max: 150,  red: 135,  low: -1,   lo: 0,  hi: 200,   st: 5,   unit: "°C" },
    fuel:     { min: 0,  max: 100,  red: -1,   low: 15,   lo: 0,  hi: 100,   st: 1,   unit: "%" },
    volt:     { min: 9,  max: 16,   red: -1,   low: 11.5, lo: 6,  hi: 20,    st: 0.5, unit: "V" },
    throttle: { min: 0,  max: 100,  red: -1,   low: -1,   lo: 0,  hi: 100,   st: 1,   unit: "%" },
    iat:      { min: -20, max: 80,  red: 60,   low: -1,   lo: -40, hi: 150,  st: 1,   unit: "°C" },
    maf:      { min: 0,  max: 250,  red: -1,   low: -1,   lo: 0,  hi: 650,   st: 5,   unit: "g/s" },
    baro:     { min: 70, max: 110,  red: -1,   low: -1,   lo: 50, hi: 120,   st: 1,   unit: "kPa" },
    load:     { min: 0,  max: 100,  red: -1,   low: -1,   lo: 0,  hi: 100,   st: 1,   unit: "%" },
    timing:   { min: -10, max: 50,  red: -1,   low: -1,   lo: -64, hi: 64,   st: 1,   unit: "°" },
    runtime:  { min: 0,  max: 240,  red: -1,   low: -1,   lo: 0,  hi: 1000,  st: 5,   unit: "min" },
    stft:     { min: -25, max: 25,  red: -1,   low: -1,   lo: -100, hi: 100, st: 1,   unit: "%" },
    ltft:     { min: -25, max: 25,  red: -1,   low: -1,   lo: -100, hi: 100, st: 1,   unit: "%" },
    o2:       { min: 0,  max: 1.1,  red: -1,   low: -1,   lo: 0,  hi: 1.3,   st: 0.05, unit: "V" },
    fuelp:    { min: 0,  max: 700,  red: -1,   low: -1,   lo: 0,  hi: 1000,  st: 10,  unit: "kPa" },
    fuelrate: { min: 0,  max: 40,   red: -1,   low: -1,   lo: 0,  hi: 200,   st: 1,   unit: "l/h" },
    lambdacmd:{ min: 0.6, max: 1.4, red: -1,   low: -1,   lo: 0,  hi: 2,     st: 0.05, unit: "λ" },
    lambda:   { min: 0.6, max: 1.4, red: -1,   low: -1,   lo: 0,  hi: 2,     st: 0.05, unit: "λ" },
    pedal:    { min: 0,  max: 100,  red: -1,   low: -1,   lo: 0,  hi: 100,   st: 1,   unit: "%" },
    torque:   { min: 0,  max: 100,  red: -1,   low: -1,   lo: -125, hi: 130, st: 1,   unit: "%" },
    milkm:    { min: 0,  max: 1000, red: -1,   low: -1,   lo: 0,  hi: 65535, st: 10,  unit: "km" },
    cat:      { min: 0,  max: 1000, red: 900,  low: -1,   lo: -40, hi: 1500, st: 10,  unit: "°C" },
    egt:      { min: 0,  max: 1000, red: 850,  low: -1,   lo: -40, hi: 1500, st: 10,  unit: "°C" },
    dpfp:     { min: 0,  max: 50,   red: 30,   low: -1,   lo: -10, hi: 200,  st: 1,   unit: "kPa" },
    dpft:     { min: 0,  max: 800,  red: 700,  low: -1,   lo: -40, hi: 1500, st: 10,  unit: "°C" },
    rail:     { min: 0,  max: 2000, red: -1,   low: -1,   lo: 0,  hi: 3000,  st: 10,  unit: "bar" },
    egr:      { min: 0,  max: 100,  red: -1,   low: -1,   lo: 0,  hi: 100,   st: 1,   unit: "%" },
    boostcmd: { min: -1, max: 2.5,  red: -1,   low: -1,   lo: -1, hi: 4,     st: 0.1, unit: "bar" },
    boost:    { min: -1, max: 2,    red: -1,   low: -1,   lo: -1, hi: 3,     st: 0.1, unit: "bar" },
    boostpsi: { min: -15, max: 30,  red: -1,   low: -1,   lo: -15, hi: 45,   st: 1,   unit: "psi" } }
// S3: boost is shown in bar or psi (1 bar = 14.5038 psi); the gauge's own lim.unit says which
var boostUnits = [ { k: "bar", n: "bar" }, { k: "psi", n: "psi" } ]
// S3: each warning row also picks its effect (fx: the lim key holding it)
// does this gauge write numbers along its scale?
function hasScaleNumbers(o) {
    if (!o) return false
    var cl = o.cluster || {}, r = renderer(o), sc = cl.scale || "ticks"
    if (r === "dial") return sc === "numbers" || sc === "wedge" || sc === "fine" || sc === "baton"
    if (r === "artDial" || r === "artShape") return cl.art_nums !== "off"
    if (r === "wing" || r === "step") return true
    if (r === "path") return cl.gp_num !== "off"
    return r === "barflat" && cl.barmarks === "numbers"
}
// a limit row that changes something on this gauge (no scale numbers, no "Numbers on scale")
function limUsed(o, k) {
    if (!o) return false
    var cl = o.cluster || {}
    return k === "shift" ? (cl.shift && cl.shift !== "off") || o.style === "shift" : k === "divs" ? hasScaleNumbers(o) : true
}
function limRows(t) {
    var r = [ { k: "min", t: "Scale starts at" }, { k: "max", t: "Scale ends at" }, { k: "red", t: "Danger starts at", fx: "fxRed" },
              { k: "low", t: "Warning below", fx: "fxLow" }, { k: "high", t: "Warning above", fx: "fxHigh" }, { k: "divs", t: "Numbers on scale" },
              { k: "mark", t: "Extra marker at" } ]
    if (t === "rpm") r.push({ k: "shift", t: "Shift lights flash at" })
    return r
}
var limMarkCols = ["#33c8ff", "#ffd000", "#4cff6a", "#ff3b30", "#ffffff", "#ff7a00"]
// S3: how a warning shows itself (the warning colour always comes on)
var warnFx = [ { k: "", n: "Steady", h: "Colour only" }, { k: "flash", n: "Flash", h: "Fades in and out" }, { k: "strobe", n: "Strobe", h: "Fast hard blink" },
               { k: "pulse", n: "Pulse", h: "Grows and shrinks" }, { k: "glow", n: "Glow", h: "A ring glows round it" }, { k: "shake", n: "Shake", h: "Quick shudder" } ]
// S3e: the chosen car's gauge ranges (File > Car), set by the Studio; they replace limTab's where given
var carRanges = null
function setCar(r) { carRanges = r || null }
function limInfo(t, speedUnit, o) {
    speedUnit = String(speedUnit).split("|")[0]          // the Inspector passes "mph|<car>" so its bindings follow the car
    var b = limInfoBase(t, speedUnit, o)
    if (!carRanges || (t === "boost" && o && o.lim && o.lim.unit === "psi")) return b
    var c = carRanges[t === "speed" ? (speedUnit === "kmh" ? "speed_kmh" : "speed_mph") : t]
    if (!c) return b
    var r = {}; for (var k in b) r[k] = b[k]
    if (c.min !== undefined) r.min = Number(c.min)
    if (c.max !== undefined) { r.max = Number(c.max); r.hi = Math.max(b.hi, r.max) }
    if (c.danger !== undefined) r.red = Number(c.danger)
    if (c.low !== undefined) r.low = Number(c.low)
    return r
}
function limInfoBase(t, speedUnit, o) {
    if (t === "speed" && speedUnit === "kmh") return { min: 0, max: 260, red: -1, low: -1, lo: 0, hi: 400, st: 5, unit: "km/h" }
    if (t === "boost" && o && o.lim && o.lim.unit === "psi") return limTab.boostpsi
    return limTab[t] || limTab.speed
}
function limVal(o, k, unit) {
    var lim = o.lim || {}
    if (lim[k] !== undefined && lim[k] !== null) return lim[k]
    var b = limInfo(o.type, unit, o)
    if (k === "max" && lim.even === true && o.type === "rpm") { var red = lim.red !== undefined ? lim.red : b.red, w = Math.round(b.max / 1000) * 1000; return w < red + 250 ? w + 1000 : w }   // as Gauge.wholeRpm
    return b[k] !== undefined ? b[k] : (k === "divs" ? 0 : -1)
}
function limText(o, k, unit) {
    var v = limVal(o, k, unit), b = limInfo(o.type, unit, o)
    if (k === "divs") return v > 0 ? "" + Math.round(v) : "Automatic"
    if (v < 0 && !(o.type === "boost" && (k === "min" || k === "max"))) return "Off"
    return (b.st < 1 ? Math.round(v * 10) / 10 : Math.round(v)) + " " + b.unit
}
// how a slider's own text shows its number: 100 for a percentage, 1 for the number itself (f: number to text)
function shownMul(f) { var m = ("" + f(1)).match(/-?\d+(\.\d+)?/); return m && Number(m[0]) !== 0 ? Number(m[0]) : 1 }
// slider position 0..1 (right is always the higher number; off is the end where it can never be reached:
// the far right for danger and warning-above, the far left for the rest)
function limTop(k) { return k === "red" || k === "high" }
function limPos(o, k, unit) {
    var v = limVal(o, k, unit), b = limInfo(o.type, unit, o)
    if (k === "divs") return v > 0 ? Math.max(0.04, (v - 2) / 10) : 0
    if (k === "min" || k === "max") return Math.max(0, Math.min(1, (v - b.lo) / (b.hi - b.lo)))
    if (v < 0) return limTop(k) ? 1 : 0
    var a = limVal(o, "min", unit), z = limVal(o, "max", unit), f = Math.max(0, Math.min(1, (v - a) / (z - a)))
    return f
}
function limFromPos(o, k, p, unit, exact) {          // exact: a typed number or one step, so only the very end is "off"
    var b = limInfo(o.type, unit, o), v
    if (k === "divs") v = (exact ? p <= 0 : p < 0.03) ? 0 : Math.round(2 + p * 10)
    else if (k === "min" || k === "max") v = Math.round((b.lo + p * (b.hi - b.lo)) / b.st) * b.st
    else if (limTop(k) ? p >= (exact ? 1 : 0.99) : exact ? p <= 0 : p < 0.03) v = -1
    else {
        var a = limVal(o, "min", unit), z = limVal(o, "max", unit)
        v = Math.round((a + p * (z - a)) / b.st) * b.st
    }
    if (k === "min" && v >= limVal(o, "max", unit)) v = limVal(o, "max", unit) - b.st
    if (k === "max" && v <= limVal(o, "min", unit)) v = limVal(o, "min", unit) + b.st
    return v
}

// ------------------------------------------------------------------ text and label
function labelIconOk(t) { return isGauge(t) }
function labelMode(o) { var x = o.txt || {}; return x.lab === false ? "off" : (x.lab === "icon" && labelIconOk(o.type) ? "icon" : "text") }

// ------------------------------------------------------------------ card shapes and edges
var shapeList = [ { k: "", n: "Standard" }, { k: "rect", n: "Square" }, { k: "slant", n: "Slant left" },
                  { k: "slantr", n: "Slant right" }, { k: "pod", n: "Hex pod" }, { k: "podv", n: "Hex tall" },
                  { k: "pill", n: "Pill" }, { k: "notch", n: "Notch A" }, { k: "notchr", n: "Notch B" },
                  { k: "chevr", n: "Arrow right" }, { k: "chevl", n: "Arrow left" },
                  { k: "cap", n: "Dome top" }, { k: "cup", n: "Dome bottom" },
                  { k: "diamond", n: "Diamond" }, { k: "oval", n: "Oval" },
                  { k: "halfl", n: "Round left" }, { k: "halfr", n: "Round right" },
                  { k: "vcutr", n: "V-cut right" }, { k: "vcutl", n: "V-cut left" },
                  { k: "octagon", n: "Octagon" }, { k: "chamfer", n: "Cut corners" }, { k: "trapup", n: "Wide base" },
                  { k: "trapdown", n: "Wide top" }, { k: "triangle", n: "Triangle" }, { k: "shield", n: "Shield" },
                  { k: "tab", n: "Tab" }, { k: "ticket", n: "Ticket" } ]
// S3: card effects (on any card or plain shape)
var cardFxList = [ { k: "", n: "Plain" }, { k: "gradient", n: "Gradient" }, { k: "glass", n: "Glass" }, { k: "glow", n: "Glow" },
                   { k: "neon", n: "Neon edge" }, { k: "carbon", n: "Carbon" }, { k: "scan", n: "Scan lines" }, { k: "bevel", n: "Bevel" },
                   { k: "inner", n: "Inner shadow" }, { k: "stripes", n: "Race stripes" } ]
var edgeList = [ { n: "Off", clip: false, fade: 0 }, { n: "Hard", clip: true, fade: 0 }, { n: "Soft", clip: true, fade: 0.15 },
                 { n: "Medium", clip: true, fade: 0.3 }, { n: "Wide", clip: true, fade: 0.5 } ]
function edgeIndex(o) {
    var f = o.fade || 0
    if (f > 0.4) return 4
    if (f > 0.2) return 3
    if (f > 0.05) return 2
    return o.clip === true ? 1 : 0
}
// S3: where a glow goes, for the gauge's Glow part and warning glow, and for a card's glow
// S3: patterns a card can have (the same set as a gauge face)
var cardPatterns = [ { k: "", n: "None" }, { k: "grid", n: "Grid" }, { k: "dots", n: "Dot matrix" }, { k: "lines", n: "Lines" }, { k: "diag", n: "Diagonal" },
                     { k: "cross", n: "Crosses" }, { k: "checker", n: "Checker" }, { k: "carbon", n: "Carbon" }, { k: "brushed", n: "Brushed metal" }, { k: "hex", n: "Hex mesh" },
                     { k: "persp", n: "Perspective grid" }, { k: "sunset", n: "Sunset" } ]
// S3g: how a card comes in when the screen starts
var cardStarts = [ { k: "", n: "None" }, { k: "fade", n: "Fade in" }, { k: "grow", n: "Grow in" }, { k: "drop", n: "Drop in" } ]
var cardTilts = [ { k: "", n: "Off" }, { k: "left", n: "Tilt left" }, { k: "right", n: "Tilt right" } ]
var cardGlows = [ { k: "", n: "Off" }, { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" } ]
var cardScreens = [ { k: "", n: "None" }, { k: "scan", n: "Scan lines" } ]
var cardSheens = [ { k: "", n: "Off" }, { k: "soft", n: "Soft sheen" }, { k: "rich", n: "Rich sheen" } ]
var cardGlass = [ { k: "", n: "Off" }, { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" } ]
var cardShades = [ { k: "", n: "Off" }, { k: "soft", n: "Soft" }, { k: "strong", n: "Strong" } ]
var cardSweeps = [ { k: "", n: "Off" }, { k: "soft", n: "Soft" }, { k: "bright", n: "Bright" } ]
var glowDirs = [ { k: "", n: "Inside" }, { k: "out", n: "Outside" }, { k: "both", n: "Both" }, { k: "centre", n: "From the centre" } ]
var alignList = [ { k: "", n: "Auto" }, { k: "left", n: "Left" }, { k: "centre", n: "Centre" }, { k: "right", n: "Right" } ]
var lineStyles = [{ k: "", n: "Solid" }, { k: "dash", n: "Dashes" }, { k: "dots", n: "Dots" }, { k: "blocks", n: "Blocks" }, { k: "double", n: "Double" },
                  { k: "ticks", n: "Ticks" }, { k: "taper", n: "Tapered" }, { k: "fade", n: "Faded ends" }, { k: "arrow", n: "Arrow" }]
function isKit(o) { return !!o && Kit.has(o.type) && Kit.styled(o.type, o.cluster || ({})) }      // made of parts (PartKit.js)
function isInfoType(t) { return t === "clock" || t === "obc" }

// the outline of a card shape as [x, y] points in a W x H box (straight edges get a middle point too):
// the starting points of the shape-points editor
function shapePoints(k, W, H) {
    var m = Math.min(W, H), kk = Math.min(H * 0.3, W * 0.18), P = [], i
    function arcPts(cx, cy, r, a0, a1, n) { var o = []; for (var j = 0; j <= n; ++j) { var a = a0 + (a1 - a0) * j / n; o.push([cx + r * Math.cos(a), cy + r * Math.sin(a)]) } return o }
    function quad(p0, c, p1, n) { var o = []; for (var j = 1; j <= n; ++j) { var t = j / n; o.push([(1 - t) * (1 - t) * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0], (1 - t) * (1 - t) * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1]]) } return o }
    var straight = true
    switch (k) {
    case "slant": var s1 = Math.min(H * 0.45, W * 0.2); P = [[s1, 0], [W, 0], [W - s1, H], [0, H]]; break
    case "slantr": var s2 = Math.min(H * 0.45, W * 0.2); P = [[0, 0], [W - s2, 0], [W, H], [s2, H]]; break
    case "podv": var kv = Math.min(H * 0.18, W * 0.3); P = [[W / 2, 0], [W, kv], [W, H - kv], [W / 2, H], [0, H - kv], [0, kv]]; break
    case "pod": P = [[kk, 0], [W - kk, 0], [W, H / 2], [W - kk, H], [kk, H], [0, H / 2]]; break
    case "notch": P = [[kk, 0], [W, 0], [W, H - kk], [W - kk, H], [0, H], [0, kk]]; break
    case "notchr": P = [[0, 0], [W - kk, 0], [W, kk], [W, H], [kk, H], [0, H - kk]]; break
    case "chevr": var kc = Math.min(W * 0.3, H * 0.5); P = [[0, 0], [W - kc, 0], [W, H / 2], [W - kc, H], [0, H]]; break
    case "chevl": var kl = Math.min(W * 0.3, H * 0.5); P = [[kl, 0], [W, 0], [W, H], [kl, H], [0, H / 2]]; break
    case "vcutr": var kr = Math.min(W * 0.4, H * 0.5); P = [[0, 0], [W, 0], [W - kr, H / 2], [W, H], [0, H]]; break
    case "vcutl": var kq = Math.min(W * 0.4, H * 0.5); P = [[0, 0], [W, 0], [W, H], [0, H], [kq, H / 2]]; break
    case "diamond": P = [[W / 2, 0], [W, H / 2], [W / 2, H], [0, H / 2]]; break
    case "octagon": var ko = m * 0.29; P = [[ko, 0], [W - ko, 0], [W, ko], [W, H - ko], [W - ko, H], [ko, H], [0, H - ko], [0, ko]]; break
    case "chamfer": var kh = m * 0.14; P = [[kh, 0], [W - kh, 0], [W, kh], [W, H - kh], [W - kh, H], [kh, H], [0, H - kh], [0, kh]]; break
    case "trapup": var ku = Math.min(W * 0.22, H * 0.6); P = [[ku, 0], [W - ku, 0], [W, H], [0, H]]; break
    case "trapdown": var kd = Math.min(W * 0.22, H * 0.6); P = [[0, 0], [W, 0], [W - kd, H], [kd, H]]; break
    case "triangle": P = [[W / 2, 0], [W, H], [0, H]]; break
    case "tab": var kt = Math.min(H * 0.28, W * 0.2), tw = W * 0.42; P = [[0, kt], [W * 0.04, 0], [tw, 0], [tw + kt, kt], [W, kt], [W, H], [0, H]]; break
    case "pill": straight = false; var rp = m / 2; P = arcPts(W - rp, H / 2, rp, -Math.PI / 2, Math.PI / 2, 8).concat(arcPts(rp, H / 2, rp, Math.PI / 2, Math.PI * 1.5, 8)); break
    case "oval": straight = false; for (i = 0; i < 24; ++i) P.push([W / 2 + W / 2 * Math.cos(i * Math.PI / 12), H / 2 + H / 2 * Math.sin(i * Math.PI / 12)]); break
    case "cap": straight = false; var rc = Math.min(W * 0.5, H * 0.35); P = [[0, H], [0, rc]].concat(quad([0, rc], [0, 0], [rc, 0], 4), [[W / 2, 0]], [[W - rc, 0]], quad([W - rc, 0], [W, 0], [W, rc], 4), [[W, H]]); break
    case "cup": straight = false; var ru = Math.min(W * 0.5, H * 0.35); P = [[0, 0], [W, 0], [W, H - ru]].concat(quad([W, H - ru], [W, H], [W - ru, H], 4), [[W / 2, H]], [[ru, H]], quad([ru, H], [0, H], [0, H - ru], 4)); break
    case "halfl": straight = false; var rl = Math.min(H / 2, W * 0.9); P = [[W, 0], [W, H / 2], [W, H], [rl, H]].concat(quad([rl, H], [0, H], [0, H / 2], 5), quad([0, H / 2], [0, 0], [rl, 0], 5)); break
    case "halfr": straight = false; var rr = Math.min(H / 2, W * 0.9); P = [[0, 0], [0, H / 2], [0, H], [W - rr, H]].concat(quad([W - rr, H], [W, H], [W, H / 2], 5), quad([W, H / 2], [W, 0], [W - rr, 0], 5)); break
    default: P = [[0, 0], [W, 0], [W, H], [0, H]]
    }
    if (straight) {
        var Q = []
        for (i = 0; i < P.length; ++i) { var n2 = P[(i + 1) % P.length]; Q.push(P[i]); Q.push([(P[i][0] + n2[0]) / 2, (P[i][1] + n2[1]) / 2]) }
        P = Q
    }
    return P
}
// the item's outline as flat fractions [x0, y0, x1, y1 ...]: its own dragged points, or its shape's standard ones
function shapeNorm(o, aspect) {
    var adj = o.shapeadj || {}
    if (adj.pts && adj.pts.length >= 6) return adj.pts.slice()
    var P = shapePoints(o.shape || "", aspect, 1), out = []
    for (var i = 0; i < P.length; ++i) { out.push(Math.round(P[i][0] / aspect * 1000) / 1000); out.push(Math.round(P[i][1] * 1000) / 1000) }
    var f = o.fx || {}                                      // flipped: so are the points it starts from
    for (i = 0; i < out.length; i += 2) { if (f.flipx === true) out[i] = 1 - out[i]; if (f.flipy === true) out[i + 1] = 1 - out[i + 1] }
    return out
}
function shapeMore(f) {                                     // a new point in the middle of every edge
    var n = f.length / 2, o = []
    if (n >= 64) return f
    for (var i = 0; i < n; ++i) {
        var j = (i + 1) % n
        o.push(f[i * 2], f[i * 2 + 1], Math.round((f[i * 2] + f[j * 2]) / 2 * 1000) / 1000, Math.round((f[i * 2 + 1] + f[j * 2 + 1]) / 2 * 1000) / 1000)
    }
    return o
}

// ------------------------------------------------------------------ the item's own colours
// which colour roles an item really uses, worded for it: [{ k, n, d }]
var gaugeRoles = {
    dial: ["needle", "needleHub", "infill", "dialText", "gaugeLabels", "track"],
    artDial: ["dialText", "gaugeLabels", "artNums"], artShape: ["dialText", "gaugeLabels", "artNums"],
    arc: ["needle", "dialText", "gaugeLabels", "track"], twin: ["needle", "dialText", "gaugeLabels", "track"], step: ["needle", "dialText", "gaugeLabels", "track"],
    path: ["needle", "needleHub", "infill", "dialText", "gaugeLabels", "track"],
    wing: ["needle", "infill", "dialText", "gaugeLabels", "track"],
    bar: ["infill", "dialText", "gaugeLabels", "track"], barLine: ["needle", "infill", "dialText", "gaugeLabels", "track"],
    barSlant: ["infill", "dialText", "gaugeLabels", "track"], barRamp: ["infill", "dialText", "gaugeLabels", "track"],
    seg: ["infill", "dialText", "gaugeLabels", "track"],
    vbar: ["needle", "dialText", "gaugeLabels", "track"], spark: ["needle", "dialText", "gaugeLabels", "track"], minimal: ["needle", "dialText", "gaugeLabels", "track"],
    shiftStrip: ["dialText", "gaugeLabels"],
    text: ["text"], textCaps: ["text", "gaugeLabels"], textRule: ["needle", "text", "gaugeLabels"],
    digital: ["dialText", "gaugeLabels"], digSplit: ["dialText", "gaugeLabels"], digBox: ["dialText", "gaugeLabels", "track"], digGhost: ["dialText", "gaugeLabels", "track"] }
function gaugeComp(o) {
    var st = o.style || "dial", cl = o.cluster || {}, art = cl.art || "", d = cl.dialv || "round"
    switch (st) {
    case "dial":
        if (art.indexOf("step_") === 0) return "step"
        if (art.indexOf("_") > 0) return "artShape"
        if (art !== "" && d === "round") return "artDial"
        return d === "wing" ? "wing" : (d === "arc" ? "arc" : (d === "twin" ? "twin" : (d === "step" ? "step" : (d === "path" ? "path" : "dial"))))
    case "vbar": case "segments":
    case "bar": { var b = barShapeOf(o); return b === "slant" ? "barSlant" : (b === "ramp" ? "barRamp" : (b === "line" ? "barLine" : (["blocks", "tacho", "chev", "dots", "fins", "pills"].indexOf(b) >= 0 ? "seg" : (b === "pointer" ? "barLine" : "bar")))) }
    case "text": { var t = cl.textv || "plain"; return t === "caps" ? "textCaps" : (t === "rule" || t === "stripe" || t === "box" ? "textRule" : "text") }
    case "arc": return "arc"
    case "spark": return "spark"
    case "minimal": return "minimal"
    case "shift": return "shiftStrip"
    }
    var g = cl.digv || "plain"
    return g === "boxed" ? "digBox" : (g === "ghost" ? "digGhost" : (g === "split" ? "digSplit" : "digital"))
}
// the same for the items made of parts, where they differ
var kitTexts = {
    any: { glow: "Glow", trayBg: "Background", track: "Tiles and empty parts", text: "Buttons", accent: "Main colour", needle: "Hand", dialText: "Numbers", dimText: "Small text", redZone: "Warning" },
    clock: { dialText: "Time, hands and marks", dimText: "Date and small marks", accent: "Second hand, ring and line", trayBg: "Background and watch face", track: "Tiles and unlit ring" },
    obc: { dialText: "Trip numbers", dimText: "Names and units", accent: "Icons and stripes", trayBg: "Background and tiles", track: "Counter drums and lines", text: "Reset button" },
    gear: { dialText: "Gear number", dimText: "Other gears and caption", accent: "The gear you are in, revs", trayBg: "Background, gate and knob", track: "Slots, tile and empty ring", redZone: "Reverse and near the limit" },
    laptimer: { dialText: "This lap", dimText: "Names and older laps", accent: "Best lap, ahead, start button", redZone: "Behind", needle: "Stopwatch hand", track: "Tiles, bar and stopwatch case", trayBg: "Background and stopwatch face", text: "Other buttons" },
    dtc: { trayBg: "Background and code reader", track: "Behind each code, buttons", text: "Button words" },
    camera: { trayBg: "Monitor frame", accent: "Rim, corner marks, front wheels", dialText: "Speed", dimText: "Heading and car" } }
var otherTexts = {
    menu: { text: "Icon and word" },
    label: { text: "Letters", glow: "Neon glow" },
    laptimer: { accent: "Running time", dialText: "Stopped time", dimText: "Previous times" },
    gear: { dialText: "Gear number", dimText: "Caption", redZone: "Reverse" },
    dtc: { accent: "Fault codes", dialText: "Heading", dimText: "Meanings and hints", redZone: "Engine light on" },
    visual: { visLow: "Low sound (bass)", visMid: "Middle sound", visHigh: "High sound", visFloor: "Floor grid", visFill: "Hiding fill" },
    gforce: { accent: "Dot glow and rings", needle: "G dot", dialText: "G number", dimText: "Outer ring and labels", track: "Grid lines", redZone: "Hard cornering" },
    clock: { text: "Time", dimText: "Date" },
    obc: { text: "Trip numbers", dimText: "Trip headings" },
    roof: { accent: "Pressed button", text: "Button names", dimText: "Status line" },
    music: { accent: "Played part and play button", track: "Rest of the bar, filled buttons", trayBg: "Panel, empty cover, cassette", dialText: "Song name", dimText: "Artist, times, app", text: "Skip buttons", needle: "Scrub handle" },
    volume: { accent: "Volume level", track: "Empty part", dialText: "Volume number", text: "Icons and buttons", needle: "Handle or pointer", dimText: "Scale marks", redZone: "Loud colour" },
    controls: { accent: "Active button", text: "Button names", track: "Slider track", dimText: "Fader ticks, search hint", trayBg: "Apps tray background" },
    custom: { accent: "Main colour", needle: "Needle or marker", dialText: "Numbers", text: "Text", dimText: "Small text", track: "Empty part", redZone: "Danger", warningZone: "Warning" },
    carplay: { accent: "Icons", text: "App names and heading", dimText: "Small text" },
    zcar: { solidPaint: "Paint", solidRoof: "Soft top", solidWheels: "Wheels", solidTyres: "Tyres", solidBrakes: "Brakes", solidGlass: "Glass", solidInterior: "Interior", solidSeats: "Seats", solidTrim: "Trim and grille", solidChrome: "Chrome", solidExhaust: "Exhaust", solidMirrors: "Mirror strip", carLines: "Model lines", carRoof: "Roof lines", carWheels: "Wheel lines", carGlass: "Glass lines", carPaint: "Edging stripe",
            roadMarks: "Road lines", carHighlight: "Scan line", carFault: "Brake glow", carHeadlights: "Headlights",
            carHighbeam: "High beam", carTaillights: "Tail lights", carSignal: "Indicators", carReverse: "Reverse light" },
    lamps: { lampOff: "Unlit lamps" } }
function gaugeRoleName(r, c) {
    var arcy = c === "arc" || c === "wing" || c === "step" || c === "twin" || c === "path", bary = c === "bar" || c === "barLine" || c === "barSlant" || c === "barRamp"
    var dig = c === "digital" || c === "digSplit" || c === "digBox" || c === "digGhost"
    switch (r) {
    case "needle": return c === "dial" ? "Needle" : (arcy ? "Arc fill" : (c === "barLine" || c === "minimal" ? "Marker" : (bary ? "Bar fill" : (c === "spark" ? "Graph line" : "Rule"))))
    case "glow": return "Glow"
    case "rlGlow": return "Glow near the red line"
    case "shLow": return "Shift lights, first"
    case "shMid": return "Shift lights, middle"
    case "shHigh": return "Shift lights, last"
    case "shFlash": return "Shift lights, flash"
    case "artNums": return "Scale numbers"
    case "artFrom": return "Start colour"
    case "artTo": return "End colour"
    case "pattern": return "Face pattern"
    case "patSky": return "Pattern sky"
    case "patSun": return "Sunset sun"
    case "needleHub": return c === "path" ? "Head at the value" : "Needle cap"
    case "infill": return c === "path" ? "Lit scale marks" : c === "seg" ? "Lit blocks" : (c === "textRule" ? "Rule" : (bary ? "Bar fill" : "Lit marks"))
    case "dialText": return dig ? "Digits" : "Big number"
    case "text": return "Text"
    case "gaugeLabels": return isDialRenderer(c) ? "Dial names and numbers" : "Label"
    case "track": return dig ? "Unlit digits" : (bary || c === "seg" ? "Empty bar" : "Empty marks")
    case "warningZone": return "Caution"
    case "redZone": return "Danger"
    }
    return r
}
// The model widget's colours: the model's (only those of parts it has, solid colours or line colours by its look),
// the highlight colour when an effect is on, and the scenery's line and stripe colours. models = the CarModels list; leave it out
// to get every colour the widget could use.
var zcLineKeys = { carLines: [], carRoof: ["roof"], carWheels: ["wheels", "rims", "tyres", "brakes"], carGlass: ["glass"] }
var zcSolidKeys = { solidPaint: ["paint"], solidRoof: ["roof"], solidWheels: ["wheels", "rims"], solidTyres: ["tyres"], solidBrakes: ["brakes"],
    solidGlass: ["glass"], solidInterior: ["interior"], solidSeats: ["seats"], solidTrim: ["trim"], solidChrome: ["chrome"], solidExhaust: ["exhaust"],
    solidMirrors: ["mirror"] }
var zcLampKeys = { carHeadlights: ["headlights"], carTaillights: ["taillights", "brakes"], carSignal: ["indicatorsl", "indicatorsr"], carReverse: ["reverselamps"] }
function zcarColourKeys(cl, models) {
    if (!models) return Object.keys(zcSolidKeys).concat(Object.keys(zcLineKeys), Object.keys(zcLampKeys), ["carHighlight", "roadMarks", "carPaint"])
    var out = []
    function add(k) { if (out.indexOf(k) < 0) out.push(k) }
    // every model in the stack (Model, and the copies added under it) contributes the colours of the parts it has
    Z.stackKeys(cl, {}, "model").forEach(function (mk) {
        var id = Z.get(cl, {}, mk), info = null
        for (var i = 0; i < models.length; ++i) if (models[i].id === id) info = models[i]
        var have = {}
        ;((info && info.parts) || []).forEach(function (f) { have[f.slice(f.indexOf("_") + 1, -4)] = true })
        function has(list) { return list.length === 0 || list.some(function (p) { return have[p] }) }
        var set = Z.get(cl, {}, mk + "_look") === "solid" ? zcSolidKeys : zcLineKeys
        if (info) {
            Object.keys(set).forEach(function (k) { if (has(set[k])) add(k) })
            Object.keys(zcLampKeys).forEach(function (k) { if (zcLampKeys[k].some(function (p) { return have[p] })) add(k) })
        }
    })
    if (Z.get(cl, {}, "fx1_on") === true || Z.get(cl, {}, "fx2_on") === true) add("carHighlight")      // the scan line and other effects
    ;["roadMarks", "carPaint"].forEach(add)
    return out
}
// (warning lamps are the fixed fdc2-telltales set: their colours are locked, only the unlit look can change)
function colourRoles(o, models) {
    var t = o.type, keys = [], cl = o.cluster || {}
    if (isGauge(t)) {
        var c = gaugeComp(o), have = gaugeRoles[c] || [], order = ["needle", "needleHub", "infill", "dialText", "text", "gaugeLabels", "artNums", "track"]
        var stepArt = cl.art && cl.art.indexOf("step_") === 0
        if (stepArt) keys.push("artFrom", "artTo")
        for (var i = 0; i < order.length; ++i) if (have.indexOf(order[i]) >= 0 && !(c === "path" && order[i] === "needleHub" && (cl.gp_head || "off") === "off") && !(c === "path" && order[i] === "infill" && cl.gp_tick === "off") && !(stepArt && order[i] === "needle")) keys.push(order[i])
        if (cl.glow && cl.glow !== "off" && relevant(o, "glow")) keys.push("glow")        // S3k: the glow's own colour
        if (t === "rpm" && ((cl.shift && cl.shift !== "off") || o.style === "shift")) keys.push("shLow", "shMid", "shHigh", "shFlash")   // S3k
        if (cl.bg && cl.bg !== "plain" && cl.bg !== "picture") keys.push("pattern")      // S3g: every gauge type has patterns
        if (cl.bg === "persp" || cl.bg === "sunset") keys.push("patSky")
        if (cl.bg === "sunset") keys.push("patSun")
        if (cl.rl_edge === true || cl.rl_tint === true) keys.push("rlGlow")
        // every effect that is on has its colour here
        function fx(k) { return !!cl[k] && cl[k] !== "off" && cl[k] !== "none" && relevant(o, k) }
        if (fx("texture")) keys.push("gTex")
        if (fx("glass")) keys.push("gGlass")
        if (fx("shimmer")) keys.push("gShim")
        if (fx("trail")) keys.push("gTrail")
        if (fx("peak")) keys.push("gPeak")
        if (fx("bezel") && !(cl.mo && cl.mo.bezel && (cl.mo.bezel.mat || cl.mo.bezel.rim))) keys.push("gBezel")
        keys.push("warningZone", "redZone")
    } else {
        switch (t) {
        case "gforce": keys = ["accent", "needle", "dialText", "dimText", "track", "redZone"]; break
        case "visual": keys = ["visLow", "visMid", "visHigh", "visFloor", "visFill"]; break
        case "clock": case "obc": keys = Kit.styled(t, cl) ? Kit.colours(t, cl) : ["text", "dimText"]; break
        case "roof": keys = ["accent", "text", "dimText"]; break
        case "volume": keys = VL.colours(cl); break
        case "music": keys = PL.colours(cl); break
        case "camera": keys = Kit.styled(t, cl) ? Kit.colours(t, cl) : []; break
        case "laptimer": keys = Kit.styled(t, cl) ? Kit.colours(t, cl) : ["accent", "dialText", "dimText"]; break
        case "gear": keys = Kit.styled(t, cl) ? Kit.colours(t, cl) : ["dialText", "dimText", "redZone"]; break
        case "dtc": keys = Kit.styled(t, cl) ? Kit.colours(t, cl) : ["accent", "dialText", "dimText", "redZone"]; break
        case "controls": keys = cl.look === "retro" ? ["accent", "text", "track", "dimText"] : ["accent", "text", "track"]
                         if (cl.bglow && cl.bglow !== "off") keys.push("glow")
                         if (cl.bglass && cl.bglass !== "off") keys.push("btGlass")
                         if (ML.opens({ type: t, cluster: cl })) keys = keys.concat(["mnBg", "mnText", "mnDim", "mnAccent", "mnBtn"], cl.mn_rows === "plain" ? [] : ["mnLine"])
                         if (cl.tray === true) keys = keys.concat(["dimText", "trayBg"]).filter(function (x, i, a) { return a.indexOf(x) === i }); break
        case "carplay": keys = ["accent", "text", "dimText"]; break
        case "custom": keys = ["accent", "needle", "dialText", "text", "dimText", "track", "redZone", "warningZone"]; break
        case "zcar": keys = zcarColourKeys(cl, models); break
        case "lamps": keys = cl.show === "lit" ? [] : ["lampOff"]; break
        case "scene": keys = cl.sc === "own" ? [] : ["scSky", "scGlow", "scLight"]; break
        case "cog": keys = (cl.cg_hub || "") !== "" || (Cogs.get(cl.cg_style || "spoke").swing && cl.cg_spring !== false) ? ["cogMetal", "cogHub"] : ["cogMetal"]; break
        case "menu": keys = ["text", "mnBg", "mnText", "mnDim", "mnAccent", "mnBtn"].concat(cl.mn_rows === "plain" ? [] : ["mnLine"]); break
        case "label": keys = cl.lb_look === "neon" ? ["text", "glow"] : ["text"]; break
        case "line": keys = cl.glow && cl.glow !== "off" ? ["lnGlow"] : []; break
        case "shape": case "picture": keys = []; break
        }
    }
    if (o.bare !== true) keys = keys.concat(madeOf(o) ? ["card"] : ["card", "cardBorder"])
    if (madeOf(o)) { var mf = o.fx; if ((mf.rim || "") !== "" || mf.frame === true) keys.push("matRim"); if ((mf.fix || "") !== "") keys.push("matFix"); if (mf.seam === true) keys.push("matThread") }
    if (o.bare !== true) {                        // what has been put on the card (Card tab)
        var cf = o.fx || {}
        if (cf.cpat) keys.push("cPat")
        if (cf.cpat === "persp" || cf.cpat === "sunset") keys.push("cPatSky")
        if (cf.cpat === "sunset") keys.push("cPatSun")
        if (cf.cglow) keys.push("cGlow")
        ;[["ctex", "cTex"], ["cfin", "cFin"], ["cvig", "cVig"], ["cglass", "cGlass"], ["cshim", "cShim"]].forEach(function (e) { if (cf[e[0]]) keys.push(e[1]) })
    }
    pieces(o).forEach(function (p) {              // the pieces that are made of something
        var m = cl.mo ? cl.mo[p] : null; if (!m || (!m.mat && !m.rim)) return
        if (m.mat) keys.push("mo_" + p); if (m.rim) keys.push("mor_" + p); if (m.fix && Made.screwed.indexOf(p) >= 0) keys.push("mof_" + p)
    })
    var c2 = isGauge(t) ? gaugeComp(o) : ""
    return keys.map(function (r) {
        var mk = /^mo([rf]?)_(.+)$/.exec(r)
        var n = mk ? Made.name(mk[2]) + (mk[1] === "r" ? ": rim" : mk[1] === "f" ? ": screws" : "") : matNames[r] ? matNames[r] : r === "card" ? (madeOf(o) && Mat.get(o.fx.mat || "") ? Mat.get(o.fx.mat).n + " colour" : "Card colour") : (r === "cardBorder" ? ({ glow: "Card outline and its glow", neon: "Neon edge", stripes: "Card outline and stripes" })[(o.fx || {}).card || ""] || "Card outline"
              : (isGauge(t) ? gaugeRoleName(r, c2) : ((Kit.styled(t, cl) && t !== "music" ? (kitTexts[t] || {})[r] : "") || (otherTexts[t] || {})[r] || kitTexts.any[r] || r)))
        return { k: r, n: n }
    })
}

// the colours of effects follow the theme (or what they lie on) until one is picked: picking another colour does not pin them
function followsOn(k, type) { return /^(c[A-Z]|g[A-Z]|btGlass|lnGlow)/.test(k) || (k === "glow" && !isGauge(type) && type !== "label") }
// the colour of an effect, by its layer (Bring forward / Send back sit beside it, in LayerSteps.qml)
var cardInk = { pat: "cPat", tex: "cTex", fin: "cFin", vig: "cVig", glass: "cGlass", glow: "cGlow", shim: "cShim", rim: "matRim" }
var gaugeInk = { pattern: "pattern", glow: "glow", texture: "gTex", glass: "gGlass", shimmer: "gShim", trail: "gTrail", peak: "gPeak", shift: "shLow" }
var matNames = { cPat: "Card pattern", cPatSky: "Card pattern: sky", cPatSun: "Card pattern: sun", cGlow: "Card glow", cTex: "Card scan lines", cFin: "Card sheen", cVig: "Card edge shading",
                 cGlass: "Card glass reflection", cShim: "Card light sweep", gTex: "Scan lines", gGlass: "Glass reflection", gShim: "Light sweep", gTrail: "Needle trail",
                 gPeak: "Highest value mark", gBezel: "Ring round the dial", btGlass: "Glass reflection", lnGlow: "Line glow", matRim: "Rim", matFix: "Screws", matThread: "Stitches", scSky: "Sky", scGlow: "Glow", scLight: "Lights", cogMetal: "Metal", mnBg: "Background", mnText: "Words", mnDim: "Small words", mnAccent: "Main colour", mnBtn: "Icon boxes and buttons", mnLine: "Lines and edges", cogHub: "Middle and spring" }
// is this item's card made of a material (or has it a rim)? (Materials.js)
// the pieces of an item that can be made of a material (Made.js)
function pieces(o) {
    var cl = o.cluster || {}, t = o.type, c = isGauge(t) ? gaugeComp(o) : ""
    if (isGauge(t) && (c === "seg" || c.indexOf("bar") === 0) && (o.style === "bar" || o.style === "vbar" || o.style === "segments")) c = "bar"
    var kit = Kit.styled(t, cl) && t !== "music" || t === "music"
    return Made.pieces(t, cl, c, kit ? function (k) { return Kit.get(t, cl, k) } : null, function (p) { return isGauge(t) ? p === "letters" && ((o.txt || {}).val !== false || labelMode(o) !== "off") : Kit.shows(t, cl, p) })
}
function withAll(o, patch) { var r = copy(o || {}); for (var k in patch) { if (patch[k] === "" || patch[k] === undefined) delete r[k]; else r[k] = patch[k] } return r }
var matKeys = ["mat_pic", "mat_name", "mat_col", "mat", "mat_g", "mat_b", "mat_s", "mat_edge", "mat_sunk", "rim", "rim_w", "rim_m", "frame", "fix", "fix_n", "fix_s", "fix_in", "seam", "seam_in", "drop", "lamp", "lamp_move"]
function madeOf(o) { var f = o ? o.fx || {} : {}; return !!o && o.bare !== true && ((f.mat || "") !== "" || (f.rim || "") !== "" || f.frame === true) }
function matFx(f) { var r = {}; matKeys.forEach(function (k) { if (f && f[k] !== undefined && f[k] !== "") r[k] = f[k] }); return r }
// S3v: the Colours tab's drop-downs: which part each colour belongs to
var colourGroups = [ { g: "card", n: "Card" }, { g: "face", n: "Face and pattern" }, { g: "needle", n: "Needle" },
                     { g: "fill", n: "Fill, bar and scale" }, { g: "text", n: "Text and numbers" }, { g: "warn", n: "Warnings" },
                     { g: "glow", n: "Glow" }, { g: "fx", n: "Effects" }, { g: "shift", n: "Shift lights" }, { g: "accent", n: "Highlights" },
                     { g: "lamps", n: "Lamps" }, { g: "line", n: "Line" }, { g: "model", n: "Model" }, { g: "vis", n: "Visualiser" }, { g: "scene", n: "Scene" }, { g: "cog", n: "Cog wheel" }, { g: "menu", n: "The menu" }, { g: "made", n: "Parts" }, { g: "other", n: "Other" } ]
function colourGroup(k, type) {
    if (/^mo[rf]?_/.test(k)) return "made"
    switch (k) {
    case "card": case "cardBorder": case "matRim": case "matFix": case "matThread": return "card"
    case "scSky": case "scGlow": case "scLight": return "scene"
    case "cogMetal": case "cogHub": return "cog"
    case "mnBg": case "mnText": case "mnDim": case "mnAccent": case "mnBtn": case "mnLine": return "menu"
    case "cPat": case "cPatSky": case "cPatSun": return "card"
    case "cGlow": return "glow"
    case "cTex": case "cFin": case "cVig": case "cGlass": case "cShim": case "gTex": case "gGlass": case "gShim": case "gTrail": case "gPeak": case "btGlass": return "fx"
    case "gBezel": return "face"
    case "lnGlow": return "line"
    case "pattern": case "patSky": case "patSun": return "face"
    case "needle": case "needleHub": return "needle"
    case "infill": case "track": case "artFrom": case "artTo": return "fill"
    case "dialText": case "text": case "gaugeLabels": case "artNums": case "dimText": return "text"
    case "warningZone": case "redZone": case "rlGlow": return "warn"
    case "glow": return "glow"
    case "shLow": case "shMid": case "shHigh": case "shFlash": return "shift"
    case "accent": return type === "volume" || type === "music" ? "fill" : "accent"
    case "lampOff": return "lamps"
    case "visLow": case "visMid": case "visHigh": case "visFloor": case "visFill": return "vis"
    case "trayBg": return "card"
    }
    return type === "zcar" ? "model" : "other"
}

// ------------------------------------------------------------------ Z4 car
// ------------------------------------------------------------------ flip (the gauge runs the other way)
// Flip mirrors the drawn gauge (numbers stay readable). Named for what this gauge does.
function flipLabel(o) {
    var inv = (o.lim || {}).inv === true, r = renderer(o), st = o.style || "dial"
    if (barUp(o)) return inv ? "Fills top to bottom" : "Fills bottom to top"
    if (r === "dial" || r === "artDial") return inv ? "Needle sweeps right to left" : "Needle sweeps left to right"
    if (["wing", "arc", "twin", "step", "path", "artShape", "s_arc"].indexOf(r) >= 0) return inv ? "Arc grows right to left" : "Arc grows left to right"
    return inv ? "Fills right to left" : "Fills left to right"
}
// the zone an item fills most, as the zone object (for the zone picker), or null
function bestZone(o, aspect) {
    var zs = zones(aspect), best = null, ba = 0
    for (var i = 0; i < zs.length; ++i) {
        var z = zs[i]
        if (z.n === "Whole screen") continue
        var w = Math.min(o.x + o.w, z.x + z.w) - Math.max(o.x, z.x), h = Math.min(o.y + o.h, z.y + z.h) - Math.max(o.y, z.y)
        if (w <= 0 || h <= 0) continue
        var a = (w * h) / Math.max(o.w * o.h, z.w * z.h)        // how well they match (1 = the same box)
        if (a > ba) { ba = a; best = z }
    }
    return ba > 0.5 ? best : null
}

buildShapeParts()
// the menu button's ready looks (Style tab > Menu button): the card's shape and what is on it. Everything can be changed after
var menuBtnLooks = [ { k: "tab", n: "Corner tab", p: { bare: false, shape: "notch" }, c: {} },
                     { k: "square", n: "Square", p: { bare: false, shape: "rect" }, c: {} },
                     { k: "round", n: "Round", p: { bare: false, shape: "oval" }, c: {} },
                     { k: "eight", n: "Eight sides", p: { bare: false, shape: "octagon" }, c: { mb_icon: "home", mb_word: "MENU", mb_size: 1.1 } },
                     { k: "word", n: "With a word", p: { bare: false, shape: "chamfer" }, c: { mb_word: "MENU" } },
                     { k: "bare", n: "Icon only", p: { bare: true, shape: "" }, c: { mb_size: 1.3 } } ]
var menuIcons = [ { k: "", n: "Lines" }, { k: "widgets", n: "Tiles" }, { k: "home", n: "Home" }, { k: "settings", n: "Settings" }, { k: "none", n: "None" } ]
var menuFroms = [ { k: "", n: "Left" }, { k: "right", n: "Right" }, { k: "bottom", n: "Bottom" } ]
var menuRows = [ { k: "", n: "Lines" }, { k: "cards", n: "Cards" }, { k: "plain", n: "Plain" } ]
var menuShapes = [ { k: "", n: "Cut corners" }, { k: "soft", n: "Rounded" }, { k: "rect2", n: "Square" }, { k: "round", n: "Round" } ]
