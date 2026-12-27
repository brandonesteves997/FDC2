// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "Fonts.js" as Fonts
import FDC2Vis
import "PlayerDefaults.js" as PL

// The Music player: whatever is playing on the device (Music, mediastate.h), in nine styles (PlayerDefaults.js). Every part
// has its own place and can be moved, resized or left out in FDC2 Studio; pl_only makes the item one part on its own.
WidgetBase {
    id: w
    readonly property var cl: cfg.cluster || ({})
    function g(k) { return PL.get(cl, k) }
    readonly property bool inStudio: typeof Studio !== "undefined"
    readonly property bool canOpen: !inStudio && typeof Apps !== "undefined" && Apps.available
    // it listens only while it is on the screen
    readonly property bool listening: visible && (inStudio || Window.visibility !== Window.Hidden)
    onListeningChanged: listening ? Music.attach("" + w, inStudio) : Music.detach("" + w)
    Component.onCompleted: if (listening) Music.attach("" + w, inStudio)
    Component.onDestruction: Music.detach("" + w)

    readonly property color panel: pc("trayBg", Theme.card)
    // words that lie on a cover: a light theme's dark text turns white there, and the small text is stronger. Not when the
    // item has colours of its own. The cassette only has its names on the cover, its buttons lie below it.
    readonly property bool onCover: !ownColours && !empty && (g("back") === "blur" || Number(g("shade")) > 0)
    readonly property bool namesOnCover: onCover || (!ownColours && g("cover") === "tape" && has("cover") && !empty)
    function lum(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b }
    function overCover(c, there) { return there && lum(c) < 0.5 ? Qt.color("#FFFFFF") : c }
    function softer(there) {
        if (!there) return dimText
        var a = lum(dialText) < 0.5 ? Qt.rgba(0.8, 0.8, 0.8, 1) : dimText, b = overCover(dialText, true)
        return Qt.rgba((a.r + b.r * 1.6) / 2.6, (a.g + b.g * 1.6) / 2.6, (a.b + b.b * 1.6) / 2.6, 1)
    }
    readonly property color soft: softer(onCover)
    readonly property bool blocked: Music.status === "noaccess"            // Android has not let FDC2 see what is playing
    readonly property bool idle: Music.status !== "on"
    readonly property bool empty: blocked || (idle && (!Music.hasSong || g("idle") === "text"))      // nothing to show: say so
    readonly property bool dimmed: idle && !empty
    readonly property bool moving: Music.playing && !Config.reduceMotion && visible
    property color tone: g("covercol") && Music.hasColour && !empty ? Music.colour : accent
    Behavior on tone { ColorAnimation { duration: 400 } }
    function on(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55 ? "#101418" : "#FFFFFF" }
    function has(p) { return PL.shows(cl, p) }
    function clock(ms) { var s = Math.max(0, Math.floor(ms / 1000)), m = Math.floor(s / 60), h = Math.floor(m / 60)
                         return (h > 0 ? h + ":" + (m % 60 < 10 ? "0" : "") : "") + m % 60 + ":" + (s % 60 < 10 ? "0" : "") + s % 60 }
    readonly property real at: bar.held >= 0 ? bar.held * Music.length : Music.position       // while scrubbing: where the finger is
    readonly property int across: ({ left: Text.AlignLeft, centre: Text.AlignHCenter, right: Text.AlignRight })[g("align")]
    readonly property real cornerPx: Math.min(width, height) * 0.5 * Number(g("corner"))
    function openApp() {
        if (!canOpen) return
        if (blocked) { Apps.askPermission("music"); return }
        var p = Music.appToOpen(), a = p !== "" ? Apps.appByPkg(p) : null
        if (a && a.pkg) Apps.openInBox(a)
        else Apps.requestAppsMenu()
    }

    component Part: Item {
        property string part: ""
        property var r: PL.place(w.cl, part)
        visible: w.has(part)
        x: r[0] * w.width; y: r[1] * w.height; width: r[2] * w.width; height: r[3] * w.height
    }
    // a line of text: cut short with ... when it is too long, or (Scroll long names) run past once for each new song
    component Line: Part {
        id: line
        property string text: ""
        property color ink: w.overCover(w.dialText, w.onCover)
        property bool strong: false
        property int side: w.across
        property bool runs: false
        property bool whole: false               // never cut: made smaller instead (the times)
        clip: runs && t.implicitWidth > width
        MadeInk { x: t.x; width: t.width; height: t.height; cfg: w.cfg; piece: "letters"; mask: t }
        Text { font.family: Fonts.of(parent) || Qt.application.font.family;
            id: t
            readonly property bool long_: line.runs && implicitWidth > line.width && !Config.reduceMotion
            width: long_ ? implicitWidth : line.width; height: line.height
            text: line.text; color: line.ink; elide: long_ || line.whole ? Text.ElideNone : Text.ElideRight; fontSizeMode: line.whole ? Text.HorizontalFit : Text.FixedSize; minimumPixelSize: 4
            font.pixelSize: Math.max(8, line.height * 0.76); font.bold: line.strong
            verticalAlignment: Text.AlignVCenter; horizontalAlignment: long_ ? Text.AlignLeft : line.side
            onTextChanged: { run.stop(); x = 0; if (long_) run.restart() }
            onLong_Changed: { run.stop(); x = 0; if (long_) run.restart() }
            SequentialAnimation {
                id: run
                PauseAnimation { duration: 1800 }
                NumberAnimation { target: t; property: "x"; to: line.width - t.implicitWidth; duration: Math.max(600, (t.implicitWidth - line.width) * 22) }
                PauseAnimation { duration: 1800 }
                NumberAnimation { target: t; property: "x"; to: 0; duration: 500; easing.type: Easing.InOutQuad }
            }
        }
    }

    // ---- behind it all
    Rectangle { visible: (PL.only(w.cl) === "" || PL.only(w.cl) === "back") && w.g("back") === "panel"; anchors.fill: parent; radius: w.cornerPx; color: w.panel }
    CoverItem { visible: (PL.only(w.cl) === "" || PL.only(w.cl) === "back") && w.g("back") === "blur"; anchors.fill: parent; music: Music; blurred: true; corner: w.cornerPx; emptyColour: w.panel
                Rectangle { anchors.fill: parent; radius: w.cornerPx; color: Qt.rgba(0, 0, 0, 0.42) } }

    MadeOf { cfg: w.cfg; piece: "back"; anchors.fill: parent; enabled: false; radius: w.cornerPx; base: w.panel; opacity: PL.only(w.cl) === "" || PL.only(w.cl) === "back" ? 1 : 0 }

    // ---- the cover
    Part {
        id: coverBox
        part: "cover"
        opacity: w.dimmed ? 0.45 : 1
        readonly property string kind: w.g("cover")
        readonly property bool full: r[2] > 0.97 && r[3] > 0.97 && kind === "square"      // fills the widget: cropped, not a square in the middle
        Item {
            id: cover
            readonly property real s: Math.min(parent.width, parent.height)
            readonly property real tw: Math.min(parent.width, parent.height * 1.58)
            width: coverBox.full ? parent.width : coverBox.kind === "tape" ? tw : s
            height: coverBox.full ? parent.height : coverBox.kind === "tape" ? tw / 1.58 : s
            x: (parent.width - width) / 2 + slide; y: (parent.height - height) / 2 + drop
            property real slide: 0
            property real drop: 0                // pulled down: let go to like the song
            Behavior on drop { enabled: !swipe.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on slide { enabled: !swipe.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            CoverItem {                          // square, or round
                visible: coverBox.kind === "square" || coverBox.kind === "circle"
                anchors.fill: parent; music: w.empty ? null : Music
                corner: coverBox.kind === "circle" ? width / 2 : coverBox.full ? w.cornerPx : Math.min(width, height) * 0.5 * Number(w.g("corner"))
                emptyColour: Qt.lighter(w.panel, 1.35); noteColour: w.dimText
            }
            MadeOf { cfg: w.cfg; piece: "cover"; visible: on && (coverBox.kind === "square" || coverBox.kind === "circle"); z: 3; enabled: false; anchors.fill: parent; base: w.panel
                     radius: coverBox.kind === "circle" ? width / 2 : coverBox.full ? w.cornerPx : Math.min(width, height) * 0.5 * Number(w.g("corner")) }
            // darker, so what lies on it can be read: from the bottom on a big cover, all over on a round one
            Rectangle {
                id: shade
                visible: Number(w.g("shade")) > 0 && (coverBox.kind === "square" || coverBox.kind === "circle")
                anchors.fill: parent; radius: coverBox.kind === "circle" ? width / 2 : coverBox.full ? w.cornerPx : Math.min(width, height) * 0.5 * Number(w.g("corner"))
                readonly property real k: Number(w.g("shade"))
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(0, 0, 0, coverBox.kind === "circle" ? shade.k : 0) }
                    GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, coverBox.kind === "circle" ? shade.k : shade.k * 0.12) }
                    GradientStop { position: 0.68; color: Qt.rgba(0, 0, 0, shade.k * (coverBox.kind === "circle" ? 1 : 0.85)) }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, shade.k) }
                }
            }

            Item {                               // a record: the cover is its label
                visible: coverBox.kind === "vinyl"
                anchors.fill: parent
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"), R = width / 2, i
                        c.reset(); if (R < 4) return
                        c.fillStyle = "#0B0C0F"; c.beginPath(); c.arc(R, R, R, 0, 6.2832); c.fill()
                        c.lineWidth = Math.max(0.5, R * 0.006)
                        for (i = 0; i < 22; ++i) { c.strokeStyle = i % 6 === 5 ? "rgba(0,0,0,0.9)" : "rgba(255,255,255," + (0.05 + 0.03 * (i % 3)) + ")"; c.beginPath(); c.arc(R, R, R * (0.44 + i * 0.0245), 0, 6.2832); c.stroke() }
                        for (i = 0; i < 2; ++i) {                    // the light on the grooves stays still while the record turns
                            var a = -0.95 + i * Math.PI, gr = c.createRadialGradient(R, R, R * 0.4, R, R, R)
                            gr.addColorStop(0, "rgba(255,255,255,0.01)"); gr.addColorStop(0.5, "rgba(255,255,255,0.055)"); gr.addColorStop(1, "rgba(255,255,255,0.015)")
                            c.fillStyle = gr
                            for (var k = 0; k < 6; ++k) { c.beginPath(); c.moveTo(R, R); c.arc(R, R, R * 0.985, a - 0.34 + k * 0.06, a + 0.34 - k * 0.06); c.closePath(); c.fill() }
                        }
                    }
                }
                Item {
                    anchors.fill: parent
                    OnBeat { running: coverBox.visible && coverBox.kind === "vinyl" && w.moving && w.g("spin") === true; onTick: (dt) => parent.rotation = (parent.rotation + dt * 90) % 360 }
                    CoverItem { anchors.centerIn: parent; width: parent.width * 0.4; height: width; corner: width / 2; music: w.empty ? null : Music; emptyColour: Qt.darker(w.tone, 1.6); noteColour: w.dimText }
                }
                Rectangle { anchors.centerIn: parent; width: parent.width * 0.03; height: width; radius: width / 2; color: "#0B0C0F"; border.color: Qt.rgba(1, 1, 1, 0.35) }
                Item {                           // the arm: it moves in as the song goes on
                    id: arm
                    x: parent.width * 0.93; y: parent.height * 0.07; width: 1; height: parent.height * 0.62
                    transformOrigin: Item.Top
                    // the needle rests on the outer edge when the song starts and stops just short of the cover when it ends
                    readonly property real done: Music.length > 0 ? Math.max(0, Math.min(1, w.at / Music.length)) : 0.3
                    function angleAt(r) { var dx = 0.43, dy = 0.43, d2 = dx * dx + dy * dy, L = 0.62      // how far to turn for the needle to be r (of the record's width) from its middle
                                          return (Math.atan2(dx, dy) - Math.acos((d2 + L * L - r * r) / (2 * Math.sqrt(d2) * L))) * 180 / Math.PI }
                    // it only glides when it is lifted, put down or sent to another place in the song. The small steps while a song plays are
                    // just taken: a glide restarted four times a second never ends, and draws the whole screen again all the time
                    readonly property real want: !coverBox.visible || coverBox.kind !== "vinyl" ? 0 : Music.playing && !w.empty ? angleAt(0.485 - 0.235 * done) : -9
                    property bool glide: false
                    onWantChanged: { if (Math.abs(want - rotation) < 0.05) return; glide = Math.abs(want - rotation) > 1.5; rotation = want }
                    Component.onCompleted: rotation = want
                    Behavior on rotation { enabled: arm.glide && !Config.reduceMotion; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Rectangle { x: -width / 2; width: Math.max(2, cover.width * 0.018); height: parent.height; radius: width / 2; color: "#C9CED6" }
                    Rectangle { x: -width / 2; y: parent.height - height * 0.6; width: cover.width * 0.05; height: cover.width * 0.085; radius: width * 0.2; color: "#9AA1AB" }
                    Rectangle { x: -width / 2; y: -height / 2; width: cover.width * 0.1; height: width; radius: width / 2; color: "#5B616B"; border.color: "#C9CED6"; border.width: Math.max(1, width * 0.1) }
                }
            }

            Item {                               // a cassette: the cover is its label, the reels turn and the tape moves across
                id: tape
                visible: coverBox.kind === "tape"
                anchors.fill: parent
                readonly property real done: Math.round((Music.length > 0 && !w.empty ? w.at / Music.length : 0.3) * 200) / 200
                readonly property real u: width / 100
                Rectangle { anchors.fill: parent; radius: tape.u * 3.4; gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(w.panel, 1.75) } GradientStop { position: 1; color: Qt.lighter(w.panel, 1.15) } }
                            border.color: Qt.lighter(w.panel, 2.3); border.width: Math.max(1, tape.u * 0.4) }
                MadeOf { cfg: w.cfg; piece: "tape"; anchors.fill: parent; radius: tape.u * 3.4; base: Qt.lighter(w.panel, 1.45) }
                CoverItem { x: tape.u * 7; y: tape.u * 5; width: tape.u * 86; height: tape.u * 40; corner: tape.u * 2.2; music: w.empty ? null : Music; blurred: true; emptyColour: Qt.lighter(w.panel, 2)
                            Rectangle { anchors.fill: parent; radius: tape.u * 2.2; color: Qt.rgba(0, 0, 0, 0.34) } }
                Rectangle { x: tape.u * 7; y: tape.u * 37.4; width: tape.u * 86; height: tape.u * 1.5; color: w.tone }
                Rectangle {                      // the window, with the tape on both reels
                    id: win
                    x: tape.u * 23; y: tape.u * 20.5; width: tape.u * 54; height: tape.u * 15; radius: height / 2; color: "#0D0F13"; clip: true
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            readonly property real k: index === 0 ? 1 - tape.done : tape.done
                            width: tape.u * (15 + 21 * Math.sqrt(k)); height: width; radius: width / 2; color: "#3A2A22"; border.color: "#59433A"; border.width: Math.max(1, tape.u * 0.3)
                            x: tape.u * (index === 0 ? 7.5 : 46.5) - width / 2; y: win.height / 2 - height / 2
                        }
                    }
                }
                Repeater {
                    model: 2
                    Item {
                        required property int index
                        x: tape.u * (index === 0 ? 30.5 : 69.5) - width / 2; y: tape.u * 28 - height / 2; width: tape.u * 11; height: width
                        Rectangle { anchors.fill: parent; radius: width / 2; color: "#E9EBEE" }
                        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: width; radius: width / 2; color: "#0D0F13" }
                        Item {
                            anchors.fill: parent
                            OnBeat { running: tape.visible && w.moving && w.g("spin") === true; onTick: (dt) => parent.rotation = (parent.rotation + dt * 112) % 360 }
                            Repeater { model: 6
                                       Item { required property int index; anchors.fill: parent; rotation: index * 60
                                              Rectangle { x: parent.width / 2 - width / 2; y: parent.height * 0.17; width: parent.width * 0.09; height: parent.height * 0.13; color: "#E9EBEE" } } }
                        }
                    }
                }
                Canvas {                         // the bottom edge of the shell and its screws
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var c = getContext("2d"), u = tape.u; c.reset(); if (u <= 0) return
                        c.fillStyle = "rgba(0,0,0,0.28)"; c.beginPath(); c.moveTo(21 * u, height); c.lineTo(25 * u, height - 13 * u); c.lineTo(75 * u, height - 13 * u); c.lineTo(79 * u, height); c.closePath(); c.fill()
                        c.fillStyle = "rgba(0,0,0,0.55)"
                        ;[[33, 5], [43, 7.5], [57, 7.5], [67, 5]].forEach(function (h) { c.beginPath(); c.arc(h[0] * u, height - h[1] * u, 1.7 * u, 0, 6.2832); c.fill() })
                        ;[[3.6, 4], [96.4, 4], [3.6, height / u - 4], [96.4, height / u - 4]].forEach(function (h) { c.fillStyle = "rgba(255,255,255,0.35)"; c.beginPath(); c.arc(h[0] * u, h[1] * u, 1.1 * u, 0, 6.2832); c.fill() })
                    }
                }
            }
        }
        MouseArea {                              // tap: the music app; swipe: the next or the one before
            id: swipe
            anchors.fill: parent
            enabled: w.empty ? w.canOpen : (w.g("tapopen") && w.canOpen) || w.g("swipe")
            preventStealing: w.g("swipe")
            property real from: 0
            property real fromY: 0
            property string way: ""              // the finger goes sideways (next, the one before) or down (like it): settled as it sets off
            onPressed: (m) => { from = m.x; fromY = m.y; way = "" }
            onPositionChanged: (m) => {
                if (!w.g("swipe") || w.empty) return
                var dx = m.x - from, dy = m.y - fromY
                if (way === "" && Math.max(Math.abs(dx), Math.abs(dy)) > 10) way = dy > Math.abs(dx) ? "down" : "side"
                if (way === "side") cover.slide = Math.max(-width * 0.35, Math.min(width * 0.35, dx * 0.6))
                else if (way === "down") cover.drop = Math.max(0, Math.min(height * 0.3, dy * 0.6))
            }
            onReleased: (m) => {
                var d = m.x - from
                cover.slide = 0; cover.drop = 0
                if (way === "down") { if (m.y - fromY > height * 0.2) heart.show(Music.like()) }
                else if (w.g("swipe") && !w.empty && Math.abs(d) > width * 0.18) { d < 0 ? Music.next() : Music.previous() }
                else if (Math.abs(d) < 12 && (w.empty || w.g("tapopen"))) w.openApp()
            }
            onCanceled: { cover.slide = 0; cover.drop = 0 }
        }
        // the answer to a swipe down: a heart, or a grey one with words where the music app lets nobody else like its songs
        Item {
            id: heart
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.46; height: width; z: 5
            visible: opacity > 0.01; opacity: 0
            property bool can: true
            function show(what) { can = what !== "no"; pop.restart() }
            Rectangle { anchors.fill: parent; radius: width / 2; color: "#B8000000" }
            MenuIcon { anchors.centerIn: parent; width: parent.width * 0.62; height: width; name: "heart"; lineW: 2; color: heart.can ? "#FF4D6D" : "#9AA1AB" }
            Text { visible: !heart.can; anchors.top: parent.bottom; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; style: Text.Outline; styleColor: "#000000"
                   font.pixelSize: Math.max(11, heart.width * 0.17); font.bold: true; color: "#FFFFFF"; text: "Not from here" }
            SequentialAnimation {
                id: pop
                ParallelAnimation {
                    NumberAnimation { target: heart; property: "opacity"; to: 1; duration: Config.reduceMotion ? 0 : 120 }
                    NumberAnimation { target: heart; property: "scale"; from: Config.reduceMotion ? 1 : 0.5; to: 1; duration: Config.reduceMotion ? 0 : 260; easing.type: Easing.OutBack }
                }
                PauseAnimation { duration: heart.can ? 700 : 1800 }
                NumberAnimation { target: heart; property: "opacity"; to: 0; duration: Config.reduceMotion ? 0 : 220 }
            }
        }
    }

    // ---- the scrub bar: the Volume widget's designs
    Part {
        part: "bar"
        visible: w.has("bar") && !w.empty
        opacity: w.dimmed ? 0.45 : 1
        LevelView {
            id: bar
            cfg: w.cfg
            anchors.fill: parent
            style: w.g("bar"); value: Music.length > 0 ? Music.position / Music.length : 0; off: w.dimmed; smooth_: false
            up: !round && height > width * 1.25
            slim: 1                                // as thick as its own box says
            fill: w.tone; track: w.dimColor; knob: w.needle; dimInk: w.dimText
            thickK: Math.min(1, Number(w.g("thick"))) * (style === "bar" ? 0.55 : 1); corner: 1; glow: Number(w.g("glow")); glowInk: "" + w.pc("glow", ""); gap: Number(w.g("gap")); segs: Number(w.g("segs")); handle: PL.barUses(w.cl, "handle") ? w.g("handle") : "none"
            movable: Music.canSeek && !w.idle; rimOnly: true
            grab: Math.min(w.height, w.width) * 0.12
            onDropped: (v) => Music.seek(v * Music.length)
        }
    }

    // ---- the words
    Line { part: "title"; strong: true; ink: w.overCover(w.dialText, w.namesOnCover); runs: w.g("scroll"); opacity: w.dimmed ? 0.6 : 1; text: w.empty ? (w.blocked ? "Music player" : "Nothing playing") : Music.title }
    Line { part: "artist"; ink: w.softer(w.namesOnCover); runs: w.g("scroll"); opacity: w.dimmed ? 0.6 : 1
           text: w.empty ? (w.blocked ? "Not allowed yet" : "")
                 : w.g("line2") === "album" && Music.album !== "" ? Music.album : w.g("line2") === "both" && Music.album !== "" ? Music.artist + ", " + Music.album : Music.artist }
    Line { part: "now"; whole: true; ink: w.soft; side: PL.only(w.cl) !== "" ? w.across : Text.AlignLeft; visible: w.has(part) && !w.empty; opacity: w.dimmed ? 0.6 : 1; text: w.clock(w.at) }
    Line { part: "total"; whole: true; ink: w.soft; side: PL.only(w.cl) !== "" ? w.across : Text.AlignRight; visible: w.has(part) && !w.empty; opacity: w.dimmed ? 0.6 : 1
           text: Music.length <= 0 ? "" : w.g("remain") ? "-" + w.clock(Music.length - w.at) : w.clock(Music.length) }
    Part {
        part: "app"
        visible: w.has(part) && !w.empty && Music.app !== ""
        opacity: w.dimmed ? 0.6 : 1
        Row {
            height: parent.height; spacing: height * 0.35
            x: w.across === Text.AlignRight ? parent.width - width : w.across === Text.AlignHCenter ? (parent.width - width) / 2 : 0
            Image { id: ic; height: parent.height; width: height; fillMode: Image.PreserveAspectFit; sourceSize.height: 128
                    readonly property var a: w.canOpen ? Apps.appByPkg(Music.pkg) : null
                    source: a && a.icon ? a.icon : ""; visible: source != "" }
            MenuIcon { visible: !ic.visible; height: parent.height; width: height; name: "note"; color: w.soft }
            Text { font.family: Fonts.of(parent) || Qt.application.font.family; height: parent.height; verticalAlignment: Text.AlignVCenter; font.pixelSize: Math.max(8, height * 0.72); color: w.soft; text: Music.app
                   elide: Text.ElideRight; width: Math.min(implicitWidth, w.width * PL.place(w.cl, "app")[2] - height * 1.35) }
        }
    }

    // ---- the buttons
    component Btn: Part {
        id: b
        property string icon: ""
        property string name: ""
        property bool main: false
        property bool open: false
        signal pressed1()
        KeyButton {
            anchors.centerIn: parent
            width: b.open ? parent.width : Math.min(parent.width, parent.height); height: b.open ? parent.height : width
            icon: b.open ? "" : b.icon; label: b.open ? (w.blocked ? "Allow" : "Open music") : ""; name: b.name
            cfg: w.cfg; look: b.main || b.open ? w.g("play") : w.g("look"); iconK: look === "plain" ? 0.86 : 0.52
            fill: b.main || b.open ? w.tone : w.dimColor; accent: w.tone; corner: 1
            ink: (b.main || b.open) && w.g("play") === "fill" ? w.on(w.tone) : w.overCover(w.textColor, w.onCover)
            onPressed1: b.pressed1()
        }
    }
    Btn { part: "prev"; icon: "mprev"; name: "Previous song"; visible: w.has(part) && !w.empty; opacity: w.dimmed ? 0.45 : 1; onPressed1: Music.previous() }
    Btn { part: "next"; icon: "mnext"; name: "Next song"; visible: w.has(part) && !w.empty; opacity: w.dimmed ? 0.45 : 1; onPressed1: Music.next() }
    // with nothing to play it becomes the button that opens the music app, across the room of all three
    Btn {
        part: "play"; main: true
        open: w.empty
        r: { var p = PL.place(w.cl, "play"); if (!open || PL.only(w.cl) !== "") return p
             var a = PL.place(w.cl, "prev"), c = PL.place(w.cl, "next"), x0 = Math.min(p[0], w.has("prev") ? a[0] : 1), x1 = Math.max(p[0] + p[2], w.has("next") ? c[0] + c[2] : 0)
             return [x0, p[1] + p[3] * 0.12, x1 - x0, p[3] * 0.76] }
        icon: Music.playing ? "mpause" : "mplay"; name: open ? (w.blocked ? "Allow FDC2 to see what is playing" : "Open music") : Music.playing ? "Pause" : "Play"
        onPressed1: open ? w.openApp() : Music.toggle()
    }
}
