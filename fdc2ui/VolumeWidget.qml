// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "VolDefaults.js" as VL

// The volume: nine styles (VolDefaults.js), drag or turn it, with mute, - and + and the number where wanted. In the Android
// app it is Android's own media volume (what Maps, Spotify and FDC2 play at); on FDC2 OS the sound mixer (Audio). In the
// Studio it moves a pretend level, never the PC's.
WidgetBase {
    id: w
    readonly property var cl: cfg.cluster || ({})
    function g(k) { return VL.get(cl, k) }
    readonly property string style: g("style")
    readonly property bool round: VL.round(cl)

    // ---- the level
    readonly property bool pretend: typeof Studio !== "undefined"
    readonly property bool android: !pretend && typeof Apps !== "undefined" && Apps.available
    property int demoVol: 60
    property bool demoMuted: false
    // the Studio: turned up for two seconds when "Change colour when loud" is switched, so it can be seen
    readonly property bool loudOn: g("loud") === true
    property bool ready_: false
    onLoudOnChanged: if (pretend && ready_) loudShow.restart()
    Timer { id: loudShow; interval: 2000 }
    Timer { interval: 300; running: w.pretend; onTriggered: w.ready_ = true }
    readonly property int vol: pretend ? (loudShow.running ? loudest : demoVol) : android ? Apps.volume : Audio.volume
    readonly property bool muted: pretend ? demoMuted : android ? Apps.volumeMuted : Audio.muted
    readonly property int loudest: Math.max(10, Number(g("max")))              // the loudest it goes: the full end of the scale
    function setVol(v) {
        v = Math.max(0, Math.min(loudest, Math.round(v)))
        if (pretend) { demoVol = v; demoMuted = false }
        else if (android) Apps.setVolumePercent(v)
        else Audio.setVolume(v)
    }
    function nudge(dir) {
        var was = vol
        setVol(was + dir * Number(g("step")))
        // Android has only about 15 levels: a small step that rounds to the same one still moves by one
        if (android && Apps.volume === was && (dir < 0 ? was > 0 : was < loudest)) Apps.nudgeVolume(dir)
    }
    function toggleMute() { if (pretend) demoMuted = !demoMuted; else if (android) Apps.toggleVolumeMute(); else Audio.toggleMute() }
    // the head unit's own buttons and other apps change Android's volume too
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: w.android && w.visible && lev.held < 0; onTriggered: Apps.refreshVolume() }
    // while dragging, the volume is set at most 12 times a second
    Timer { id: push; interval: 80; onTriggered: if (lev.held >= 0) w.setVol(lev.held * w.loudest) }

    // ---- where everything goes: one line of parts along the widget; a knob or ring in a tall box has its buttons under it
    readonly property bool flat: round || g("dir") === "auto" ? width >= height * 1.25 : g("dir") === "flat"
    readonly property bool inside: style === "bar"                         // the icon and number sit in the bar itself
    readonly property bool numIn: inside || round || style === "buttons"
    readonly property bool srcOn: g("src") && !android
    readonly property var parts: {
        var a = [], n = g("num") !== "off" && !numIn
        if (flat || round) { if (g("mute") && !inside) a.push("mute"); if (g("pm")) a.push("minus"); a.push("level"); if (g("pm")) a.push("plus"); if (n) a.push("num"); if (srcOn) a.push("src") }
        else { if (n) a.push("num"); if (g("pm")) a.push("plus"); a.push("level"); if (g("pm")) a.push("minus"); if (g("mute") && !inside) a.push("mute"); if (srcOn) a.push("src") }
        return a
    }
    readonly property bool under: round && !flat && parts.length > 1
    readonly property var wide: ({ mute: 1, minus: 1, plus: 1, num: flat || round ? 1.25 : 0.75, src: flat || round ? 1.9 : 0.75 })
    readonly property real sum: { var t = 0; parts.forEach(function (p) { if (p !== "level") t += w.wide[p] + 0.2 }); return t }
    readonly property real along: flat || under ? width : height
    readonly property real across: flat ? height : width
    // the buttons never take more than about half the length
    readonly property real bs: under ? Math.min(height * 0.24, width / Math.max(1, sum)) : Math.min(across * (round ? 0.5 : 0.82), along * (style === "buttons" ? 0.66 : flat ? 0.5 : 0.62) / Math.max(1, sum), along * (flat ? 0.16 : 0.2))
    readonly property string only: cl.only || ""                             // one piece on its own (Split into separate items)
    readonly property var at: cl.vl_at || ({})                                 // pieces that were moved: { piece: [x, y, w, h] }
    function own(p) { var a = at[p]; return a && a.length === 4 ? Qt.rect(a[0] * width, a[1] * height, a[2] * width, a[3] * height) : null }
    function shown_(p) { return only === "" || only === p }
    function partRects() {
        var out = [], names = { level: style === "buttons" ? "Number" : round ? "Knob" : "Bar", mute: "Mute", minus: "Quieter", plus: "Louder", num: "Number", src: "Source" }
        function add(k, r) { if (shown_(k)) out.push({ key: k, label: names[k], r: [r.x / width, r.y / height, r.width / width, r.height / height] }) }
        parts.forEach(function (p) {
            var b = box(p)
            if (p === "level" && !round && style !== "buttons" && !own(p)) {       // the bar itself, not the room round it
                var t = Math.min(lev.up ? b.width : b.height, lev.thick * (g("marks") ? 1.6 : 1.1))
                b = lev.up ? Qt.rect(b.x + (b.width - t) / 2, b.y, t, b.height) : Qt.rect(b.x, b.y + (b.height - t) / 2, b.width, t)
            }
            add(p, b)
        })
        if (inside && g("mute")) add("mute", Qt.rect(barKey.x, barKey.y, barKey.width, barKey.height))
        if (inside && g("num") !== "off") add("num", Qt.rect(barNum.x, barNum.y, barNum.width, barNum.height))
        return out
    }
    function box(p) {
        var o = own(p)
        if (o) return o
        if (under) {
            var lh = Math.min(width, height - bs * 1.12), y0 = (height - lh - bs * 1.12) / 2
            if (p === "level") return Qt.rect(0, y0, width, lh)
            var x = (width - (sum - 0.2) * bs) / 2
            for (var i = 0; i < parts.length && parts[i] !== p; ++i) if (parts[i] !== "level") x += (wide[parts[i]] + 0.2) * bs
            return Qt.rect(x, y0 + lh + bs * 0.12, wide[p] * bs, bs)
        }
        var len = along - sum * bs
        if (round) len = Math.min(len, across)
        var at = (along - len - sum * bs) / 2
        for (var j = 0; j < parts.length && parts[j] !== p; ++j) at += parts[j] === "level" ? len + 0.2 * bs : (wide[parts[j]] + 0.2) * bs
        var l = p === "level" ? len : wide[p] * bs, t = p === "level" ? across : ((p === "src" || p === "num") && !flat ? Math.min(across, bs * 2) : bs)
        return flat ? Qt.rect(at, (height - t) / 2, l, t) : Qt.rect((width - t) / 2, at, t, l)
    }
    // black or white, whichever reads better on a colour
    function on(c) { return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55 ? "#101418" : "#FFFFFF" }
    readonly property string words: muted ? "Off" : vol + (g("num") === "pct" ? "%" : "")
    readonly property string icon: muted || vol === 0 ? "mute" : vol < 45 ? "speakerlow" : "speaker"

    // ---- the level itself
    LevelView {
        id: lev
        visible: w.shown_("level")
        readonly property rect b: w.box("level")
        x: b.x; y: b.y; width: b.width; height: b.height
        cfg: w.cfg; style: w.style; value: w.vol / w.loudest; off: w.muted; up: !w.flat && !w.round && w.style !== "buttons"
        fill: w.accent; track: w.dimColor; knob: w.needle; dimInk: w.dimText; loud: w.redZone
        thickK: Number(w.g("thick")); corner: Number(w.g("round")); glow: Number(w.g("glow")); glowInk: "" + w.pc("glow", ""); gap: Number(w.g("gap")); segs: Number(w.g("segs")); handle: w.g("handle")
        marks: w.g("marks") && VL.uses(w.cl, "marks"); blend: w.g("blend"); loudAt: w.g("loud") ? Number(w.g("loudat")) / w.loudest : 1
        touch: w.g("touch"); grab: w.bs
        onDragged: if (!push.running) push.start()
        onDropped: (v) => { push.stop(); if (Math.round(v * w.loudest) !== w.vol) w.setVol(v * w.loudest) }
        // the number in the middle: ring, knob, and big between the buttons with a fine level line under it
        MadeInk { anchors.fill: midNum; cfg: w.cfg; piece: "letters"; mask: midNum; visible: midNum.visible }
        FitText {
            id: midNum
            visible: (w.round || w.style === "buttons") && (w.g("num") !== "off" || w.style === "buttons")
            readonly property real d: Math.min(lev.width, lev.height)
            width: w.round ? d * (w.style === "ring" ? 0.56 : 0.4) : lev.width; height: w.round ? d * (w.style === "ring" ? 0.32 : 0.24) : Math.min(lev.height * 0.72, lev.width * 0.6)
            x: (lev.width - width) / 2; y: (lev.height - height) / 2 + (w.round ? d * 0.03 : -lev.height * 0.05)
            horizontalAlignment: Text.AlignHCenter; font.bold: true; text: w.words; color: w.muted ? w.dimText : w.dialText
        }
        Rectangle {
            visible: w.style === "buttons"
            width: lev.width * 0.8; height: Math.max(3, lev.height * 0.045); radius: height / 2; x: lev.width * 0.1; y: lev.height - height * 1.6; color: w.dimColor
            Rectangle { width: parent.width * lev.shown; height: parent.height; radius: height / 2; color: lev.off ? lev.dimInk : lev.at(lev.shown) }
        }
    }
    // ---- in the bar: the icon (tap = mute) at the start and the number at the end
    readonly property real th: Math.min(lev.thick, lev.len * 0.3)
    VolKey {
        id: barKey
        readonly property var o: w.own("mute")
        visible: w.inside && w.g("mute") && w.shown_("mute")
        look: "plain"; icon: w.icon; name: w.muted ? "Sound on" : "Mute"
        width: o ? o.width : w.th; height: o ? o.height : w.th
        x: o ? o.x : lev.x + (lev.up ? (lev.width - width) / 2 : w.th * 0.12); y: o ? o.y : lev.y + (lev.up ? lev.height - height - w.th * 0.12 : (lev.height - height) / 2)
        ink: !o && lev.shown * lev.len > w.th * 0.6 ? w.on(lev.at(0)) : w.textColor
        onPressed1: w.toggleMute()
    }
    MadeInk { anchors.fill: barNum; cfg: w.cfg; piece: "letters"; mask: barNum; visible: barNum.visible; z: 1 }
    FitText {
        id: barNum
        readonly property var o: w.own("num")
        visible: w.inside && w.g("num") !== "off" && w.shown_("num")
        width: o ? o.width : w.th * (lev.up ? 0.84 : 1.3); height: o ? o.height : w.th * (lev.up ? 0.4 : 0.52)
        x: o ? o.x : lev.x + (lev.up ? (lev.width - width) / 2 : lev.width - width - w.th * 0.3); y: o ? o.y : lev.y + (lev.up ? w.th * 0.4 : (lev.height - height) / 2)
        horizontalAlignment: o || lev.up ? Text.AlignHCenter : Text.AlignRight; font.bold: true; text: w.words
        color: !o && lev.shown * lev.len > lev.len - w.th * 0.9 ? w.on(lev.at(lev.shown)) : w.dialText
    }

    // ---- the parts beside the level
    component VolKey: KeyButton {
        cfg: w.cfg
        look: w.g("look"); ink: w.textColor; fill: w.dimColor; accent: w.accent
        corner: VL.uses(w.cl, "round") ? Math.max(0.3, Number(w.g("round"))) : 1
    }
    component Placed: VolKey {
        property string part: ""
        readonly property bool has: w.parts.indexOf(part) >= 0
        readonly property rect b: has ? w.box(part) : Qt.rect(0, 0, 1, 1)
        visible: has && w.shown_(part); x: b.x; y: b.y; width: b.width; height: b.height
    }
    Placed { part: "mute"; icon: w.icon; name: w.muted ? "Sound on" : "Mute"; onPressed1: w.toggleMute() }
    Placed { part: "minus"; icon: "minus"; name: "Quieter"; repeats: true; onPressed1: w.nudge(-1) }
    Placed { part: "plus"; icon: "plus"; name: "Louder"; repeats: true; onPressed1: w.nudge(1) }
    Placed { part: "src"; label: w.pretend ? "CarPlay" : Audio.sourceName; name: "Next source"; onPressed1: if (!w.pretend) Audio.nextSource() }
    MadeInk { anchors.fill: ownNum; cfg: w.cfg; piece: "letters"; mask: ownNum; visible: ownNum.visible; z: 1 }
    FitText {
        id: ownNum
        readonly property bool has: w.parts.indexOf("num") >= 0
        readonly property rect b: has ? w.box("num") : Qt.rect(0, 0, 1, 1)
        visible: has && w.shown_("num"); x: b.x; y: b.y + (b.height - height) / 2; width: b.width; height: b.height * (w.flat || w.round ? 0.6 : 0.8)
        horizontalAlignment: Text.AlignHCenter; font.bold: true; text: w.words; color: w.muted ? w.dimText : w.dialText
    }
}
