// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// One row of the side menu. It only knows how a KIND of control looks and behaves; what it is for comes from the menu
// (menu.val / menu.sub / menu.act / menu.set, by the row's id), so every setting of one kind works the same everywhere.
//   nav     opens a page  >            act    does something            sw    on / off switch
//   seg     2 to 4 choices in a strip  rad    one of a list             sld   slider (lo .. hi in steps)
//   theme   a theme: tap shows it, the bin removes it (asks first)       app   an app with its icon
//   head    a heading                  note   text to read
Item {
    id: row
    property var menu
    property var d: ({})                        // { k, id, label, icon, opts, lo, hi, step, sure }
    readonly property real u: menu.ru
    readonly property string k: d.k || ""
    readonly property var val: menu.val(d.id || "")
    readonly property string sub: menu.sub(d.id || "")
    readonly property bool tappable: k === "nav" || k === "act" || k === "sw" || k === "rad" || k === "theme" || k === "app"
    readonly property bool asking: (k === "theme" || d.sure !== undefined) && menu.askId === d.id
    readonly property bool on: k === "rad" ? val === true : (k === "theme" && val === true)
    readonly property real pad: u * (menu.rowLook === "cards" ? 0.042 : 0.028)
    readonly property real lineH: Math.max(42, u * 0.092)
    readonly property real stripH: Math.max(48, u * 0.07)

    Accessible.role: k === "sw" ? Accessible.CheckBox : k === "rad" ? Accessible.RadioButton : k === "head" ? Accessible.Heading
                   : k === "note" ? Accessible.StaticText : tappable ? Accessible.Button : Accessible.Grouping
    Accessible.name: k === "note" ? note.text : (d.label || "")
    Accessible.description: k === "note" ? "" : sub
    Accessible.checkable: k === "sw" || k === "rad"
    Accessible.checked: val === true
    Accessible.onPressAction: if (tappable) tap.act()
    readonly property real textX: icon.visible ? icon.x + icon.width + pad * 0.8 : pad

    width: ListView.view ? ListView.view.width : 0
    height: k === "head" ? Math.max(32, u * 0.072)
          : k === "note" ? note.implicitHeight + pad * 1.3
          : k === "seg" || k === "sld" ? lineH + stripH + u * 0.016
          : Math.max(54, u * 0.115)          // never under 48, the smallest a finger hits reliably (Android's own minimum, dp)

    Loader {                                    // each row on a card of its own
        anchors.fill: parent; anchors.leftMargin: row.u * 0.012; anchors.rightMargin: row.u * 0.02; anchors.topMargin: row.u * 0.006; anchors.bottomMargin: row.u * 0.006
        active: row.menu.rowLook === "cards" && row.k !== "head" && row.k !== "note"
        sourceComponent: Component { ShapeCard { shape: row.menu.barShape === "pill" ? "soft" : row.menu.barShape; adjSize: 0.5; strokeW: 1; stroke: row.menu.cLine
                                                 fill: Qt.rgba(row.menu.cBtn.r, row.menu.cBtn.g, row.menu.cBtn.b, row.menu.cBtn.a * 0.6) } }
    }
    Rectangle {                                 // pressed / chosen
        anchors.fill: parent
        visible: row.tappable
        color: row.menu.cAccent
        opacity: tap.pressed && !row.asking ? 0.3 : (row.on ? 0.16 : 0)
    }
    Rectangle { visible: row.on; width: 4; height: parent.height; color: row.menu.cAccent }
    Rectangle { visible: row.menu.rowLook === "" && row.k !== "head" && row.k !== "note"; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: row.menu.cLine; opacity: 0.5 }

    Text {
        font.family: row.menu.fam
        visible: row.k === "head"
        x: row.pad; anchors.bottom: parent.bottom; anchors.bottomMargin: row.u * 0.012
        width: parent.width - 2 * x; elide: Text.ElideRight
        font.pixelSize: Math.max(13, row.u * 0.03); font.bold: true
        color: row.menu.cAccent
        text: row.d.label || ""
    }
    Text {
        font.family: row.menu.fam
        id: note
        visible: row.k === "note"
        x: row.pad; y: row.pad * 0.65
        width: parent.width - 2 * x; wrapMode: Text.WordWrap
        font.pixelSize: Math.max(13, row.u * 0.03); lineHeight: 1.15
        color: row.menu.cDim
        text: row.k === "note" ? (row.sub !== "" ? row.sub : (row.d.label || "")) : ""
    }

    // ---- the row's main line ----
    Item {
        id: line
        visible: row.k !== "head" && row.k !== "note"
        width: parent.width
        height: row.k === "seg" || row.k === "sld" ? row.lineH : parent.height

        Item {
            id: icon
            visible: (row.d.icon || "") !== "" || row.k === "app"
            x: row.pad; anchors.verticalCenter: parent.verticalCenter
            width: row.u * 0.068; height: width
            // (each part is only made for the kinds of row that show it: a page of rows opens several times quicker)
            Loader { anchors.fill: parent; active: icon.visible && row.k !== "app"; sourceComponent: Component { Item {
                ShapeCard { visible: row.menu.rowLook !== "plain"; anchors.fill: parent; shape: row.menu.boxShape; strokeW: 1; fill: row.on ? row.menu.cAccent : row.menu.cBtn; stroke: row.menu.cLine }
                MenuIcon { pack: row.menu.pack; anchors.centerIn: parent; width: parent.width * 0.56; height: width; lineW: 2
                           name: row.d.icon || "layout"; color: row.menu.rowLook === "plain" ? (row.on ? row.menu.cAccent : row.menu.cText) : row.on ? row.menu.cOn : row.menu.cText } } } }
            Image { anchors.fill: parent; visible: row.k === "app"; fillMode: Image.PreserveAspectFit; asynchronous: true
                    sourceSize.width: 96; sourceSize.height: 96
                    source: row.k === "app" && row.d.pic ? "file://" + row.d.pic : "" }
        }
        Column {
            visible: !row.asking
            x: row.textX; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - right.width - row.pad * 1.5
            spacing: row.u * 0.004
            Text { font.family: row.menu.fam; width: parent.width; elide: Text.ElideRight; color: row.menu.cText; font.bold: row.on
                   font.pixelSize: Math.max(15, row.u * 0.037); text: row.d.label || "" }
            Text { font.family: row.menu.fam; width: parent.width; elide: Text.ElideRight; visible: text !== ""; color: row.menu.cDim
                   font.pixelSize: Math.max(12, row.u * 0.026); text: row.sub }
        }
        Item {                                  // what sits at the right end
            id: right
            anchors.right: parent.right; anchors.rightMargin: row.k === "theme" ? 0 : row.pad * 0.8
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            width: row.k === "sw" ? row.u * 0.1 : row.k === "sld" ? row.u * 0.15
                 : row.k === "theme" ? (menu.canRemove(row.d.id) ? Math.max(48, row.u * 0.1) : row.u * 0.03)
                 : row.k === "nav" || row.k === "rad" ? row.u * 0.05 : 0
            Loader { anchors.centerIn: parent; active: row.k === "nav"; sourceComponent: Component { MenuIcon { pack: row.menu.pack; width: row.u * 0.034; height: width; name: "next"; color: row.menu.cDim; lineW: 2.2 } } }
            Loader { anchors.centerIn: parent; active: row.k === "rad" && row.on; sourceComponent: Component { MenuIcon { pack: row.menu.pack; width: row.u * 0.042; height: width; name: "check"; color: row.menu.cAccent; lineW: 2.6 } } }
            Loader { anchors.centerIn: parent; active: row.k === "sw"; sourceComponent: Component { Rectangle {                         // the switch
                readonly property bool isOn: row.k === "sw" && row.val === true
                width: row.u * 0.092; height: row.u * 0.05; radius: height / 2
                color: isOn ? row.menu.cAccent : row.menu.cBtn
                border.width: 1.5; border.color: isOn ? row.menu.cAccent : row.menu.cLine
                Rectangle {
                    width: parent.height * 0.74; height: width; radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.isOn ? parent.width - width - parent.height * 0.13 : parent.height * 0.13
                    color: parent.isOn ? row.menu.cOn : row.menu.cDim
                    Behavior on x { enabled: !Config.reduceMotion; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }
            } } }
            Text { font.family: row.menu.fam; visible: row.k === "sld"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                   font.pixelSize: Math.max(13, row.u * 0.034); font.bold: true; color: row.menu.cAccent
                   text: row.k === "sld" ? menu.sldText(row.d.id, row.val) : "" }
        }
        MouseArea {
            id: tap
            anchors.fill: parent
            enabled: row.tappable && !row.asking
            onPressed: if (row.d.hold) holdTimer.restart()
            onReleased: holdTimer.stop()
            onCanceled: holdTimer.stop()
            onClicked: {
                if (holdTimer.fired) { holdTimer.fired = false; return }
                act()
            }
            function act() {
                if (row.k === "sw") menu.set(row.d.id, row.val !== true)
                else if (row.k === "rad") menu.set(row.d.id, true)
                else if (row.d.sure !== undefined) menu.askId = row.d.id
                else menu.act(row.d.id)
            }
            Timer { id: holdTimer; property bool fired: false; interval: 5000; onTriggered: { fired = true; menu.go(row.d.hold) } }
        }
        Loader {                                // a theme's bin, over the row's own tap area
            active: row.k === "theme" && menu.canRemove(row.d.id) && !row.asking
            anchors.right: parent.right
            sourceComponent: Component { Item {
            width: Math.max(48, row.u * 0.1); height: line.height
            Accessible.role: Accessible.Button; Accessible.name: "Remove " + (row.d.label || ""); Accessible.onPressAction: menu.askId = row.d.id
            MenuIcon { pack: row.menu.pack; anchors.centerIn: parent; width: row.u * 0.042; height: width; name: "trash"; color: bin.pressed ? Theme.error : row.menu.cDim; lineW: 2 }
            MouseArea { id: bin; anchors.fill: parent; onClicked: menu.askId = row.d.id }
        } }
        }
        Loader {                                // "are you sure", in the row itself
            active: row.asking
            anchors.right: parent.right; anchors.rightMargin: row.pad; anchors.verticalCenter: parent.verticalCenter
            sourceComponent: Component { Row {
            spacing: row.pad * 0.6
            ActionButton { width: row.u * 0.2; height: Math.max(48, row.u * 0.078); danger: true; label: row.k === "theme" ? "Delete" : (row.d.sure || "Yes")
                           onClicked: { var m = row.menu, id = row.d.id; m.askId = ""; m.confirmed(id) } }
            ActionButton { width: row.u * 0.16; height: Math.max(48, row.u * 0.078); label: "Keep"; onClicked: menu.askId = "" }
        } }
        }
        Text {
            font.family: row.menu.fam
            visible: row.asking
            x: row.textX; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - row.u * 0.42; elide: Text.ElideRight
            font.pixelSize: Math.max(13, row.u * 0.034); font.bold: true; color: row.menu.cText
            text: row.k === "theme" ? row.d.label + "?" : row.d.label
        }
    }

    Row {                                       // seg: the choices side by side
        id: strip
        visible: row.k === "seg"
        x: row.pad; y: line.height
        width: parent.width - 2 * x; height: row.stripH
        spacing: row.u * 0.008
        readonly property var opts: row.k === "seg" ? (row.d.opts || []) : []
        // one size for all of them, small enough for the longest
        FontMetrics { id: segM; font.family: row.menu.fam; font.pixelSize: 40; font.bold: true }
        readonly property real fs: { var most = 1, n = Math.max(1, opts.length); for (var i = 0; i < opts.length; ++i) most = Math.max(most, segM.advanceWidth("" + opts[i].n))
                                     return Math.max(10, Math.min(Math.max(13, row.u * 0.03), (width - (n - 1) * spacing) / n * 0.86 / most * 40)) }
        Repeater {
            model: strip.opts
            ShapeCard {                         // the same shape and edge as every button (ActionButton)
                required property var modelData
                readonly property bool isOn: row.val === modelData.v
                width: (strip.width - (strip.opts.length - 1) * strip.spacing) / Math.max(1, strip.opts.length); height: strip.height
                shape: row.menu.barShape
                Accessible.role: Accessible.RadioButton; Accessible.name: modelData.n; Accessible.checked: isOn
                Accessible.onPressAction: if (!isOn) row.menu.set(row.d.id, modelData.v)
                fill: segTap.pressed ? Qt.darker(row.menu.cAccent, 1.3) : (isOn ? row.menu.cAccent : row.menu.cBtn)
                stroke: isOn ? Qt.lighter(row.menu.cAccent, 1.35) : row.menu.cLine; strokeW: isOn ? 1.6 : 1
                Text { font.family: row.menu.fam; anchors.centerIn: parent; width: parent.width * 0.94; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                       font.pixelSize: strip.fs; font.bold: parent.isOn; color: parent.isOn ? row.menu.cOn : row.menu.cText; text: parent.modelData.n }
                MouseArea { id: segTap; anchors.fill: parent; onClicked: if (!parent.isOn) row.menu.set(row.d.id, parent.modelData.v) }
            }
        }
    }
    Loader {
        active: row.k === "sld"
        x: row.pad; y: line.height
        width: parent.width - 2 * x; height: row.stripH
        sourceComponent: Component { TouchSlider {
        c0: row.menu.cBtn; c1: row.menu.cAccent
        readonly property real lo: row.d.lo || 0
        readonly property real hi: row.d.hi || 100
        value: row.k === "sld" ? ((Number(row.val) || 0) - lo) / Math.max(1, hi - lo) : 0
        onMoved: (v) => { var st = row.d.step || 1, n = lo + Math.round(v * (hi - lo) / st) * st; if (n !== row.val) row.menu.set(row.d.id, n) }
    } }
    }
}
