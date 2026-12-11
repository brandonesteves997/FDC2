import QtQuick

// Colour editor inside the side menu. This item is the SECOND column: the list of parts.
// Tapping a part slides out a THIRD column with the sliders and a HEX code keypad.
Item {
    id: ed
    signal wantName()                      // SAVE NEW: the menu opens its keyboard
    property real mu: 400                  // the side menu's size unit, so rows match it
    property bool openRight: true          // third column goes right (menu on the left) or left
    property real farOffset: 0             // width of the menu list, skipped when opening left
    property bool beside: true             // false = no room: third column covers this one
    readonly property real u: Math.max(1, Math.min(width, height))
    readonly property real gap: mu * 0.02
    readonly property real rowH: mu * 0.095
    readonly property real lineH: mu * 0.115       // same row height as the menu
    readonly property color solid: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 1)

    property string fld: ""
    property real hue: 0
    property real sat: 1
    property real val: 1
    property real alp: 1
    property bool confirmDelete: false
    property bool hexOpen: false
    property string hex: ""
    readonly property bool isShape: fld === "radius"

    property int rev: 0                    // bumps when any colour changes, so the badges follow live
    Connections { target: Theme; function onChanged() { ed.rev++ } }
    readonly property var fields: buildFields()
    function buildFields() {
        var rows = Theme.editRows(), out = [], last = ""
        for (var i = 0; i < rows.length; ++i) {
            if (rows[i].group !== last) { out.push({ key: "", label: rows[i].group, head: true }); last = rows[i].group }
            out.push({ key: rows[i].key, label: rows[i].label, head: false })
        }
        out.push({ key: "", label: "STYLE", head: true })
        out.push({ key: "radius", label: "Shape and style", head: false })
        return out
    }
    function colorOf(k) { return Theme.editValue(k) }
    // contrast check (WCAG): text colours against the background, text-on-accent against the accent
    function lum(c) {
        function f(x) { return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }
    function ratioOf(a, b) {
        var l1 = lum(a), l2 = lum(b)
        return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
    }
    readonly property var contrastKeys: ["text", "dim_text", "accent", "on_accent", "good"]
    readonly property real cRatio: (rev >= 0 && fld !== "" && !isShape && contrastKeys.indexOf(fld) >= 0)
                                   ? ratioOf(colorOf(fld), colorOf(fld === "on_accent" ? "accent" : "bg")) : 0
    function labelOf(k) {
        for (var i = 0; i < fields.length; ++i)
            if (fields[i].key === k) return fields[i].label
        return ""
    }
    function load() {
        hexOpen = false
        if (fld === "" || isShape) return
        var c = Theme.editColor(fld)
        hue = c.h; sat = c.s; val = c.v; alp = c.a
    }
    function push() { Theme.setEditColor(fld, hue, sat, val, alp) }
    function hexNow() {
        function two(x) { return ("0" + Math.round(x * 255).toString(16)).slice(-2) }
        var c = Qt.hsva(hue, sat, val, 1)
        return (two(c.r) + two(c.g) + two(c.b)).toUpperCase()
    }
    function key(k) {
        if (k === "DEL") hex = hex.slice(0, -1)
        else if (k === "OK") {
            if (hex.length !== 6) return
            var c = Qt.rgba(parseInt(hex.slice(0, 2), 16) / 255, parseInt(hex.slice(2, 4), 16) / 255,
                            parseInt(hex.slice(4, 6), 16) / 255, 1)
            hue = Math.max(0, c.hsvHue); sat = c.hsvSaturation; val = c.hsvValue
            push()
            hexOpen = false
        } else if (hex.length < 6) hex += k
    }

    onFldChanged: load()
    onVisibleChanged: if (visible) { fld = ""; confirmDelete = false; hexOpen = false }

    // same design as the side menu: flat panel, accent header line, notched badges
    component Back: Rectangle {
        anchors.fill: parent
        color: ed.solid
        MouseArea { anchors.fill: parent }
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.outline; opacity: 0.6 }
    }
    component Header: Item {
        id: hd
        property string title: ""
        property bool closable: false
        signal closed()
        width: parent.width; height: ed.lineH * 0.95
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.accent; opacity: 0.7 }
        FitText {
            x: ed.gap * 1.5; width: parent.width - x - parent.height; height: parent.height * 0.42
            anchors.verticalCenter: parent.verticalCenter
            font.bold: true; color: Theme.accent; text: hd.title
        }
        Item {
            visible: hd.closable
            anchors.right: parent.right; width: parent.height; height: parent.height
            MenuIcon { anchors.centerIn: parent; width: parent.height * 0.36; height: width; name: "close"; color: Theme.text; lineW: 2.4 }
            MouseArea { anchors.fill: parent; onClicked: hd.closed() }
        }
    }
    component Line: Item {
        id: ln
        property string label: ""
        property bool sel: false
        property color badge: sel ? Theme.accent : Theme.button
        signal tapped()
        width: parent ? parent.width : 0; height: ed.lineH
        Rectangle {
            anchors.fill: parent
            color: ln.sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : "transparent"
        }
        Rectangle { visible: ln.sel; width: ed.mu * 0.01; height: parent.height; color: Theme.accent }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.outline; opacity: 0.4 }
        ShapeCard {
            x: ed.gap * 1.2; anchors.verticalCenter: parent.verticalCenter
            width: ed.lineH * 0.62; height: width
            shape: "notch"
            fill: ln.badge
            stroke: ln.sel ? Qt.lighter(Theme.accent, 1.3) : Theme.outline
        }
        FitText {
            x: ed.gap * 2.2 + ed.lineH * 0.62; width: parent.width - x - ed.gap; height: parent.height * 0.34
            anchors.verticalCenter: parent.verticalCenter
            font.bold: ln.sel; color: Theme.text; text: ln.label
        }
        MouseArea { anchors.fill: parent; onClicked: ln.tapped() }
    }

    // ---------------- column 2: what can be changed
    Back {}
    Header { id: title; title: "EDIT COLOURS" }
    ListView {
        y: title.height
        width: parent.width; height: btns.y - y - ed.gap
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ed.fields
        delegate: Item {
            required property var modelData
            width: ListView.view.width
            height: modelData.head ? ed.lineH * 0.6 : ed.lineH
            FitText {
                visible: modelData.head
                x: ed.gap * 1.2; width: parent.width - x - ed.gap; height: parent.height * 0.55
                anchors.verticalCenter: parent.verticalCenter
                font.bold: true; color: Theme.dimText; text: modelData.label
            }
            Line {
                visible: !modelData.head
                width: parent.width
                label: modelData.label
                sel: ed.fld === modelData.key
                badge: modelData.key === "radius" ? Theme.button : (ed.rev >= 0 ? ed.colorOf(modelData.key) : "#000000")
                onTapped: ed.fld = modelData.key
            }
        }
    }
    Row {
        id: btns
        x: ed.gap; y: parent.height - height - ed.gap
        width: parent.width - 2 * ed.gap; height: ed.rowH * 1.1
        spacing: ed.gap
        readonly property int n: 2 + (Theme.editIsSaved ? 1 : 0) + (Theme.editCanDelete ? 1 : 0)
        readonly property real bw: (width - (n - 1) * spacing) / n
        ActionButton { visible: Theme.editIsSaved; width: btns.bw; height: btns.height; label: "SAVE"; highlight: true
                       onClicked: Qt.callLater(function() { Theme.saveEdit() }) }
        ActionButton { width: btns.bw; height: btns.height; label: "SAVE NEW"; highlight: Theme.editIsNew
                       onClicked: ed.wantName() }
        ActionButton { visible: Theme.editCanDelete; width: btns.bw; height: btns.height; danger: true
                       label: ed.confirmDelete ? "TAP AGAIN" : "DELETE"
                       onClicked: {
                           if (ed.confirmDelete) Qt.callLater(function() { Theme.deleteEdited() })
                           else ed.confirmDelete = true
                       } }
        ActionButton { width: btns.bw; height: btns.height; label: "CANCEL"
                       onClicked: Qt.callLater(function() { Theme.cancelEdit() }) }
    }

    // ---------------- column 3: the colour stack
    Item {
        id: third
        visible: ed.fld !== ""
        width: ed.width; height: ed.height
        x: !ed.beside ? 0 : (ed.openRight ? ed.width + 2 : -ed.farOffset - ed.width - 2)
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
        transform: Translate {
            x: third.visible ? 0 : (ed.openRight ? -ed.u * 0.1 : ed.u * 0.1)
            Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        }

        Back {}
        Header { title: ed.labelOf(ed.fld).toUpperCase(); closable: true; onClosed: ed.fld = "" }

        component SRow: Column {
            id: r
            property string label: ""
            property real value: 0
            property bool hue: false
            property color c0: "black"
            property color c1: "white"
            signal moved(real v)
            width: parent.width
            FitText { width: parent.width; height: ed.rowH * 0.4; color: Theme.dimText; text: r.label }
            TouchSlider { width: parent.width; height: ed.rowH; value: r.value; hue: r.hue; c0: r.c0; c1: r.c1
                          onMoved: (v) => r.moved(v) }
        }
        component Choice: ActionButton { width: parent.width; height: ed.rowH * 0.95 }
        Rectangle {                                     // contrast warning, shown under the sliders
            visible: ed.cRatio > 0 && !ed.hexOpen
            x: ed.gap; width: parent.width - 2 * ed.gap; height: ed.rowH * 0.8
            y: parent.height - height - ed.gap
            radius: height * 0.2
            color: ed.cRatio >= 4.5 ? Qt.rgba(0.2, 0.7, 0.4, 0.18) : Qt.rgba(0.9, 0.3, 0.2, 0.25)
            border.color: ed.cRatio >= 4.5 ? Theme.good : Theme.error; border.width: 1
            FitText {
                anchors.fill: parent; anchors.margins: parent.height * 0.18
                horizontalAlignment: Text.AlignHCenter
                color: Theme.text
                text: ed.cRatio >= 4.5 ? "Easy to read: contrast " + ed.cRatio.toFixed(1) + " to 1"
                                       : "Hard to read in sunlight: contrast " + ed.cRatio.toFixed(1) + " to 1 (aim for 4.5)"
            }
        }

        Column {
            visible: !ed.isShape && !ed.hexOpen
            x: ed.gap; y: ed.lineH + ed.gap
            width: parent.width - 2 * ed.gap
            spacing: ed.gap * 0.6
            SRow { label: "COLOUR"; hue: true; value: ed.hue; onMoved: (v) => { ed.hue = v; ed.push() } }
            SRow { label: "RICHNESS"; value: ed.sat; c0: Qt.hsva(ed.hue, 0, ed.val, 1); c1: Qt.hsva(ed.hue, 1, ed.val, 1)
                   onMoved: (v) => { ed.sat = v; ed.push() } }
            SRow { label: "BRIGHT"; value: ed.val; c0: "#000000"; c1: Qt.hsva(ed.hue, ed.sat, 1, 1)
                   onMoved: (v) => { ed.val = v; ed.push() } }
            SRow { label: "SEE-THRU"; value: ed.alp; c0: Qt.hsva(ed.hue, ed.sat, ed.val, 0); c1: Qt.hsva(ed.hue, ed.sat, ed.val, 1)
                   onMoved: (v) => { ed.alp = v; ed.push() } }
            Choice { label: "HEX  #" + ed.hexNow(); onClicked: { ed.hex = ""; ed.hexOpen = true } }
        }

        Column {
            visible: !ed.isShape && ed.hexOpen
            x: ed.gap; y: ed.lineH + ed.gap
            width: parent.width - 2 * ed.gap
            spacing: ed.gap
            FitText { width: parent.width; height: ed.rowH; horizontalAlignment: Text.AlignHCenter
                      font.bold: true; color: Theme.text; text: "#" + (ed.hex + "______").slice(0, 6) }
            Grid {
                id: pad
                width: parent.width
                columns: 4
                spacing: ed.gap
                Repeater {
                    model: ["1", "2", "3", "A", "4", "5", "6", "B", "7", "8", "9", "C", "DEL", "0", "OK", "D", "E", "F"]
                    delegate: ActionButton {
                        required property string modelData
                        width: (pad.width - 3 * pad.spacing) / 4; height: ed.rowH * 0.95
                        label: modelData
                        highlight: modelData === "OK" && ed.hex.length === 6
                        onClicked: ed.key(modelData)
                    }
                }
            }
        }

        Column {
            visible: ed.fld === "radius"
            y: ed.lineH
            width: parent.width
            SRow { x: ed.gap; width: parent.width - 2 * ed.gap; label: "ROUNDNESS"; value: Theme.radius / 3
                   c0: "#404040"; c1: "#C0C0C0"; onMoved: (v) => Theme.setEditRadius(v * 3) }
            Line { label: Theme.outlines ? "Outlines: on" : "Outlines: off"; sel: Theme.outlines
                   onTapped: Theme.setEditOutlines(!Theme.outlines) }
            Repeater {
                model: ["stacked", "big", "inline"]
                delegate: Line {
                    required property string modelData
                    label: "Clock: " + modelData
                    sel: Theme.clockStyle === modelData
                    onTapped: Theme.setEditClockStyle(modelData)
                }
            }
            Line { label: "Trip info: " + Theme.obcStyle
                   onTapped: Theme.setEditObcStyle(Theme.obcStyle === "list" ? "columns" : "list") }
        }
    }
}
