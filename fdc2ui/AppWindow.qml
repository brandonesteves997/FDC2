// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// The app window: the part of a theme where the device's own screen shows. On Android any app runs inside it (AppBox.qml);
// in FDC2 OS it is the phone's CarPlay / Android Auto picture (Phase 5); in the Studio a stand-in with pretend apps.
// It draws no box of its own: its shape, edge, colours and outline are the item's card (Card and Colours tabs), like
// every other item. What it shows until an app is open is set in the Style tab (cluster):
//   aw_show  "" the list of apps | icon (a picture and its name) | none     aw_head / aw_names  false hides the heading / names
//   aw_size  how big the icons are (1 = standard)                           aw_pad   room inside the edge (0 .. 0.2)
WidgetBase {
    id: cp
    // live = on the screen itself (not a preview in a menu): only that one opens apps
    property bool live: false
    readonly property var cl: cfg.cluster || ({})
    readonly property bool appBox: typeof Apps !== "undefined" && Apps.available
    readonly property bool inStudio: typeof Studio !== "undefined"
    readonly property bool wantHead: cl.aw_head !== false
    readonly property bool wantNames: cl.aw_names !== false
    readonly property bool square: ["", "rect"].indexOf(cfg.shape || "") >= 0      // on any other shape the heading is centred, clear of the corners
    // buttons or an apps tray laid over most of the window: the list would only show through behind them, so it stays
    // empty until an app opens (unless the Style tab says what to show)
    readonly property bool covered: {
        var f = Layouts.freeWidgets, all = f ? Layouts.currentShapes() : [], me = null, i, o
        for (i = 0; i < all.length; ++i) if (all[i].id === cfg.id) me = all[i]
        if (!me) return false
        for (i = 0; i < all.length; ++i) {
            o = all[i]
            if (o.type !== "controls" || (o.z || 0) < (me.z || 0)) continue
            var w = Math.min(o.x + o.w, me.x + me.w) - Math.max(o.x, me.x), h = Math.min(o.y + o.h, me.y + me.h) - Math.max(o.y, me.y)
            if (w > 0 && h > 0 && w * h > 0.5 * me.w * me.h) return true
        }
        return false
    }
    // an apps tray anywhere in the theme is the list already
    readonly property bool tray: { var f = Layouts.freeWidgets; return (f ? Layouts.currentShapes() : []).some(function (o) { return o.type === "controls" && (o.cluster || {}).tray === true }) }
    readonly property string show: cl.aw_show || (covered || tray ? "none" : "apps")
    readonly property real iconK: cl.aw_size !== undefined && cl.aw_size !== "" ? Math.max(0.5, Math.min(2, Number(cl.aw_size))) : 1
    readonly property real pad: u * (cl.aw_pad !== undefined && cl.aw_pad !== "" ? Math.max(0, Math.min(0.2, Number(cl.aw_pad))) : 0.05)
    Loader {
        anchors.fill: parent
        active: cp.appBox
        sourceComponent: Component { AppBox { box: cp; u: cp.u; accent: cp.accent; live: cp.live; ink: cp.textColor; dim: cp.dimText
                                              show: cp.show; tray: cp.tray; wantHead: cp.wantHead; wantNames: cp.wantNames; iconK: cp.iconK; pad: cp.pad; square: cp.square } }
    }
    readonly property var apps: [ { n: "nav", t: "Maps" }, { n: "music", t: "Music" }, { n: "phone", t: "Phone" }, { n: "msg", t: "Messages" },
                                  { n: "clock", t: "Clock" }, { n: "camera", t: "Camera" }, { n: "settings", t: "Settings" }, { n: "apps", t: "More" } ]
    Item {
        id: stand
        anchors.fill: parent
        visible: !cp.appBox
        readonly property string say: Projection.connected ? (cp.inStudio ? "" : Projection.kindName + ", " + Projection.phoneName)
                                    : cp.inStudio ? "App window" : (Projection.state === "connecting" ? "Connecting to " + Projection.phoneName + "…" : "Waiting for CarPlay or Android Auto")
        Text {
            id: head
            visible: cp.wantHead && cp.show !== "none" && !(Projection.connected && cp.inStudio)
            x: cp.pad; y: cp.pad; width: parent.width - 2 * x; elide: Text.ElideRight; horizontalAlignment: cp.square ? Text.AlignLeft : Text.AlignHCenter
            font.pixelSize: Math.max(7, cp.u * 0.065); font.bold: true; color: cp.textColor; text: stand.say
        }
        // the list of apps, laid out as it is on the phone
        Item {
            id: area
            visible: cp.show === "apps" && (cp.inStudio ? !Projection.connected : Projection.connected)
            x: cp.pad; y: head.visible ? head.y + head.height + cp.u * 0.03 : cp.pad
            width: parent.width - 2 * x; height: parent.height - y - cp.pad
            readonly property int cols: Math.max(2, Math.floor(width / (cp.u * 0.26 * cp.iconK)))
            readonly property real cw: width / cols
            clip: true
            Grid {
                columns: area.cols
                Repeater {
                    model: cp.apps
                    Item {
                        required property var modelData
                        width: area.cw; height: cp.u * (cp.wantNames ? 0.3 : 0.22) * cp.iconK
                        Rectangle {
                            id: tile
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: cp.u * 0.17 * cp.iconK; height: width; radius: width * 0.24
                            color: Qt.rgba(cp.accent.r, cp.accent.g, cp.accent.b, 0.22)
                            MenuIcon { anchors.centerIn: parent; width: parent.width * 0.58; height: width; name: parent.parent.modelData.n; color: cp.accent; lineW: 2 }
                        }
                        Text { visible: cp.wantNames; anchors.top: tile.bottom; anchors.topMargin: cp.u * 0.012; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                               font.pixelSize: Math.max(6, cp.u * 0.042 * Math.sqrt(cp.iconK)); color: cp.textColor; text: parent.modelData.t }
                    }
                }
            }
        }
        Column {
            visible: cp.show === "icon" && !Projection.connected || (!cp.inStudio && !Projection.connected && cp.show === "apps")
            anchors.centerIn: parent; spacing: cp.u * 0.03
            MenuIcon { anchors.horizontalCenter: parent.horizontalCenter; width: cp.u * 0.26 * cp.iconK; height: width; name: "apps"; color: cp.accent; lineW: 2 }
            Text { visible: cp.wantNames; anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: Math.max(7, cp.u * 0.06); color: cp.dimText; text: "Tap to open an app" }
        }
        Canvas {                                           // Studio, Test Drive > App open: a pretend map fills the window
            id: map
            anchors.fill: parent
            visible: cp.inStudio && Projection.connected
            onVisibleChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset()
                if (!visible) return
                var w = width, h = height, m = Math.min(w, h)
                c.fillStyle = "#1B2430"; c.fillRect(0, 0, w, h)
                c.fillStyle = "#1E3A2E"; c.fillRect(w * 0.62, h * 0.08, w * 0.3, h * 0.3); c.fillStyle = "#17324A"; c.fillRect(0, h * 0.74, w * 0.36, h * 0.26)
                c.strokeStyle = "#394658"; c.lineWidth = m * 0.03
                ;[[0, 0.3, 1, 0.22], [0, 0.62, 1, 0.7], [0.2, 0, 0.28, 1], [0.55, 0, 0.5, 1], [0.84, 0, 0.9, 1]].forEach(function (l) { c.beginPath(); c.moveTo(l[0] * w, l[1] * h); c.lineTo(l[2] * w, l[3] * h); c.stroke() })
                c.strokeStyle = "#3D8BFF"; c.lineWidth = m * 0.04; c.lineJoin = "round"; c.lineCap = "round"
                c.beginPath(); c.moveTo(w * 0.27, h * 0.9); c.lineTo(w * 0.245, h * 0.635); c.lineTo(w * 0.515, h * 0.66); c.lineTo(w * 0.54, h * 0.26); c.lineTo(w * 0.86, h * 0.235); c.stroke()
                c.fillStyle = "#FFFFFF"; c.beginPath(); c.arc(w * 0.27, h * 0.86, m * 0.045, 0, Math.PI * 2); c.fill()
                c.fillStyle = "#3D8BFF"; c.beginPath(); c.arc(w * 0.27, h * 0.86, m * 0.03, 0, Math.PI * 2); c.fill()
            }
        }
    }
}
