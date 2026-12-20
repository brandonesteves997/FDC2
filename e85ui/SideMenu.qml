import QtQuick
import "ZcSlots.js" as Z
import "VisDefaults.js" as VD

// OEM-style side menu. Slides in from the left edge (tap the small edge tab).
//   left column  : scrollable list with sub-lists (Menu > Widgets > Gauges > Speed ...)
//   right column : PREVIEW of whatever is highlighted, then HOW / WHERE it will be placed
// Tap a row = highlight it (the preview updates). Tap it again, or press the big button
// under the preview, to apply it. Rows with a > open a sub-list.
//
// STYLE EDITOR: "Create style" (or "Edit this style") keeps the menu in editor mode - the item
// list stays available - until the style is named with the keyboard and saved, or discarded.
Item {
    id: sm
    property bool shown: false
    property bool suppressed: false            // true while Edit Layout / colour editor is open
    signal clusterTest(bool on)
    property bool clusterTestOn: false
    readonly property bool editorOn: typeof EditorEnabled !== "undefined" && EditorEnabled === true   // false in the head unit (themes are designed in the FDC2 Studio)
    readonly property bool onRight: Config.menuSide === "right"

    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property bool sheet: Config.menuLayout === "sheet"          // bottom sheet instead of the side panel
    readonly property real pw: sheet ? width : (width < height * 1.7 ? width * 0.94 : Math.min(width * 0.52, height * 2.4))
    readonly property real ph: sheet ? height * 0.64 : height
    readonly property real lw: pw * 0.42
    readonly property real gap: u * 0.02
    readonly property real rowH: u * 0.115
    readonly property real aspect: Math.max(1.2, width / Math.max(1, height))     // screen shape: zones adapt to it
    readonly property bool styling: Layouts.styling

    // ---------------------------------------------------------------- data
    readonly property var wNames: ({ rpm: "RPM", speed: "Speed", coolant: "Coolant", oil: "Oil", fuel: "Fuel",
                                     volt: "Battery", throttle: "Throttle", clock: "Clock", obc: "Trip info",
                                     lamps: "Lamps", roof: "Roof and window panel", zcar: "Model", carplay: "CarPlay", volume: "Volume", gforce: "G-force", visual: "Visualiser", laptimer: "Lap timer", gear: "Gear", controls: "Controls",
                                     ctl_roof: "Roof controls", ctl_window: "Window controls", ctl_volume: "Volume controls",
                                     ctl_bright: "Brightness controls", ctl_climate: "Climate controls",
                                     boost: "Boost", iat: "Intake air", maf: "Airflow", baro: "Outside pressure", load: "Engine load",
                                     timing: "Ignition timing", runtime: "Run time", stft: "Short fuel trim", ltft: "Long fuel trim",
                                     o2: "O2 sensor", fuelp: "Fuel pressure", dtc: "Fault codes",
                                     fuelrate: "Fuel rate", lambdacmd: "Lambda target", lambda: "Lambda", pedal: "Accelerator pedal",
                                     torque: "Engine torque", milkm: "Distance, light on", cat: "Catalyst temp", egt: "Exhaust temp",
                                     dpfp: "DPF pressure", dpft: "DPF temp", rail: "Rail pressure", egr: "EGR", boostcmd: "Boost target",
                                     lmp_all: "All lamps", lmp_signals: "Indicator lamps", lmp_lights: "Light lamps", lmp_warn: "Warning lamps", lmp_status: "Status lamps", lmp_one: "Single lamp" })
    readonly property var wHints: ({ rpm: "Engine speed dial", speed: "Road speed dial or digits", coolant: "Coolant temperature",
                                     oil: "Oil temperature", fuel: "Fuel level", volt: "Battery voltage", throttle: "Throttle position",
                                     clock: "Time and date", obc: "Range, average and consumption",
                                     iat: "Intake air temperature (OBD)", maf: "Airflow sensor, g/s (OBD)", baro: "Outside air pressure (OBD)",
                                     load: "Engine load (OBD)", timing: "Ignition timing (OBD)", runtime: "Engine running time (OBD)",
                                     stft: "Short-term fuel trim (OBD)", ltft: "Long-term fuel trim (OBD)", o2: "O2 sensor voltage (OBD)",
                                     fuelp: "Fuel pressure (OBD)", dtc: "Engine fault codes, read and clear (OBD)",
                                     fuelrate: "Fuel used, litres an hour (OBD)", lambdacmd: "Air-fuel target, lambda (OBD)",
                                     lambda: "Wideband lambda (OBD)", pedal: "Accelerator pedal (OBD)", torque: "Engine torque, % of most (OBD)",
                                     milkm: "Distance driven with the engine light on (OBD)", cat: "Catalytic converter temperature (OBD)",
                                     egt: "Exhaust temperature (OBD)", dpfp: "Diesel particulate filter pressure, soot load (OBD, diesel)",
                                     dpft: "Diesel particulate filter temperature (OBD, diesel)", rail: "Fuel rail pressure (OBD)",
                                     egr: "Exhaust gas recirculation (OBD, mostly diesel)", boostcmd: "Turbo boost target (OBD, diesel)",
                                     lamps: "Indicators, lights and warnings", roof: "Roof and window status and buttons",
                                     zcar: "3D Z4 that reacts to the car",
                                     carplay: "Phone screen (video needs the dongle)",
                                     volume: "Volume bar with mute and source",
                                     gforce: "G-force circle (estimated)", visual: "Music visualiser: bars, lines, terrain or a sphere", laptimer: "Tap start and stop, double tap resets", gear: "Gear number (estimated)", controls: "Roof, window, volume, climate buttons",
                                     ctl_roof: "Open and close the soft top",
                                     ctl_window: "Driver and passenger windows",
                                     ctl_volume: "Mute, volume and source",
                                     ctl_bright: "Screen brightness",
                                     ctl_climate: "Temperature, fan, A/C (demo only for now)",
                                     lmp_all: "Every lamp in one row", lmp_signals: "Left, hazard and right indicators", lmp_lights: "Low beam, high beam, fog",
                                     lmp_warn: "Handbrake, brake, engine, DSC", lmp_status: "Sport, cruise, doors, lock, reverse", lmp_one: "One lamp of your choice" })
    readonly property var lmpGroups: [ { k: "all", n: "All lamps" }, { k: "signals", n: "Indicators" }, { k: "lights", n: "Lights" }, { k: "warn", n: "Warnings" }, { k: "status", n: "Status" }, { k: "one", n: "Single lamp" } ]
    readonly property var lmpLamps: [ { k: "left", n: "Left indicator" }, { k: "right", n: "Right indicator" }, { k: "hazard", n: "Hazard" }, { k: "beam", n: "Low beam" },
                                      { k: "high", n: "High beam" }, { k: "fog", n: "Fog light" }, { k: "hand", n: "Handbrake" }, { k: "brake", n: "Brake" },
                                      { k: "engine", n: "Engine" }, { k: "dsc", n: "DSC active" }, { k: "dscoff", n: "DSC off" }, { k: "sport", n: "Sport" },
                                      { k: "cruise", n: "Cruise control" }, { k: "doorR", n: "Door driver" }, { k: "doorL", n: "Door passenger" },
                                      { k: "lock", n: "Locked" }, { k: "rev", n: "Reverse" } ]
    readonly property var lmpLooks: [ { k: "oem", n: "OEM", h: "Drawn symbols, faint until lit" }, { k: "glow", n: "Glow", h: "A soft halo when lit" },
                                      { k: "chip", n: "Tile", h: "Tile fills with the lamp colour" }, { k: "led", n: "LED bar", h: "Small bar lights under the symbol" } ]
    readonly property var lmpShows: [ { k: "always", n: "Always visible", h: "Dim when off" }, { k: "lit", n: "Only when lit", h: "Hidden until the car turns it on" } ]
    function lmpList(p) { return p === "p_lgroup" ? lmpGroups : (p === "p_llamp" ? lmpLamps : (p === "p_llook" ? lmpLooks : lmpShows)) }
    function lmpKey(p) { return p === "p_lgroup" ? "group" : (p === "p_llamp" ? "lamp" : (p === "p_llook" ? "look" : "show")) }
    function lmpVal(key) { return wCl[key] || (key === "group" ? "all" : (key === "lamp" ? "left" : (key === "look" ? "oem" : "always"))) }
    function lmpName(key) { var l = lmpList(key === "group" ? "p_lgroup" : (key === "lamp" ? "p_llamp" : (key === "look" ? "p_llook" : "p_lshow"))), v = lmpVal(key); for (var i = 0; i < l.length; ++i) if (l[i].k === v) return l[i].n; return v }
    function lmpSummary() { return (lmpVal("group") === "one" ? lmpName("lamp") : lmpName("group")) + " / " + lmpName("look") }
    function lmpTitleFor(cl) {
        var g = (cl && cl.group) || "all", i
        if (g === "one") { for (i = 0; i < lmpLamps.length; ++i) if (lmpLamps[i].k === ((cl && cl.lamp) || "left")) return lmpLamps[i].n + " lamp"; return "Lamp" }
        for (i = 0; i < lmpGroups.length; ++i) if (lmpGroups[i].k === g) return g === "all" ? "All lamps" : lmpGroups[i].n + " lamps"
        return "Lamps"
    }
    readonly property var ctlIcon: ({ roof: "roof", window: "window", volume: "speaker", bright: "sun", climate: "fan", android: "home" })
    readonly property var ctlGroups: [ { k: "roof", n: "Roof" }, { k: "window", n: "Windows" }, { k: "volume", n: "Volume" }, { k: "bright", n: "Brightness" }, { k: "climate", n: "Climate" },
                                       { k: "android", n: "Android" } ]
    readonly property var ctlVariants: [ { k: "full", n: "Full set", h: "Every button of the set" }, { k: "single", n: "Single button", h: "One button for the main action" },
                                         { k: "menu", n: "Sub menu", h: "One button that opens the full set" } ]
    readonly property var ctlLooks: [ { k: "oem", n: "OEM iDrive", h: "Notched buttons, slider beside" },
                                      { k: "glass", n: "Round glass", h: "Round buttons grow into a slider" },
                                      { k: "pill", n: "Flat pill", h: "Flat pills, slider beside" },
                                      { k: "retro", n: "Retro hardware", h: "Chunky buttons grow into a fader" } ]
    readonly property var obdIcons: ({ iat: "coolant", maf: "throttle", baro: "boost", load: "rpm", timing: "rpm", runtime: "clock",
                                       stft: "fuel", ltft: "fuel", o2: "obc", fuelp: "fuel", dtc: "lamps",
                                       fuelrate: "fuel", lambdacmd: "obc", lambda: "obc", pedal: "throttle", torque: "rpm",
                                       milkm: "lamps", cat: "coolant", egt: "coolant", dpfp: "boost", dpft: "coolant",
                                       rail: "fuel", egr: "throttle", boostcmd: "boost" })
    function typeIcon(t) { return t.indexOf("ctl_") === 0 ? ctlIcon[t.slice(4)] : (t.indexOf("lmp_") === 0 ? "lamps" : (obdIcons[t] || t)) }
    function ctlVal(cat) { return wCl[cat] || (cat === "group" ? "roof" : (cat === "variant" ? "full" : "oem")) }
    function ctlList(cat) { return cat === "group" ? ctlGroups : (cat === "variant" ? ctlVariants : ctlLooks) }
    function ctlName(cat) { var l = ctlList(cat), v = ctlVal(cat); for (var i = 0; i < l.length; ++i) if (l[i].k === v) return l[i].n; return v }
    function ctlSummary() { return ctlName("group") + " / " + ctlName("variant") + " / " + ctlName("look") }
    function wTypeName() { return wType === "controls" ? (ctlName("group") + " controls") : (wType === "lamps" ? lmpTitleFor(wCl) : (wNames[wType] || "")) }
    function itemName(o) { return o.type === "controls" ? (ctlLabelFor(o.cluster) + " controls") : (o.type === "lamps" ? lmpTitleFor(o.cluster) : (wNames[o.type] || o.type)) }
    function ctlLabelFor(cl) { var g = (cl && cl.group) || "roof"; for (var i = 0; i < ctlGroups.length; ++i) if (ctlGroups[i].k === g) return ctlGroups[i].n; return g }
    function itemIcon(o) { return o.type === "laptimer" ? "clock" : (o.type === "gear" ? "rpm" : o.type === "controls" ? ctlIcon[(o.cluster && o.cluster.group) || "roof"] : (obdIcons[o.type] || o.type)) }
    readonly property var cats: ({
        w_gauges: { title: "Gauges", types: ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle"] },
        w_obd:    { title: "OBD readings", types: ["iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp",
                                                  "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd", "dtc"] },
        w_car:    { title: "Car",    types: ["zcar", "roof", "gforce", "visual"] },
        w_lamps:  { title: "Lamps",  types: ["lmp_all", "lmp_signals", "lmp_lights", "lmp_warn", "lmp_status", "lmp_one"] },
        w_info:   { title: "Info",   types: ["clock", "obc", "laptimer", "gear"] },
        w_media:  { title: "Media",  types: ["carplay", "volume"] },
        w_ctrl:   { title: "Controls", types: ["ctl_roof", "ctl_window", "ctl_volume", "ctl_bright", "ctl_climate"] } })
    readonly property var titles: ({ root: "MENU", o_datasrc: "CAR DATA", appwin: "APP WINDOW", avolume: "VOLUME", o_avlevel: "VOLUME LEVEL", o_obdlink: "OBD ADAPTER", o_obdusb: "USB ADAPTER", o_obdbt: "BLUETOOTH ADAPTER", o_obdwifi: "WI-FI ADAPTER", o_appscale: "APP SIZE", o_appshape: "ORIENTATION", apppick: "CHOOSE THE APP", apppos: "POSITION", o_screen: "SCREEN SIZE", cl_root: "DESIGN", txt: "TEXT", txtpos: "TEXT POSITION", bodypos: "SHAPE POSITION", labpos: "LABEL POSITION", cl_gdesign: "G-METER STYLE", cl_fam: "READY-MADE DESIGNS", cl_dialv: "ARTWORK", cl_barv: "BAR SHAPE", cl_barmarks: "BAR SCALE MARKS", cl_bartrack: "BAR OUTLINE", cl_digv: "NUMBER STYLE", cl_textv: "TEXT STYLE", cl_needle: "NEEDLE", cl_scale: "SCALE STYLE", lim: "LIMITS AND MARKER", cl_glow: "GLOW", cl_startup: "START-UP SWEEP", cl_ease: "MOVEMENT", cl_bg: "FACE PATTERN", cl_texture: "SCREEN EFFECT", cl_bezel: "RIM", cl_depth: "SURFACE FINISH", cl_art: "DIAL ARTWORK", layouts: "THEMES", sport: "SPORT", save: "SAVE", saveas: "SAVE OVER", usbimport: "IMPORT FROM STORAGE", o_unit: "SPEED UNIT", o_reverse: "REVERSE CAMERA", o_corner: "MENU BUTTON", o_side: "MENU SIDE", o_rotation: "ROTATION", o_dual: "DUAL DISPLAY", o_cluster: "CLUSTER TEST", o_sshift: "SHIFT LIGHT", o_dmode: "DRIVE MODE", o_dcomfort: "COMFORT COLOURS", o_deco: "ECO COLOURS", o_dview: "VIEW", o_dshrink: "SHRINK DIALS", o_dsound: "MODE SOUND", cl_bglayer: "PATTERN LAYER", cl_glass: "GLASS REFLECTION", cl_vignette: "EDGE SHADING", cl_shimmer: "MOVING LIGHT SWEEP", cl_tilt: "3D TILT", cl_trail: "NEEDLE TRAIL", cl_peak: "PEAK MARKER", cl_shift: "SHIFT LIGHTS", cl_shifttype: "SHIFT LIGHT TYPE", cl_shiftside: "SHIFT LIGHT EDGE", cl_shiftqty: "SHIFT LIGHT AMOUNT", sound: "SOUND", phone: "PHONE", o_guides: "CAMERA GUIDES", o_asrc: "SOURCE", o_abass: "BASS", o_atreble: "TREBLE", o_abal: "BALANCE", o_afade: "FADE", o_aboost: "SPEED VOLUME", o_awheel: "WHEEL KEYS", o_astrip: "EDGE STRIP", o_smode: "SPORT COLOURS", o_stheme: "SPORT COLOUR SET", o_mlayout: "MENU STYLE", shapepeak: "SHAPE POINTS", o_iconpack: "ICONS AND BUTTONS", zgfx: "MODEL GRAPHICS", o_reduce: "REDUCE MOTION", tone: "TONE", p_look: "LOOK", p_size: "SIZE AND POSITION", p_edge: "EDGE", p_pal: "THIS ITEM'S COLOURS", p_type: "TYPE", o_stransition: "TRANSITION", o_sspeed: "TRANSITION SPEED", o_slayout: "SPORT LAYOUT", styles: "LIBRARY", winfo: "WIDGETS", cwidgets: "WIDGETS", settings: "SETTINGS", installer: "INSTALLER", w_root: "ADD ITEM", w_gauges: "GAUGES", w_obd: "OBD READINGS", w_car: "CAR",
                                     w_info: "INFO", w_media: "MEDIA", w_ctrl: "CONTROLS", w_lamps: "LAMPS", p_lgroup: "LAMP GROUP", p_llamp: "SINGLE LAMP", p_llook: "STYLE", p_lshow: "WHEN TO SHOW", p_cgroup: "CONTROL GROUP", p_cvar: "BUTTONS", p_clook: "STYLE", themes: "THEME COLOURS", place: "PLACE WIDGET", shapes: "SHAPE",
                                     items: "WHAT'S ON SCREEN", zones: "POSITION", scale: "WIDTH AND HEIGHT", fine: "NUDGE" })
    readonly property var sizes: [ { n: "Small", f: 0.7 }, { n: "Medium", f: 1.0 }, { n: "Large", f: 1.25 } ]
    readonly property var shapeList: [ { k: "", n: "Standard" }, { k: "rect", n: "Square" }, { k: "slant", n: "Slant left" },
                                       { k: "slantr", n: "Slant right" }, { k: "pod", n: "Hex pod" }, { k: "podv", n: "Hex tall" },
                                       { k: "pill", n: "Pill" }, { k: "notch", n: "Notch A" }, { k: "notchr", n: "Notch B" },
                                       { k: "chevr", n: "Arrow right" }, { k: "chevl", n: "Arrow left" },
                                       { k: "cap", n: "Dome top" }, { k: "cup", n: "Dome bottom" },
                                       { k: "diamond", n: "Diamond" }, { k: "oval", n: "Oval" },
                                       { k: "halfl", n: "Half round left" }, { k: "halfr", n: "Half round right" },
                                       { k: "vcutr", n: "V-cut right" }, { k: "vcutl", n: "V-cut left" } ]
    readonly property var styleList: [ { k: "dial", n: "Dial" }, { k: "bar", n: "Bar" }, { k: "digital", n: "Digital" }, { k: "text", n: "Text" },
                                   { k: "arc", n: "Arc" }, { k: "segments", n: "Segments" }, { k: "vbar", n: "Upright bar" }, { k: "spark", n: "Graph" }, { k: "minimal", n: "Minimal" } ]
    // what the Type page offers: the gauge types, each with the drawing style and dial shape it sets
    readonly property var typeList: [
        { n: "Dial", s: "dial", dv: "", g: "dial" }, { n: "Wing", s: "dial", dv: "wing", g: "arc" }, { n: "Open arc", s: "dial", dv: "arc", g: "arc" },
        { n: "Twin arcs", s: "dial", dv: "twin", g: "arc" }, { n: "Angled path", s: "dial", dv: "step", g: "bar" },
        { n: "Bar", s: "bar", dv: "", g: "bar" }, { n: "Segments", s: "segments", dv: "", g: "segments" }, { n: "Upright bar", s: "vbar", dv: "", g: "vbar" },
        { n: "Graph", s: "spark", dv: "", g: "spark" }, { n: "Minimal", s: "minimal", dv: "", g: "minimal" },
        { n: "Digital", s: "digital", dv: "", g: "digital" }, { n: "Text", s: "text", dv: "", g: "text" } ]
    function typeIdxNow() {
        var st = styleList[wStyle].k, i
        if (st === "dial") {
            var ctx = wCl.dialv || (wCl.art ? artShapeOf(wCl.art) : "round")
            for (i = 0; i < 5; ++i) if (typeList[i].dv === (ctx === "round" ? "" : ctx)) return i
            return 0
        }
        if (st === "arc") return 2
        for (i = 5; i < typeList.length; ++i) if (typeList[i].s === st) return i
        return 0
    }
    function typeName() { return typeList[typeIdxNow()].n }
    function setType(i) {
        var t = typeList[i], m = {}
        for (var k in wCl) m[k] = wCl[k]
        delete m.art                                           // artwork belongs to one type
        if (t.dv === "") delete m.dialv; else m.dialv = t.dv
        wStyle = Math.max(0, styleList.map(function(e) { return e.k }).indexOf(t.s))
        wCl = m; wClTry = null
    }
    // artwork that exists for the gauge type being edited
    function artForType() {
        var ctx = typeList[typeIdxNow()].dv === "" ? "round" : typeList[typeIdxNow()].dv, parts = Theme.clusterParts(), out = []
        for (var i = 0; i < parts.length; ++i) if (parts[i].key === "art")
            for (var j = 0; j < parts[i].items.length; ++j)
                if (artShapeOf(parts[i].items[j].key) === ctx) out.push(parts[i].items[j])
        return out
    }
    readonly property var fadeList: [ { v: 0, n: "Off" }, { v: 0.15, n: "Soft" }, { v: 0.3, n: "Medium" }, { v: 0.5, n: "Wide" } ]
    // one "Edge" control = clip to the shape + how soft the edge is
    readonly property var edgeList: [ { n: "Off", clip: false, fade: 0 }, { n: "Hard", clip: true, fade: 0 }, { n: "Soft", clip: true, fade: 0.15 },
                                      { n: "Medium", clip: true, fade: 0.3 }, { n: "Wide", clip: true, fade: 0.5 } ]
    function edgeIdx() { return wFade > 0 ? Math.min(4, wFade + 1) : (wClip ? 1 : 0) }
    function edgeLabel() { return edgeList[edgeIdx()].n }
    function isPlacePage() { return page === "place" || page.indexOf("p_") === 0 }
    function layerLabel(id) {
        var it = Layouts.currentShapes(), arr = [], i
        for (i = 0; i < it.length; ++i) if (it[i].id !== "viewport") arr.push({ o: it[i], n: i })
        arr.sort(function (a, b) { return ((a.o.z || 0) - (b.o.z || 0)) || (a.n - b.n) })
        for (i = 0; i < arr.length; ++i)
            if (arr[i].o.id === id) return "Layer " + (i + 1) + " of " + arr.length + " (1 is the back)"
        return ""
    }
    function findItem(id) {
        var it = Layouts.currentShapes()
        for (var i = 0; i < it.length; ++i) if (it[i].id === id) return it[i]
        return null
    }
    function toastShow(msg) { toast = msg; undoText = ""; toastTimer.restart() }
    property string undoText: ""                // the toast that carries an UNDO button
    property int undoVer: -1                    // Layouts.histVer when it was shown: UNDO is only offered while nothing newer happened
    readonly property bool undoOffered: toast !== "" && toast === undoText && Layouts.histVer === undoVer
    property var lookClip: null                 // copied look: design parts, text settings, colours
    property string qsId: ""                    // item whose quick sheet is open (long-press on the screen)
    function copyLook() { lookClip = { cluster: wCl, txt: wTxt, palette: wPal, cols: wCols }; toastShow("Look copied") }
    function pasteLook() {
        if (lookClip === null) { toastShow("Nothing copied yet"); return }
        wCl = lookClip.cluster; wTxt = lookClip.txt; wPal = lookClip.palette; wCols = lookClip.cols || ({}); colRole = ""
        wClTry = null; wPalTry = null; wDemo = ""; pvTick++
        toastShow("Look pasted")
    }
    function applyAll() {
        var it = Layouts.currentShapes(), n = 0, i
        Layouts.beginBatch()
        for (i = 0; i < it.length; ++i)
            if (it[i].id !== wEditId && isGauge(it[i].type)) { Layouts.updateWidget(it[i].id, { cluster: wCl, txt: wTxt, palette: wPal, cols: wCols }); ++n }
        Layouts.endBatch()
        toastShow(n === 0 ? "No other gauges on screen" : "Look copied to " + n + " other gauge" + (n === 1 ? "" : "s"))
    }
    function resetItem() {
        wCl = ({}); wTxt = ({}); wPal = ""; wCols = ({}); wLim = ({}); wColsKeep = ({}); colRole = ""; wClTry = null; wPalTry = null; wDemo = ""
        wBare = ["carplay", "obc", "roof", "volume", "controls"].indexOf(wType) < 0
        wShape = wBare ? 0 : 2
        wClip = wType === "carplay"; wFade = wType === "carplay" ? 1 : 0
        wScW = 1; wScH = 1; wDx = 0; wDy = 0
        wStyle = (wType === "rpm" || wType === "speed") ? 0 : 1
        wAlign = 0; wTfit = true; wWrap = false
        pvTick++
        toastShow("Item reset")
    }
    function editById(id) {                     // tapped on the real screen while editing a theme
        if (!styling || !shown || naming) return
        if (pmode === "place") { revertTry(); liveTimer.stop(); liveApply(true); wLiveNew = false; wEditId = "" }
        stack = ["root", "items"]
        fill()
        enterEdit(id)
    }
    function afterHistory() {                   // undo / redo / revert changed the screen: go back to the list
        wLiveNew = false; wEditId = ""; wClTry = null; wPalTry = null
        stack = ["root", "items"]
        fill()
    }
    function removeWithUndo(id) {
        var o = findItem(id), nm = o ? (wNames[o.type] || o.type) : "Item"
        Layouts.removePlaced(id)
        toast = nm + " removed"
        undoText = toast
        undoVer = Layouts.histVer
        toastTimer.restart()
    }
    function qsDo(a) {
        var id = qsId, o = findItem(id)
        qsId = ""
        if (o === null) return
        if (a === "fwd") Layouts.moveLayer(id, 1)
        else if (a === "back") Layouts.moveLayer(id, -1)
        else if (a === "copy") { lookClip = { cluster: o.cluster || ({}), txt: o.txt || ({}), palette: o.palette || "", cols: o.cols || ({}) }; toastShow("Look copied") }
        else if (a === "dup") {
            if (singleTypes.indexOf(o.type) >= 0) { toastShow("Only one of these fits on the screen"); return }
            Layouts.beginBatch()
            Layouts.setSnap(false)
            var nid = Layouts.placeWidget(o.type, Math.min(1 - o.w, o.x + 0.03), Math.min(1 - o.h, o.y + 0.03), o.w, o.h, o.shape || "", o.bare === true, o.style || "", o.clip === true, o.fade || 0)
            if (nid !== "") Layouts.updateWidget(nid, { palette: o.palette || "", cols: o.cols || ({}), cluster: o.cluster || ({}), txt: o.txt || ({}), align: o.align || "", tfit: o.tfit !== false, wrap: o.wrap === true })
            Layouts.setSnap(true)
            Layouts.endBatch()
            toastShow("Item duplicated")
        }
        else if (a === "rm") removeWithUndo(id)
        if (page === "items") fill()
    }
    function toneLabel() {
        function sg(v) { return (v > 0 ? "+" : "") + v }
        return "Bass " + sg(Audio.bass) + "  Treble " + sg(Audio.treble) + " dB"
    }

    // Placement zones. They are worked out from the screen shape, so a very wide display gets
    // narrower side columns than a normal one and everything still fits.
    readonly property var zones: buildZones(aspect)
    function buildZones(A) {
        var sw = Math.max(0.14, Math.min(0.26, 0.8 / A))      // side column width
        var m = 0.01, g = 0.006
        var z = []
        var cx0 = m + sw + 0.01, cw = 1 - 2 * cx0             // the middle part between the side columns
        function row3(grp, y, h, x0, w) {
            var t = w / 3, nm = ["Left", "Middle", "Right"]
            for (var i = 0; i < 3; ++i)
                z.push({ g: grp, n: nm[i], x: x0 + i * t + g / 2, y: y, w: t - g, h: h })
        }
        function col(grp, x) {
            var t = 0.98 / 3, nm = ["Top", "Middle", "Bottom"]
            for (var i = 0; i < 3; ++i)
                z.push({ g: grp, n: nm[i], x: x, y: 0.01 + i * t + g / 2, w: sw, h: t - g })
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
    function zi(g, n) {
        for (var i = 0; i < zones.length; ++i)
            if (zones[i].g === g && zones[i].n === n) return i
        return 0
    }
    function zoneLabel() { return wZone < 0 ? "Keep position" : zones[wZone].g + " " + zones[wZone].n.toLowerCase() }
    function scaleLabel() { return (wScW === 1 && wScH === 1) ? "Preset size" : Math.round(wScW * 100) + "% x " + Math.round(wScH * 100) + "%" }
    function fineLabel() { return (wDx === 0 && wDy === 0) ? "Snapped" : "x " + Math.round(wDx * 1000) / 10 + "  y " + Math.round(wDy * 1000) / 10 }
    function sizeLabel() { return wSize < 0 ? "Keep" : sizes[wSize].n }
    function shapeLabel() { return shapeList[wShape].n }
    function isGauge(t) { return cats.w_gauges.types.indexOf(t) >= 0 || t === "boost" || (cats.w_obd.types.indexOf(t) >= 0 && t !== "dtc") }
    function shapeIndex(k) {
        for (var i = 0; i < shapeList.length; ++i)
            if (shapeList[i].k === (k || "")) return i
        return 0
    }
    function fadeIndex(v) {
        var best = 0
        for (var i = 0; i < fadeList.length; ++i)
            if (Math.abs(fadeList[i].v - (v || 0)) < Math.abs(fadeList[best].v - (v || 0))) best = i
        return best
    }
    // What's on screen: the up / down arrows on a row move that item one layer forward or back
    function moveLayer(id, dir) {
        Layouts.moveLayer(id, dir)
        fill()
        for (var j = 0; j < lm.count; ++j)
            if (lm.get(j).kind === "item" && lm.get(j).arg === id) { fi = j; break }
    }
    function itemSummary(o) {
        var s = isGauge(o.type) ? (o.style || "") : ""
        var sh = o.shape ? shapeList[shapeIndex(o.shape)].n.toLowerCase() : ""
        s += (s ? " / " : "") + (o.bare === true ? "bare" : "card") + (sh ? " / " + sh : "")
        if (o.clip === true) s += " / clipped"
        return s
    }

    // ---------------------------------------------------------------- state
    property var stack: ["root"]
    readonly property string page: stack[stack.length - 1]
    property int fi: -1                         // highlighted row
    property var cur: null                      // copy of the highlighted row
    property var pvShapes: []                   // mini-screen content
    property string wType: "speed"              // widget being placed / edited
    property string wEditId: ""                 // "" = placing a new one, else the id being edited
    property var wRect: ({ x: 0, y: 0, w: 0.2, h: 0.3 })     // current rectangle of the item being edited
    property var itemData: ({})                 // items on screen, by id
    property int wZone: 0                       // -1 = keep the position (edit)
    property int wSize: 1                       // -1 = keep the size (edit)
    property real wScW: 1.0                     // Scale page: width multiplier on top of the preset size
    property real wScH: 1.0                     // Scale page: height multiplier
    property bool wScLock: true                 // width and height move together
    property real wDx: 0                        // Fine tune page: shift from the snapped spot (screen fractions)
    property real wDy: 0
    property int wHistMark: 0                   // undo history position before a new item was placed
    property bool wLiveNew: false               // a new widget was put on screen straight away; Back removes it
    readonly property var singleTypes: ["carplay"]          // S3v: only the app window is one of a kind

    // everything changes on the real screen as you go: no APPLY needed
    property var wTxt: ({})                     // this widget's text settings: val, lab (bool), size, dx, dy
    readonly property var txtSizes: [0.6, 0.8, 1, 1.25, 1.5, 1.8]
    readonly property var txtOffs: [-0.3, -0.2, -0.1, 0, 0.1, 0.2, 0.3]
    function txtOn(k) { return wTxt[k] !== false }
    function txtSizeIdx() {
        var v = wTxt.size > 0 ? wTxt.size : 1, b = 2
        for (var q = 0; q < txtSizes.length; ++q) if (Math.abs(txtSizes[q] - v) < Math.abs(txtSizes[b] - v)) b = q
        return b
    }
    function txtOffIdx(k) {
        var v = wTxt[k] || 0, b = 3
        for (var q = 0; q < txtOffs.length; ++q) if (Math.abs(txtOffs[q] - v) < Math.abs(txtOffs[b] - v)) b = q
        return b
    }
    function lblSizeIdx() {
        var v = wTxt.lsize > 0 ? wTxt.lsize : 1, b = 2
        for (var q = 0; q < txtSizes.length; ++q) if (Math.abs(txtSizes[q] - v) < Math.abs(txtSizes[b] - v)) b = q
        return b
    }
    function lblSizeLabel() { return Math.round(txtSizes[lblSizeIdx()] * 100) + "%" }
    function txtSizeLabel() { return Math.round(txtSizes[txtSizeIdx()] * 100) + "%" }
    function txtOffLabel(k, neg, pos) { var v = txtOffs[txtOffIdx(k)]; return v === 0 ? "Default" : (v < 0 ? neg : pos) + " " + Math.round(Math.abs(v) * 100) + "%" }
    function txtPosLabel() {
        var x = wTxt.dx || 0, y = wTxt.dy || 0
        return (x === 0 && y === 0) ? "Default" : "x " + Math.round(x * 100) + "  y " + Math.round(y * 100)
    }
    // ---- gauge limits (wLim: min, max, red, low, high, divs, mark, markCol); anything not set follows the car's normal values
    readonly property var limTab: ({
        rpm:      { min: 0,  max: 7200, red: 6500, shift: -1, low: -1,   lo: 0,  hi: 12000, st: 100, unit: "rpm" },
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
        boostcmd: { min: -1, max: 2.5,  red: -1,   low: -1,   lo: -1, hi: 4,     st: 0.1, unit: "bar" }
    })
    readonly property var limRowList: [
        { k: "min",  t: "Scale starts at",   off: false },
        { k: "max",  t: "Scale ends at",     off: false },
        { k: "red",  t: "Danger starts at",  off: true },
        { k: "low",  t: "Warning below",     off: true },
        { k: "high", t: "Warning above",     off: true },
        { k: "divs", t: "Numbers on scale",  off: true },
        { k: "mark", t: "Extra marker at",   off: true }
    ]
    readonly property var limRowShown: wType === "rpm" ? limRowList.concat([{ k: "shift", t: "Shift lights flash at", off: true }]) : limRowList
    readonly property var limMarkCols: ["#33c8ff", "#ffd000", "#4cff6a", "#ff3b30", "#ffffff", "#ff7a00"]
    function limInfo() {
        var b = limTab[wType] || limTab.speed
        if (wType === "speed" && Config.speedUnit === "kmh") return { min: 0, max: 260, red: -1, low: -1, lo: 0, hi: 400, st: 5, unit: "km/h" }
        return b
    }
    function limVal(k) {
        if (wLim && wLim[k] !== undefined && wLim[k] !== null) return wLim[k]
        var b = limInfo()
        return b[k] !== undefined ? b[k] : (k === "divs" ? 0 : -1)
    }
    function limText(k) {
        var v = limVal(k), b = limInfo()
        if (k === "divs") return v > 0 ? "" + Math.round(v) : "Automatic"
        if (v < 0) return "Off"
        return (b.st < 1 ? Math.round(v * 10) / 10 : Math.round(v)) + " " + b.unit
    }
    // the zone and marker sliders run along the dial's own scale (start to end). All are Off at the far left.
    // Danger and Warning above start at the scale's highest number (far left) and count DOWN as the slider moves right;
    // Warning below and the marker count up.
    function limTop(k) { return k === "red" || k === "high" }
    function limPos(k) {
        var v = limVal(k), b = limInfo()
        if (k === "divs") return v > 0 ? Math.max(0.05, (v - 2) / 10) : 0
        if (k === "min" || k === "max") return Math.max(0, Math.min(1, (v - b.lo) / (b.hi - b.lo)))
        if (v < 0) return 0
        var a = limVal("min"), z = limVal("max"), f = Math.max(0, Math.min(1, (v - a) / (z - a)))
        return limTop(k) ? 1 - f : f
    }
    function limMove(k, p) {
        var b = limInfo(), v
        if (k === "divs") v = p < 0.03 ? 0 : Math.round(2 + p * 10)
        else if (k === "min" || k === "max") v = Math.round((b.lo + p * (b.hi - b.lo)) / b.st) * b.st
        else if (p < 0.03) v = -1
        else {
            var a = limVal("min"), z = limVal("max")
            v = Math.round((a + (limTop(k) ? 1 - p : p) * (z - a)) / b.st) * b.st
        }
        if (k === "min" && v >= limVal("max")) v = limVal("max") - b.st
        if (k === "max" && v <= limVal("min")) v = limVal("min") + b.st
        limSet(k, v)
    }
    function limSet(k, v) { var m = {}; for (var q in wLim) m[q] = wLim[q]; m[k] = v; wLim = m }
    // the limits only show in the preview while this page is open; going back applies them
    Timer { id: limTimer; interval: 500; onTriggered: sm.pvTick++ }
    function invertRelevant() { return wType !== "gforce" && isGauge(wType) && ["dial", "bar", "arc", "segments", "vbar", "minimal"].indexOf(styleList[wStyle].k) >= 0 }
    function limSummary() { var n = 0; for (var q in wLim) ++n; return n === 0 ? "Normal for this gauge" : "Customised" }
    // layer arrows: which setting the arrows on the current page control (null = none here)
    function layerSpec() {
        var c = clShown()
        if (page === "cl_bg") return (!!c.bg && c.bg !== "plain") ? { src: "cl", key: "bglayer", def: "std" } : null
        if (page.indexOf("cl_shift") === 0) return (!!c.shift && c.shift !== "off") ? { src: "cl", key: "shiftlayer", def: "top" } : null
        if (page === "cl_glass" || page === "cl_vignette" || page === "cl_shimmer") return { src: "cl", key: "fxlayer", def: "top" }
        if (page === "txt") return { src: "txt", key: "layer", def: "top" }
        return null
    }
    function layerCur() {
        var sp = layerSpec()
        if (sp === null) return ""
        var v = sp.src === "txt" ? wTxt[sp.key] : clShown()[sp.key]
        return v || sp.def
    }
    function layerSet(k) {
        var sp = layerSpec()
        if (sp === null) return
        var same = layerCur() === k
        if (sp.src === "txt") txtSet(sp.key, same ? "" : k)
        else setPart(sp.key, same ? "" : k)
        pvTick++
    }
    function labelIconOk() { return ["rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle"].indexOf(wType) >= 0 }
    function labelMode() { return wTxt.lab === false ? "Off" : (wTxt.lab === "icon" && labelIconOk() ? "Icon" : "Text") }
    // ---- the card shape's points (Edit > Edge > Shape points): every corner and edge is a dot you can drag on the preview
    function shapeHasPeak() { return shapeList[wShape].k !== "" }
    function adjSummary() { return wAdj.pts && wAdj.pts.length >= 6 ? (wAdj.pts.length / 2) + " points" : "Standard" }
    function polyBase(k, W, H) {                  // the outline of a shape as [x, y] px points (straight edges get a middle point too)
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
        case "pill": straight = false; var rp = m / 2; P = arcPts(W - rp, H / 2, rp, -Math.PI / 2, Math.PI / 2, 8).concat(arcPts(rp, H / 2, rp, Math.PI / 2, Math.PI * 1.5, 8)); break
        case "oval": straight = false; for (i = 0; i < 24; ++i) P.push([W / 2 + W / 2 * Math.cos(i * Math.PI / 12), H / 2 + H / 2 * Math.sin(i * Math.PI / 12)]); break
        case "cap": straight = false; var rc = Math.min(W * 0.5, H * 0.35); P = [[0, H], [0, rc]].concat(quad([0, rc], [0, 0], [rc, 0], 4), [[W / 2, 0]], [[W - rc, 0]], quad([W - rc, 0], [W, 0], [W, rc], 4), [[W, H]]); break
        case "cup": straight = false; var ru = Math.min(W * 0.5, H * 0.35); P = [[0, 0], [W, 0], [W, H - ru]].concat(quad([W, H - ru], [W, H], [W - ru, H], 4), [[W / 2, H]], [[ru, H]], quad([ru, H], [0, H], [0, H - ru], 4)); break
        case "halfl": straight = false; var rl = Math.min(H / 2, W * 0.9); P = [[W, 0], [W, H / 2], [W, H], [rl, H]].concat(quad([rl, H], [0, H], [0, H / 2], 5), quad([0, H / 2], [0, 0], [rl, 0], 5)); break
        case "halfr": straight = false; var rr = Math.min(H / 2, W * 0.9); P = [[0, 0], [0, H / 2], [0, H], [W - rr, H]].concat(quad([W - rr, H], [W, H], [W, H / 2], 5), quad([W, H / 2], [W, 0], [W - rr, 0], 5)); break
        default: P = [[0, 0], [W, 0], [W, H], [0, H]]
        }
        if (straight) {                           // a dot in the middle of every straight edge as well
            var Q = []
            for (i = 0; i < P.length; ++i) { var n2 = P[(i + 1) % P.length]; Q.push(P[i]); Q.push([(P[i][0] + n2[0]) / 2, (P[i][1] + n2[1]) / 2]) }
            P = Q
        }
        return P
    }
    function pkNorm() {                          // the outline in use as flat fractions [x0, y0, ...]: the dragged one, or the shape's standard one
        if (wAdj.pts && wAdj.pts.length >= 6) return wAdj.pts.slice()
        var asp = placeAspect(), P = polyBase(shapeList[wShape].k, asp, 1), o = []
        for (var i = 0; i < P.length; ++i) { o.push(Math.round(P[i][0] / asp * 1000) / 1000); o.push(Math.round(P[i][1] * 1000) / 1000) }
        return o
    }
    function pkDots(W, H) {
        var f = pkNorm(), d = []
        for (var i = 0; i + 1 < f.length; i += 2) d.push({ n: i / 2, x: f[i] * W, y: f[i + 1] * H })
        return d
    }
    function pkPut(n, x, y, W, H) {
        var f = pkNorm()
        f[n * 2] = Math.round(Math.max(0, Math.min(1, x / W)) * 1000) / 1000
        f[n * 2 + 1] = Math.round(Math.max(0, Math.min(1, y / H)) * 1000) / 1000
        wAdj = { pts: f }; pvTick++
    }
    function pkMore() {                          // a new point in the middle of every edge
        var f = pkNorm(), n = f.length / 2
        if (n >= 64) { toastShow("That is the most points"); return }
        var o = []
        for (var i = 0; i < n; ++i) {
            var j = (i + 1) % n
            o.push(f[i * 2], f[i * 2 + 1], Math.round((f[i * 2] + f[j * 2]) / 2 * 1000) / 1000, Math.round((f[i * 2 + 1] + f[j * 2 + 1]) / 2 * 1000) / 1000)
        }
        wAdj = { pts: o }; pvTick++
    }
    function txtSet(k, v) { var m = {}; for (var q in wTxt) m[q] = wTxt[q]; m[k] = v; wTxt = m }
    function txtSummary() {
        var n = 0
        if (wTxt.val === false) ++n
        if (wTxt.lab === false || wTxt.lab === "icon") ++n
        if (wTxt.size > 0 && wTxt.size !== 1) ++n
        if (wTxt.dx) ++n
        if (wTxt.dy) ++n
        if (wTxt.ldx || wTxt.ldy) ++n
        if (wTxt.lsize > 0 && wTxt.lsize !== 1) ++n
        return n === 0 ? "Default" : (wTxt.val === false && wTxt.lab === false ? "No text" : "Customised")
    }
    property var wClTry: null                   // design part being PREVIEWED (tap); only the big button commits it into wCl
    property var wPalTry: null
    function clShown() { return wClTry !== null ? wClTry : wCl }
    function palShown() { return wPalTry !== null ? wPalTry : wPal }
    function revertTry() {                      // drop an uncommitted preview and put the committed design back on screen
        if (wClTry === null && wPalTry === null) return
        wClTry = null; wPalTry = null
        liveTimer.stop(); liveApply(true)
    }
    onPageChanged: { colRole = ""; if (wClTry !== null || wPalTry !== null) { wClTry = null; wPalTry = null; pvTick++ } }
    onShownChanged: if (!shown) { colRole = ""; revertTry() }
    property string wDemo: ""                   // play token sent to the gauge: "<n>:run" or "<n>:sweep"
    property int demoN: 0
    function playDemo(kind) { demoN++; wDemo = demoN + ":" + kind }
    function liveApply(force) {
        if (wEditId === "" || (force !== true && (!shown || pmode !== "place"))) return     // only while the Place pages are open
        var r = placeRect(), p = placeProps()
        Layouts.setSnap(!(wDx !== 0 || wDy !== 0))
        Layouts.updateWidget(wEditId, { style: p.style, shape: p.shape, shapeadj: p.shapeadj, bare: p.bare, clip: p.clip, fade: p.fade, palette: p.palette, cols: p.cols, lim: p.lim, cluster: p.cluster, txt: p.txt, demo: wDemo,
                                        align: p.align, tfit: p.tfit, wrap: p.wrap, x: r.x, y: r.y, w: r.w, h: r.h })
        Layouts.setSnap(true)
    }
    Timer { id: liveTimer; interval: 90; onTriggered: sm.liveApply() }
    function liveSoon() { if (!liveTimer.running) liveTimer.start() }
    onPvTickChanged: { if (pmode === "place") liveSoon() }
    function dropLive() {                       // leaving the page without confirming a live-placed widget
        if (wLiveNew && wEditId !== "") {
            var id = wEditId
            Layouts.removePlaced(id)
            Layouts.histTrim(wHistMark)
        }
        wLiveNew = false
        wEditId = ""
    }
    property int wShape: 0
    property var wAdj: ({})                     // the card shape's point: size, ts (start), tip, te (end)
    property int wStyle: 0
    property var wCl: ({})                      // this gauge's own design parts (needle, scale, art ...); empty = built-in look
    property string wPal: ""                    // this widget's own colour preset ("" = the theme's)
    function palList() {
        return [{ k: "", n: "Theme colours" }].concat(Theme.sportThemeList().map(function(t) { return { k: t.key, n: t.name } }))
    }
    // ---- colour strip: follow the theme, or own colours with single-colour overrides (wCols: role -> "#rrggbb")
    property var wCols: ({})
    property var wLim: ({})                     // this gauge's own limits and marker (min, max, red, low, high, divs, mark, markCol)
    property var wColsKeep: ({})                // overrides remembered while the item follows the theme again
    property string colRole: ""                 // colour whose third column is open
    property color colWas: "#ffffff"
    // what each colour does, worded for the item being edited: [name, what it colours]
    readonly property var colTexts: ({
        gauge: {
            needle: ["Needle and bar", "The needle on dials, or the bar or arc on bar looks, while the value is normal."],
            needleHub: ["Needle cap", "The round cap at the centre of the needle (dial looks only)."],
            infill: ["Lit marks", "The tick marks or segments that light up as the value rises."],
            dialText: ["Big number", "The big value on the gauge, for example 3500."],
            text: ["Text readout", "The value written out in the text-line and bar-readout looks."],
            gaugeLabels: ["Dial names", "The gauge name, for example RPM, and the numbers around the scale."],
            track: ["Empty marks", "The unlit tick marks and the empty part of a bar."],
            warningZone: ["Caution", "The gauge turns this colour when the value is in the caution range."],
            redZone: ["Danger", "The red band, and the gauge itself when the value is in the danger range."] },
        laptimer: {
            accent: ["Running time", "The time while the timer is running."],
            dialText: ["Stopped time", "The big time while the timer is stopped."],
            dimText: ["Previous times", "The two previous times underneath."] },
        gear: {
            dialText: ["Gear number", "The big gear number."],
            dimText: ["Caption", "The small word under the number."],
            redZone: ["Reverse", "The R shown when reverse is on."] },
        visual: {
            visLow: ["Low sound", "The bass end: the left bars, the front of a ball, the middle of a terrain."],
            visMid: ["Middle sound", "Voices and most instruments: the middle of the colour run."],
            visHigh: ["High sound", "The top end: hi-hats and cymbals, the right bars."],
            visFloor: ["Floor grid", "The grid under the 3D bars and lines."],
            visFill: ["Hiding fill", "What hides the lines behind the front ones (stacked lines, terrain, ball). Clear it to see through."] },
        gforce: {
            accent: ["Dot glow and rings", "The inner rings, the cross lines and the glow around the G dot."],
            needle: ["G dot", "The dot that shows the force on the car. It turns red above 0.8 G."],
            dialText: ["G number", "The number under the circle, for example 0.42 G."],
            dimText: ["Outer ring and labels", "The outer ring, the ACC and BRK labels and the word estimate."],
            track: ["Grid lines", "The faint rings and cross lines behind the dot."],
            redZone: ["Hard cornering", "The dot and its glow turn this colour above 0.8 G."] },
        clock: {
            text: ["Time", "The time on the first line."],
            dimText: ["Date", "The date and any other lines under the time."] },
        obc: {
            text: ["Trip numbers", "The numbers for average, consumption and range."],
            dimText: ["Trip headings", "The words AVG, CONS and RANGE, and every line in list style."] },
        roof: {
            accent: ["Pressed button", "The button colour while you hold it down."],
            text: ["Button names", "The words on the buttons, for example OPEN and CLOSE."],
            dimText: ["Status line", "The line of text above the buttons that shows the roof and window state."] },
        volume: {
            accent: ["Volume bar", "The filled part of the volume bar."],
            dialText: ["Volume number", "The volume percentage, or -- when muted."],
            track: ["Empty bar", "The empty part of the volume bar."] },
        controls: {
            accent: ["Active button", "The fill of a pressed or active button, and the slider bar."],
            text: ["Button names", "The names and icons on the buttons."],
            track: ["Slider track", "The empty part of a slider."],
            dimText: ["Fader ticks", "The small marks along the slider in the Retro look."] },
        carplay: {
            accent: ["Icon and frame", "The phone icon and the edge of the frame."] },
        zcar: {
            solidPaint: ["Paint", "Colour of this part of the model when it is drawn solid."],
            solidRoof: ["Soft top", "Colour of this part of the model when it is drawn solid."],
            solidWheels: ["Wheels", "Colour of this part of the model when it is drawn solid."],
            solidTyres: ["Tyres", "Colour of this part of the model when it is drawn solid."],
            solidBrakes: ["Brakes", "Colour of this part of the model when it is drawn solid."],
            solidGlass: ["Glass", "Colour of this part of the model when it is drawn solid."],
            solidInterior: ["Interior", "Colour of this part of the model when it is drawn solid."],
            solidSeats: ["Seats", "Colour of this part of the model when it is drawn solid."],
            solidTrim: ["Trim and grille", "Colour of this part of the model when it is drawn solid."],
            solidChrome: ["Chrome", "Colour of this part of the model when it is drawn solid."],
            solidExhaust: ["Exhaust", "Colour of this part of the model when it is drawn solid."],
            solidMirrors: ["Mirror strip", "Colour of this part of the model when it is drawn solid."],
            carLines: ["Model lines", "The model's lines when it is drawn as an Outline or Mesh."],
            carRoof: ["Roof lines", "The roof's lines. They fold away when the roof opens."],
            carWheels: ["Wheel lines", "The wheels' lines."],
            carGlass: ["Glass lines", "The windows' lines."],
            carPaint: ["Edging stripe", "The stripe on the kerbs (or any edging's stripe)."],
            roadMarks: ["Road lines", "The road lines, and the scenery when it is drawn as lines."],
            carHighlight: ["Highlight", "The colour of the scan line and any effect or part that uses MAT_Highlight."],
            carFault: ["Brake glow", "The glow on the brakes when you slow down."],
            carHeadlights: ["Headlights", "The headlights and the lamps on the lamp posts."],
            carHighbeam: ["High beam", "The long beam when the high beam is on."],
            carTaillights: ["Tail lights", "The rear lights, brighter when you brake."],
            carSignal: ["Indicators", "The indicator lights when they flash."],
            carReverse: ["Reverse light", "The white reverse light."] },
        lamps: {
            lampSignal: ["Turn signals"], lampBeam: ["Beams, fog, cruise"], lampHigh: ["High beam"], lampAlert: ["Hazard, brakes, doors, Sport"],
            lampInfo: ["Lock and reverse"], warning: ["Engine and DSC"], lampOff: ["Unlit lamps"] }
    })
    // lamps: which colour each lamp uses, and which lamps an item holds (so the text names exactly those)
    readonly property var lampRole: ({ left: "lampSignal", right: "lampSignal", hazard: "lampAlert", beam: "lampBeam", high: "lampHigh", fog: "lampBeam",
                                       hand: "lampAlert", brake: "lampAlert", engine: "warning", dsc: "warning", dscoff: "warning", sport: "lampAlert",
                                       cruise: "lampBeam", doorR: "lampAlert", doorL: "lampAlert", lock: "lampInfo", rev: "lampInfo" })
    readonly property var lampGroupIds: ({
        all: ["left", "beam", "high", "fog", "hazard", "hand", "brake", "engine", "dsc", "dscoff", "sport", "cruise", "doorR", "doorL", "lock", "rev", "right"],
        signals: ["left", "hazard", "right"], lights: ["beam", "high", "fog"], warn: ["hand", "brake", "engine", "dsc", "dscoff"],
        status: ["sport", "cruise", "doorR", "doorL", "lock", "rev"] })
    function lampIdsNow() { var g = (wCl && wCl.group) || "all"; return g === "one" ? [(wCl && wCl.lamp) || "left"] : (lampGroupIds[g] || lampGroupIds.all) }
    function lampName(id) { for (var i = 0; i < lmpLamps.length; ++i) if (lmpLamps[i].k === id) return lmpLamps[i].n; return id }
    // which shape this gauge is drawn with (mirrors the choice Gauge.qml makes from its style and design parts)
    function gaugeComp() {
        var st = styleList[wStyle].k, cl = wCl || ({}), art = cl.art || "", d = cl.dialv || "round"
        switch (st) {
        case "dial":
            if (art.indexOf("step_") === 0) return "step"
            if (art.indexOf("_") > 0) return "artShape"
            if (art !== "" && d === "round") return "artDial"
            return d === "wing" ? "wing" : (d === "arc" ? "arc" : (d === "twin" ? "twin" : (d === "step" ? "step" : "dial")))
        case "bar": { var b = cl.barv || "flat"; return b === "slant" ? "barSlant" : (b === "ramp" ? "barRamp" : (b === "line" ? "barLine" : (b === "blocks" ? "seg" : "bar"))) }
        case "text": { var t = cl.textv || "plain"; return t === "caps" ? "textCaps" : (t === "rule" ? "textRule" : "text") }
        case "arc": return "arc"
        case "segments": return "seg"
        case "vbar": return "vbar"
        case "spark": return "spark"
        case "minimal": return "minimal"
        }
        var g = cl.digv || "plain"
        return g === "boxed" ? "digBox" : (g === "ghost" ? "digGhost" : (g === "split" ? "digSplit" : "digital"))
    }
    readonly property var gaugeRoles: ({
        dial: ["needle", "needleHub", "infill", "dialText", "gaugeLabels", "track"],
        artDial: ["dialText", "gaugeLabels"], artShape: ["dialText", "gaugeLabels"],
        arc: ["needle", "dialText", "gaugeLabels", "track"], twin: ["needle", "dialText", "gaugeLabels", "track"], step: ["needle", "dialText", "gaugeLabels", "track"],
        wing: ["needle", "infill", "dialText", "gaugeLabels", "track"],
        bar: ["needle", "infill", "dialText", "gaugeLabels", "track"], barLine: ["needle", "infill", "dialText", "gaugeLabels", "track"],
        barSlant: ["infill", "dialText", "gaugeLabels", "track"], barRamp: ["infill", "dialText", "gaugeLabels", "track"],
        seg: ["infill", "dialText", "gaugeLabels", "track"],
        vbar: ["needle", "dialText", "gaugeLabels", "track"], spark: ["needle", "dialText", "gaugeLabels", "track"], minimal: ["needle", "dialText", "gaugeLabels", "track"],
        text: ["text"], textCaps: ["text", "gaugeLabels"], textRule: ["needle", "text", "gaugeLabels"],
        digital: ["dialText", "gaugeLabels"], digSplit: ["dialText", "gaugeLabels"], digBox: ["dialText", "gaugeLabels", "track"], digGhost: ["dialText", "gaugeLabels", "track"] })
    // name and plain sentence for a gauge colour, worded for the shape it is drawn with
    function gaugeText(r, c) {
        var arcy = c === "arc" || c === "wing" || c === "step" || c === "twin", bary = c === "bar" || c === "barLine" || c === "barSlant" || c === "barRamp"
        var dig = c === "digital" || c === "digSplit" || c === "digBox" || c === "digGhost"
        switch (r) {
        case "needle":
            if (c === "dial") return ["Needle", "The needle while the value is normal."]
            if (arcy) return ["Arc fill", "The curved fill that grows with the value, while it is normal."]
            if (bary) return ["Bar fill", "The filled part of the bar while the value is normal."]
            if (c === "vbar") return ["Bar fill", "The filled part of the upright bar while the value is normal."]
            if (c === "spark") return ["Graph line", "The line that draws the last minute of values."]
            if (c === "minimal") return ["Marker", "The thin marker that shows the value."]
            return ["Rule", "The line under the text."]
        case "artFrom": return ["Start colour", "The colour at the low end of the angled path."]
        case "artTo": return ["End colour", "The colour at the high end of the angled path."]
        case "pattern": return ["Face pattern", "The grid, dots, lines or hatch drawn on the gauge face."]
        case "needleHub": return ["Needle cap", "The round cap at the centre of the needle."]
        case "infill":
            if (c === "seg") return ["Lit segments", "The segments that light up as the value rises."]
            if (c === "textRule") return ["Rule", "The line under the text."]
            return ["Lit marks", bary ? "The tick marks along the bar that light up." : "The tick marks that light up as the value rises."]
        case "dialText": return dig ? ["Digits", "The digits of the readout."] : ["Big number", "The big value on the gauge, for example 3500."]
        case "text": return ["Text", c === "text" ? "The text line, for example RPM 3500." : "The value in the text line."]
        case "gaugeLabels":
            if (c === "dial" || c === "wing" || c === "arc" || c === "twin" || c === "step" || c === "artDial" || c === "artShape")
                return ["Dial names", "The gauge name, for example RPM, and the numbers around the scale."]
            return ["Label", "The gauge name and its unit."]
        case "track":
            if (dig) return ["Unlit digits", "The faint digits and box behind the live number."]
            if (bary || c === "vbar") return ["Empty bar", "The empty part of the bar and its marks."]
            return ["Empty marks", "The unlit marks and the empty part of the gauge."]
        case "warningZone": return ["Caution", "The gauge turns this colour when the value is in the caution range."]
        }
        return ["Danger", "The red marks, and the gauge itself when the value is in the danger range."]
    }
    function colGroup(t) { return isGauge(t) ? "gauge" : t }
    // which colours each kind of item really uses (an item never lists a colour that changes nothing)
    // the card behind the item: its colour (use SEE-THRU for transparency) and its outline; only when the item has a card
    function colKeysFor(t) { var k = colKeysItem(t); return wBare ? k : k.concat(["card", "cardBorder"]) }
    function colKeysItem(t) {
        if (isGauge(t)) {
            var have = gaugeRoles[gaugeComp()] || [], order = ["needle", "needleHub", "infill", "dialText", "text", "gaugeLabels", "track"], gk = []
            var stepArt = wCl && wCl.art && wCl.art.indexOf("step_") === 0
            if (stepArt) gk.push("artFrom", "artTo")                                          // the colour run replaces the plain fill colour
            for (var gi = 0; gi < order.length; ++gi) if (have.indexOf(order[gi]) >= 0 && !(stepArt && order[gi] === "needle")) gk.push(order[gi])
            if (styleList[wStyle].k === "dial" && wCl.bg && wCl.bg !== "plain") gk.push("pattern")     // the face pattern has its own colour
            return gk.concat(["warningZone", "redZone"])
        }
        switch (t) {
        case "gforce": return ["accent", "needle", "dialText", "dimText", "track", "redZone"]
        case "clock": case "obc": return ["text", "dimText"]
        case "roof": return ["accent", "text", "dimText"]
        case "volume": return ["accent", "dialText", "track"]
        case "laptimer": return ["accent", "dialText", "dimText"]
        case "gear": return ["dialText", "dimText", "redZone"]
        case "controls": return (wCl && wCl.look === "retro") ? ["accent", "text", "track", "dimText"] : ["accent", "text", "track"]
        case "carplay": return ["accent"]
        case "visual": return ["visLow", "visMid", "visHigh", "visFloor", "visFill"]
        case "zcar": return (Z.get(wCl, {}, "model_look") === "solid"
                             ? ["solidPaint", "solidRoof", "solidWheels", "solidTyres", "solidBrakes", "solidGlass", "solidInterior", "solidSeats", "solidTrim", "solidChrome", "solidExhaust", "solidMirrors"]
                             : ["carLines", "carRoof", "carWheels", "carGlass"]).concat(["carHeadlights", "carTaillights", "carSignal", "carReverse", "carHighlight", "roadMarks", "carPaint"])
        case "lamps": {
            var ids = lampIdsNow(), order = ["lampSignal", "lampBeam", "lampHigh", "lampAlert", "lampInfo", "warning"], out = []
            for (var q = 0; q < order.length; ++q)
                for (var w = 0; w < ids.length; ++w) if (lampRole[ids[w]] === order[q]) { out.push(order[q]); break }
            if (!(wCl && wCl.show === "lit")) out.push("lampOff")     // unlit lamps are only seen in "Always visible"
            return out
        }
        default: return []
        }
    }
    readonly property var colListNow: { var k = colKeysFor(wType), g = colTexts[colGroup(wType)] || ({}); var lamps = wType === "lamps", ids = lamps ? lampIdsNow() : []
        return k.map(function(r) {
            var t = r === "card" ? ["Card colour", "The panel behind this item. Slide SEE-THRU to make it see-through."]
                  : (r === "cardBorder" ? ["Card outline", "The thin line around the card."]
                  : (isGauge(wType) ? gaugeText(r, gaugeComp()) : (g[r] || [r, ""]))), d = t[1] || ""
            if (lamps) {
                if (r === "lampOff") d = "Every lamp that is switched off, so you can still see where it is."
                else { var nm = []; for (var i = 0; i < ids.length; ++i) if (lampRole[ids[i]] === r) nm.push(lampName(ids[i])); d = nm.join(", ") + " when lit." }
            }
            return { k: r, n: t[0], d: d } }) }
    function colInfo(k) { for (var i = 0; i < colListNow.length; ++i) if (colListNow[i].k === k) return colListNow[i]; return { k: k, n: "", d: "" } }
    property var colCache: ({})                 // preset colours looked up once, not on every redraw
    Connections { target: Theme; function onChanged() { sm.colCache = ({}) } }
    function colBase() {
        var k = wPal !== "" ? wPal : Config.theme
        if (colCache[k] === undefined) colCache[k] = Theme.presetColors(k)
        return colCache[k]
    }
    // colour drags only update the small previews at once; the real screen follows 0.3 s after the finger pauses
    Timer { id: colTimer; interval: 300; onTriggered: sm.liveApply() }
    readonly property var stepPresetCols: ({ step_bmw: ["#2F7BFF", "#FF2A2A"], step_ice: ["#D6F6FF", "#3AA4FF"],
                                             step_fire: ["#FFC000", "#FF2400"], step_neon: ["#00F0FF", "#B04DFF"] })
    function colTheme(k) {
        if (k === "artFrom" || k === "artTo") { var sp = stepPresetCols[wCl.art || ""]; return sp ? sp[k === "artFrom" ? 0 : 1] : (k === "artFrom" ? Theme.needle : Theme.redZone) }
        return colThemeBase(k)
    }
    function colThemeBase(k) { return k === "pattern" ? (Theme.light ? Qt.darker(Theme.track, 1.5) : Qt.lighter(Theme.track, 2.0)) : Theme[k] }    // the colour the theme on screen gives this role (live, so it always matches what is drawn)
    function colValue(k) {
        if (wCols && wCols[k] !== undefined) return wCols[k]
        if (wPal === "") return colTheme(k)
        var b = colBase()[k]
        return b !== undefined ? b : colTheme(k)         // roles the palette does not list (card, card outline) use the theme on screen
    }
    function openCol(k) {
        if (wPal === "") return
        if (colRole === k) { colRole = ""; return }
        colWas = colValue(k)
        colRole = k
    }
    function setCol(k, hex) { var c = {}; for (var q in wCols) c[q] = wCols[q]; c[k] = hex; wCols = c; wPalTry = null; colTimer.restart() }
    function resetCol(k) {                      // USE THEME COLOUR: this role takes the colour the theme on screen has now
        var c = {}
        for (var q in wCols) if (q !== k) c[q] = wCols[q]
        if (wPal !== "") c[k] = "" + colTheme(k)
        wCols = c; colTimer.restart()
    }
    function colChanged(k) { return k !== "" && ("" + colValue(k)) !== ("" + colTheme(k)) }
    function toggleFollow() {
        if (wPal === "") {                       // untie: start from the theme's own colours, so nothing jumps
            var snap = {}, ks = colKeysFor(wType)
            for (var si = 0; si < ks.length; ++si) snap[ks[si]] = "" + colTheme(ks[si])
            for (var kq in wColsKeep) snap[kq] = wColsKeep[kq]
            wPal = Config.theme; wCols = snap; wPalTry = null
        } else {
            wColsKeep = wCols; wCols = ({}); wPal = ""; wPalTry = null; colRole = ""
        }
        pvTick++
        for (var pj = 0; pj < lm.count; ++pj) {
            if (lm.get(pj).kind !== "pal") continue
            var pm = lm.get(pj).arg === wPal
            lm.setProperty(pj, "mark", pm); lm.setProperty(pj, "hint", pm ? "In use now" : "Tap to use it")
        }
    }
    function previewCfg() {
        return { id: "preview", type: wType, style: styleList[wStyle].k, region: "free", bare: wBare, shape: shapeList[wShape].k, shapeadj: wAdj,
                 clip: wClip, fade: fadeList[wFade].v, align: alignList[wAlign].k, tfit: wTfit, wrap: wWrap,
                 palette: palShown(), cols: wCols, lim: wLim, hot: colRole === "accent", cluster: clShown(), txt: wTxt, demo: "", x: 0, y: 0, w: 1, h: 1, z: 0 }
    }
    onWEditIdChanged: if (wEditId === "") colRole = ""
    function palName(k) { var l = palList(); for (var i = 0; i < l.length; ++i) if (l[i].k === k) return l[i].n; return k }
    property bool wBare: true
    property bool wClip: false
    property int wAlign: 0                      // info text: 0 auto, 1 left, 2 centre, 3 right
    property bool wTfit: true                   // info text stays inside the shape
    property bool wWrap: false                  // info text may wrap onto more lines
    readonly property var alignList: [ { k: "", n: "Auto" }, { k: "left", n: "Left" }, { k: "centre", n: "Centre" }, { k: "right", n: "Right" } ]
    function isInfoType(t) { return t === "clock" || t === "obc" }
    property int wFade: 0
    property string toast: ""
    property bool delArm: false                 // second tap needed to delete / discard
    property bool naming: false                 // keyboard open
    property int pvTick: 0
    readonly property bool sliderPage: page === "scale" || page === "fine" || page === "txtpos" || page === "bodypos" || page === "labpos" || page === "lim"
    readonly property string pmode: page === "o_iconpack" ? "pack" : page === "zgfx" ? "widget" : (page === "tone" || page === "apppos") ? "tone" : (page === "place" || page.indexOf("p_") === 0 || page === "shapes" || page === "zones" || sliderPage || page === "txt" || page === "shapepeak" || page.indexOf("cl_") === 0) ? "place"
        : (page === "items" ? "items" : (page === "root" && styling ? "mini"
        : (cur === null ? "info" : (cur.kind === "layout" || cur.kind === "target" ? "layout" : (cur.kind === "wtype" || cur.kind === "winfo" ? "widget" : (cur.kind === "theme" || (cur.kind === "choice" && cur.c1 !== "") ? "theme" : "info"))))))

    ListModel { id: lm }
    function phoneHead() {
        return Projection.connected ? ("CONNECTED: " + Projection.kindName + " / " + Projection.phoneName)
               : (Projection.state === "connecting" ? "CONNECTING ..." : "NO PHONE CONNECTED")
    }
    Connections {                                   // keep the Phone page's status line live
        target: Projection
        function onChanged() { if (page === "phone" && lm.count > 0) lm.setProperty(0, "label", sm.phoneHead()) }
    }

    function add(kind, label, icon, arg, hint, mark, c1, c2) {
        lm.append({ kind: kind, label: label, icon: icon, arg: arg || "", hint: hint || "",
                    mark: mark === true, c1: c1 || "", c2: c2 || "" })
    }
    function setHint(arg, text) {
        for (var i = 0; i < lm.count; ++i)
            if (lm.get(i).arg === arg) lm.setProperty(i, "hint", text)
    }

    function dropEdit() { if (Theme.editing) Theme.cancelEdit() }     // unsaved colours are thrown away

    property string styleBack: ""               // style to return to if a preview is not applied
    function endPreview() {
        var k = styleBack
        styleBack = ""
        if (k !== "" && k !== Layouts.activeKey) Layouts.select(k)
        Layouts.endPreview()
    }
    function preview(kind, key) {
        if (kind === "theme") Layouts.previewPreset(key)
        else if (kind === "layout") {
            if (styleBack === "") styleBack = Layouts.activeKey
            Layouts.select(key)
        }
    }
    property string nameFor: "style"            // what the keyboard is naming: style | preset

    // ---- Gauge design pages (per item): cl_root (parts + ready-made designs), cl_fam, cl_<part>. They change THIS gauge only.
    // which design parts make sense for the gauge style being edited
    // which renderer Gauge.qml will actually draw for this gauge (mirrors its shape Loader)
    function clRenderer() {
        if (wType === "gforce") return "gforce"
        var st = styleList[wStyle].k, art = wCl.art || "", d = wCl.dialv || "round"
        if (st === "dial") {
            if (art.indexOf("step_") === 0) return "step"
            if (art.indexOf("_") > 0) return "artShape"
            if (art !== "" && d === "round") return "artDial"
            return d === "round" ? "dial" : d              // dial | wing | arc | twin | step
        }
        if (st === "bar") return (wCl.barv || "flat") === "flat" ? "barflat" : "bar"
        return "s_" + st                                   // s_digital s_text s_arc s_segments s_vbar s_spark s_minimal
    }
    // Only the parts that visibly change the shape being drawn right now. Everything else is hidden, never shown as a dead option.
    function clusterRelevant(cat) {
        var caps = {
            gforce:   ["gdesign"],
            dial:     ["dialv", "art", "needle", "scale", "glow", "startup", "bg", "texture", "depth", "bezel"],
            artDial:  ["dialv", "art", "glow", "startup", "bg", "texture"],
            artShape: ["dialv", "art", "glow", "startup", "bg", "texture"],
            wing:     ["dialv", "art", "glow", "startup", "bg", "texture"],
            arc:      ["dialv", "art", "glow", "startup", "bg", "texture"],
            twin:     ["dialv", "art", "glow", "startup", "bg", "texture"],
            step:     ["dialv", "art", "glow", "startup", "bg", "texture", "depth"],
            barflat:  ["barv", "barmarks", "bartrack", "depth"],
            bar:      ["barv", "depth"],
            s_digital:  ["digv"],
            s_text:     ["textv"],
            s_arc:      ["depth"], s_segments: ["depth"], s_vbar: ["depth"], s_minimal: ["depth"],
            s_spark:    ["depth"]
        }
        if (cat === "shiftside" || cat === "shiftqty") return clusterRelevant("shift") && !!wCl.shift && wCl.shift !== "off"
        if (cat === "bglayer") return clusterRelevant("bg") && !!wCl.bg && wCl.bg !== "plain"
        var r = clRenderer(), list = (caps[r] || ["depth"]).slice()
        var isDial = r === "dial" || r === "artDial" || r === "artShape" || r === "wing" || r === "arc" || r === "twin" || r === "step"
        if (isDial) list = list.concat(["glass", "vignette", "shimmer"])
        if (r === "dial") list = list.concat(["trail", "peak"])
        if (r === "dial" || r === "artDial" || r === "artShape" || r === "wing" || r === "arc" || r === "twin" || r === "step" || r === "barflat" || r === "bar")
            if (wType === "rpm") list.push("shift")
        return list.indexOf(cat) >= 0
    }
    // ready-made designs that suit the gauge being edited: same dial shape, bar shape or number style, only their variants
    function designKeyNow() {
        var r = clRenderer()
        if (r === "dial" || r === "artDial" || r === "artShape" || r === "wing" || r === "arc" || r === "twin" || r === "step") {
            var sh = wCl.dialv || (wCl.art ? artShapeOf(wCl.art) : "round")
            return { k: "dialv", v: sh }
        }
        if (r === "barflat" || r === "bar") return { k: "barv", v: wCl.barv || "flat" }
        if (r === "s_digital") return { k: "digv", v: wCl.digv || "plain" }
        if (r === "s_text") return { k: "textv", v: wCl.textv || "plain" }
        return null
    }
    function designFits(key) { var n = designKeyNow(); return n !== null && Theme.clusterDesign(key).parts[n.k] === n.v }
    function designsHere() { var d = Theme.clusterFamilies(), c = 0; for (var i = 0; i < d.length; ++i) if (designFits(d[i].key)) ++c; return c }
    function shapeWord() { var n = designKeyNow(); return n === null ? "gauge" : (n.k === "dialv" ? "dial shape" : (n.k === "barv" ? "bar shape" : "style")) }
    function clusterSummary() {
        var n = 0
        for (var k in wCl) if (wCl[k] !== "" && clusterRelevant(k)) ++n
        return n === 0 ? "Standard design" : n + " parts chosen"
    }
    // the standard choice of each part (what you get when nothing is picked); artwork has none
    readonly property var clDefKey: ({ dialv: "round", barv: "flat", barmarks: "none", bartrack: "filled", digv: "plain", textv: "plain",
                                       gdesign: "rings", needle: "line", scale: "ticks", glow: "off", startup: "off", bg: "plain",
                                       texture: "none", depth: "flat", bezel: "none", bglayer: "std", glass: "off", vignette: "off", shimmer: "off", tilt: "off", trail: "off", peak: "off", shift: "off", shiftside: "outer", shiftqty: "many" })
    // wording of the pattern edge choices, matched to the shape being edited
    function bgFitText() {
        var r = clRenderer(), f = wCl.bgfit || "inside", names
        if (r === "step") names = ["Under the line", "Above the line"]
        else if (r === "wing") names = ["Under the wing", "Above the wing"]
        else if (r === "arc" || r === "twin") names = ["Inside the arc", "Outside the arc"]
        else if (r === "dial" || r === "artDial") names = ["Inside the rim", "Outside the rim"]
        else names = ["Inside the edge", "Outside the edge"]
        return f === "fill" ? "Whole item" : (f === "outside" ? names[1] : names[0])
    }
    function artShapeOf(k) {
        if (k.indexOf("wing_") === 0) return "wing"
        if (k.indexOf("prog_") === 0 || k.indexOf("dots_") === 0 || k.indexOf("arcbar_") === 0) return "arc"
        if (k.indexOf("vbar_") === 0) return "bar"
        if (k.indexOf("step_") === 0) return "step"
        return "round"
    }
    function clusterLabel(cat) {
        var parts = Theme.clusterParts(), cur = wCl[cat] || (cat === "dialv" && wCl.art ? "" : (clDefKey[cat] || "")), i, j
        if (cat === "dialv") {
            if (!wCl.art) return "Plain"
            for (i = 0; i < parts.length; ++i) if (parts[i].key === "art")
                for (j = 0; j < parts[i].items.length; ++j) if (parts[i].items[j].key === wCl.art) return parts[i].items[j].label
        }
        for (i = 0; i < parts.length; ++i) {
            if (parts[i].key !== cat) continue
            for (j = 0; j < parts[i].items.length; ++j)
                if (parts[i].items[j].key === cur) return parts[i].items[j].label
        }
        return "Standard"
    }
    function fillCluster() {
        var parts = Theme.clusterParts(), fams = Theme.clusterGroups(), designs = Theme.clusterFamilies(), i, j, f
        if (page === "cl_root") {
            if (wType !== "gforce" && designsHere() > 0)
                add("page", "Ready-made designs", "theme", "cl_fam", "A whole design for this " + shapeWord())
            for (i = 0; i < parts.length; ++i)
                if (clusterRelevant(parts[i].key) && parts[i].key !== "art" && parts[i].key !== "shiftside" && parts[i].key !== "shiftqty" && (parts[i].key !== "dialv" || artForType().length > 0))
                    add("page", parts[i].label, "rpm", "cl_" + parts[i].key, clusterLabel(parts[i].key))
            if (isGauge(wType))
                add("sub", "Shape position", "obc", "bodypos", (wTxt.bx || wTxt.by) ? "x " + Math.round((wTxt.bx || 0) * 100) + "  y " + Math.round((wTxt.by || 0) * 100) : "Default")
            if (wType !== "gforce")
                add("page", "Limits and marker", "rpm", "lim", limSummary())
            if (invertRelevant())
                add("cycle", "Invert scale", "rpm", "invert", wLim.inv === true ? "On" : "Off", false, "On|Off")
            add("action", "Reset design", "trash", "clclear", "Back to the standard design")
        } else if (page === "cl_shift") {                         // every shift light setting lives in this one sub menu
            add("page", "Type", "rpm", "cl_shifttype", clusterLabel("shift"))
            if (wCl.shift && wCl.shift !== "off") {
                add("page", "Edge", "rpm", "cl_shiftside", clusterLabel("shiftside"))
                add("page", "Amount", "rpm", "cl_shiftqty", clusterLabel("shiftqty"))
                add("page", "Flash point", "rpm", "lim", limVal("shift") > 0 ? limText("shift") : "Same as danger point")
            }
        } else if (page === "cl_fam") {
            for (f = 0; f < fams.length; ++f) {
                var hd = false
                for (i = 0; i < designs.length; ++i)
                    if (designs[i].family === fams[f].key && designFits(designs[i].key)) {
                        if (!hd) { add("head", fams[f].label.toUpperCase(), "", "", ""); hd = true }
                        add("cfam", designs[i].label, "theme", designs[i].key, "Tap to preview, tap again to use")
                    }
            }
        } else {
            var cat = page === "cl_shifttype" ? "shift" : page.substring(3), items = [], def = clDefKey[cat] || "", curKey = wCl[cat] || ""
            for (i = 0; i < parts.length; ++i) if (parts[i].key === cat)
                for (j = 0; j < parts[i].items.length; ++j) items.push({ cat: cat, key: parts[i].items[j].key, label: parts[i].items[j].label, family: parts[i].items[j].family })
            if (cat === "dialv") {                                // the Artwork page: only artwork that exists for this gauge type
                items = []
                var aw = artForType()
                add("cpart", "Plain (drawn in the app)", "rpm", "art|", wCl.art ? "Tap to preview, tap again to use" : "In use now", !wCl.art)
                for (j = 0; j < aw.length; ++j) {
                    var onA = wCl.art === aw[j].key
                    add("cpart", aw[j].label, "rpm", "art|" + aw[j].key, onA ? "In use now" : "Tap to preview, tap again to use", onA)
                }
                return
            }
            var isOn = function(it) {
                if (it.cat === "art") return wCl.art === it.key
                if (cat === "dialv" && wCl.art) return false
                return it.key === def ? (curKey === "" || curKey === def) : curKey === it.key
            }
            var usePlain = "Tap to preview, tap again to use"
            for (j = 0; j < items.length; ++j)                    // the standard choice first
                if (items[j].cat === cat && items[j].key === def)
                    add("cpart", items[j].label, "rpm", cat + "|", isOn(items[j]) ? "In use now" : usePlain, isOn(items[j]))
            for (f = 0; f < fams.length; ++f) {
                var first = true
                for (j = 0; j < items.length; ++j) {
                    if (items[j].family !== fams[f].key || (items[j].cat === cat && items[j].key === def)) continue
                    if (first) { add("head", fams[f].label.toUpperCase(), "", "", ""); first = false }
                    var on = isOn(items[j])
                    add("cpart", items[j].label, "rpm", items[j].cat + "|" + items[j].key, on ? "In use now" : usePlain, on)
                }
            }
        }
    }
    function clusterMark(cat, key) {
        for (var j = 0; j < lm.count; ++j) {
            var o = lm.get(j)
            if (o.kind !== "cpart") continue
            var hit = o.arg === cat + "|" + key
            lm.setProperty(j, "mark", hit)
            lm.setProperty(j, "hint", hit ? "In use now" : "Tap to preview, tap again to use")
        }
    }
    function tryPart(cat, key) {                 // tap = preview only: play it on the gauge, change nothing permanent
        var m = {}
        for (var k in wCl) m[k] = wCl[k]
        if (key === "") delete m[cat]; else m[cat] = key
        if (cat === "dialv") delete m.art
        wClTry = m; wPalTry = null
        playDemo(cat === "startup" ? "sweep" : "run")
        pvTick++
    }
    function setPart(cat, key) {
        var m = {}
        for (var k in wCl) m[k] = wCl[k]
        if (key === "") delete m[cat]; else m[cat] = key
        // shape and artwork are alternatives: picking one drops the other so every tap shows a change
        if (cat === "dialv") delete m.art
        wCl = m; wClTry = null; wPalTry = null
        wDemo = ""
        pvTick++
    }

    function fill() {
        dropEdit()
        endPreview()
        spLeave()
        lm.clear()
        fi = -1
        delArm = false
        var i
        if (page === "root") {
            if (styling) {
                add("page", "Add item", "plus", "w_root", "Place a gauge, lamp, control or screen")
                add("page", "What's on screen", "layout", "items", "Tap an item to edit it")
                add("page", "Theme colours", "theme", "themes", "Try a colour set on this theme")
                add("page", "Save", "check", "save", "Save new, or replace one of yours")
                add("action", "Discard theme", "trash", "discard", "Throw this theme away")
            } else {
                add("page", "Themes", "theme", editorOn ? "layouts" : "styles", editorOn ? "Choose, create or edit a theme" : "Choose a theme")
                if (!editorOn && carWidgets().length > 0)            // S2: only when the theme has animated widgets
                    add("page", "Widgets", "zcar", "cwidgets", "Change this theme's moving widgets")
                if (editorOn) add("page", "Sport", "rpm", "sport", "What changes in Sport mode")      // car: Sport is seen by switching Sport mode on
                if (onAndroid) {                    // Android app: Android's own media volume instead of Sound and Phone
                    Apps.refreshVolume()
                    add("page", "Volume", "speaker", "avolume", volHint())
                } else {
                    add("page", "Sound", "music", "sound", "Volume, source, tone, wheel keys")
                    add("page", "Phone", "carplay", "phone", "Phone status and test connection")
                }
                add("page", "Settings", "settings", "settings", "Units, camera, menu, display")
                if (typeof Demo !== "undefined" && Demo)          // S3m: the 3-minute demo drive on this theme
                    add("action", Demo.demo ? "Stop demo drive" : "Demo drive", "speed", "demo",
                        Demo.demo ? "Back to the car's own data" : "3 minutes: B road, motorway, twisty road"
                                    + ((typeof Apps !== "undefined" && Apps.carData === "obd" && onAndroid) ? " (what OBD gives)" : ""))
                if (onAndroid) {                    // Android app only: the app window, back to the head unit (the screen's
                    Apps.updateInline()             // size comes from the device itself)
                    add("page", "App window", "carplay", "appwin", appWinHint())
                    add("action", "Exit to head unit", "back", "exithu", "Back to the head unit's own home screen")
                }
            }
        } else if (page === "layouts") {
            if (editorOn) add("action", "Create theme", "plus", "create", "Start from an empty screen")
            if (editorOn) add("action", "Edit this theme", "edit", "editstyle", "Change the items on this theme")
            add("page", "Library", "layout", "styles", "Every built-in and saved theme")
            if (editorOn) add("page", "Icons and buttons", "widgets", "o_iconpack", "Now: " + optLabel("iconpack"))
            if (editorOn) add("action", "Edit colours", "edit", "colours", "Change this theme's colours")
            if (editorOn) add("page", "Theme colours", "theme", "themes", "Use a ready-made colour set")
        } else if (page === "txt") {
            add("cycle", "Value text", "obc", "tval", txtOn("val") ? "On" : "Off", false, "On|Off")
            add("cycle", "Label", "obc", "tlab", labelMode(), false, labelIconOk() ? "Text|Icon|Off" : "Text|Off")
            add("cycle", "Value size", "obc", "tsize", txtSizeLabel())
            add("cycle", "Label size", "obc", "lsize", lblSizeLabel())
            add("sub", "Value position", "obc", "txtpos", txtPosLabel())
            add("sub", "Label position", "obc", "labpos", (wTxt.ldx || wTxt.ldy) ? "x " + Math.round((wTxt.ldx || 0) * 100) + "  y " + Math.round((wTxt.ldy || 0) * 100) : "Default")
            add("action", "Reset text", "trash", "txtreset", "Back to the default text")
        } else if (page.indexOf("cl_") === 0) {
            fillCluster()
        } else if (page === "save") {
            add("action", "Save current", "check", "savecurrent", Layouts.isBuiltin ? "Built-in: use Save new" : "Keep it as " + Layouts.activeName)
            add("action", "Save new", "plus", "namesave", "Name it and save as new")
            add("page", "Save as", "layout", "saveas", "Replace one of your own themes")
        } else if (page === "saveas") {
            var mine = Layouts.presets
            for (i = 0; i < mine.length; ++i)
                if (mine[i].key.indexOf("custom_") === 0)
                    add("target", mine[i].name, "layout", mine[i].key, "Tap again to replace it")
            if (lm.count === 0) add("head", "NO THEMES OF YOUR OWN YET", "", "", "")
        } else if (page === "styles") {
            var ps = Layouts.presets
            for (i = 0; i < ps.length; ++i) {
                var on = ps[i].key === Layouts.activeKey
                add("layout", ps[i].name, "layout", ps[i].key, on ? "Showing now" : "Tap again to show it", on)
                if (on) fi = i
            }
            if (Layouts.hiddenCount() > 0)
                add("action", "Bring back deleted themes", "plus", "restorethemes", "Shows the built-in themes you removed")
            if (!editorOn && typeof Packages !== "undefined") {   // car: themes made in the FDC2 Studio arrive on a USB stick or the device's storage
                var nu = storageOk() ? Packages.scanUsb() : 0
                add("page", "Import from storage", "plus", "usbimport",
                    !storageOk() ? "Allow FDC2 to read this device's storage first"
                    : (nu > 0 ? nu + " theme" + (nu === 1 ? "" : "s") + " found: pick one" : "No theme files found on this device or a USB stick"))
            }
        } else if (page === "appwin") {             // Android app: how apps show in the theme's app window
            Apps.updateInline()
            add("head", appWinHint().toUpperCase(), "", "", "")
            var hs = Apps.inlineState
            if (hs === "need-pair" || hs === "off" || hs === "starting") {
                add("action", "Set up step by step", "settings", "hsetup", "The setup wizard")
                add("action", "Start the helper", "check", "hstart", Apps.helperStatus !== "" ? Apps.helperStatus : "Uses Wireless debugging")
            }
            if (hs !== "ready" && hs !== "old-android") {
                add("action", "Start from a computer", "display", "hpc", "One adb line")
                add("action", "Check again", "back", "inlinecheck", "After starting the helper")
            }
            add("page", "Choose the app", "carplay", "apppick", Apps.boxApp.label ? "Now: " + Apps.boxApp.label : "None yet")
            add("page", "App size", "display", "o_appscale", "Now: " + optLabel("appscale"))
            if (Apps.boxApp.label) {
                add("page", "Orientation", "display", "o_appshape", (Apps.boxApp.label || "") + ": " + optLabel("appshape"))
                add("action", "Position", "display", "appposlive", (Apps.boxApp.label || "") + ": " + posLabel())
            }
        } else if (page === "usbimport" && !storageOk()) {   // Android: FDC2 must be allowed to read the device's storage first
            add("head", "FDC2 CAN'T READ THIS DEVICE'S STORAGE YET", "", "", "")
            add("action", "Allow access to storage", "check", "storageallow", "Opens Android's permission screen for FDC2")
            add("action", "Look again", "back", "usbrescan", "After allowing it, look again")
        } else if (page === "usbimport") {          // S3: the theme files found; tap one to bring it into the car
            Packages.scanUsb()
            var ut = Packages.usbThemes
            for (i = 0; i < ut.length; ++i) {
                var uh = ut[i].problem ? "Can't be used: " + ut[i].problem
                       : (ut[i].installed ? "Already in the car: tap to update it" : "Tap to import and show it")
                var up = ("" + ut[i].file).split("/")           // the folder it is in, so two files of one name can be told apart
                if (up.length > 2) uh += "  (in " + (up[up.length - 2] === "themes" && up.length > 3 ? up[up.length - 3] + "/" : "") + up[up.length - 2] + ")"
                add("action", ut[i].name, "layout", "usbone|" + ut[i].file, uh)
            }
            if (ut.length === 0) {
                add("head", "NO THEME FILES FOUND IN THE USUAL FOLDERS", "", "", "")
            }
            add("action", "Look again", "back", "usbrescan", "Checks the storage and any USB stick again")
            var sp = Packages.storagePlaces()               // browse any folder on this device or a stick
            add("head", "BROWSE", "", "", "")
            for (i = 0; i < sp.length; ++i)
                add("page", sp[i].name, "layout", "br|" + sp[i].path, sp[i].path)
        } else if (page.indexOf("br|") === 0) {     // one folder: its folders, then its theme files
            var bl = Packages.browse(page.substring(3)), nf = 0
            for (i = 0; i < bl.length; ++i) {
                if (bl[i].dir) add("page", bl[i].name, "layout", "br|" + bl[i].path, "Folder")
                else { add("action", bl[i].name, "plus", "usbone|" + bl[i].path, "Theme file: tap to import and show it"); ++nf }
            }
            if (bl.length === 0) add("head", "THIS FOLDER IS EMPTY", "", "", "")
            else if (nf === 0) add("head", "NO THEME FILES HERE: OPEN A FOLDER", "", "", "")
        } else if (page === "cwidgets") {           // S2 car Widgets menu: saved in the car's settings for this theme, never in the theme
            var zw = carWidgets(), zkeys = [["model_on", "Model"], ["ground_on", "Ground"], ["edging_on", "Edging"], ["prop1_on", "Prop"], ["fx1_on", "FX"], ["glow", "Glow"]]
            for (i = 0; i < zw.length; ++i) {
                add("head", zw.length > 1 ? "MODEL " + (i + 1) : "MODEL", "", "", "")
                for (var zj = 0; zj < zkeys.length; ++zj)
                    add("cycle", zkeys[zj][1], "zcar", "wg|" + zw[i].id + "|" + zkeys[zj][0], wgOn(zw[i], zkeys[zj][0]) ? "On" : "Off", false, "On|Off")
            }
            if (zw.length === 0) add("head", "THIS THEME HAS NO MOVING WIDGETS", "", "", "")
            else add("action", "Back to theme default", "back", "wgreset", "Undo your changes to these widgets")
        } else if (page === "winfo") {
            var cs = ["w_gauges", "w_obd", "w_car", "w_lamps", "w_info", "w_media", "w_ctrl"]
            for (var c = 0; c < cs.length; ++c) {
                add("head", cats[cs[c]].title.toUpperCase(), "", "", "")
                var wt = cats[cs[c]].types
                for (i = 0; i < wt.length; ++i)
                    add("winfo", wNames[wt[i]], typeIcon(wt[i]), wt[i], wHints[wt[i]])
            }
            fi = 1
        } else if (page === "sport") {
            spPreviewRow()
            if (editorOn) {                     // Sport look, transition and drive modes are part of the theme (FDC2 Studio)
            add("page", "Sport colours", "theme", "o_smode", "Now: " + optLabel("smode"))
            if (Config.sportThemeMode === "preset")
                add("page", "Sport colour set", "theme", "o_stheme", "Now: " + optLabel("stheme"))
            add("page", "Transition", "rpm", "o_stransition", "Now: " + optLabel("stransition"))
            if (Config.sportTransition !== "off")
                add("page", "Transition speed", "rpm", "o_sspeed", "Now: " + optLabel("sspeed"))
            add("page", "Sport layout", "layout", "o_slayout", "Now: " + optLabel("slayout"))
            add("page", "Shift light", "rpm", "o_sshift", "Now: " + optLabel("sshift"))
            add("head", "DRIVE MODES AND VIEWS", "", "", "")
            add("page", "Drive mode", "rpm", "o_dmode", "Now: " + optLabel("dmode"))
            if (Config.driveMode !== "off")
                add("page", Config.driveMode === "eco" ? "Eco colours" : "Comfort colours", "theme", Config.driveMode === "eco" ? "o_deco" : "o_dcomfort", "Now: " + optLabel(Config.driveMode === "eco" ? "deco" : "dcomfort"))
            add("page", "View", "layout", "o_dview", "Now: " + optLabel("dview"))
            add("page", "Shrink dials with CarPlay", "carplay", "o_dshrink", "Now: " + optLabel("dshrink"))
            add("page", "Mode sound", "music", "o_dsound", "Now: " + optLabel("dsound"))
            }
        } else if (page === "phone") {
            add("head", phoneHead(), "", "", "")
            add("action", "Test CarPlay", "carplay", "pjcp", "Pretend an iPhone connects")
            add("action", "Test Android Auto", "carplay", "pjaa", "Pretend an Android phone connects")
            add("action", "Disconnect", "close", "pjoff", "End the test connection")
            add("head", "THE REAL DONGLE ARRIVES WITH THE HARDWARE", "", "", "")
        } else if (page === "sound") {
            add("action", "Louder", "up", "avolup", "Volume " + Audio.volume + "%")
            add("action", "Quieter", "down", "avoldn", "Volume " + Audio.volume + "%")
            add("action", Audio.muted ? "Unmute" : "Mute", "active", "amute", Audio.muted ? "Sound is muted" : "Sound is on")
            add("page", "Source", "music", "o_asrc", "Now: " + optLabel("asrc"))
            add("page", "Tone", "music", "tone", toneLabel())
            add("page", "Speed volume", "speed", "o_aboost", "Now: " + optLabel("aboost"))
            add("page", "Wheel keys", "settings", "o_awheel", "Now: " + optLabel("awheel"))
            if (editorOn) add("page", "Edge strip", "display", "o_astrip", "Now: " + optLabel("astrip"))      // a theme look: FDC2 Studio
            add("action", "Reset tone", "back", "atonereset", "Back to flat and centred")
        } else if (page === "avolume") {            // Android app: the media volume (Maps, Spotify, FDC2)
            Apps.refreshVolume()
            add("action", "Louder", "up", "avup", volHint())
            add("action", "Quieter", "down", "avdn", volHint())
            add("action", Apps.volumeMuted ? "Unmute" : "Mute", Apps.volumeMuted ? "mute" : "speaker", "avmute",
                Apps.volumeMuted ? "Sound is muted" : "Sound is on")
            add("page", "Volume level", "speaker", "o_avlevel", "Now: " + optLabel("avlevel"))
            add("action", "Android sound settings", "settings", "sndset", "Ringtone, alarms, notifications ...")
        } else if (page === "apppick") {          // S3n: the last 4 apps, the app list, close all
            var rec = onAndroid ? Apps.recentApps : []
            add("head", rec.length ? "LAST APPS" : "NO APPS OPENED YET", "", "", "")
            for (var ri = 0; ri < Math.min(4, rec.length); ++ri)
                add("action", rec[ri].label || rec[ri].pkg, "carplay", "recent:" + ri,
                    (Apps.boxApp.pkg === rec[ri].pkg ? "Showing now" : "Open it in the app window"), Apps.boxApp.pkg === rec[ri].pkg)
            add("head", "", "", "", "")
            add("action", "Home", "home", "pickapp", "All your apps")
            add("action", closeArm ? "Tap again to close all" : "Close all", "trash", "closeall",
                closeArm ? "Stops every app opened here" : "Stops every app opened in the app window")
        } else if (page === "apppos") {
            add("head", "ZOOM AND MOVE ARE ON THE RIGHT", "", "", "")
            add("action", "Reset", "back", "appposreset", "Fits the box exactly")
        } else if (page === "tone") {
            add("head", "BASS, TREBLE, BALANCE AND FADE ARE ON THE RIGHT", "", "", "")
            add("action", "Reset tone", "back", "atonereset", "Everything back to the middle")
        } else if (page.indexOf("o_") === 0) {
            var k = page.substring(2), ch = choices(k)
            var tl = (k === "stheme" || k === "dcomfort" || k === "deco") ? Theme.sportThemeList() : []
            if (sportPage()) spPreviewRow()
            for (i = 0; i < ch.length; ++i) {
                var now = optValue(k) === ch[i].v
                add("choice", ch[i].n, "theme", k + ":" + i, now ? "In use now" : (k === "iconpack" ? "Tap to preview, tap again to use" : "Tap to use it"), now,
                    tl[i] ? "" + tl[i].accent : "", tl[i] ? "" + tl[i].bg : "")
                if (now) fi = lm.count - 1
            }
            if (onAndroid && k === "datasrc" && Apps.carData === "obd") {      // OBD-II: which adapter
                add("head", "OBD-II ADAPTER", "", "", "")
                add("action", "Connect an adapter step by step", "obc", "obdwizard",
                    Obd.connected ? "Connected: " + optLabel("obdbt") : "Find it, connect and check the car answers")
                add("page", "OBD adapter", "obc", "o_obdlink", "Now: " + optLabel("obdlink"))
                if (Apps.obdLink === "usb")
                    add("page", "USB adapter", "obc", "o_obdusb", "Now: " + optLabel("obdusb"))
                if (Apps.obdLink === "bt")
                    add("page", "Bluetooth adapter", "phone", "o_obdbt", "Now: " + optLabel("obdbt"))
                if (Apps.obdLink === "wifi")
                    add("page", "Wi-Fi adapter address", "obc", "o_obdwifi", "Now: " + optLabel("obdwifi"))
                add("head", "STATUS: " + (Vehicle.obdStatus || "OFF").toUpperCase(), "", "", "")
                if (Obd.connected) {
                    add("action", "Read fault codes", "lamps", "obdcodes", Vehicle.dtcs.length ? Vehicle.dtcs.length + " stored" : "None stored")
                    if (Obd.protocol !== "") add("head", Obd.protocol.toUpperCase(), "", "", "")
                }
            }
            if (onAndroid && k === "obdbt") {
                add("head", "NOT LISTED? FIND IT STEP BY STEP (BLUETOOTH LE ADAPTERS LIKE THE CARISTA EVO TOO)", "", "", "")
                add("action", "Find adapters", "obc", "obdwizard", "Classic and Bluetooth LE")
                add("action", "Bluetooth settings", "phone", "bt", "Pair a classic adapter (code usually 1234 or 0000)")
            }
            if (onAndroid && k === "obdlink" && Apps.obdLink === "usb") {     // USB: which kind
                add("head", "USB", "", "", "")
                add("page", "USB adapter", "obc", "o_obdusb", "Now: " + optLabel("obdusb"))
            }
        } else if (page === "settings") {
            var st
            if (editorOn) {
                st = [["Speed unit", "unit", "unit"], ["Reverse camera", "camera", "reverse"], ["Camera guides", "camera", "guides"],
                      ["Menu button", "menu", "corner"], ["Menu opens on", "layout", "side"],
                      ["Screen rotation", "display", "rotation"], ["Dual display", "display", "dual"],
                      ["Cluster test", "window", "cluster"],
                      ["Menu style", "menu", "mlayout"], ["Reduce motion", "active", "reduce"], ["Icons and buttons", "widgets", "iconpack"]]
            } else {
                // car: only what a driver changes; menu placement and icons are part of the theme (FDC2 Studio),
                // screen fitting is on the hidden installer page (hold Settings for 5 seconds)
                st = [["Speed unit", "unit", "unit"], ["Reverse camera", "camera", "reverse"], ["Camera guides", "camera", "guides"],
                      ["Reduce motion", "active", "reduce"]]
            }
            if (onAndroid) st.unshift(["Car data", "obc", "datasrc"])     // Android app: CAN bus or OBD-II
            for (i = 0; i < st.length; ++i) {
                add("page", st[i][0], st[i][1], "o_" + st[i][2], "Now: " + optLabel(st[i][2]))
                if (onAndroid && st[i][2] === "datasrc")      // Android app: pair the OBD adapter or a phone
                    add("action", "Bluetooth", "phone", "bt", "Pair the OBD adapter or a phone")
            }
            if (editorOn) add("action", "Apply & restart", "check", "apply", "Needed after rotation or dual display")
            // S3r: how long FDC2 took to start, to find what is slow on a head unit
            if (typeof Startup !== "undefined" && Startup.text)
                add("head", "LAST START: " + Startup.text.toUpperCase(), "", "", "")
        } else if (page === "installer") {          // hidden: hold Settings for 5 seconds (set once when fitting the screen)
            add("head", "SCREEN FITTING", "", "", "")
            var ins = [["Screen rotation", "display", "rotation"], ["Dual display", "display", "dual"], ["Cluster test", "window", "cluster"]]
            for (i = 0; i < ins.length; ++i)
                add("page", ins[i][0], ins[i][1], "o_" + ins[i][2], "Now: " + optLabel(ins[i][2]))
            add("action", "Apply & restart", "check", "apply", "Needed after rotation or dual display")
        } else if (page === "w_root") {
            add("page", "Gauges", "speed", "w_gauges", "Dials and bars for engine data")
            add("page", "OBD readings", "rpm", "w_obd", "Intake air, airflow, load, timing, fuel trims, fault codes")
            add("page", "Car", "zcar", "w_car", "3D Z4, roof and windows, G-force")
            add("page", "Info", "clock", "w_info", "Clock and trip computer")
            add("page", "Media", "carplay", "w_media", "CarPlay / Android Auto")
            add("page", "Lamps", "lamps", "w_lamps", "Groups of lamps, or single lamps")
            add("page", "Controls", "widgets", "w_ctrl", "Roof, window, volume, climate buttons")
        } else if (cats[page] !== undefined) {
            var ts = cats[page].types
            for (i = 0; i < ts.length; ++i)
                add("wtype", wNames[ts[i]], typeIcon(ts[i]), ts[i], wHints[ts[i]])
        } else if (page === "themes") {
            var th = Theme.themeList()
            for (i = 0; i < th.length; ++i) {
                add("theme", th[i].name, "theme", th[i].key, th[i].saved ? "Your saved theme" : "Built-in theme",
                    th[i].current === true, "" + th[i].accent, "" + th[i].bg)
                if (th[i].current === true) fi = i
            }
            add("action", "New preset", "plus", "newpreset", "Start a new colour preset from the current colours")
        } else if (page === "items") {
            var it = Layouts.currentShapes(), map = {}, arr = [], nI = 0
            for (i = 0; i < it.length; ++i) {
                if (it[i].id === "viewport") continue
                arr.push({ o: it[i], n: nI++ })
            }
            arr.sort(function (a, b) { return ((b.o.z || 0) - (a.o.z || 0)) || (a.n - b.n) })      // front layer first
            for (i = 0; i < arr.length; ++i) {
                var io = arr[i].o
                map[io.id] = io
                add("item", itemName(io), itemIcon(io), io.id, "Layer " + (arr.length - i) + " of " + arr.length + " / " + itemSummary(io))
            }
            itemData = map
            if (lm.count === 0) add("head", "NOTHING PLACED YET", "", "", "")
        } else if (page === "place") {
            add("page", "Look", "rpm", "p_look", wType === "controls" ? ctlSummary() : (wType === "lamps" ? lmpSummary() : isGauge(wType) || wType === "gforce" ? clusterSummary() : "Colours and text"))
            add("page", "Size and position", "layout", "p_size", zoneLabel() + " / " + scaleLabel())
            add("page", "Edge", "carplay", "p_edge", edgeLabel() + " / " + shapeLabel())
            if (wEditId !== "") {
                add("action", "Bring forward", "up", "lfwd", layerLabel(wEditId))
                add("action", "Send back", "down", "lback", layerLabel(wEditId))
            }
            if (isGauge(wType) || wType === "gforce") {
                add("action", "Copy look", "widgets", "copylook", "Copies the look, text and colours")
                add("action", "Paste look", "widgets", "pastelook", lookClip === null ? "Nothing copied yet" : "Put the copied look on this item")
                add("action", "Apply look to all gauges", "check", "applyall", "Copy this look to every gauge")
            }
            add("action", "Reset this item", "back", "resetitem", "Back to how it was when first placed")
            if (wEditId !== "")
                add("danger", "Remove from screen", "trash", "remove", "")
        } else if (page === "p_cgroup" || page === "p_cvar" || page === "p_clook") {
            var cc = page === "p_cgroup" ? "group" : (page === "p_cvar" ? "variant" : "look"), cl2 = ctlList(cc)
            for (i = 0; i < cl2.length; ++i) {
                var cnow = cl2[i].k === ctlVal(cc)
                add("ctl", cl2[i].n, cc === "group" ? ctlIcon[cl2[i].k] : (cc === "variant" ? (cl2[i].k === "full" ? "widgets" : (cl2[i].k === "single" ? "active" : "menu")) : "theme"),
                    cc + "|" + cl2[i].k, cnow ? "In use now" : (cl2[i].h || "Tap to use it"), cnow)
                if (cnow) fi = lm.count - 1
            }
        } else if (page === "p_lgroup" || page === "p_llamp" || page === "p_llook" || page === "p_lshow") {
            var lk = lmpKey(page), ll = lmpList(page)
            for (i = 0; i < ll.length; ++i) {
                var lnow = ll[i].k === lmpVal(lk)
                add("ctl", ll[i].n, "lamps", lk + "|" + ll[i].k, lnow ? "In use now" : (ll[i].h || "Tap to use it"), lnow)
                if (lnow) fi = lm.count - 1
            }
        } else if (page === "p_look") {
            if (wType === "lamps") {
                add("page", "Lamp group", "lamps", "p_lgroup", lmpName("group"))
                if (lmpVal("group") === "one") add("page", "Single lamp", "lamps", "p_llamp", lmpName("lamp"))
                add("page", "Style", "theme", "p_llook", lmpName("look"))
                add("page", "When to show", "active", "p_lshow", lmpName("show"))
            }
            if (wType === "controls") {
                add("page", "Control group", "widgets", "p_cgroup", ctlName("group"))
                add("page", "Buttons", "layout", "p_cvar", ctlName("variant"))
                add("page", "Style", "theme", "p_clook", ctlName("look"))
            }
            if (isGauge(wType))
                add("page", "Type", wType, "p_type", typeName())
            if (isGauge(wType) || wType === "gforce")
                add("page", "Design", "rpm", "cl_root", clusterSummary())
            if (isGauge(wType) || wType === "gforce")
                add("page", "Text", "obc", "txt", txtSummary())
            if (wType === "visual") {                                  // S3v: the music visualiser's own settings
                add("cycle", "Sound from", "volume", "vz|src", VD.labelOf(VD.sources, VD.get(wCl, "src")), false, VD.sources.map(s => s.label).join("|"))
                add("cycle", "Intensity", "volume", "vz|int", Math.round(VD.get(wCl, "int") * 100) + " %", false, "50 %|75 %|100 %|150 %|200 %|300 %")
                add("cycle", "Style", "theme", "vz|style", VD.labelOf(VD.styles, VD.get(wCl, "style")), false, VD.styles.map(s => s.label).join("|"))
                add("cycle", "Kind", "theme", "vz|var", VD.labelOf(VD.variants[VD.styleOf(wCl)], VD.get(wCl, "var")), false,
                    VD.variants[VD.styleOf(wCl)].map(s => s.label).join("|"))
                add("cycle", "2D or 3D", "layout", "vz|3d", VD.get(wCl, "3d") ? "3D" : "2D", false, "2D|3D")
                add("cycle", "Smoothing", "active", "vz|smooth", Math.round(VD.get(wCl, "smooth") * 100) + " %", false, "0 %|30 %|60 %|85 %")
                add("cycle", "Turning by itself", "active", "vz|spin", VD.get(wCl, "spin") === 0 ? "Off" : Math.round(VD.get(wCl, "spin")) + " °/s", false, "Off|8 °/s|20 °/s|45 °/s")
                add("cycle", "Glow", "theme", "vz|glow", Math.round(VD.get(wCl, "glow") * 100) + " %", false, "0 %|50 %|100 %")
                add("cycle", "Gentle motion when silent", "active", "vz|idle", VD.get(wCl, "idle") ? "On" : "Off", false, "On|Off")
                add("head", (typeof Spectrum !== "undefined" ? Spectrum.statusText : "").toUpperCase(), "", "", "")
            }
            if (isGauge(wType) || wType === "volume" || wType === "gforce" || wType === "laptimer" || wType === "gear" || wType === "visual")
                add("page", "This item's colours", "theme", "p_pal", wPal === "" ? "Follows the theme" : palName(wPal))
            if (isInfoType(wType)) {
                add("cycle", "Text align", "obc", "talign", alignList[wAlign].n)
                add("cycle", "Fit text to shape", "obc", "tfit", wTfit ? "On" : "Off", false, "On|Off")
                add("cycle", "Wrap text", "obc", "wrap", wWrap ? "On" : "Off", false, "On|Off")
            }
            if (wType === "zcar") {                                    // the model widget's own settings (S3h: five slots, see ZcSlots.js; stored in the theme)
                var zShown = Z.shownSlots(wCl, {})
                for (var zs = 0; zs < zShown.length; ++zs) {
                    var sl = zShown[zs], zl = zcList(sl.k), offOk = true                 // S3u: the model can be off too
                    var nowName = offOk && !Z.on(wCl, {}, sl.k + "_on") ? "Off" : (Z.name(zl, Z.get(wCl, {}, sl.k)) || "Missing")
                    add("cycle", Z.slotName(sl), "zcar", "zslot|" + sl.k, nowName, false, (offOk ? ["Off"] : []).concat(zl.map(m => m.name)).join("|"))
                    add("cycle", Z.slotName(sl) + " look", "zcar", "zlook|" + sl.k, Z.lookName(Z.get(wCl, {}, sl.k + "_look")), false, "Solid|Outline|Mesh")
                }
                for (var ze = 0; ze < Z.effects.length; ++ze)
                    add("cycle", Z.effects[ze].n, "zcar", "zc_" + Z.effects[ze].k, zcOn(Z.effects[ze].k) ? "On" : "Off", false, "On|Off")
            }
            if (lm.count === 0) add("head", "NOTHING TO CHANGE HERE", "", "", "")
        } else if (page === "p_type") {
            for (i = 0; i < typeList.length; ++i) {
                add("gtype", typeList[i].n, "", "" + i, "", i === typeIdxNow())
                if (i === typeIdxNow()) fi = i
            }
        } else if (page === "p_pal") {
            var pt = Theme.sportThemeList()
            add("pal", "Follow the theme", "theme", "", wPal === "" ? "In use now" : "Tap to use it", wPal === "")
            for (i = 0; i < pt.length; ++i)
                add("pal", pt[i].name, "theme", pt[i].key, wPal === pt[i].key ? "In use now" : "Tap to use it", wPal === pt[i].key, "" + pt[i].accent, "" + pt[i].bg)
        } else if (page === "p_size") {
            add("sub", "Position", "layout", "zones", zoneLabel())
            add("cycle", "Size", "unit", "size", sizeLabel())
            add("sub", "Width and height", "unit", "scale", scaleLabel())
            add("sub", "Nudge", "layout", "fine", fineLabel())
        } else if (page === "p_edge") {
            add("sub", "Shape", "layout", "shapes", shapeLabel())
            if (shapeHasPeak() && !wBare) add("sub", "Shape points", "layout", "shapepeak", adjSummary())
            add("cycle", "Edge", "active", "edge", edgeLabel())
            add("cycle", "Card behind", "widgets", "bare", wBare ? "Off" : "On", false, "On|Off")
        } else if (page === "labpos") {
            add("head", "SLIDE THE LABEL", "", "", "")
            add("action", "Reset label position", "obc", "labposreset", "Back to the default spot")
        } else if (page === "bodypos") {
            add("head", "SLIDE THE SHAPE", "", "", "")
            add("action", "Reset shape position", "obc", "bodyposreset", "Back to the default spot")
        } else if (page === "txtpos") {
            add("head", "SLIDE THE TEXT", "", "", "")
            add("action", "Reset text position", "obc", "txtposreset", "Back to the default spot")
        } else if (page === "lim") {
            add("head", "SLIDE THE LIMITS", "", "", "")
            if (invertRelevant())
                add("cycle", "Invert scale", "rpm", "invert", wLim.inv === true ? "On" : "Off", false, "On|Off")
            add("action", "Back to normal limits", "trash", "limreset", "What this car normally uses")
        } else if (page === "scale") {
            add("head", "WIDTH AND HEIGHT", "", "", "")
            add("cycle", "Link width and height", "unit", "sclock", wScLock ? "On" : "Off", false, "On|Off")
            add("action", "Reset size", "unit", "scalereset", "Back to the preset size")
        } else if (page === "fine") {
            add("head", "NUDGE OFF THE SNAP", "", "", "")
            add("action", "Reset position", "layout", "finereset", "Back to the snapped spot")
        } else if (page === "zgfx") {
            add("head", "THE MODEL'S SETTINGS ARE PER THEME NOW", "", "", "")
            add("head", "WIDGETS (THIS THEME), OR THE MODEL ITEM'S LOOK PAGE", "", "", "")
        } else if (page === "zones") {
            var last = ""
            for (i = 0; i < zones.length; ++i) {
                if (zones[i].g !== last) { add("head", zones[i].g.toUpperCase(), "", "", ""); last = zones[i].g }
                add("zone", zones[i].n, "layout", "" + i, "")
                if (i === wZone) fi = lm.count - 1
            }
        } else if (page === "shapepeak") {
            add("head", "TOUCH THE PREVIEW: MOVES THE NEAREST DOT", "", "", "")
            add("action", "Add more points", "plus", "adjmore", "A new point in the middle of every edge")
            add("action", "Standard shape", "trash", "adjreset", "Back to this shape's normal outline")
        } else if (page === "shapes") {
            for (i = 0; i < shapeList.length; ++i)
                add("shape", shapeList[i].n, "", "" + i, "", i === wShape)
            fi = wShape
        }
        updateCur()
        enterAnim.restart()
    }

    function updateCur() {
        if (fi >= 0 && fi < lm.count) {
            var o = lm.get(fi)
            var hh = o.hint
            if (!o.mark && (o.kind === "theme" || o.kind === "zone" || o.kind === "shape")) hh = (hh !== "" ? hh + ". " : "") + "Tap again to use"
            cur = { kind: o.kind, label: o.label, icon: o.icon, arg: o.arg, hint: hh, mark: o.mark, c1: o.c1, c2: o.c2 }
        } else {
            cur = null
        }
        if (page === "place" || page.indexOf("p_") === 0 || page === "shapes" || page === "zones" || sliderPage || page === "txt" || page.indexOf("cl_") === 0 || page === "items" || (page === "root" && styling))
            pvShapes = Layouts.currentShapes()
        else if (cur !== null && (cur.kind === "layout" || cur.kind === "target"))
            pvShapes = Layouts.layoutShapes(cur.arg)
    }
    onFiChanged: { delArm = false; updateCur() }

    Connections {
        target: Layouts
        function onChanged() {
            if (!sm.shown) return
            if (sm.page === "items") sm.fill()
            else sm.updateCur()
        }
        function onStylingChanged() { if (sm.page === "root") sm.fill() }
    }

    function push(p) { stack = stack.concat([p]); fill() }
    function pop() {
        if (page === "place") {
            if (wEditId !== "" && !(wLiveNew && !Layouts.styling)) {   // back keeps the item as it is (no DONE button needed)
                wClTry = null; wPalTry = null; liveTimer.stop(); liveApply(); wLiveNew = false; wEditId = ""
            } else dropLive()
        }
        var wasLim = page === "lim"
        if (stack.length > 1) { stack = stack.slice(0, stack.length - 1); fill() } else close()
        if (wasLim) pvTick++ }                    // the limits only reach the real screen when you go back
    function open() { stack = ["root"]; shown = true; fill() }
    function close() { if (page === "lim" && wEditId !== "") liveApply(true); dropLive(); dropEdit(); endPreview(); spEnd(); shown = false }

    // where the item goes (fractions of the screen)
    function placeRect() {
        var f = wSize < 0 ? 1.0 : sizes[wSize].f
        var bx, by, bw, bh
        if (wZone < 0) { bx = wRect.x; by = wRect.y; bw = wRect.w; bh = wRect.h }
        else { var z = zones[wZone]; bx = z.x; by = z.y; bw = z.w; bh = z.h }
        var w = Math.max(0.06, Math.min(1, bw * f * wScW)), h = Math.max(0.06, Math.min(1, bh * f * wScH))
        var x = Math.max(0, Math.min(1 - w, bx + bw / 2 - w / 2 + wDx))
        var y = Math.max(0, Math.min(1 - h, by + bh / 2 - h / 2 + wDy))
        return { x: x, y: y, w: w, h: h }
    }
    function placeProps() {
        return { style: styleList[wStyle].k, shape: shapeList[wShape].k, shapeadj: wAdj, bare: wBare, clip: wClip, fade: fadeList[wFade].v,
                 align: alignList[wAlign].k, tfit: wTfit, wrap: wWrap, palette: palShown(), cols: wCols, lim: wLim, cluster: clShown(), txt: wTxt }
    }
    // preview helpers (mini screen highlight)
    function hlNow() {
        if (pmode === "place") return placeRect()
        if (pmode === "items" && cur !== null && itemData[cur.arg] !== undefined) {
            var o = itemData[cur.arg]
            return { x: o.x, y: o.y, w: o.w, h: o.h }
        }
        return null
    }
    function hlTypeNow() {
        if (pmode === "place") return wType === "controls" ? ctlIcon[ctlVal("group")] : wType
        if (pmode === "items" && cur !== null && itemData[cur.arg] !== undefined) return itemIcon(itemData[cur.arg])
        return ""
    }
    function hlShapeNow() {
        if (pmode === "place") return shapeList[wShape].k
        if (pmode === "items" && cur !== null && itemData[cur.arg] !== undefined) return itemData[cur.arg].shape || ""
        return ""
    }
    function placeAspect() {
        var r = placeRect()
        return Math.max(0.3, Math.min(6, r.w * aspect / Math.max(0.01, r.h)))
    }

    readonly property var corners: ({ tl: "Top left", tr: "Top right", br: "Bottom right", bl: "Bottom left" })
    function optLabel(k) {
        switch (k) {
        case "smode": return ({ preset: "Colour preset", off: "Off" })[Config.sportThemeMode]
        case "stransition": return ({ off: "Off", breathe: "Breathe", swell: "Swell", sweep: "Sweep" })[Config.sportTransition]
        case "sspeed": return ({ quick: "Quick", smooth: "Smooth", slow: "Slow" })[Config.sportTransitionSpeed]
        case "stheme": return Theme.themeName(Config.sportThemeKey)
        case "slayout": return Config.sportLayoutEnabled ? presetName(Config.sportLayoutKey) : "Keep my layout"
        case "sshift": return Config.sportShiftLight ? "On" : "Off"
        case "dmode": return ({ off: "Off (theme colours)", comfort: "Comfort", eco: "Eco" })[Config.driveMode]
        case "dcomfort": return Theme.themeName(Config.comfortTheme)
        case "deco": return Theme.themeName(Config.ecoTheme)
        case "dview": return ({ full: "Full", focus: "Focus (gauges only)", reduced: "Reduced (speed and gear)" })[Config.driveView]
        case "dshrink": return Config.shrinkDials ? "On" : "Off"
        case "dsound": return Config.modeSound ? "On" : "Off"
        case "asrc": case "abass": case "atreble": case "abal": case "afade": case "aboost": case "awheel": case "astrip": return labelOf(k)
        case "guides": return Config.cameraGuides ? "On" : "Off"
        case "unit": return Config.speedUnit === "mph" ? "MPH" : "KM/H"
        case "reverse": return Config.reverseCameraEnabled ? "On" : "Off"
        case "corner": return corners[Config.menuCorner] || "Top left"
        case "side": return onRight ? "Right" : "Left"
        case "mlayout": return sheet ? "Bottom sheet" : "Side panel"
        case "iconpack": return packNames[Theme.iconPack] || "FDC2 OEM"
        case "reduce": return Config.reduceMotion ? "On" : "Off"
        case "datasrc": return !(onAndroid && Apps.carData === "obd") ? "CAN bus"
                               : (Apps.obdLink === "wifi" ? "OBD-II, ELM327 Wi-Fi" : (Apps.obdLink !== "usb" ? "OBD-II, ELM327 Bluetooth" : (Apps.obdUsb === "esp32" ? "OBD-II, USB, ESP32" : "OBD-II, USB")))
        case "obdlink": return onAndroid && Apps.obdLink === "usb" ? "USB" : (onAndroid && Apps.obdLink === "wifi" ? "ELM327 Wi-Fi" : "ELM327 Bluetooth")
        case "obdbt": return onAndroid && Apps.obdDevice !== "" ? (Apps.obdDeviceName || Apps.obdDevice) : "None chosen"
        case "obdwifi": return onAndroid && Apps.obdWifi !== "" ? Apps.obdWifi : "192.168.0.10:35000"
        case "avlevel": return onAndroid ? (Apps.volumeMuted ? "Muted" : Apps.volume + "%") : ""
        case "obdusb": return onAndroid && Apps.obdUsb === "esp32" ? "ESP32 (ELM327 over USB)" : "Standard OBD USB"
        case "appscale": return (onAndroid ? Apps.appScale : 70) + "%"
        case "appshape": return (onAndroid && Apps.boxShape === "portrait") ? "Portrait" : "Landscape"
        case "screen": return screenName()
        case "rotation": return Config.screenRotation + "°"
        case "dual": return Config.dualDisplay ? "On" : "Off"
        case "cluster": return clusterTestOn ? "Shown" : "Hidden"
        }
        return ""
    }
    function labelOf(k) {
        var ch = choices(k), v = optValue(k)
        for (var i = 0; i < ch.length; ++i) if (ch[i].v === v) return ch[i].n
        return "" + v
    }
    function soundRefresh() {
        setHint("avolup", "Volume " + Audio.volume + "%")
        setHint("avoldn", "Volume " + Audio.volume + "%")
        for (var i = 0; i < lm.count; ++i)
            if (lm.get(i).arg === "amute") {
                lm.setProperty(i, "label", Audio.muted ? "Unmute" : "Mute")
                lm.setProperty(i, "hint", Audio.muted ? "Sound is muted" : "Sound is on")
            }
        updateCur()
    }
    readonly property var packNames: ({ oem: "FDC2 OEM", cartoon: "Cartoon", realistic: "Realistic", neon: "Neon", blueprint: "Blueprint", retro: "Retro pixel", glass: "Glass" })
    function pairs(values, names) { return values.map(function(v, i) { return { v: v, n: names[i] } }) }
    function choices(k) {
        var onOff = pairs([true, false], ["On", "Off"])
        switch (k) {
        case "smode": return pairs(["preset", "off"], ["Colour preset", "Off"])
        case "stransition": return pairs(["off", "breathe", "swell", "sweep"], ["Off", "Breathe", "Swell", "Sweep"])
        case "sspeed": return pairs(["quick", "smooth", "slow"], ["Quick", "Smooth", "Slow"])
        case "stheme": case "dcomfort": case "deco": return Theme.sportThemeList().map(function(t) { return { v: t.key, n: t.name } })
        case "dmode": return pairs(["off", "comfort", "eco"], ["Off (theme colours)", "Comfort", "Eco"])
        case "dview": return pairs(["full", "focus", "reduced"], ["Full", "Focus (gauges only)", "Reduced (speed and gear)"])
        case "dshrink": case "dsound": return onOff
        case "slayout": return [{ v: "", n: "Keep my layout" }].concat(Layouts.presets.map(function(p) { return { v: p.key, n: p.name } }))
        case "asrc": return pairs(["carplay", "bluetooth", "usb", "aux"], ["CarPlay", "Bluetooth", "USB", "Aux"])
        case "abass": case "atreble": return pairs([-10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10], ["-10", "-8", "-6", "-4", "-2", "0", "+2", "+4", "+6", "+8", "+10"])
        case "abal": return pairs([-10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10], ["Left 10", "Left 8", "Left 6", "Left 4", "Left 2", "Centre", "Right 2", "Right 4", "Right 6", "Right 8", "Right 10"])
        case "afade": return pairs([-10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10], ["Rear 10", "Rear 8", "Rear 6", "Rear 4", "Rear 2", "Centre", "Front 2", "Front 4", "Front 6", "Front 8", "Front 10"])
        case "aboost": return pairs([0, 1, 2, 3, 4, 5], ["Off", "1 (gentle)", "2", "3", "4", "5 (strong)"])
        case "awheel": return pairs([true, false], ["On", "Off"])
        case "astrip": return pairs(["off", "left", "right", "bottom"], ["Off", "Left edge", "Right edge", "Bottom edge"])
        case "unit": return pairs(["mph", "kmh"], ["MPH", "KM/H"])
        case "corner": return pairs(["tl", "tr", "bl", "br"], ["Top left", "Top right", "Bottom left", "Bottom right"])
        case "side": return pairs(["left", "right"], ["Left", "Right"])
        case "mlayout": return pairs(["panel", "sheet"], ["Side panel", "Bottom sheet"])
        case "iconpack": return pairs(["oem", "cartoon", "realistic", "neon", "blueprint", "retro", "glass"], ["FDC2 OEM", "Cartoon", "Realistic", "Neon", "Blueprint", "Retro pixel", "Glass"])
        case "reduce": return onOff
        case "datasrc": return pairs(["can", "obd"], ["CAN bus", "OBD-II"])
        case "avlevel": return pairs([0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100], ["0%", "10%", "20%", "30%", "40%", "50%", "60%", "70%", "80%", "90%", "100%"])
        case "obdlink": return pairs(["bt", "wifi", "usb"], ["ELM327 Bluetooth", "ELM327 Wi-Fi", "USB (not supported yet)"])
        case "obdbt": { btList = onAndroid ? Apps.obdDevices() : []
                        return btList.map(function(d) { return { v: d.address, n: d.name } }) }
        case "obdwifi": return pairs(["192.168.0.10:35000", "192.168.4.1:35000", "192.168.1.10:35000"],
                                     ["192.168.0.10 (most adapters)", "192.168.4.1 (ESP32 and some others)", "192.168.1.10"])
        case "obdusb": return pairs(["std", "esp32"], ["Standard OBD USB", "ESP32 (ELM327 over USB)"])
        case "appshape": return pairs(["fill", "portrait"], ["Landscape", "Portrait"])
        case "appscale": return pairs(["50", "60", "70", "80", "90", "100"],
                                      ["50% (smallest)", "60%", "70% (default)", "80%", "90%", "100% (as on the phone)"])
        case "screen": return [{ v: "", n: "Fill the screen" }].concat(Profiles.list.map(function(p) { return { v: p.id, n: p.name } }))
        case "rotation": return pairs([0, 90, 180, 270], ["0°", "90°", "180°", "270°"])
        case "reverse": case "dual": case "sshift": case "guides": return onOff
        case "cluster": return pairs([true, false], ["Shown", "Hidden"])
        }
        return []
    }
    function optValue(k) {
        switch (k) {
        case "smode": return Config.sportThemeMode
        case "stheme": return Config.sportThemeKey
        case "stransition": return Config.sportTransition
        case "sspeed": return Config.sportTransitionSpeed
        case "slayout": return Config.sportLayoutEnabled ? Config.sportLayoutKey : ""
        case "sshift": return Config.sportShiftLight
        case "dmode": return Config.driveMode
        case "dcomfort": return Config.comfortTheme
        case "deco": return Config.ecoTheme
        case "dview": return Config.driveView
        case "dshrink": return Config.shrinkDials
        case "dsound": return Config.modeSound
        case "asrc": return Audio.source
        case "abass": return Audio.bass
        case "atreble": return Audio.treble
        case "abal": return Audio.balance
        case "afade": return Audio.fade
        case "aboost": return Audio.speedBoost
        case "awheel": return Audio.wheelButtons
        case "astrip": return Audio.strip
        case "guides": return Config.cameraGuides
        case "unit": return Config.speedUnit
        case "reverse": return Config.reverseCameraEnabled
        case "corner": return Config.menuCorner
        case "side": return Config.menuSide
        case "mlayout": return Config.menuLayout
        case "iconpack": return Theme.iconPack
        case "reduce": return Config.reduceMotion
        case "datasrc": return onAndroid ? Apps.carData : "can"
        case "obdlink": return onAndroid ? Apps.obdLink : "bt"
        case "obdbt": return onAndroid ? Apps.obdDevice : ""
        case "obdwifi": return onAndroid && Apps.obdWifi !== "" ? Apps.obdWifi : "192.168.0.10:35000"
        case "avlevel": return onAndroid ? Math.round(Apps.volume / 10) * 10 : 0
        case "obdusb": return onAndroid ? Apps.obdUsb : "std"
        case "appscale": return String(onAndroid ? Apps.appScale : 70)
        case "appshape": return onAndroid ? Apps.boxShape : "fill"
        case "screen": return onAndroid ? Apps.screenProfile : ""
        case "rotation": return Config.screenRotation
        case "dual": return Config.dualDisplay
        case "cluster": return clusterTestOn
        }
        return ""
    }
    function optSet(k, v) {
        switch (k) {
        case "smode": Config.setSportThemeMode(v); break
        case "stheme": Theme.selectSport(v); break
        case "stransition": Config.setSportTransition(v); break
        case "sspeed": Config.setSportTransitionSpeed(v); break
        case "slayout":
            if (v === "") Config.setSportLayoutEnabled(false)
            else { Config.setSportLayoutPreset(v); Config.setSportLayoutEnabled(true) }
            break
        case "sshift": Config.setSportShiftLight(v); break
        case "dmode": Config.setDrive("drive_mode", v); break
        case "dcomfort": Config.setDrive("comfort_theme", v); break
        case "deco": Config.setDrive("eco_theme", v); break
        case "dview": Config.setDrive("drive_view", v); break
        case "dshrink": Config.setDrive("shrink_dials", v); break
        case "dsound": Config.setDrive("mode_sound", v); break
        case "asrc": Audio.setSource(v); break
        case "abass": Audio.setBass(v); break
        case "atreble": Audio.setTreble(v); break
        case "abal": Audio.setBalance(v); break
        case "afade": Audio.setFade(v); break
        case "aboost": Audio.setSpeedBoost(v); break
        case "awheel": Audio.setWheelButtons(v); break
        case "astrip": Audio.setStrip(v); break
        case "guides": Config.setCameraGuides(v); break
        case "unit": Config.setSpeedUnit(v); break
        case "reverse": Config.setReverseCamera(v); break
        case "corner": Config.setMenuCorner(v); break
        case "side": Config.setMenuSide(v); break
        case "mlayout": Config.setMenuLayout(v); break
        case "iconpack": Theme.setLookValue("icon_pack", v); break     // S2: stored in the theme
        case "reduce": Config.setReduceMotion(v); break
        case "datasrc": Apps.setCarData(v); Qt.callLater(refillKeep)          // OBD shows its adapter rows
                        // S3v: OBD-II with no adapter yet: straight to the step-by-step wizard
                        if (v === "obd" && onAndroid && Apps.obdLink === "bt" && Apps.obdDevice === "") { close(); Apps.requestObdSetup() }
                        break
        case "obdlink": Apps.setObdLink(v); Qt.callLater(refillKeep); break     // USB shows its own row
        case "obdusb": Apps.setObdUsb(v); break
        case "obdbt": { var bn = ""; for (var bi = 0; bi < btList.length; ++bi) if (btList[bi].address === v) bn = btList[bi].name
                        Apps.setObdDevice(v, bn); break }
        case "obdwifi": Apps.setObdWifi(v); break
        case "appscale": Apps.appScale = parseInt(v); break
        case "appshape": Apps.setBoxShape(v); break
        case "avlevel": Apps.setVolumePercent(v); break
        case "screen": setScreen(v); break
        case "rotation": Config.setScreenRotation(v); break
        case "dual": Config.setDualDisplay(v); break
        case "cluster": clusterTest(v); break
        }
        setHint(k, optLabel(k))
        pvTick++
        updateCur()
    }

    // ---------------------------------------------------------------- Sport: preview, live choices
    property bool sportPreviewOn: false
    function presetName(key) {
        var p = Layouts.presets
        for (var i = 0; i < p.length; ++i) if (p[i].key === key) return p[i].name
        return key
    }
    function parseChoice(arg) { var p = arg.split(":"); return { key: p[0], n: parseInt(p[1]) } }
    function sportPage() { return page === "sport" || ["o_smode", "o_stheme", "o_stransition", "o_sspeed", "o_slayout", "o_sshift"].indexOf(page) >= 0 }
    function spPreviewRow() { if (!sportPreviewOn) sportPreviewSet(true) }      // the Sport look shows on screen by itself while a Sport page is open
    function sportPreviewSet(on) {
        sportPreviewOn = on
        Theme.setSportPreview(on)
        Layouts.setSportPreview(on)
        for (var i = 0; i < lm.count; ++i)
            if (lm.get(i).arg === "spprev") {
                lm.setProperty(i, "label", on ? "Preview Sport: ON" : "Preview Sport: OFF")
                lm.setProperty(i, "hint", on ? "Back or close ends the preview" : "Show the Sport look on screen now")
            }
        updateCur()
    }
    function spLeave() { if (!sportPage() && sportPreviewOn) sportPreviewSet(false) }    // called on every page change
    function spEnd() { if (sportPreviewOn) sportPreviewSet(false) }
    function markChoices(key, n) {
        for (var j = 0; j < lm.count; ++j) {
            var o = lm.get(j)
            if (o.kind !== "choice" || parseChoice(o.arg).key !== key) continue
            var hit = parseChoice(o.arg).n === n
            lm.setProperty(j, "mark", hit)
            lm.setProperty(j, "hint", hit ? "In use now" : "Tap to use it")
        }
    }
    function descFor() {                        // plain-words help under the preview for a highlighted choice
        if (cur === null || cur.kind !== "choice") return ""
        var pc = parseChoice(cur.arg)
        switch (pc.key) {
        case "smode": return ["Sport switches to one ready-made colour preset", "Sport never changes the colours"][pc.n]
        case "stransition": return ["The colours change at once", "Colours melt slowly from one set to the other", "Colours swell to a brighter red, then settle", "A band of light sweeps across as the colours change"][pc.n]
        case "sspeed": return ["About half a second", "About one second", "About one and a half seconds"][pc.n]
        case "slayout": return pc.n === 0 ? "Sport leaves your layout alone" : "Sport switches to this theme's layout and colours"
        case "sshift": return pc.n === 0 ? "RPM flashes near the limit in Sport" : "No shift flash"
        case "datasrc": return [canText, obdText][pc.n]
        case "obdlink": return ["ELM327 Bluetooth: a small plug-in adapter in the OBD socket that talks to the head unit over "
                                + "Bluetooth. Pair it first in Settings > Bluetooth.",
                                "USB: the adapter is wired to the head unit's USB port. Choose the kind of USB adapter on the "
                                + "next row."][pc.n]
        case "obdusb": return ["Standard OBD USB: a ready-made OBD-II to USB cable (ELM327 USB). Plug it into the OBD socket "
                               + "and the head unit's USB port.",
                               "ESP32: your own ESP32 board connected to the ELM327 adapter, and to the head unit over USB. "
                               + "The ESP32 passes the OBD data through."][pc.n]
        case "screen": return pc.n === 0 ? "The cluster stretches to fill the whole screen."
                                         : "The cluster keeps this screen's shape. Any space left over is black."
        }
        return ""
    }
    // Android app: plain words for the right-hand window
    readonly property bool onAndroid: typeof Apps !== "undefined" && Apps.available
    property var btList: []                     // OBD: the paired Bluetooth devices last listed
    property bool closeArm: false               // Choose the app > Close all: second tap needed
    Timer { id: closeArmTimer; interval: 5000; onTriggered: { sm.closeArm = false; if (sm.page === "apppick") sm.refillKeep() } }
    function posLabel() {
        var b = onAndroid ? Apps.boxView : ({ zoom: 1, x: 0, y: 0 })
        return (b.zoom === 1 && b.x === 0 && b.y === 0) ? "Fits the box" : ("Zoom " + Math.round(b.zoom * 100) + "%, moved")
    }
    readonly property string canText: "CAN bus: reads the car's own network through a CAN adapter. Every value the car shares, "
                                      + "updated quickly. Best for the Z4's gauges, lamps and controls."
    readonly property string obdText: "OBD-II: reads the diagnostic socket under the dashboard through a plug-in OBD adapter. "
                                      + "Engine values only (speed, RPM, temperatures), updated more slowly. Easy to fit, no wiring."
    // What each source can read (the box under the description; it scrolls with a finger)
    readonly property var canParams: [
        { h: "Read by FDC2 now" },
        { t: "Engine speed (RPM)" }, { t: "Road speed" }, { t: "Throttle position" },
        { t: "Coolant temperature" }, { t: "Oil temperature" }, { t: "Steering angle" },
        { t: "Brake pedal" }, { t: "Sport button" }, { t: "Engine warning light (MIL)" },
        { t: "Cruise control light" }, { t: "Overheat warning" }, { t: "DSC off / DSC working" },
        { t: "Boost (add-on boost sensor)" },
        { h: "On the CAN, not shown yet" },
        { t: "Wheel speeds (each wheel)" }
    ]
    readonly property var obdParams: [
        { h: "Standard OBD-II values" },
        { t: "Engine speed (RPM)" }, { t: "Road speed" }, { t: "Throttle position" },
        { t: "Coolant temperature" }, { t: "Intake air temperature" }, { t: "Engine load" },
        { t: "Air flow (MAF)" }, { t: "Ignition timing advance" }, { t: "Fuel trims, short and long term" },
        { t: "Oxygen sensors" }, { t: "Fuel system status" },
        { h: "Faults" },
        { t: "Engine fault codes, read and clear" }, { t: "Engine warning light (MIL)" }, { t: "Readiness monitors" },
        { h: "From the adapter" },
        { t: "Battery voltage" },
        { h: "Note" },
        { t: "Which values the car answers depends on its engine computer. Not on OBD: oil temperature, steering, brake, lights, doors." }
    ]
    function paramsNow() {
        if (cur === null || cur.kind !== "choice") return []
        var pc = parseChoice(cur.arg)
        return pc.key === "datasrc" ? (pc.n === 0 ? canParams : obdParams) : []
    }
    function infoText() {                       // shown under the big icon when a row is highlighted
        if (cur === null) return ""
        if (cur.kind === "choice") return descFor()
        if (cur.arg.indexOf("br|") === 0) return "Opens this folder: " + cur.arg.substring(3)
        if (cur.arg.indexOf("usbone|") === 0) return "Imports this theme and shows it: " + cur.arg.substring(7)
        switch (cur.arg) {
        case "o_datasrc": return "Where the car data comes from: the CAN bus (the car's own network) or the OBD-II socket "
                                 + "under the dashboard. Open it to see what each one gives you."
        case "o_screen": return "The shape of the screen the cluster is drawn for. On a screen of another shape the cluster keeps "
                                + "its shape and the rest is black. \"Fill the screen\" stretches it instead."
        case "o_obdlink": return "How the OBD-II adapter connects to the head unit: Bluetooth (ELM327) or USB."
        case "o_appshape": return "Landscape: the app's screen is the box's own shape. Portrait: a taller-than-wide screen in the "
                                  + "middle of the box. Kept for each app."
        case "appposlive": return "Closes the menu and puts Zoom, Left / right and Up / down beside the app window, so you see it "
                                  + "move as you slide. Kept for each app."
        case "apppos": return "Zoom makes the app's screen bigger than the box, so its edges go out of view (the box's shape "
                              + "cuts them off); then move it left, right, up and down. Kept for each app. Reset fits the box again."
        case "apppick": return "Your last 4 apps, Home for the list of all your apps, and Close all, which stops every app "
                               + "opened in the app window."
        case "o_appscale": return "How big the app inside the app window draws its buttons and text. Smaller fits more of "
                                  + "the app in the window. The app redraws straight away."
        case "o_obdusb": return "Which USB adapter: a standard OBD USB cable, or your ESP32 connected to the ELM327."
        case "usbimport": return "Finds FDC2 theme files (.e85theme) on this device's own storage and on any USB stick or SD "
                                 + "card: in E85/themes (where the FDC2 Studio exports them), Download or Documents."
        case "storageallow": return "Android asks you to let FDC2 read files. On newer Android this is a switch called "
                                    + "\"All files access\" (or \"Allow access to manage all files\"): turn it on, then come back."
        case "appwin": case "inlinecheck":
            if (Apps.inlineState === "ready")
                return "Apps open inside the theme's app window, at exactly its size, with the cluster around them. "
                       + "FDC2's helper is running until the device restarts."
                       + (Apps.inlineError !== "" ? "\n\nLast problem: " + Apps.inlineError : "")
            if (Apps.inlineState === "old-android")
                return "Apps inside the app window need Android 10 or newer."
            return "To open apps inside the app window, FDC2 starts a small helper of its own (no other app, no root). "
                   + "Set up step by step walks you through it, once (about two minutes, Wi-Fi needed). "
                   + "After that FDC2 starts the helper by itself when it opens and whenever Wi-Fi connects."
                   + (Apps.helperStatus !== "" ? "\n\nNow: " + Apps.helperStatus : "")
                   + (Apps.inlineError !== "" ? "\n\nLast problem: " + Apps.inlineError : "")
        case "hstart": return "Starts FDC2's helper through Wireless debugging (or adb on 127.0.0.1:5555 on emulators). "
                              + "If FDC2 was paired before it switches Wireless debugging on and off by itself."
                              + (Apps.helperStatus !== "" ? "\n\nNow: " + Apps.helperStatus : "")
        case "hsetup": return "Opens the setup wizard: Developer options, Wi-Fi, then pairing with Wireless debugging. "
                              + "Each step moves on by itself once it's done."
        case "hpair": return "Pairing, once:\n1. FDC2 opens Developer options. Turn on Wireless debugging.\n"
                             + "2. Tap Pair device with pairing code.\n3. Pull down the notifications: in FDC2's, tap "
                             + "Enter code and type the 6 digits.\nFDC2 then starts the helper. Wi-Fi must be connected."
        case "hpc": return "With the device connected to a computer with adb (USB debugging on), run:\n\nadb shell sh "
                           + Apps.helperScript + "\n\nThe helper runs until the device restarts."
        case "pickapp": return "Shows the list of apps in the app window. Tap one to put it there."
        case "avolume": case "avup": case "avdn": case "avmute": case "o_avlevel":
            return "Android's media volume: what Maps, Spotify and the other apps play at.\n\nNow: "
                   + (Apps.volumeMuted ? "muted" : Apps.volume + "%")
        case "sndset": return "Opens Android's sound settings in the app window: ringtone, alarm and notification volumes."
        case "demo": return "Plays a 3-minute drive on this theme: a minute on a B road, a minute on the motorway and a minute on a twisty road. Only what your car data source gives moves (on OBD-II most lamps stay grey). It goes back to the car by itself at the end, or tap again to stop."
        case "obdcodes": return "Asks the engine computer for its stored fault codes and shows them with their meaning."
        case "obdwizard": return "Opens the OBD setup, one step at a time: plug the adapter in, turn on Bluetooth, choose "
                                 + "your adapter from a search (classic and Bluetooth LE ones, like the Carista EVO), then "
                                 + "FDC2 checks it can reach the adapter and that the car answers."
        case "exithu": return "Opens the head unit's own home screen. Press Home to come back to FDC2."
        case "bt": return "Opens Android's Bluetooth settings in the app window. Pair your OBD adapter there, or connect a "
                          + "phone. Tap the app window afterwards to bring your app back."
        }
        return ""
    }
    function appWinHint() {                     // how apps show in the app window on this device
        switch (Apps.inlineState) {
        case "ready": return "Apps open inside the window"
        case "starting": return "Starting the helper ..."
        case "need-pair": return "Pair FDC2 with Wireless debugging"
        case "old-android": return "Needs Android 10 or newer"
        }
        return Apps.inlineState === "off" ? "Waiting for Wi-Fi" : "Not set up yet"
    }
    function volHint() { return Apps.volumeMuted ? "Muted" : "Media volume " + Apps.volume + "%" }
    function volRefresh() {                     // after a volume button: new hints, Mute/Unmute label, right-hand text
        setHint("avup", volHint()); setHint("avdn", volHint())
        for (var i = 0; i < lm.count; ++i)
            if (lm.get(i).arg === "avmute") {
                lm.setProperty(i, "label", Apps.volumeMuted ? "Unmute" : "Mute")
                lm.setProperty(i, "icon", Apps.volumeMuted ? "mute" : "speaker")
                lm.setProperty(i, "hint", Apps.volumeMuted ? "Sound is muted" : "Sound is on")
            }
        setHint("o_avlevel", "Now: " + optLabel("avlevel"))
        updateCur()
    }
    function storageOk() { return !onAndroid || Apps.hasStorageAccess() }
    function refillKeep() {                     // rebuild the list after a choice that adds or removes rows
        var a = cur ? cur.arg : ""
        fill()
        for (var i = 0; i < lm.count; ++i) if (lm.get(i).arg === a) fi = i
        updateCur()
    }
    function screenName() {
        if (!onAndroid || Apps.screenProfile === "") return "Fill the screen"
        var p = Profiles.get(Apps.screenProfile)
        return p.name ? p.name : Apps.screenProfile
    }
    function setScreen(id) {
        if (id === "") { Apps.setScreenShape("", 0, 0); return }
        var p = Profiles.get(id)
        Apps.setScreenShape(id, p.width_px || 0, p.height_px || 0)
    }

    // S2: Z4 wireframe settings of the item being edited (theme defaults when the item does not set them)
    function zcOn(k) { return Z.on(wCl, {}, k) }
    function zcList(k) {                                  // the items in a slot's folder (widgets/models/model, ground, edging, prop)
        var n = (Z.slot(k) || {}).list
        if (n === "CarModels") return typeof CarModels !== "undefined" ? CarModels : []
        if (n === "SceneGrounds") return typeof SceneGrounds !== "undefined" ? SceneGrounds : []
        if (n === "SceneEdgings") return typeof SceneEdgings !== "undefined" ? SceneEdgings : []
        if (n === "SceneFx") return typeof SceneFx !== "undefined" ? SceneFx : []
        return typeof SceneProps !== "undefined" ? SceneProps : []
    }
    // S2: car Widgets menu - the current theme's animated widgets, changed for this theme in the car's own settings
    function carWidgets() {
        var it = Layouts.currentShapes(), out = []
        for (var i = 0; i < it.length; ++i) if (it[i].type === "zcar") out.push(it[i])
        return out
    }
    function wgOn(item, k) {
        var all = Config.widgetOverrides, th = all ? all[Layouts.activeKey] : undefined, ov = (th && th[item.id]) ? th[item.id] : ({})
        return Z.on(item.cluster || ({}), ov, k)
    }
    function cycle(what) {
        delArm = false
        if (what.indexOf("wg|") === 0) {                 // car Widgets menu: wg|<item id>|<setting>
            var wp = what.split("|"), wit = findItem(wp[1])
            if (wit === null) return
            var wnow = !wgOn(wit, wp[2])
            Config.setWidgetOverride(Layouts.activeKey, wp[1], wp[2], wnow)
            setHint(what, wnow ? "On" : "Off")
            return
        }
        if (what.indexOf("zslot|") === 0 || what.indexOf("zlook|") === 0) {   // S3h: a slot's item (Off, then each one) or its look
            var zk2 = what.slice(6), zsl = Z.slot(zk2), zm2 = {}
            for (var zq2 in wCl) zm2[zq2] = wCl[zq2]
            if (Z.oldWire(wCl, {}))                              // an older theme: keep its wireframe look as things change
                Z.slots.forEach(function (q) { zm2["zc_" + q.k + "_look"] = Z.get(wCl, {}, q.k + "_look") })
            var shown
            if (what.indexOf("zlook|") === 0) {
                var lk = ["solid", "outline", "mesh"], cur = lk.indexOf(Z.get(wCl, {}, zk2 + "_look"))
                zm2["zc_" + zk2 + "_look"] = lk[(cur + 1) % 3]
                shown = Z.lookName(lk[(cur + 1) % 3])
            } else {
                var zl2 = zcList(zk2), offOk2 = true
                var order = (offOk2 ? [""] : []).concat(zl2.map(m => m.id))
                var at = offOk2 && !Z.on(wCl, {}, zk2 + "_on") ? 0 : order.indexOf(Z.get(wCl, {}, zk2))   // not found: -1, so the next is the first
                var nxt = order.length ? order[(at + 1) % order.length] : ""
                if (offOk2) zm2["zc_" + zk2 + "_on"] = nxt !== ""
                if (nxt !== "") zm2["zc_" + zk2] = nxt
                shown = nxt === "" ? "Off" : (Z.name(zl2, nxt) || nxt)
            }
            wCl = zm2; wClTry = null; pvTick++
            setHint(what, shown)
            return
        }
        if (what.indexOf("vz|") === 0) {                         // S3v: the visualiser's settings (stored in the theme)
            var vk = what.slice(3), vm = {}, shownV = ""
            for (var vq in wCl) vm[vq] = wCl[vq]
            function nextOf(list, now) { var i = list.indexOf(now); return list[(i + 1) % list.length] }
            if (vk === "src" || vk === "style" || vk === "var") {
                var opts = vk === "src" ? VD.sources : (vk === "style" ? VD.styles : VD.variants[VD.styleOf(wCl)])
                var keys = opts.map(o => o.key), nk = nextOf(keys, VD.get(wCl, vk))
                vm["vz_" + vk] = nk
                if (vk === "style") delete vm.vz_var              // the new style's own standard kind
                shownV = VD.labelOf(opts, nk)
            } else if (vk === "3d" || vk === "idle") {
                vm["vz_" + vk] = !VD.get(wCl, vk); shownV = vk === "3d" ? (vm.vz_3d ? "3D" : "2D") : (vm.vz_idle ? "On" : "Off")
            } else {
                var steps = { int: [0.5, 0.75, 1, 1.5, 2, 3], smooth: [0, 0.3, 0.6, 0.85], spin: [0, 8, 20, 45], glow: [0, 0.5, 1] }[vk]
                var cur = VD.get(wCl, vk), at = 0
                for (var si = 0; si < steps.length; ++si) if (Math.abs(steps[si] - cur) < Math.abs(steps[at] - cur)) at = si
                var nv = steps[(at + 1) % steps.length]
                vm["vz_" + vk] = nv
                shownV = vk === "spin" ? (nv === 0 ? "Off" : nv + " °/s") : Math.round(nv * 100) + " %"
            }
            wCl = vm; wClTry = null; pvTick++
            setHint(what, shownV)
            if (vk === "style") refillKeep()
            return
        }
        if (what.indexOf("zc_") === 0 && page === "p_look") {     // the item's own Z4 settings (stored in the theme)
            var zk = what.slice(3), zm = {}
            for (var zq in wCl) zm[zq] = wCl[zq]
            zm["zc_" + zk] = !zcOn(zk)
            wCl = zm; wClTry = null; pvTick++
            setHint(what, zcOn(zk) ? "On" : "Off")
            return
        }
        if (what === "size") {
            wSize = wSize >= 2 ? (wEditId !== "" ? -1 : 0) : wSize + 1
            setHint("size", sizeLabel())
        } else if (what === "bgfit") {
            var bm = {}, bf = wCl.bgfit || "inside"; for (var bk in wCl) bm[bk] = wCl[bk]
            bm.bgfit = bf === "inside" ? "outside" : (bf === "outside" ? "fill" : "inside"); wCl = bm; wClTry = null; pvTick++
            setHint("bgfit", bgFitText())
        } else if (what === "invert") {
            limSet("inv", !(wLim.inv === true))
            if (page !== "lim") pvTick++                 // on the Limits page it shows in the preview and applies when you go back
            setHint("invert", wLim.inv === true ? "On" : "Off")
        } else if (what === "sclock") {
            wScLock = !wScLock
            if (wScLock) wScH = wScW
            setHint("sclock", wScLock ? "On" : "Off")
        } else if (what === "gstyle") {
            wStyle = (wStyle + 1) % styleList.length
            setHint("gstyle", styleList[wStyle].n)
        } else if (what === "bare") {
            wBare = !wBare
            setHint("bare", wBare ? "Off" : "On")
        } else if (what === "edge") {
            var ei = (edgeIdx() + 1) % edgeList.length
            wClip = edgeList[ei].clip; wFade = fadeIndex(edgeList[ei].fade)
            setHint("edge", edgeLabel())
        } else if (what === "clip") {
            wClip = !wClip
            setHint("clip", wClip ? "On" : "Off")
        } else if (what === "fade") {
            wFade = (wFade + 1) % fadeList.length
            setHint("fade", fadeList[wFade].n)
        } else if (what === "wpal") {
            var pl = palList(), pi = 0
            for (var q = 0; q < pl.length; ++q) if (pl[q].k === wPal) pi = q
            wPal = pl[(pi + 1) % pl.length].k
            setHint("wpal", palName(wPal))
        } else if (what === "talign") {
            wAlign = (wAlign + 1) % alignList.length
            setHint("talign", alignList[wAlign].n)
        } else if (what === "tfit") {
            wTfit = !wTfit
            setHint("tfit", wTfit ? "On" : "Off")
        } else if (what === "wrap") {
            wWrap = !wWrap
            setHint("wrap", wWrap ? "On" : "Off")
        } else if (what === "tval") {
            txtSet("val", !txtOn("val")); setHint("tval", txtOn("val") ? "On" : "Off")
        } else if (what === "tlab") {
            var lm0 = labelMode(), nx = lm0 === "Text" ? (labelIconOk() ? "icon" : false) : (lm0 === "Icon" ? false : true)
            txtSet("lab", nx); setHint("tlab", labelMode())
        } else if (what === "lsize") {
            txtSet("lsize", txtSizes[(lblSizeIdx() + 1) % txtSizes.length]); setHint("lsize", lblSizeLabel())
        } else if (what === "tsize") {
            txtSet("size", txtSizes[(txtSizeIdx() + 1) % txtSizes.length]); setHint("tsize", txtSizeLabel())
        } else if (what === "tdy") {
            txtSet("dy", txtOffs[(txtOffIdx("dy") + 1) % txtOffs.length]); setHint("tdy", txtOffLabel("dy", "Up", "Down"))
        } else if (what === "tdx") {
            txtSet("dx", txtOffs[(txtOffIdx("dx") + 1) % txtOffs.length]); setHint("tdx", txtOffLabel("dx", "Left", "Right"))
        }
        pvTick++
    }

    function enterPlace(type) {
        var ctl = ""
        var lmp = ""
        if (type.indexOf("ctl_") === 0) { ctl = type.slice(4); type = "controls" }
        else if (type.indexOf("lmp_") === 0) { lmp = type.slice(4); type = "lamps" }
        wType = type
        wEditId = ""
        wSize = 1
        wScW = 1; wScH = 1; wScLock = true; wDx = 0; wDy = 0
        wBare = ["carplay", "obc", "roof", "volume", "controls"].indexOf(type) < 0
        wShape = wBare ? 0 : 2
        wAdj = ({})
        wStyle = (type === "rpm" || type === "speed") ? 0 : 1
        wAlign = 0; wTfit = true; wWrap = false; wPal = ""; wCols = ({}); wLim = ({}); wColsKeep = ({}); colRole = ""; wCl = ctl !== "" ? ({ group: ctl, variant: "full", look: "oem" }) : (lmp !== "" ? (lmp === "one" ? ({ group: "one", lamp: "left", look: "oem", show: "always" }) : ({ group: lmp, look: "oem", show: "always" })) : ({})); wTxt = ({}); wDemo = ""
        wClip = type === "carplay"
        wFade = type === "carplay" ? 1 : 0
        if (type === "zcar" || type === "carplay") wZone = zi("Centre", "Centre stage")
        else if (type === "lamps" || type === "volume") wZone = zi("Outer bottom", "Middle")
        else if (type === "controls") wZone = zi("Right side", "Bottom")
        else if (type === "clock" || type === "obc") wZone = zi("Left side", "Bottom")
        else wZone = zi("Left side", "Top")
        wLiveNew = false
        if (singleTypes.indexOf(type) < 0) {
            var r0 = placeRect(), p0 = placeProps()
            wHistMark = Layouts.histMark()
            var nid = Layouts.placeWidget(type, r0.x, r0.y, r0.w, r0.h, p0.shape, p0.bare, p0.style, p0.clip, p0.fade)
            if (nid !== "") { wEditId = nid; wLiveNew = true; if (ctl !== "" || lmp !== "") Layouts.updateWidget(nid, { cluster: wCl }) }
        }
        push("place")
    }

    function enterEdit(id) {
        var o = itemData[id]
        if (o === undefined) return
        wType = o.type
        wEditId = id
        wRect = { x: o.x, y: o.y, w: o.w, h: o.h }
        wZone = -1
        wSize = -1
        wScW = 1; wScH = 1; wScLock = true; wDx = 0; wDy = 0
        wShape = shapeIndex(o.shape)
        wAdj = o.shapeadj || ({})
        wStyle = Math.max(0, styleList.map(function(e) { return e.k }).indexOf(o.style))
        wBare = o.bare === true
        wClip = o.clip === true
        wAlign = Math.max(0, alignList.map(function(e) { return e.k }).indexOf(o.align || ""))
        wTfit = o.tfit !== false
        wWrap = o.wrap === true
        wPal = o.palette || ""; wCols = o.cols || ({}); wLim = o.lim || ({}); wColsKeep = ({}); colRole = ""
        wCl = o.cluster || ({}); wTxt = o.txt || ({}); wDemo = ""
        wFade = fadeIndex(o.fade)
        push("place")
    }

    function doPlace() {
        var r = placeRect(), t = wType, p = placeProps(), id = wEditId
        var wasNew = wLiveNew
        var nosnap = (wDx !== 0 || wDy !== 0)
        if (id !== "") { wClTry = null; wPalTry = null; liveTimer.stop(); liveApply(); wLiveNew = false; wEditId = ""; toast = "Done"; toastTimer.restart(); stack = wasNew ? (Layouts.styling ? ["root", "w_root"] : ["root"]) : ["root", "items"]; fill(); if (!Layouts.styling && wasNew) closeLater.restart(); return }
        Layouts.setSnap(!nosnap)
        if (id !== "") {
            Qt.callLater(function() {
                Layouts.updateWidget(id, { style: p.style, shape: p.shape, shapeadj: p.shapeadj, bare: p.bare, clip: p.clip, fade: p.fade, palette: p.palette, cols: p.cols, lim: p.lim, cluster: p.cluster, txt: p.txt,
                                           align: p.align, tfit: p.tfit, wrap: p.wrap, x: r.x, y: r.y, w: r.w, h: r.h })
                Layouts.setSnap(true)
            })
            toast = "Changes applied"
            toastTimer.restart()
            stack = ["root", "items"]
            fill()
            return
        }
        Qt.callLater(function() {
            var nid = Layouts.placeWidget(t, r.x, r.y, r.w, r.h, p.shape, p.bare, p.style, p.clip, p.fade)
            if (nid !== "" && isInfoType(t))
                Layouts.updateWidget(nid, { align: p.align, tfit: p.tfit, wrap: p.wrap })
            Layouts.setSnap(true)
        })
        toast = wNames[t] + " placed: " + zoneLabel()
        toastTimer.restart()
        if (Layouts.styling) {                  // style editor: stay in the menu, back to the item list
            stack = ["root", "w_root"]
            fill()
        } else {
            stack = ["root"]
            fill()
            closeLater.restart()
        }
    }

    function doDanger(i) {                      // no confirm: it is removed at once and the toast offers UNDO for six seconds
        var id = wEditId
        liveTimer.stop()
        wLiveNew = false
        wEditId = ""
        removeWithUndo(id)
        stack = ["root", "items"]
        fill()
    }

    property string renameKey: ""
    function editTheme(key) {                   // open the theme editor on the highlighted theme
        if (!editorOn) return
        Layouts.endPreview(); styleBack = ""
        if (key !== Layouts.activeKey) Layouts.select(key)
        doAction("editstyle")
    }
    function doDeleteTheme(key) {
        if (Layouts.presets.length <= 1) { toastShow("This is your only theme, it cannot be removed"); return }
        Layouts.endPreview(); styleBack = ""
        Layouts.deleteLayout(key)
        fill()
        toastShow("Theme removed")
    }
    function doAction(a) {
        // head unit: the theme editor actions do nothing (they live in the FDC2 Studio)
        if (!editorOn && ["create", "editstyle", "colours", "newpreset", "discard", "savecurrent", "namesave"].indexOf(a) >= 0) return
        if (a === "hstart") { Apps.startHelper(); refillKeep(); return }
        if (a === "obdcodes") { Obd.readCodes(); toastShow(Vehicle.dtcs.length ? Vehicle.dtcs.map(function(d) { return d.code + " " + d.text }).join("\n") : "No fault codes stored"); return }
        if (a === "demo") { if (Demo.demo) Demo.stopDemo(); else { Demo.startDemo(); close() } return }
        if (a === "hsetup") { close(); Apps.requestSetup(); return }
        if (a === "obdwizard") { close(); Apps.requestObdSetup(); return }
        if (a === "hpair") { var pe = Apps.pairHelper(); if (pe !== "") toastShow(pe); else close(); return }
        if (a === "hpc") return
        if (a === "inlinecheck") { Apps.updateInline(); fill(); return }
        if (a === "pickapp") { close(); Apps.requestPick(); return }
        if (a.indexOf("recent:") === 0) { var ra = Apps.recentApps[parseInt(a.substring(7))]; if (ra) { close(); Apps.openInBox(ra) } return }
        if (a === "closeall") {
            if (!closeArm) { closeArm = true; closeArmTimer.restart(); refillKeep(); return }
            closeArm = false; Apps.closeAll(); close(); return
        }
        if (a === "appposreset") { Apps.resetBoxView(); return }
        if (a === "appposlive") { close(); Apps.requestAdjust(); return }       // the sliders beside the app window
        if (a === "avup") { Apps.nudgeVolume(1); volRefresh(); return }
        if (a === "avdn") { Apps.nudgeVolume(-1); volRefresh(); return }
        if (a === "avmute") { Apps.toggleVolumeMute(); volRefresh(); return }
        if (a === "sndset") { var ve = Apps.openSoundSettings(); if (ve !== "") toastShow("Could not open it: " + ve); else close(); return }
        if (a === "bt") { var be = Apps.openBluetooth(); if (be !== "") toastShow("Could not open it: " + be); else close(); return }
        if (a === "exithu") { var e = Apps.exitToHeadUnit(); if (e !== "") toastShow("Could not open it: " + e); else close(); return }
        if (a === "wgreset") { Config.clearWidgetOverrides(Layouts.activeKey); fill(); toastShow("Back to the theme's own settings"); return }
        if (a === "restorethemes") { Layouts.restoreHidden(); fill(); toastShow("Built-in themes are back"); return }
        if (a === "usbimport") { var rep = Packages.importUsb(); fill(); toastShow(rep); return }
        if (a === "storageallow") { var se = Apps.requestStorageAccess(); if (se !== "") toastShow("Could not ask: " + se); return }
        if (a === "usbrescan") { fill(); toastShow(Packages.usbCount + " theme" + (Packages.usbCount === 1 ? "" : "s") + " found"); return }
        if (a.indexOf("usbone|") === 0) {       // S3: import the picked theme and show it at once
            var r = Packages.importTheme(a.substring(7))
            if (!r.ok) { toastShow("Not imported: " + r.error); return }
            Layouts.endPreview(); styleBack = ""
            Layouts.select(r.key)
            fill()
            toastShow(r.name + " imported, showing now")
            return
        }
        if (a === "lfwd" || a === "lback") {
            Layouts.moveLayer(wEditId, a === "lfwd" ? 1 : -1)
            var ll = layerLabel(wEditId); setHint("lfwd", ll); setHint("lback", ll); updateCur()
            return
        }
        if (a === "copylook") { copyLook(); setHint("pastelook", "Put the copied look on this item"); return }
        if (a === "pastelook") { pasteLook(); return }
        if (a === "applyall") { applyAll(); return }
        if (a === "resetitem") { resetItem(); fill(); return }
        if (a === "limreset") { wLim = ({}); return }
        if (a === "scalereset") { wScW = 1; wScH = 1; pvTick++; return }
        if (a === "finereset") { wDx = 0; wDy = 0; pvTick++; return }
        if (a === "adjmore") { pkMore(); return }
        if (a === "adjreset") { wAdj = ({}); pvTick++; return }
        if (a === "labposreset") { txtSet("ldx", 0); txtSet("ldy", 0); pvTick++; return }
        if (a === "bodyposreset") { txtSet("bx", 0); txtSet("by", 0); pvTick++; return }
        if (a === "txtposreset") { txtSet("dx", 0); txtSet("dy", 0); pvTick++; return }
        if (a === "txtreset") { wTxt = ({}); pvTick++; fill(); return }
        if (a === "clclear") { wCl = ({}); pvTick++; toast = "Design reset"; toastTimer.restart(); setHint("cl_root", ""); return }
        if (a === "spprev") { sportPreviewSet(!sportPreviewOn); return }
        if (a === "pjcp" || a === "pjaa") { Projection.simulate(a === "pjcp" ? "carplay" : "androidauto"); toast = "Test phone connecting"; toastTimer.restart(); return }
        if (a === "pjoff") { Projection.disconnectNow(); toast = "Phone disconnected"; toastTimer.restart(); return }
        if (a === "avolup") { Audio.nudgeVolume(1); soundRefresh(); return }
        if (a === "avoldn") { Audio.nudgeVolume(-1); soundRefresh(); return }
        if (a === "amute") { Audio.toggleMute(); soundRefresh(); return }
        if (a === "atonereset") { Audio.resetTone(); setHint("atonereset", "Done"); return }
        if (a === "create") {
            Qt.callLater(function() { Layouts.beginStyle(true) })
            toast = "Theme editor: add your first item"
            toastTimer.restart()
            stack = ["root", "w_root"]
            fill()
            return
        }
        if (a === "editstyle") {
            Qt.callLater(function() { Layouts.beginStyle(false) })
            toast = "Theme editor open"
            toastTimer.restart()
            stack = ["root", "items"]
            fill()
            return
        }
        if (a === "savecurrent") {
            if (Layouts.isBuiltin) { toastShow("Built-in themes are never changed. Use Save new"); return }
            Layouts.finishStyle(Layouts.activeName)
            saved("Theme saved")
            return
        }
        if (a === "namesave") {
            osk.text = (Layouts.isBuiltin || Layouts.activeName.indexOf("New style") === 0) ? "" : Layouts.activeName
            nameFor = "style"
            naming = true
            return
        }
        if (a === "discard") {
            if (!delArm) {
                delArm = true
                setHint("discard", "TAP AGAIN to throw this theme away")
                return
            }
            delArm = false
            Qt.callLater(function() { Layouts.cancelStyle() })
            toast = "Theme discarded"
            toastTimer.restart()
            stack = ["root"]
            fill()
            closeLater.restart()
            return
        }
        if (a === "apply") {
            if (Config.displayDirty) Qt.callLater(function() { Config.applyDisplayAndRestart() })
            else { toast = "Nothing to apply"; toastTimer.restart() }
            return
        }
        if (a === "colours" || a === "newpreset") {
            for (var i = 0; i < lm.count; ++i)
                if (lm.get(i).arg === a) fi = i
            if (a === "newpreset") Theme.startEditNew()
            else Theme.startEdit()
            return
        }
        close()
    }

    function saved(msg) {
        toast = msg
        toastTimer.restart()
        stack = ["root"]
        fill()
        closeLater.restart()
    }
    function nameDone() {
        var n = osk.text
        naming = false
        if (nameFor === "rename") {
            Layouts.renameLayout(renameKey, n)
            toastShow("Theme renamed")
            fill()
            return
        }
        if (nameFor === "preset") {
            Theme.saveEditAsNew(n)
            toast = "Colour preset saved"
            toastTimer.restart()
            return
        }
        Layouts.saveStyleAsNew(n)
        saved("Theme saved")
    }

    function markRows(key) {
        for (var i = 0; i < lm.count; ++i) {
            var o = lm.get(i)
            if (o.kind === "layout" || o.kind === "theme")
                lm.setProperty(i, "mark", o.arg === key)
        }
        updateCur()
    }

    function primary() {
        if (isPlacePage()) { doPlace(); return }
        if (page === "shapes" || page === "zones" || sliderPage || page === "tone" || page === "apppos") { pop(); return }
        if (cur === null) return
        var k = cur.arg
        if (cur.kind === "layout") {
            styleBack = ""                      // keep what is on screen
            Layouts.select(k)
            markRows(k)
        } else if (cur.kind === "theme") {
            Layouts.endPreview()
            Theme.select(k)
            markRows(k)
        } else if (cur.kind === "choice") {
            var pc = parseChoice(k)
            optSet(pc.key, choices(pc.key)[pc.n].v)
            markChoices(pc.key, pc.n)
            updateCur()
        } else if (cur.kind === "target") {
            Layouts.overwriteStyle(k)
            saved("Theme saved")
        } else if (cur.kind === "cpart") {
            var cp = k.split("|")
            setPart(cp[0], cp[1])
            if (cp[0] === "dialv" || cp[0] === "art") fill()          // the artwork list follows the shape
            else clusterMark(cp[0], cp[1])
            updateCur()
        } else if (cur.kind === "cfam") {
            var dz = Theme.clusterDesign(k)
            wCl = dz.parts
            if (dz.colours) wPal = dz.colours
            wClTry = null; wPalTry = null; wDemo = ""
            pvTick++
            toast = "Design applied to this gauge"; toastTimer.restart()
        } else if (cur.kind === "wtype") enterPlace(k)
        else if (cur.kind === "item") enterEdit(k)
        // S2: the Z4 road settings are part of each Z4 item (its Look page) and the car's Widgets menu, so the info page only previews
        else if (cur.kind === "page") push(k)
        else if (cur.kind === "action") doAction(k)
    }

    function tapRow(i) {
        var o = lm.get(i)
        if (o.kind === "head") return
        if (o.arg !== "colours" && o.arg !== "newpreset") dropEdit()
        if (o.kind === "page" || o.kind === "sub") { push(o.arg); return }
        if (o.kind === "action") { doAction(o.arg); return }
        if (o.kind === "cycle") { cycle(o.arg); return }
        if (o.kind === "danger") { doDanger(i); return }
        if (o.kind === "choice" && page === "o_iconpack" && fi !== i) { fi = i; updateCur(); return }      // first tap previews the style, tap again uses it
        if (o.kind === "choice") { fi = i; primary(); return }   // one tap applies, the screen changes live
        if (o.kind === "ctl") {                   // one tap sets it, the button set on screen changes at once
            var cp2 = o.arg.split("|"), cm = {}
            for (var ck in wCl) cm[ck] = wCl[ck]
            cm[cp2[0]] = cp2[1]
            if (wType === "controls" && !cm.group) cm.group = "roof"
            wCl = cm
            for (var cj = 0; cj < lm.count; ++cj) {
                var chit = lm.get(cj).arg === o.arg
                lm.setProperty(cj, "mark", chit)
            }
            fi = i; pvTick++
            return
        }
        if (o.kind === "gtype") {
            setType(parseInt(o.arg))
            for (var gj = 0; gj < lm.count; ++gj) lm.setProperty(gj, "mark", gj === typeIdxNow())
            fi = i; pvTick++
            return
        }
        if (o.kind === "pal") {
            wPal = o.arg; wPalTry = null; wCols = ({}); colRole = ""
            for (var pj = 0; pj < lm.count; ++pj) {
                var pm = lm.get(pj).arg === wPal
                lm.setProperty(pj, "mark", pm); lm.setProperty(pj, "hint", pm ? "In use now" : "Tap to use it")
            }
            fi = i; pvTick++
            return
        }
        if (o.kind === "cpart") {                 // first tap previews, a second tap on the same row uses it
            if (fi === i && wClTry !== null) { primary(); return }
            fi = i; var tp = o.arg.split("|"); tryPart(tp[0], tp[1]); return
        }
        if (o.kind === "cfam") {
            if (fi === i && wClTry !== null) { primary(); return }
            fi = i
            var tz = Theme.clusterDesign(o.arg)
            wClTry = tz.parts; wPalTry = tz.colours || null
            playDemo("run"); pvTick++
            return
        }
        if (fi === i) { primary(); return }             // second tap = apply
        if (o.kind === "zone") wZone = parseInt(o.arg)
        if (o.kind === "shape") {
            wShape = parseInt(o.arg)
            wAdj = ({})                                  // each shape has its own point, so start from its standard one
            if (wBare && !wClip) wBare = false          // a card is needed to see the shape
            for (var j = 0; j < lm.count; ++j) lm.setProperty(j, "mark", j === wShape)
        }
        fi = i
        if (pmode === "place") liveSoon()
        preview(o.kind, o.arg)
    }

    function aspectOf(t) {
        switch (t) {
        case "zcar": return 0.5
        case "lamps": return 5
        case "clock": return 1.3
        case "obc": return 1.2
        case "roof": return 1.5
        case "carplay": return 1.7
        case "volume": return 4
        default: return 1.0
        }
    }

    function primaryLabel() {
        if (Theme.editing) return ""
        if (page === "shapes" || page === "zones" || page === "zgfx" || sliderPage || page === "tone" || page === "apppos") return ""     // back arrow is enough
        if (isPlacePage()) {
            if (wEditId === "") return "PLACE HERE"
            return (wLiveNew && !Layouts.styling) ? "DONE" : ""      // back would cancel a brand-new item outside styling, so keep DONE there
        }
        if (cur === null) return ""
        switch (cur.kind) {
        case "layout": case "theme": case "target": case "choice": case "cpart": case "cfam": return ""     // one-tap rule: tap or tap again, no big button
        case "wtype": return "PLACE THIS WIDGET  >"
        case "winfo": return cur.arg === "zcar" ? "Z4 GRAPHIC  >" : ""
        case "item": return "EDIT THIS ITEM  >"
        case "gtype": case "pal": return ""
        case "page": return "OPEN  >"
        case "action": return cur.arg === "spprev" ? (sportPreviewOn ? "STOP PREVIEW" : "SHOW SPORT NOW") : "OPEN"
        default: return ""
        }
    }
    readonly property bool editingMenu: pmode === "place" || pmode === "items" || styling || Theme.editing
    function headTitle() {
        if (page === "place") return (wEditId !== "" ? "EDIT  " : "PLACE  ") + wTypeName().toUpperCase()
        if (page === "root" && styling) return "THEME EDITOR - DRAFT"
        if (page.indexOf("br|") === 0) { var bp = page.split("/"); return (bp[bp.length - 1] || "BROWSE").toUpperCase() }
        return titles[page] || ""
    }

    Timer { id: toastTimer; interval: sm.toast !== "" && sm.toast === sm.undoText ? 6000 : 3500; onTriggered: { sm.toast = ""; sm.undoText = "" } }
    Timer { id: closeLater; interval: 650; onTriggered: sm.close() }
    // Menu > App window: follows the helper while it starts (the rows and the right-hand text change)
    Timer {
        interval: 1500; repeat: true
        running: sm.shown && sm.page === "appwin"
        onTriggered: {
            var before = Apps.inlineState + "|" + Apps.helperStatus + "|" + Apps.inlineError
            Apps.updateInline()
            if (Apps.inlineState + "|" + Apps.helperStatus + "|" + Apps.inlineError !== before) sm.refillKeep()
        }
    }

    // ---------------------------------------------------------------- scrim
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: sm.shown && !sm.styling && !Theme.editing && sm.page !== "styles" && sm.page !== "themes" ? 0.35 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 250 } }
        MouseArea { anchors.fill: parent; enabled: sm.shown && !sm.styling; onClicked: sm.close() }
    }

    // ---------------------------------------------------------------- edge tab (always reachable)
    Item {
        id: tab
        visible: !sm.shown && !sm.suppressed
        width: sm.u * 0.1; height: width
        x: Config.menuCorner.charAt(1) === "r" ? sm.width - width : 0
        y: Config.menuCorner.charAt(0) === "b" ? sm.height - height : 0
        opacity: sm.styling ? 1.0 : 0.6
        ShapeCard {
            anchors.fill: parent
            shape: "notch"
            fill: sm.styling ? Theme.accent : Theme.panel
            stroke: Theme.accent
            strokeW: 1
        }
        MenuIcon {
            anchors.centerIn: parent
            width: parent.width * 0.5; height: width
            name: sm.styling ? "edit" : "menu"; color: sm.styling ? Theme.onAccent : Theme.text
        }
        MouseArea { anchors.fill: parent; anchors.margins: -sm.u * 0.02; onClicked: sm.open() }
    }

    // ---------------------------------------------------------------- panel
    Rectangle {
        id: panel
        x: sm.sheet ? 0 : (sm.onRight ? (sm.shown ? sm.width - width : sm.width + sm.u * 0.03)
                      : (sm.shown ? 0 : -width - sm.u * 0.03))
        y: sm.sheet ? (sm.shown ? sm.height - height : sm.height + sm.u * 0.03) : 0
        width: sm.pw
        height: sm.ph
        color: Theme.panel
        visible: sm.sheet ? y < sm.height : (sm.onRight ? x < sm.width : x > -width)
        Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }                  // swallow taps

        // swap the menu to the other side while editing: >> sends it right, << sends it left
        Item {
            id: swapBtn
            visible: sm.editingMenu && !sm.sheet
            z: 3
            width: sm.u * 0.075; height: sm.u * 0.045
            x: parent.width - width - sm.u * 0.014
            y: sm.u * 0.014
            Rectangle {
                anchors.fill: parent
                color: Theme.panel
                border.color: Theme.accent; border.width: 1.5
                radius: height * 0.25
                Text {
                    anchors.centerIn: parent
                    text: sm.onRight ? "<<" : ">>"
                    font.pixelSize: parent.height * 0.6
                    font.bold: true
                    color: Theme.accent
                }
            }
            MouseArea { anchors.fill: parent; anchors.margins: -sm.u * 0.01; onClicked: Config.setMenuSide(sm.onRight ? "left" : "right") }
        }

        Rectangle { visible: !sm.sheet; x: sm.onRight ? 0 : parent.width - width; width: 2; height: parent.height; color: Theme.accent }
        Rectangle { visible: sm.sheet; x: 0; y: 0; width: parent.width; height: 2; color: Theme.accent }
        Rectangle { x: sm.lw; width: 1; height: parent.height; color: Theme.outline; opacity: 0.6 }

        // ===================== list column =====================
        Item {
            id: listCol
            x: 0; y: 0
            width: sm.lw; height: parent.height

            Item {
                id: head
                width: parent.width; height: sm.rowH * 0.95
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.accent; opacity: 0.7 }
                Item {
                    id: backBtn
                    x: 0; width: sm.rowH * 0.95; height: parent.height
                    visible: sm.stack.length > 1
                    MenuIcon { anchors.centerIn: parent; width: parent.height * 0.42; height: width; name: "back"; color: Theme.accent; lineW: 2.4 }
                    MouseArea { anchors.fill: parent; onClicked: sm.pop() }
                }
                FitText {
                    x: backBtn.visible ? backBtn.width : sm.gap * 1.5
                    width: parent.width - x - sm.rowH * 0.95
                    height: parent.height * 0.42
                    anchors.verticalCenter: parent.verticalCenter
                    font.bold: true
                    color: Theme.accent
                    text: sm.headTitle()
                }
                Item {
                    anchors.right: parent.right
                    width: sm.rowH * 0.95; height: parent.height
                    MenuIcon { anchors.centerIn: parent; width: parent.height * 0.36; height: width; name: "close"; color: Theme.text; lineW: 2.4 }
                    MouseArea { anchors.fill: parent; onClicked: sm.close() }
                }
            }

            Item {
                id: listWrap
                y: head.height
                width: parent.width; height: parent.height - head.height - (draftBar.visible ? draftBar.height : 0)
                clip: true

                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation { target: lv; property: "x"; from: sm.u * 0.06; to: 0; duration: 260; easing.type: Easing.OutCubic }
                    NumberAnimation { target: lv; property: "opacity"; from: 0; to: 1; duration: 260 }
                }

                // gauge limits: scale start / end, danger, warnings, numbers, one extra marker (sliders, live on the gauge above)
                Item {
                    visible: sm.page === "lim" && sm.shown
                    z: 3
                    x: 0; y: sm.rowH * 1.6
                    width: parent.width; height: parent.height - y
                                        Flickable {
                        id: limFl
                        anchors { fill: parent; margins: sm.gap }
                        clip: true
                        contentWidth: width
                        contentHeight: limCol.height
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: limCol
                            width: limFl.width
                            spacing: sm.gap
                            readonly property real rh: (limFl.height - 3 * sm.gap) / 4
                            Repeater {
                                model: sm.limRowShown
                                delegate: Item {
                                    required property var modelData
                                    width: limCol.width; height: limCol.rh
                                    FitText {
                                        width: parent.width; height: parent.height * 0.36
                                        color: Theme.text; font.bold: true
                                        text: modelData.t + "   " + sm.limText(modelData.k)
                                    }
                                    TouchSlider {
                                        y: parent.height * 0.42; width: parent.width; height: parent.height * 0.5
                                        c0: Theme.outline; c1: Theme.accent
                                        value: sm.limPos(modelData.k)
                                        onMoved: function(v) { sm.limMove(modelData.k, v) }
                                    }
                                }
                            }
                            Item {
                                width: limCol.width; height: limCol.rh
                                FitText {
                                    width: parent.width; height: parent.height * 0.36
                                    color: Theme.text; font.bold: true
                                    text: "Extra marker colour"
                                }
                                Row {
                                    y: parent.height * 0.42; height: parent.height * 0.5; spacing: sm.gap
                                    Repeater {
                                        model: sm.limMarkCols
                                        delegate: Rectangle {
                                            required property string modelData
                                            width: height * 1.3; height: parent.height
                                            radius: sm.gap; color: modelData
                                            border.width: ((sm.wLim.markCol || "#33c8ff") === modelData) ? 4 : 1
                                            border.color: ((sm.wLim.markCol || "#33c8ff") === modelData) ? Theme.accent : Theme.outline
                                            MouseArea { anchors.fill: parent; onClicked: sm.limSet("markCol", modelData) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                ListView {
                    id: lv
                    width: parent.width; height: parent.height
                    model: lm
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Item {
                        id: row
                        readonly property string kind: model.kind
                        readonly property string argv: model.arg
                        readonly property bool sel: sm.fi === index && kind !== "head"
                        readonly property string opts: model.c1
                        readonly property string hintStr: model.hint
                        readonly property bool seg: kind === "cycle" && opts === "On|Off"
                        width: lv.width
                        height: kind === "head" ? sm.rowH * 0.6 : sm.rowH

                        Item {
                            id: slide
                            width: row.width; height: row.height

                        Rectangle {
                            anchors.fill: parent
                            color: row.sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : (ma.pressed ? Theme.button : "transparent")
                        }
                        Rectangle { visible: row.sel; width: sm.u * 0.01; height: parent.height; color: Theme.accent }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.outline; opacity: 0.4 }

                        // icon badge (notched, lights up when highlighted)
                        Item {
                            visible: row.kind !== "head"
                            x: sm.gap * 1.2; anchors.verticalCenter: parent.verticalCenter
                            width: sm.rowH * 0.62; height: width
                            ShapeCard {
                                anchors.fill: parent
                                shape: row.kind === "shape" ? (sm.shapeList[parseInt(model.arg)].k || "rect") : "notch"
                                fill: row.kind === "shape" ? Theme.card : (row.sel ? Theme.accent : Theme.button)
                                stroke: row.sel ? Qt.lighter(Theme.accent, 1.3) : Theme.outline
                            }
                            MenuIcon {
                                visible: row.kind !== "shape" && row.kind !== "gtype" && model.icon !== "" && !chip.visible && !artImg.visible
                                anchors.centerIn: parent
                                width: parent.width * 0.58; height: width
                                name: model.icon
                                color: row.sel ? Theme.onAccent : Theme.dimText
                            }
                            StyleGlyph {                                   // gauge type picker: a tiny picture of each type
                                visible: row.kind === "gtype"
                                anchors.centerIn: parent
                                width: parent.width * 0.8; height: width
                                kind: row.kind === "gtype" ? sm.typeList[parseInt(model.arg)].g : "dial"
                                col: row.sel ? Theme.onAccent : Theme.text
                                dim: row.sel ? Theme.onAccent : Theme.dimText
                            }
                            Rectangle {                                    // colour chip: the preset's background and accent
                                id: chip
                                visible: (row.kind === "theme" || row.kind === "choice" || row.kind === "pal") && model.c1 !== ""
                                anchors.centerIn: parent
                                width: parent.width * 0.78; height: width
                                radius: width * 0.2
                                color: model.c2 !== "" ? model.c2 : Theme.bg
                                border.color: model.c1 !== "" ? model.c1 : Theme.accent; border.width: 2
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width * 0.42; height: width; radius: width / 2
                                    color: model.c1 !== "" ? model.c1 : Theme.accent
                                }
                            }
                            Image {                                        // dial artwork thumbnail
                                id: artImg
                                visible: row.kind === "cpart" && model.arg.indexOf("art|") === 0 && model.arg.length > 4 && status === Image.Ready
                                anchors.centerIn: parent
                                width: parent.width * 0.9; height: width
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                source: row.kind === "cpart" && model.arg.indexOf("art|") === 0 && model.arg.length > 4
                                        ? ((typeof ArtFiles !== "undefined" && ArtFiles[model.arg.substring(4) + "_face_gen"]) || Qt.resolvedUrl("art/" + model.arg.substring(4) + "_face_gen.png")) : ""
                            }
                        }
                        FitText {
                            x: row.kind === "head" ? sm.gap * 1.2 : sm.gap * 1.2 + sm.rowH * 0.62 + sm.gap
                            width: parent.width - x - (row.seg ? sm.rowH * 1.45 : (row.kind === "cycle" || row.kind === "sub" || row.kind === "danger" ? parent.width * 0.4 : (row.kind === "item" ? sm.rowH * 2.5 : sm.rowH * 0.9)))
                            height: row.kind === "head" ? parent.height * 0.6 : parent.height * 0.34
                            anchors.verticalCenter: parent.verticalCenter
                            font.bold: row.sel || row.kind === "head"
                            color: row.kind === "head" ? Theme.dimText : (row.kind === "danger" ? (Theme.light ? "#C00018" : "#FF6060") : Theme.text)
                            text: model.label
                        }
                        // value of a cycle row
                        // On / Off toggles are drawn as a two-part switch so both choices are always visible
                        Row {
                            id: segRow
                            visible: row.seg
                            anchors.right: parent.right; anchors.rightMargin: sm.gap * 1.2
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Repeater {
                                model: row.seg ? row.opts.split("|") : []
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool on: modelData === row.hintStr
                                    width: sm.rowH * 0.62; height: sm.rowH * 0.5
                                    radius: height * 0.25
                                    color: on ? Theme.accent : Theme.button
                                    border.color: on ? Qt.lighter(Theme.accent, 1.3) : Theme.outline; border.width: 1
                                    FitText {
                                        anchors.fill: parent; anchors.margins: parent.height * 0.18
                                        horizontalAlignment: Text.AlignHCenter
                                        font.bold: parent.on
                                        color: parent.on ? Theme.onAccent : Theme.dimText
                                        text: parent.modelData
                                    }
                                }
                            }
                        }
                        FitText {
                            visible: !row.seg && (row.kind === "cycle" || row.kind === "sub" || row.kind === "danger")
                            anchors.right: parent.right; anchors.rightMargin: row.kind === "sub" ? sm.gap * 3 : sm.gap * 1.2
                            //: parent.right; anchors.rightMargin: sm.gap * 1.2
                            width: parent.width * 0.36; height: parent.height * 0.3
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            font.bold: true
                            color: Theme.accent
                            text: model.hint
                        }
                        // sub-list arrow / current tick
                        MenuIcon {
                            visible: row.kind === "page" || row.kind === "action" || row.kind === "sub"
                            anchors.right: parent.right; anchors.rightMargin: sm.gap
                            anchors.verticalCenter: parent.verticalCenter
                            width: sm.rowH * 0.4; height: width
                            name: "next"; color: Theme.dimText
                        }
                        MenuIcon {
                            visible: model.mark
                            anchors.right: parent.right; anchors.rightMargin: sm.gap
                            anchors.verticalCenter: parent.verticalCenter
                            width: sm.rowH * 0.4; height: width
                            name: "check"; color: Theme.accent; lineW: 2.6
                        }
                        MouseArea { id: ma; anchors.fill: parent
                                    // hold Settings for 5 seconds: the hidden installer page (screen fitting).
                                    // A timer, not pressAndHold, so a small wobble of the finger or mouse does not cancel it.
                                    property bool held: false
                                    onPressed: { held = false; if (row.argv === "settings" && sm.page === "root") installerHold.restart() }
                                    onReleased: installerHold.stop()
                                    onCanceled: installerHold.stop()
                                    onClicked: { if (held) { held = false; return } sm.tapRow(index) }
                                    Timer { id: installerHold; interval: 5000; onTriggered: { ma.held = true; sm.push("installer") } } }
                        // layer arrows (What's on screen): front / back
                        Row {
                            visible: row.kind === "item"
                            anchors.right: parent.right; anchors.rightMargin: sm.gap
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: sm.gap * 1.1
                            Repeater {
                                model: [{ ic: "up", d: 1 }, { ic: "down", d: -1 }]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: sm.rowH * 0.85; height: width
                                    radius: width * 0.2
                                    color: arrowMa.pressed ? Theme.accent : Theme.button
                                    border.color: Theme.outline; border.width: 1
                                    MenuIcon {
                                        anchors.centerIn: parent
                                        width: parent.width * 0.6; height: width
                                        name: parent.modelData.ic
                                        color: arrowMa.pressed ? Theme.onAccent : Theme.text
                                        lineW: 2.4
                                    }
                                    MouseArea { id: arrowMa; anchors.fill: parent; onClicked: sm.moveLayer(row.argv, parent.modelData.d) }
                                }
                            }
                        }
                        }   // end of slide: confirm overlay and swipe handler follow
                    }
                }
                // scroll indicator
                Rectangle {
                    visible: lv.contentHeight > lv.height + 1
                    anchors.right: parent.right
                    width: sm.u * 0.006
                    radius: width / 2
                    color: Theme.accent
                    opacity: 0.6
                    y: lv.visibleArea.yPosition * lv.height
                    height: Math.max(sm.u * 0.03, lv.visibleArea.heightRatio * lv.height)
                }
            }
        }

        // ===================== draft bar: Undo / Redo / Revert / Save while a theme is being edited =====================
        Item {
            id: draftBar
            visible: false                      // removed: changes save as you go; Save and Discard theme stay on the Edit theme page
            x: 0; y: parent.height - height
            width: sm.lw; height: sm.rowH * 0.95
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.accent; opacity: 0.7 }
            Row {
                anchors { fill: parent; margins: sm.gap * 0.6 }
                spacing: sm.gap * 0.5
                readonly property real bw: (width - 3 * spacing) / 4
                ActionButton { width: parent.bw; height: parent.height; label: "UNDO"; enabled: Layouts.canUndo
                               onClicked: { Layouts.undo(); sm.afterHistory(); sm.toastShow("Undone") } }
                ActionButton { width: parent.bw; height: parent.height; label: "REDO"; enabled: Layouts.canRedo
                               onClicked: { Layouts.redo(); sm.afterHistory(); sm.toastShow("Redone") } }
                ActionButton { width: parent.bw; height: parent.height; label: "REVERT"; enabled: Layouts.canUndo
                               onClicked: { Layouts.revertToSaved(); sm.afterHistory(); sm.toastShow("Back to how it was. UNDO brings it back") } }
                ActionButton { width: parent.bw; height: parent.height; label: "SAVE"; highlight: true
                               onClicked: { sm.stack = ["root", "save"]; sm.fill() } }
            }
        }

        // ===================== preview column =====================
        Item {
            id: pvCol
            x: sm.lw + 1; y: 0
            width: parent.width - sm.lw - 3; height: parent.height
            readonly property real m: sm.gap * 1.5

            // limits page: a big live gauge that follows the sliders (the real screen follows when you pause)
            Rectangle {
                anchors.fill: parent
                z: 6
                visible: sm.page === "lim" && sm.shown
                color: Theme.panel
                Loader {
                    anchors.fill: parent
                    anchors.margins: sm.gap * 2
                    active: sm.page === "lim" && sm.shown
                    sourceComponent: WidgetHost {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height * 1.3)
                        height: width / 1.3
                        cfg: sm.previewCfg()
                    }
                }
            }

            ThemeEditor {
                anchors.fill: parent
                z: 4
                visible: Theme.editing && sm.shown
                mu: sm.u
                openRight: !sm.onRight
                farOffset: sm.lw
                beside: sm.width - sm.pw >= width
                onWantName: { osk.text = ""; sm.nameFor = "preset"; sm.naming = true }
            }

            FitText {
                id: pvTitle
                x: pvCol.m; y: pvCol.m
                width: parent.width - 2 * pvCol.m - (sm.editingMenu ? swapBtn.width + sm.gap : 0); height: sm.u * 0.065
                font.bold: true
                color: Theme.text
                text: sm.pmode === "place" ? sm.wTypeName() + "  >  " + sm.zoneLabel()
                      : (sm.pmode === "mini" ? Layouts.activeName : (sm.cur ? sm.cur.label : sm.headTitle()))
            }
            FitText {
                x: pvCol.m; y: pvTitle.y + pvTitle.height
                width: parent.width - 2 * pvCol.m; height: sm.u * 0.04
                color: Theme.dimText
                text: sm.pmode === "place" ? "Top: where it goes.  Bottom: how it looks"
                      : (sm.pmode === "mini" ? "Your theme as it is now - add items from the list"
                      : (sm.cur ? sm.cur.hint : "Pick something from the list"))
            }

            // ---- the preview picture ----
            Item {
                id: pvArea
                x: pvCol.m
                y: pvTitle.y + pvTitle.height + sm.u * 0.06
                width: parent.width - 2 * pvCol.m
                height: Math.max(1, pvBtn.y - sm.u * 0.12 - y)

                // layout / placement: the whole screen in miniature
                MiniScreen {
                    x: 0; y: 0
                    width: parent.width
                    height: sm.pmode === "place" ? parent.height * 0.5 : parent.height
                    visible: sm.pmode === "layout" || sm.pmode === "place" || sm.pmode === "items" || sm.pmode === "mini"
                    aspect: sm.aspect
                    shapes: sm.pvShapes
                    hl: (sm.pmode === "place" || sm.pmode === "items") ? (sm.pvTick >= 0 ? sm.hlNow() : null) : null
                    hlType: sm.hlTypeNow()
                    hlShape: sm.hlShapeNow()
                }
                // placement: the real widget in the chosen style, shape, clip and fade
                Item {
                    visible: sm.pmode === "place" && sm.shown && !sm.sliderPage
                    x: 0; y: parent.height * 0.52
                    width: parent.width; height: parent.height * 0.48
                    Rectangle { anchors.fill: parent; color: Theme.bg; border.color: Theme.outline; border.width: 1 }
                    Loader {
                        anchors.fill: parent
                        anchors.margins: parent.height * 0.06
                        active: sm.pmode === "place" && sm.shown
                        sourceComponent: Item {
                            readonly property real asp: sm.pvTick >= 0 ? sm.placeAspect() : 1
                            Item {                                         // shape peak editor: touch the card and the nearest dot jumps there
                                id: adjOv
                                anchors.fill: pvHost
                                z: 10
                                visible: sm.page === "shapepeak"
                                readonly property var dots: sm.pvTick >= 0 && width > 1 ? sm.pkDots(width, height) : []
                                Repeater {
                                    model: adjOv.dots
                                    delegate: Rectangle {
                                        required property var modelData
                                        x: modelData.x - width / 2; y: modelData.y - height / 2
                                        width: sm.u * (adjOv.dots.length > 24 ? 0.026 : 0.034); height: width; radius: width / 2
                                        color: Theme.bg
                                        border.color: Theme.accent; border.width: 2
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    preventStealing: true
                                    property int grab: -1
                                    function nearest(mx, my) {
                                        var best = -1, bd = 1e9, ds = adjOv.dots
                                        for (var i = 0; i < ds.length; ++i) { var dd = Math.hypot(mx - ds[i].x, my - ds[i].y); if (dd < bd) { bd = dd; best = ds[i].n } }
                                        return best
                                    }
                                    onPressed: (e) => { grab = nearest(e.x, e.y); if (grab >= 0) sm.pkPut(grab, e.x, e.y, width, height) }
                                    onPositionChanged: (e) => { if (grab >= 0) sm.pkPut(grab, e.x, e.y, width, height) }
                                }
                            }
                            WidgetHost {
                                id: pvHost
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height * parent.asp)
                                height: width / parent.asp
                                cfg: ({ id: "preview", type: sm.wType, style: sm.styleList[sm.wStyle].k,
                                        region: "free", bare: sm.wBare, shape: sm.shapeList[sm.wShape].k, shapeadj: sm.wAdj,
                                        clip: sm.wClip, fade: sm.fadeList[sm.wFade].v, align: sm.alignList[sm.wAlign].k,
                                        tfit: sm.wTfit, wrap: sm.wWrap, palette: sm.pvTick >= 0 ? sm.palShown() : "", cols: sm.pvTick >= 0 ? sm.wCols : ({}), lim: sm.pvTick >= 0 ? sm.wLim : ({}), cluster: sm.pvTick >= 0 ? sm.clShown() : ({}), txt: sm.pvTick >= 0 ? sm.wTxt : ({}), demo: sm.wDemo, x: 0, y: 0, w: 1, h: 1, z: 0 })
                            }
                        }
                    }
                }
                // Scale / Fine tune: finger sliders under the mini screen
                Item {
                    visible: sm.sliderPage && sm.shown && sm.page !== "lim"
                    x: 0; y: parent.height * 0.52
                    width: parent.width; height: parent.height * 0.48
                    Rectangle { anchors.fill: parent; color: Theme.bg; border.color: Theme.outline; border.width: 1 }
                    Column {
                        anchors { fill: parent; margins: sm.gap }
                        spacing: sm.gap
                        readonly property real rh: (height - spacing) / 2
                        Item {
                            width: parent.width; height: parent.rh
                            FitText {
                                width: parent.width; height: parent.height * 0.36
                                color: Theme.text; font.bold: true
                                text: sm.page === "scale" ? "Width  " + Math.round(sm.wScW * 100) + "%"
                                                          : (sm.page === "labpos" ? "Label left / right  " + Math.round((sm.wTxt.ldx || 0) * 100) : sm.page === "bodypos" ? "Shape left / right  " + Math.round((sm.wTxt.bx || 0) * 100) : sm.page === "txtpos" ? "Text left / right  " + Math.round((sm.wTxt.dx || 0) * 100)
                                                                                  : "Left / right  " + Math.round(sm.wDx * 1000) / 10)
                            }
                            TouchSlider {
                                y: parent.height * 0.42; width: parent.width; height: parent.height * 0.5
                                c0: Theme.outline; c1: Theme.accent
                                value: sm.page === "scale" ? (sm.wScW - 0.4) / 1.6 : (sm.page === "labpos" ? ((sm.wTxt.ldx || 0) + 0.5) : sm.page === "bodypos" ? ((sm.wTxt.bx || 0) + 0.5) : sm.page === "txtpos" ? ((sm.wTxt.dx || 0) + 0.5) : (sm.wDx + 0.12) / 0.24)
                                onMoved: function(v) {
                                    if (sm.page === "scale") { sm.wScW = Math.round((0.4 + v * 1.6) * 100) / 100; if (sm.wScLock) sm.wScH = sm.wScW }
                                    else if (sm.page === "labpos") sm.txtSet("ldx", Math.round((v - 0.5) * 100) / 100)
                                    else if (sm.page === "bodypos") sm.txtSet("bx", Math.round((v - 0.5) * 100) / 100)
                                    else if (sm.page === "txtpos") sm.txtSet("dx", Math.round((v - 0.5) * 100) / 100)
                                    else sm.wDx = Math.round((v * 0.24 - 0.12) * 1000) / 1000
                                    sm.pvTick++
                                }
                            }
                        }
                        Item {
                            width: parent.width; height: parent.rh
                            FitText {
                                width: parent.width; height: parent.height * 0.36
                                color: Theme.text; font.bold: true
                                text: sm.page === "scale" ? "Height  " + Math.round(sm.wScH * 100) + "%"
                                                          : (sm.page === "labpos" ? "Label up / down  " + Math.round((sm.wTxt.ldy || 0) * 100) : sm.page === "bodypos" ? "Shape up / down  " + Math.round((sm.wTxt.by || 0) * 100) : sm.page === "txtpos" ? "Text up / down  " + Math.round((sm.wTxt.dy || 0) * 100)
                                                                                  : "Up / down  " + Math.round(sm.wDy * 1000) / 10)
                            }
                            TouchSlider {
                                y: parent.height * 0.42; width: parent.width; height: parent.height * 0.5
                                c0: Theme.outline; c1: Theme.accent
                                value: sm.page === "scale" ? (sm.wScH - 0.4) / 1.6 : (sm.page === "labpos" ? ((sm.wTxt.ldy || 0) + 0.5) : sm.page === "bodypos" ? ((sm.wTxt.by || 0) + 0.5) : sm.page === "txtpos" ? ((sm.wTxt.dy || 0) + 0.5) : (sm.wDy + 0.12) / 0.24)
                                onMoved: function(v) {
                                    if (sm.page === "scale") { sm.wScH = Math.round((0.4 + v * 1.6) * 100) / 100; if (sm.wScLock) sm.wScW = sm.wScH }
                                    else if (sm.page === "labpos") sm.txtSet("ldy", Math.round((v - 0.5) * 100) / 100)
                                    else if (sm.page === "bodypos") sm.txtSet("by", Math.round((v - 0.5) * 100) / 100)
                                    else if (sm.page === "txtpos") sm.txtSet("dy", Math.round((v - 0.5) * 100) / 100)
                                    else sm.wDy = Math.round((v * 0.24 - 0.12) * 1000) / 1000
                                    sm.pvTick++
                                }
                            }
                        }
                    }
                }
                // S3n: App window > Position: zoom, left / right, up / down for the app in the box
                Item {
                    visible: sm.page === "apppos" && sm.shown
                    anchors.fill: parent
                    readonly property var bv: sm.onAndroid ? Apps.boxView : ({ zoom: 1, x: 0, y: 0 })
                    Column {
                        anchors.fill: parent
                        spacing: sm.gap * 2
                        readonly property real sh: height * 0.2
                        Item {
                            width: parent.width; height: parent.sh
                            FitText { width: parent.width; height: parent.height * 0.34; color: Theme.text; font.bold: true
                                      text: "Zoom  " + Math.round(parent.parent.parent.bv.zoom * 100) + "%" }
                            TouchSlider { y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6
                                          c0: Theme.outline; c1: Theme.accent; value: (parent.parent.parent.bv.zoom - 1) / 1.5
                                          onMoved: function(v) { var b = Apps.boxView; Apps.setBoxView(Math.round((1 + v * 1.5) * 100) / 100, b.x, b.y) } }
                        }
                        Item {
                            width: parent.width; height: parent.sh
                            FitText { width: parent.width; height: parent.height * 0.34; color: Theme.text; font.bold: true
                                      text: "Left / right  " + Math.round(parent.parent.parent.bv.x * 100) }
                            TouchSlider { y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6
                                          c0: Theme.outline; c1: Theme.accent; value: (parent.parent.parent.bv.x + 1) / 2
                                          onMoved: function(v) { var b = Apps.boxView; Apps.setBoxView(b.zoom, Math.round((v * 2 - 1) * 100) / 100, b.y) } }
                        }
                        Item {
                            width: parent.width; height: parent.sh
                            FitText { width: parent.width; height: parent.height * 0.34; color: Theme.text; font.bold: true
                                      text: "Up / down  " + Math.round(parent.parent.parent.bv.y * 100) }
                            TouchSlider { y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6
                                          c0: Theme.outline; c1: Theme.accent; value: (parent.parent.parent.bv.y + 1) / 2
                                          onMoved: function(v) { var b = Apps.boxView; Apps.setBoxView(b.zoom, b.x, Math.round((v * 2 - 1) * 100) / 100) } }
                        }
                        FitText { width: parent.width; height: parent.height * 0.08; color: Theme.dimText
                                  text: "The app shows behind the menu: close the menu to check it" }
                    }
                }
                // tone: bass and treble sliders (dB) and a balance / fade puck that snaps to the centre
                Item {
                    visible: sm.page === "tone" && sm.shown
                    anchors.fill: parent
                    Column {
                        anchors.fill: parent
                        spacing: sm.gap
                        readonly property real sh: height * 0.17
                        Item {
                            width: parent.width; height: parent.sh
                            FitText { width: parent.width; height: parent.height * 0.34; color: Theme.text; font.bold: true
                                      text: "Bass  " + (Audio.bass > 0 ? "+" : "") + Audio.bass + " dB" }
                            TouchSlider { y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6
                                          c0: Theme.outline; c1: Theme.accent; value: (Audio.bass + 10) / 20
                                          onMoved: function(v) { Audio.setBass(Math.round(v * 20 - 10)) } }
                        }
                        Item {
                            width: parent.width; height: parent.sh
                            FitText { width: parent.width; height: parent.height * 0.34; color: Theme.text; font.bold: true
                                      text: "Treble  " + (Audio.treble > 0 ? "+" : "") + Audio.treble + " dB" }
                            TouchSlider { y: parent.height * 0.4; width: parent.width; height: parent.height * 0.6
                                          c0: Theme.outline; c1: Theme.accent; value: (Audio.treble + 10) / 20
                                          onMoved: function(v) { Audio.setTreble(Math.round(v * 20 - 10)) } }
                        }
                        FitText { width: parent.width; height: parent.height * 0.06; color: Theme.dimText
                                  text: "Balance " + (Audio.balance === 0 ? "centre" : (Audio.balance < 0 ? "left " + (-Audio.balance) : "right " + Audio.balance))
                                        + "  /  Fade " + (Audio.fade === 0 ? "centre" : (Audio.fade < 0 ? "rear " + (-Audio.fade) : "front " + Audio.fade)) }
                        Rectangle {
                            id: pad2
                            width: parent.width; height: Math.max(1, parent.height - 2 * parent.sh - parent.height * 0.06 - 3 * parent.spacing)
                            color: Theme.card; border.color: Theme.outline; border.width: 1; radius: sm.gap
                            Rectangle { x: parent.width / 2; width: 1; height: parent.height; color: Theme.outline }
                            Rectangle { y: parent.height / 2; height: 1; width: parent.width; color: Theme.outline }
                            FitText { x: sm.gap; y: parent.height / 2 - height / 2; width: parent.width * 0.12; height: parent.height * 0.1; color: Theme.dimText; text: "L" }
                            FitText { anchors.right: parent.right; anchors.rightMargin: sm.gap; y: parent.height / 2 - height / 2; width: parent.width * 0.12; height: parent.height * 0.1
                                      horizontalAlignment: Text.AlignRight; color: Theme.dimText; text: "R" }
                            FitText { x: parent.width / 2 - width / 2; y: sm.gap * 0.5; width: parent.width * 0.3; height: parent.height * 0.1
                                      horizontalAlignment: Text.AlignHCenter; color: Theme.dimText; text: "FRONT" }
                            FitText { x: parent.width / 2 - width / 2; y: parent.height - height - sm.gap * 0.5; width: parent.width * 0.3; height: parent.height * 0.1
                                      horizontalAlignment: Text.AlignHCenter; color: Theme.dimText; text: "REAR" }
                            Rectangle {
                                width: sm.u * 0.07; height: width; radius: width / 2
                                color: Theme.accent; border.color: "#FFFFFF"; border.width: 2
                                x: (Audio.balance + 10) / 20 * parent.width - width / 2
                                y: (10 - Audio.fade) / 20 * parent.height - height / 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                preventStealing: true
                                function pick(mx, my) {
                                    var b = Math.round(Math.max(0, Math.min(1, mx / width)) * 20 - 10)
                                    var f = Math.round(10 - Math.max(0, Math.min(1, my / height)) * 20)
                                    if (Math.abs(b) <= 1) b = 0                     // snaps to the centre
                                    if (Math.abs(f) <= 1) f = 0
                                    Audio.setBalance(b); Audio.setFade(f)
                                }
                                onPressed: (m) => pick(m.x, m.y)
                                onPositionChanged: (m) => pick(m.x, m.y)
                            }
                        }
                    }
                }
                // widget: the real widget, live
                Loader {
                    id: wvLoader
                    anchors.fill: parent
                    active: sm.pmode === "widget" && sm.shown
                    sourceComponent: Item {
                        readonly property string t: sm.page === "zgfx" ? "zcar" : (sm.cur ? sm.cur.arg : "speed")
                        readonly property bool isCtl: t.indexOf("ctl_") === 0
                        readonly property bool isLmp: t.indexOf("lmp_") === 0
                        readonly property real asp: isCtl ? 2.2 : (isLmp ? (t === "lmp_one" ? 1.0 : (t === "lmp_all" ? 5.0 : 3.0)) : sm.aspectOf(t))
                        WidgetHost {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height * parent.asp)
                            height: width / parent.asp
                            cfg: ({ id: "preview", type: parent.isCtl ? "controls" : (parent.isLmp ? "lamps" : parent.t), style: (parent.t === "rpm" || parent.t === "speed") ? "dial" : "digital",
                                    cluster: parent.isCtl ? ({ group: parent.t.slice(4), variant: "full", look: "oem" }) : (parent.isLmp ? ({ group: parent.t.slice(4), lamp: "left", look: "oem", show: "always" }) : ({})),
                                    region: "free", bare: false, shape: "", x: 0, y: 0, w: 1, h: 1, z: 0 })
                        }
                    }
                }
                // theme: colour swatch
                Item {
                    anchors.fill: parent
                    visible: sm.pmode === "theme" && sm.cur !== null
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height * 2.2); height: width / 2.2
                        radius: height * 0.08
                        color: sm.cur && sm.cur.c2 !== "" ? sm.cur.c2 : Theme.bg
                        border.color: sm.cur && sm.cur.c1 !== "" ? sm.cur.c1 : Theme.accent
                        border.width: 2
                        Rectangle {
                            x: parent.width * 0.08; y: parent.height * 0.2
                            width: parent.width * 0.42; height: parent.height * 0.6; radius: width / 2
                            color: "transparent"
                            border.color: sm.cur && sm.cur.c1 !== "" ? sm.cur.c1 : Theme.accent
                            border.width: Math.max(3, parent.height * 0.04)
                        }
                        Rectangle {
                            x: parent.width * 0.55; y: parent.height * 0.34
                            width: parent.width * 0.37; height: parent.height * 0.1; radius: height / 2
                            color: sm.cur && sm.cur.c1 !== "" ? sm.cur.c1 : Theme.accent
                        }
                        Rectangle {
                            x: parent.width * 0.55; y: parent.height * 0.54
                            width: parent.width * 0.25; height: parent.height * 0.1; radius: height / 2
                            color: sm.cur && sm.cur.c1 !== "" ? sm.cur.c1 : Theme.accent
                            opacity: 0.5
                        }
                    }
                }
                // icons and buttons: what is on screen now, and what the highlighted style turns them into
                Column {
                    id: packPv
                    anchors { fill: parent; margins: sm.gap }
                    visible: sm.pmode === "pack" && sm.shown
                    spacing: sm.gap
                    readonly property string nowPack: Theme.iconPack
                    readonly property string tryPack: (sm.cur !== null && sm.cur.kind === "choice" && sm.cur.arg.indexOf("iconpack:") === 0) ? sm.choices("iconpack")[sm.parseChoice(sm.cur.arg).n].v : Theme.iconPack
                    Repeater {
                        model: [ { t: "NOW", p: packPv.nowPack }, { t: "WITH THIS STYLE", p: packPv.tryPack } ]
                        delegate: Item {
                            id: pane
                            required property var modelData
                            readonly property string pp: modelData.p
                            width: packPv.width; height: (packPv.height - sm.gap) / 2
                            FitText { width: parent.width; height: parent.height * 0.1; color: Theme.dimText; font.bold: true; text: modelData.t + "   " + (sm.packNames[modelData.p] || "") }
                            Row {                                                   // sample icons
                                y: parent.height * 0.13; height: parent.height * 0.3; spacing: sm.gap
                                Repeater {
                                    model: ["speed", "rpm", "coolant", "oil", "fuel", "volt", "throttle", "camera", "music", "phone", "settings", "layout"]
                                    delegate: MenuIcon {
                                        required property string modelData
                                        width: (packPv.width - sm.gap * 11) / 12; height: width
                                        name: modelData; pack: pane.pp; color: Theme.text; lineW: 1.8
                                    }
                                }
                            }
                            Row {                                                   // sample buttons and a menu row badge
                                y: parent.height * 0.5; height: parent.height * 0.42; spacing: sm.gap
                                Repeater {
                                    model: [ { l: "Button", h: false }, { l: "Selected", h: true } ]
                                    delegate: Item {
                                        required property var modelData
                                        width: packPv.width * 0.26; height: parent.height
                                        ShapeCard {
                                            anchors.fill: parent; shape: "notch"; packOverride: pane.pp
                                            fill: parent.modelData.h ? Theme.accent : Theme.button
                                            stroke: parent.modelData.h ? Qt.lighter(Theme.accent, 1.35) : Theme.outline
                                            strokeW: parent.modelData.h ? 1.6 : 1
                                        }
                                        FitText {
                                            anchors.fill: parent; anchors.margins: parent.height * 0.2
                                            horizontalAlignment: Text.AlignHCenter; font.bold: true
                                            text: parent.modelData.l
                                            color: parent.modelData.h ? Theme.onAccent : Theme.text
                                        }
                                    }
                                }
                                Item {                                              // menu row: badge with icon and a label
                                    width: packPv.width * 0.42; height: parent.height
                                    ShapeCard {
                                        id: badge
                                        width: parent.height * 0.9; height: width; y: (parent.height - height) / 2
                                        shape: "notch"; packOverride: pane.pp
                                        fill: Theme.button; stroke: Theme.outline
                                    }
                                    MenuIcon {
                                        anchors.centerIn: badge; width: badge.width * 0.58; height: width
                                        name: "settings"; pack: pane.pp; color: Theme.dimText
                                    }
                                    FitText {
                                        x: badge.width + sm.gap; width: parent.width - x; height: parent.height * 0.5; y: parent.height * 0.25
                                        color: Theme.text; text: "Menu row"
                                    }
                                }
                            }
                        }
                    }
                }
                // everything else: big icon
                MenuIcon {
                    id: bigInfoIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: infoDesc.text === "" ? (parent.height - height) / 2 : parent.height * 0.04
                    visible: sm.pmode === "info"
                    width: Math.min(parent.width, parent.height) * (infoDesc.text === "" ? 0.5 : (paramBox.visible ? 0 : 0.24)); height: width
                    name: sm.cur ? sm.cur.icon : "menu"
                    color: Theme.accent; lineW: 1.6
                }
                Text {                          // plain-words description of the highlighted row (car data, screen size ...)
                    id: infoDesc
                    visible: sm.pmode === "info" && text !== ""
                    anchors.top: bigInfoIcon.bottom; anchors.topMargin: paramBox.visible ? 0 : sm.u * 0.04
                    width: parent.width
                    height: paramBox.visible ? Math.min(descMeasure.implicitHeight, (parent.height - y) * 0.55) : parent.height - y
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    font.pixelSize: Math.max(11, sm.u * 0.036)
                    lineHeight: 1.15
                    color: Theme.text
                    text: sm.pmode === "info" ? sm.infoText() : ""
                }
                Text {                          // measures the description (no elide), so its box can fit the text
                    id: descMeasure
                    visible: false
                    width: infoDesc.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: infoDesc.font.pixelSize
                    lineHeight: infoDesc.lineHeight
                    text: infoDesc.text
                }
                Rectangle {                     // what the highlighted source can read: drag with a finger, no scroll bar
                    id: paramBox
                    readonly property var rows: sm.pmode === "info" ? sm.paramsNow() : []
                    visible: rows.length > 0
                    anchors.top: infoDesc.bottom; anchors.topMargin: sm.u * 0.03
                    width: parent.width
                    height: Math.max(sm.u * 0.1, parent.height - y)
                    radius: sm.u * 0.015
                    color: Qt.rgba(0, 0, 0, 0.25)
                    border.color: Theme.outline; border.width: 1
                    clip: true
                    Flickable {
                        id: paramFlick
                        anchors.fill: parent
                        anchors.margins: sm.u * 0.025
                        contentWidth: width
                        contentHeight: paramCol.height
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        Connections { target: paramBox; function onRowsChanged() { paramFlick.contentY = 0 } }
                        Column {
                            id: paramCol
                            width: paramFlick.width
                            spacing: sm.u * 0.008
                            Repeater {
                                model: paramBox.rows
                                delegate: Text {
                                    required property var modelData
                                    width: paramCol.width
                                    wrapMode: Text.WordWrap
                                    topPadding: modelData.h ? sm.u * 0.012 : 0
                                    font.pixelSize: Math.max(11, sm.u * (modelData.h ? 0.03 : 0.034))
                                    font.bold: !!modelData.h
                                    color: modelData.h ? Theme.accent : Theme.text
                                    text: modelData.h ? modelData.h.toUpperCase() : "\u2022  " + modelData.t
                                }
                            }
                        }
                    }
                }
            }

            // ---- caption: how / where it is placed ----
            Column {
                id: pvCap
                visible: false                  // the placement summary text is gone: the preview uses the room
                x: pvCol.m
                width: parent.width - 2 * pvCol.m
                y: pvBtn.y - sm.gap - height
                spacing: sm.u * 0.006
                FitText {
                    width: parent.width; height: sm.u * 0.05
                    font.bold: true
                    color: Theme.text
                    text: sm.pmode === "place"
                          ? sm.zoneLabel() + "  /  " + sm.sizeLabel() + "  /  "
                            + (sm.wBare ? "bare" : sm.shapeList[sm.wShape].n + " card")
                            + (sm.wClip ? "  /  clipped" : "")
                            + (sm.isInfoType(sm.wType) && sm.wAlign > 0 ? "  /  text " + sm.alignList[sm.wAlign].n.toLowerCase() : "")
                          : (sm.pmode === "layout" ? (sm.cur && sm.cur.mark ? "This is the theme on screen now" : "Shows the whole screen like this")
                             : (sm.pmode === "items" ? "Tap an item, then EDIT THIS ITEM" : sm.descFor()))
                }
                FitText {
                    width: parent.width; height: sm.u * 0.04
                    color: Theme.dimText
                    visible: sm.pmode === "place" || sm.pmode === "widget"
                    text: sm.pmode === "place"
                          ? (Layouts.isBuiltin ? "Built-in layouts are never changed: this saves a new Custom layout"
                                               : (Layouts.styling ? "Changes save as you go." : "Saved into the layout " + Layouts.activeName))
                          : "Live preview - this is how it looks with your car data"
                }
            }

            Row {
                id: presetBtns
                visible: sm.pmode === "theme" && sm.cur !== null && sm.cur.kind === "theme" && !Theme.editing
                x: pvCol.m
                y: pvBtn.y
                height: pvBtn.height
                spacing: sm.gap
                ActionButton {
                    visible: sm.editorOn
                    width: pvCol.width * 0.2; height: presetBtns.height
                    label: "EDIT"
                    onClicked: {
                        var k = sm.cur.arg
                        Layouts.endPreview()
                        Theme.startEditPreset(k)
                    }
                }
                ActionButton {
                    visible: sm.cur !== null && sm.cur.arg.indexOf("saved themes/") === 0
                    width: pvCol.width * 0.2; height: presetBtns.height
                    danger: true
                    label: sm.delArm ? "TAP AGAIN" : "DELETE"
                    onClicked: {
                        if (!sm.delArm) { sm.delArm = true; return }
                        var k = sm.cur.arg
                        sm.delArm = false
                        Layouts.endPreview()
                        Theme.deletePreset(k)
                        sm.fill()
                    }
                }
            }
            Row {                                       // Library: what you can do with the highlighted theme
                id: themeBtns
                visible: sm.pmode === "layout" && sm.cur !== null && sm.cur.kind === "layout"
                x: pvCol.m; y: pvBtn.y; height: pvBtn.height
                spacing: sm.gap
                readonly property real bw: (pvCol.width - 2 * pvCol.m - 2 * spacing) / 3
                readonly property bool mine: sm.cur !== null && sm.cur.arg.indexOf("custom_") === 0
                ActionButton { visible: sm.editorOn; width: themeBtns.bw; height: themeBtns.height; label: "RENAME"; enabled: themeBtns.mine
                               onClicked: { sm.renameKey = sm.cur.arg; osk.text = sm.cur.label; sm.nameFor = "rename"; sm.naming = true } }
                ActionButton { visible: sm.editorOn; width: themeBtns.bw; height: themeBtns.height; label: "EDIT"
                               onClicked: sm.editTheme(sm.cur.arg) }
                ActionButton { width: themeBtns.bw; height: themeBtns.height; danger: true
                               label: sm.delArm ? "TAP AGAIN" : "DELETE"
                               onClicked: {
                                   if (!sm.delArm) { sm.delArm = true; return }
                                   var k = sm.cur.arg
                                   sm.delArm = false
                                   Qt.callLater(function() { sm.doDeleteTheme(k) })
                               } }
            }
            Item {                                      // colours this item uses: follow the theme (greyed), or its own (tap a colour to change it)
                id: colStrip
                visible: sm.pmode === "place" && sm.wEditId !== "" && sm.primaryLabel() === "" && sm.colListNow.length > 0
                x: pvCol.m; y: pvBtn.y; height: pvBtn.height
                width: parent.width - 2 * pvCol.m
                readonly property bool follow: sm.wPal === ""
                readonly property real th: height * 0.44
                Item {                                  // the toggle
                    id: tgl
                    width: parent.width; height: colStrip.th
                    Rectangle {
                        id: track
                        width: height * 1.9; height: parent.height
                        radius: height / 2
                        color: colStrip.follow ? Theme.accent : Theme.button
                        border.color: colStrip.follow ? Qt.lighter(Theme.accent, 1.35) : Theme.outline; border.width: 1.5
                        Rectangle {
                            width: parent.height * 0.76; height: width; radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            x: colStrip.follow ? parent.width - width - parent.height * 0.12 : parent.height * 0.12
                            color: colStrip.follow ? Theme.onAccent : Theme.text
                            Behavior on x { NumberAnimation { duration: 140 } }
                        }
                    }
                    FitText {
                        x: track.width + sm.gap; width: parent.width - x; height: parent.height * 0.62
                        anchors.verticalCenter: parent.verticalCenter
                        font.bold: true; color: Theme.text
                        text: colStrip.follow ? "Colours follow the theme" : "Own colours: tap one to change it"
                    }
                    MouseArea { anchors.fill: parent; onClicked: sm.toggleFollow() }
                }
                Row {                                   // the colours: greyed while following the theme
                    id: dots
                    y: parent.height - height
                    height: colStrip.height * 0.46
                    spacing: sm.u * 0.01
                    readonly property real dw: Math.min(height, (colStrip.width - spacing * (sm.colListNow.length - 1)) / Math.max(1, sm.colListNow.length))
                    opacity: colStrip.follow ? 0.3 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Repeater {
                        model: sm.colListNow
                        Item {
                            required property var modelData
                            width: dots.dw; height: dots.height
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width * 0.9; height: width; radius: width * 0.28
                                color: sm.pvTick >= 0 ? sm.colValue(modelData.k) : "#808080"
                                border.color: sm.colRole === modelData.k ? Theme.accent : Theme.outline
                                border.width: sm.colRole === modelData.k ? 3 : 1
                            }
                            MouseArea { anchors.fill: parent; enabled: !colStrip.follow; onClicked: sm.openCol(modelData.k) }
                        }
                    }
                }
            }
            ItemColours {                               // third column: what the colour does, a live preview, sliders, hex
                anchors.fill: parent
                z: 4
                role: sm.shown && colStrip.visible ? sm.colRole : ""
                title: sm.colInfo(sm.colRole).n
                desc: sm.colInfo(sm.colRole).d
                value: sm.pvTick >= 0 && sm.colRole !== "" ? sm.colValue(sm.colRole) : "#ffffff"
                was: sm.colWas
                changed: sm.pvTick >= 0 && sm.wCols !== undefined && sm.colChanged(sm.colRole)
                pcfg: sm.pvTick >= 0 ? sm.previewCfg() : ({})
                pasp: sm.pvTick >= 0 ? sm.placeAspect() : 1
                mu: sm.u
                openRight: !sm.onRight
                farOffset: sm.lw
                beside: sm.width - sm.pw >= width
                onPicked: (r, hex) => sm.setCol(r, hex)
                onReset: (r) => sm.resetCol(r)
                onClosed: sm.colRole = ""
            }
            Row {                                       // layer arrows: arrow up = in front, arrow down = behind (tap the lit one again for standard)
                id: layerBtns
                visible: sm.shown && sm.pvTick >= 0 && sm.layerSpec() !== null
                x: pvCol.m
                height: sm.u * 0.07
                width: height * 2 + spacing
                y: pvBtn.y - sm.gap * 2 - height
                spacing: sm.gap
                Repeater {
                    model: [ { k: "top", n: "\u2191" }, { k: "under", n: "\u2193" } ]
                    delegate: ActionButton {
                        required property var modelData
                        width: layerBtns.height
                        height: layerBtns.height
                        label: modelData.n
                        highlight: sm.pvTick >= 0 && sm.layerCur() === modelData.k
                        onClicked: sm.layerSet(modelData.k)
                    }
                }
            }
            ActionButton {
                id: pvBtn
                x: presetBtns.visible ? presetBtns.x + presetBtns.width + sm.gap : pvCol.m
                y: parent.height - pvCol.m - height
                width: parent.width - x - pvCol.m
                height: colStrip.visible ? sm.u * 0.2 : sm.u * 0.11
                visible: label !== ""
                highlight: true
                label: sm.primaryLabel()
                onClicked: sm.primary()
            }
        }
    }

    // ---------------------------------------------------------------- naming keyboard
    OSK {
        id: osk
        anchors.fill: parent
        z: 10
        visible: sm.naming
        title: sm.nameFor === "preset" ? "Name your colour preset" : (sm.nameFor === "rename" ? "Rename your theme" : "Name your theme")
        onAccepted: sm.nameDone()
        onCancelled: sm.naming = false
    }

    // ---------------------------------------------------------------- toast (with UNDO after a removal)
    Rectangle {
        id: toastBox
        // always in free space: beside the menu (and its colour column), never over a button, list or the menu itself
        readonly property real edge: sm.u * 0.16                    // keeps clear of the corner menu button
        readonly property real extra: (sm.shown && !sm.sheet && (Theme.editing || sm.colRole !== "")) ? pvCol.width + 2 : 0
        readonly property real fx0: !sm.shown || sm.sheet || sm.onRight ? edge : sm.pw + extra + sm.gap
        readonly property real fx1: !sm.shown || sm.sheet || !sm.onRight ? sm.width - edge : sm.width - sm.pw - extra - sm.gap
        readonly property real fw: fx1 - fx0
        visible: sm.toast !== ""
        x: fw >= sm.u * 0.5 ? fx0 + (fw - width) / 2 : (sm.width - width) / 2
        y: sm.u * 0.04
        width: Math.max(sm.u * 0.5, Math.min(fw, sm.u * 1.6)); height: sm.u * 0.1
        radius: height * 0.3
        color: Theme.panel
        border.color: Theme.accent; border.width: 2
        z: 5
        FitText {
            x: parent.height * 0.22; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - parent.height * 0.44 - (sm.undoOffered ? parent.height * 2.2 : 0); height: parent.height * 0.5
            horizontalAlignment: sm.undoOffered ? Text.AlignLeft : Text.AlignHCenter
            font.bold: true
            color: Theme.text
            text: sm.toast
        }
        ActionButton {
            visible: sm.undoOffered
            anchors.right: parent.right; anchors.rightMargin: parent.height * 0.12; anchors.verticalCenter: parent.verticalCenter
            width: parent.height * 2.0; height: parent.height * 0.76
            label: "UNDO"; highlight: true
            onClicked: { Layouts.undo(); sm.toastShow("Brought back"); if (sm.page === "items") sm.fill() }
        }
    }

    // ---------------------------------------------------------------- quick sheet (press and hold an item on the screen)
    Item {
        visible: sm.qsId !== "" && sm.shown
        anchors.fill: parent
        z: 6
        MouseArea { anchors.fill: parent; onClicked: sm.qsId = "" }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.5, sm.u * 1.1); height: qsCol.height + sm.gap * 3
            radius: sm.gap
            color: Theme.panel
            border.color: Theme.accent; border.width: 2
            MouseArea { anchors.fill: parent }
            Column {
                id: qsCol
                x: sm.gap * 1.5; y: sm.gap * 1.5
                width: parent.width - sm.gap * 3
                spacing: sm.gap * 0.6
                FitText {
                    width: parent.width; height: sm.u * 0.06
                    font.bold: true; color: Theme.accent
                    text: { var o = sm.qsId !== "" ? sm.findItem(sm.qsId) : null; return o ? (sm.wNames[o.type] || o.type).toUpperCase() : "" }
                }
                Repeater {
                    model: [{ a: "fwd", t: "BRING FORWARD" }, { a: "back", t: "SEND BACK" }, { a: "copy", t: "COPY LOOK" },
                            { a: "dup", t: "DUPLICATE" }, { a: "rm", t: "REMOVE" }]
                    delegate: ActionButton {
                        required property var modelData
                        width: qsCol.width; height: sm.u * 0.085
                        label: modelData.t
                        danger: modelData.a === "rm"
                        onClicked: sm.qsDo(modelData.a)
                    }
                }
                ActionButton { width: qsCol.width; height: sm.u * 0.085; label: "CLOSE"; onClicked: sm.qsId = "" }
            }
        }
    }
}
