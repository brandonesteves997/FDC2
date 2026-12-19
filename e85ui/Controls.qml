import QtQuick

// Control sets: roof, windows, volume, brightness, climate, Android.
// cfg.cluster = { group: roof | window | volume | bright | climate | camera | android,
//                 variant: full (every button) | single (one button) | menu (one button that opens the full set),
//                 look: oem | glass | pill | retro }
// S3n: group "apps": app buttons (Android app). appCount buttons (1 .. 8, 4 by default); appShow "last" (the last apps
// opened in the app window, the one showing first) or "fav" (favourites: each button's app is picked on the device by
// tapping its plus; hold a favourite to change or remove it). The app's own icon sits in the set's button style.
// Buttons that carry a value (volume, brightness, temperature, fan) open a slider when pressed.
// The slider opens beside the buttons (oem, pill) or the button grows into the slider (glass, retro).
WidgetBase {
    id: c
    readonly property var cl: cfg.cluster || ({})
    readonly property string group: cl.group || "roof"
    readonly property string variant: cl.variant || "full"
    readonly property string look: cl.look || "oem"
    readonly property bool grow: look === "glass" || look === "retro"        // slider style belongs to the set

    property bool menuOpen: false          // "menu" variant: the full set is showing
    property string slider: ""             // key of the control whose slider is open
    property bool wDown: false             // single window button: next press lowers
    readonly property bool showFull: variant === "full" || (variant === "menu" && menuOpen)

    // ---------------------------------------------------------------- what each set contains
    readonly property var fullKeys: ({
        roof: ["ropen", "rclose"],
        window: ["wdu", "wdd", "wpu", "wpd"],
        volume: ["vmute", "vvol", "vsrc"],
        bright: ["bday", "bri", "bnight"],
        climate: ["ctemp", "cfan", "cac", "crecirc", "cdef"],
        camera: ["cam"],                    // S3: show the rear camera without reverse
        android: ["aback", "ahome", "arecent", "aexit"],      // Android app: drive the theme's app window
        apps: appKeys })
    readonly property var appKeys: { var a = []; for (var i = 1; i <= Math.max(1, Math.min(8, Number(cl.appCount || 4))); ++i) a.push("app" + i); return a }
    readonly property bool favMode: (cl.appShow || "last") === "fav"
    property string holdKey: ""            // a favourite held: Change / Remove showing on it
    function isApp(k) { return k.indexOf("app") === 0 && k.length <= 5 && k !== "apps" }
    function appSlot(k) { return parseInt(k.substring(3)) - 1 }
    // the app a button shows ({} = none yet)
    function appOf(k) {
        if (typeof Apps === "undefined" || !Apps.available) return ({})
        var i = appSlot(k)
        if (!favMode) return Apps.recentApps[i] || ({})
        var l = Apps.favourites[c.cfg.id || ""] || []
        var f = l[i] || ({})
        if (!f.pkg) return ({})
        var a = Apps.appByPkg(f.pkg)
        return a.pkg ? a : f
    }
    readonly property var mainKey: ({ roof: "rtoggle", window: "wtoggle", volume: "vvol", bright: "bri", climate: "ctemp", camera: "cam", android: "aback", apps: "app1" })
    readonly property var groupIcon: ({ roof: "roof", window: "window", volume: "speaker", bright: "sun", climate: "fan", camera: "camera", android: "home", apps: "carplay" })
    readonly property var groupName: ({ roof: "ROOF", window: "WINDOWS", volume: "VOLUME", bright: "BRIGHTNESS", climate: "CLIMATE", camera: "CAMERA", android: "ANDROID", apps: "APPS" })
    readonly property bool topOpen: Vehicle.top === 1 || Vehicle.top === 2
    // S3k: buttons that are not in any standard set but can be added in the Studio's Button setup
    readonly property var knownKeys: { var a = ["rtoggle", "wtoggle", "afull"]; for (var g in fullKeys) a = a.concat(fullKeys[g]); return a }

    readonly property var keys: {
        if (showFull) {
            // S3k: the theme can set its own buttons (cluster.buttons: any buttons, from any set, in its order)
            var own = (group !== "apps" && cl.buttons && cl.buttons.length) ? cl.buttons.filter(function (x) { return c.knownKeys.indexOf(x) >= 0 }) : []
            var k = own.length ? own : (fullKeys[group] || []).slice()
            if (variant === "menu") k.push("close")
            return k
        }
        // S3g: a single button can be any button of its set (cl.button); the set's main action by default
        if (variant === "single" && cl.button && (fullKeys[group] || []).concat([mainKey[group]]).indexOf(cl.button) >= 0) return [cl.button]
        return [ variant === "menu" ? "menu" : mainKey[group] ]
    }

    function isSlider(k) { return k === "vvol" || k === "bri" || k === "ctemp" || k === "cfan" }
    function icon(k) {
        switch (k) {
        case "ropen": case "rclose": case "rtoggle": return "roof"
        case "wdu": case "wdd": case "wpu": case "wpd": case "wtoggle": return "window"
        case "vmute": return Audio.muted ? "mute" : "speaker"
        case "vvol": return Audio.muted ? "mute" : "speaker"
        case "vsrc": return "music"
        case "bday": case "bri": return "sun"
        case "bnight": return "moon"
        case "ctemp": return "coolant"
        case "cfan": return "fan"
        case "cac": return "snow"
        case "crecirc": return "recirc"
        case "cdef": return "defrost"
        case "cam": return "camera"
        case "aback": return "back"
        case "ahome": return "home"
        case "arecent": return "recent"
        case "aexit": return "exithu"
        case "afull": return "fullscr"
        case "menu": return groupIcon[group]
        case "close": return "close"
        }
        if (isApp(k)) return favMode && !appOf(k).pkg ? "plus" : "carplay"
        return "active"
    }
    function label(k) {
        switch (k) {
        case "ropen": return "OPEN"
        case "rclose": return "CLOSE"
        case "rtoggle": return topOpen ? "CLOSE ROOF" : "OPEN ROOF"
        case "wdu": return "DRIVER ▲"
        case "wdd": return "DRIVER ▼"
        case "wpu": return "PASS ▲"
        case "wpd": return "PASS ▼"
        case "wtoggle": return wDown ? "WINDOWS UP" : "WINDOWS DOWN"
        case "vmute": return Audio.muted ? "MUTED" : "MUTE"
        case "vvol": return "VOLUME"
        case "vsrc": return Audio.sourceName
        case "bday": return "DAY"
        case "bnight": return "NIGHT"
        case "bri": return "BRIGHTNESS"
        case "ctemp": return "TEMP"
        case "cfan": return "FAN"
        case "cac": return "A/C"
        case "crecirc": return "RECIRC"
        case "cdef": return "DEFROST"
        case "cam": return Config.cameraManual ? "CAMERA OFF" : "CAMERA"
        case "aback": return "BACK"
        case "ahome": return "HOME"
        case "arecent": return "RECENT"
        case "aexit": return "HEAD UNIT"
        case "afull": return "FULL SCREEN"
        case "menu": return groupName[group]
        case "close": return "CLOSE"
        }
        if (isApp(k)) { var a = appOf(k); return a.label ? String(a.label).toUpperCase() : (favMode ? "ADD APP" : "") }
        return ""
    }
    function isOn(k) {
        switch (k) {
        case "vmute": return Audio.muted
        case "bday": return Config.brightness >= 0.95
        case "bnight": return Config.brightness <= 0.4
        case "cac": return Config.climateAc
        case "crecirc": return Config.climateRecirc
        case "cdef": return Config.climateDefrost
        case "cam": return Config.cameraManual
        }
        return false
    }
    // slider helpers: value 0..1, text, setter
    function sVal(k) {
        switch (k) {
        case "vvol": return Audio.volume / 100
        case "bri": return (Config.brightness - 0.15) / 0.85
        case "ctemp": return (Config.climateTemp - 16) / 12
        case "cfan": return Config.climateFan / 7
        }
        return 0
    }
    function sTxt(k) {
        switch (k) {
        case "vvol": return Audio.muted ? "MUTED" : Audio.volume + "%"
        case "bri": return Math.round(Config.brightness * 100) + "%"
        case "ctemp": return Config.climateTemp.toFixed(1) + "°C"
        case "cfan": return "Fan " + Config.climateFan
        }
        return ""
    }
    function sSet(k, x) {
        var v
        if (k === "vvol") Audio.setVolume(Math.round(x * 100))
        else if (k === "bri") Config.setBrightness(0.15 + x * 0.85)
        else if (k === "ctemp") { v = Math.round((16 + x * 12) * 2) / 2; Config.setClimate("temp", v); Commands.climate("temp", v) }
        else if (k === "cfan") { v = Math.round(x * 7); Config.setClimate("fan", v); Commands.climate("fan", v) }
    }
    function fire(k) {
        touch()
        switch (k) {
        case "ropen": Commands.roof(true); break
        case "rclose": Commands.roof(false); break
        case "rtoggle": Commands.roof(!topOpen); break
        case "wdu": Commands.window(1, 1); break
        case "wdd": Commands.window(1, 2); break
        case "wpu": Commands.window(2, 1); break
        case "wpd": Commands.window(2, 2); break
        case "wtoggle": Commands.window(1, wDown ? 1 : 2); Commands.window(2, wDown ? 1 : 2); wDown = !wDown; break
        case "vmute": Audio.toggleMute(); break
        case "vsrc": Audio.nextSource(); break
        case "bday": Config.setBrightness(1.0); break
        case "bnight": Config.setBrightness(0.35); break
        case "cac": Config.setClimate("ac", !Config.climateAc); Commands.climate("ac", Config.climateAc); break
        case "crecirc": Config.setClimate("recirc", !Config.climateRecirc); Commands.climate("recirc", Config.climateRecirc); break
        case "cdef": Config.setClimate("defrost", !Config.climateDefrost); Commands.climate("defrost", Config.climateDefrost); break
        case "cam": Config.toggleCamera(); break
        case "aback": android("back"); break
        case "ahome": android("home"); break
        case "arecent": android("recent"); break
        case "aexit": android("exit"); break
        case "afull": android("full"); break
        default:
            if (isApp(k)) {
                if (holdKey !== "") { holdKey = ""; return }
                var ap = appOf(k)
                if (ap.pkg) Apps.openInBox(ap)
                else if (favMode && typeof Apps !== "undefined" && Apps.available) Apps.requestFavourite(c.cfg.id || "", appSlot(k))
            }
            break
        case "menu": menuOpen = true; break
        case "close": menuOpen = false; slider = ""; break
        }
    }
    // Android buttons: Back (the app in the app window), Home (the window's app list), Recent (the app before),
    // Head unit (the head unit's own home screen). Only the Android app acts on them (Apps.available).
    function android(what) {
        if (typeof Apps === "undefined" || !Apps.available) return
        var e = Apps.navigate(what)
        if (e !== "") console.log("Android button " + what + ": " + e)
    }
    function press(k) {
        if (isSlider(k)) { touch(); slider = (slider === k) ? "" : k; return }
        slider = ""
        fire(k)
    }
    // a menu or slider closes itself a few seconds after the last touch
    function touch() { idle.restart() }
    Timer {
        id: idle
        interval: 6000
        onTriggered: { c.slider = ""; if (c.variant === "menu") c.menuOpen = false }
    }
    onVariantChanged: { menuOpen = false; slider = "" }
    onGroupChanged: { menuOpen = false; slider = "" }

    // ---------------------------------------------------------------- button
    component Btn: Item {
        id: b
        property string k: ""
        property real valueNow: -1
        readonly property bool on: c.isOn(k) || c.slider === k
        readonly property bool down: ma.pressed
        readonly property bool hot: down || on || (c.cfg.hot === true && c.keys.length > 0 && c.keys[0] === k)     // hot: colour-picker preview shows the lit state
        readonly property color fg: hot ? Theme.onAccent : c.textColor
        readonly property string valueText: c.isSlider(k) ? c.sTxt(k) : ""
        readonly property string shown: c.look === "glass" ? valueText : (valueText !== "" ? c.label(k) + "  " + valueText : c.label(k))
        readonly property bool wide: c.look === "pill"

        // The plate and the icon are drawn on canvases. When the screen lays itself out (the Test tab, the car, the
        // Android app), a canvas resized while the layout settles could stop drawing for good, leaving only the text:
        // so they are made afresh once the button's size has settled.
        readonly property string sizeKey: Math.round(width) + "x" + Math.round(height)
        onSizeKeyChanged: remake.restart()
        Timer { id: remake; interval: 120; onTriggered: { plateL.active = false; plateL.active = true } }
        Loader {
            id: plateL
            anchors.fill: parent
            sourceComponent: Item {
                ShapeCard {
                    visible: c.look === "oem"
                    anchors.fill: parent
                    shape: "notch"
                    fill: b.hot ? c.accent : Theme.button
                    stroke: b.hot ? Qt.lighter(c.accent, 1.3) : Theme.outline
                    strokeW: b.hot ? 1.6 : 1
                }
            }
        }
        Rectangle {
            visible: c.look !== "oem"
            anchors.fill: parent
            radius: c.look === "glass" ? Math.min(width, height) / 2 : (c.look === "pill" ? height / 2 : Math.min(width, height) * 0.1)
            color: b.hot ? c.accent : Theme.button
            border.color: c.look === "retro" ? c.textColor : (b.hot ? Qt.lighter(c.accent, 1.3) : Theme.outline)
            border.width: c.look === "retro" ? Math.max(2, Math.min(width, height) * 0.05) : (c.look === "glass" && b.on ? 3 : 1)
        }
        // S3n: an app button: the app's own icon
        readonly property var app: c.isApp(k) ? c.appOf(k) : ({})
        readonly property bool appIcon: !!(app.icon)
        opacity: c.isApp(k) && !c.favMode && !app.pkg && typeof Apps !== "undefined" && Apps.available ? 0.4 : 1   // a Last button with no app yet
        Item {
            id: ico
            readonly property bool txt: b.shown !== ""
            width: b.wide ? parent.height * 0.5 : Math.min(parent.width, parent.height) * (txt ? 0.42 : 0.5); height: width
            x: b.wide ? parent.height * 0.32 : (parent.width - width) / 2
            y: b.wide ? (parent.height - height) / 2 : (txt ? parent.height * 0.12 : (parent.height - height) / 2)
            Loader {
                id: icoL
                anchors.fill: parent
                sourceComponent: MenuIcon { name: c.icon(b.k); color: b.fg; lineW: 2.4 }
                visible: !b.appIcon
            }
            Image {
                visible: b.appIcon
                anchors.fill: parent
                source: b.appIcon ? "file://" + b.app.icon : ""
                sourceSize.width: 128; sourceSize.height: 128
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            Connections { target: remake; function onTriggered() { icoL.active = false; icoL.active = true } }
        }
        FitText {
            visible: b.shown !== ""
            x: b.wide ? ico.x + ico.width + parent.height * 0.18 : parent.width * 0.06
            y: b.wide ? parent.height * 0.2 : ico.y + ico.height + parent.height * 0.03
            width: b.wide ? parent.width - x - parent.height * 0.3 : parent.width * 0.88
            height: b.wide ? parent.height * 0.6 : parent.height * 0.22
            horizontalAlignment: b.wide ? Text.AlignLeft : Text.AlignHCenter
            font.bold: true
            color: b.fg
            text: b.shown
        }
        MouseArea {
            id: ma; anchors.fill: parent; onPressed: c.touch(); onClicked: c.press(b.k)
            // S3n: hold a favourite app button: Change / Remove
            onPressAndHold: if (c.isApp(b.k) && c.favMode && b.app.pkg) c.holdKey = b.k
        }
        Row {                                   // Change / Remove on a held favourite
            visible: c.holdKey === b.k
            anchors.fill: parent
            z: 5
            Repeater {
                model: ["CHANGE", "REMOVE"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    width: b.width / 2; height: b.height
                    color: index === 0 ? c.accent : Theme.button
                    border.color: Theme.outline; border.width: 1
                    FitText { anchors.fill: parent; anchors.margins: parent.height * 0.25; horizontalAlignment: Text.AlignHCenter
                              text: modelData; font.bold: true; color: index === 0 ? Theme.onAccent : c.textColor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            var slot = c.appSlot(b.k), id = c.cfg.id || ""
                            c.holdKey = ""
                            if (index === 0) Apps.requestFavourite(id, slot)
                            else Apps.removeFavourite(id, slot)
                        }
                    }
                }
            }
        }
    }
    Timer { interval: 5000; running: c.holdKey !== ""; onTriggered: c.holdKey = "" }

    // ---------------------------------------------------------------- slider bar (look-specific)
    component Fader: Item {
        id: f
        property real value: 0
        signal moved(real v)
        readonly property real th: c.look === "oem" ? height * 0.14 : (c.look === "retro" ? height * 0.34 : height * 0.5)
        Rectangle {
            id: trk
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: f.th
            radius: c.look === "retro" ? 2 : height / 2
            color: c.dimColor
            border.color: Theme.outline; border.width: 1
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, f.value * parent.width); height: f.th
            radius: c.look === "retro" ? 2 : height / 2
            color: c.accent
        }
        Repeater {                                              // fader ticks (retro)
            model: c.look === "retro" ? 11 : 0
            delegate: Rectangle {
                required property int index
                x: index / 10 * (f.width - width); y: f.height * 0.05
                width: 2; height: f.height * (index % 5 === 0 ? 0.2 : 0.12)
                color: c.dimText
            }
        }
        Rectangle {
            width: c.look === "retro" ? f.height * 0.45 : f.height * (c.look === "oem" ? 0.5 : 0.8)
            height: c.look === "retro" ? f.height * 0.9 : (c.look === "oem" ? width : f.height * 0.8)
            radius: c.look === "retro" ? 3 : width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(1, f.value)) * (f.width - width)
            color: "#FFFFFF"
            border.color: c.accent; border.width: Math.max(2, f.height * 0.06)
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            function pick(mx) { c.touch(); f.moved(Math.max(0, Math.min(1, mx / width))) }
            onPressed: (m) => pick(m.x)
            onPositionChanged: (m) => pick(m.x)
        }
    }

    // ---------------------------------------------------------------- layout
    readonly property bool sliderOpen: slider !== ""
    readonly property real gridW: sliderOpen && !grow ? Math.min(width * 0.34, height * 1.4) : width

    Item {                                                       // the buttons
        id: gridBox
        width: c.gridW; height: parent.height
        opacity: c.sliderOpen && c.grow ? 0 : 1
        visible: opacity > 0.01
        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        readonly property int n: c.keys.length
        readonly property int cols: Math.max(1, Math.min(n, Math.round(Math.sqrt(n * width / Math.max(1, height)))))
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real gap: Math.min(width, height) * 0.04
        readonly property real cw: (width - (cols - 1) * gap) / cols
        readonly property real ch: (height - (rows - 1) * gap) / rows
        Repeater {
            model: c.keys
            delegate: Btn {
                required property string modelData
                required property int index
                k: modelData
                x: (index % gridBox.cols) * (gridBox.cw + gridBox.gap)
                y: Math.floor(index / gridBox.cols) * (gridBox.ch + gridBox.gap)
                width: gridBox.cw; height: gridBox.ch
                Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
        }
    }

    Item {                                                       // the slider panel
        id: panel
        x: c.sliderOpen ? (c.grow ? 0 : c.gridW + gridBox.gap) : c.width
        width: c.grow ? c.width : Math.max(1, c.width - c.gridW - gridBox.gap)
        height: parent.height
        visible: x < c.width - 1
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        readonly property real bs: c.grow ? Math.min(height, width * 0.4) : 0
        readonly property real x0: c.grow ? bs + height * 0.08 : height * 0.05
        Btn {                                                    // grow style: the pressed button becomes the head of the slider; tap it to close
            visible: c.grow
            k: c.slider
            width: panel.bs; height: panel.bs
            anchors.verticalCenter: parent.verticalCenter
        }
        FitText {
            x: panel.x0
            width: parent.width - x; height: parent.height * 0.26
            y: parent.height * 0.08
            font.bold: true
            color: c.textColor
            text: c.label(c.slider) + "   " + c.sTxt(c.slider)
        }
        Fader {
            x: panel.x0
            width: parent.width - x - panel.height * 0.05
            y: parent.height * 0.42; height: parent.height * 0.5
            value: c.sVal(c.slider)
            onMoved: (v) => c.sSet(c.slider, v)
        }
    }
}
