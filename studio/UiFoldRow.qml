import QtQuick
import "UiStyle.js" as S

// The one drop-down row of the Studio: its name, what is chosen now, and an arrow. Every fold, settings group, parts
// group, help group and pick list shows this same row, so anything that opens looks and works alike.
Rectangle {
    id: fr
    property string label: ""
    property string sub: ""                  // a second, quieter line
    property string value: ""                // what is chosen now, or how many there are
    property string tip: ""                  // (i) beside the name
    property bool open: false
    property bool enabledRow: true
    property int role: Accessible.Button
    property alias key: rk                   // the keyboard part, for a pick list's own keys
    property real lead: 0                    // room for something in front of the name (a colour swatch)
    readonly property bool hovered: fm.containsMouse
    property bool byKey: false               // pressed from the keyboard, not the mouse
    signal pressed()
    width: parent ? parent.width : 280
    height: sub !== "" ? 46 : S.rowH
    radius: S.radius
    color: fm.pressed ? S.btnPress : (fm.containsMouse ? S.hover : S.row)
    border.color: open ? S.accent : S.line
    Text { id: fl; x: 12 + fr.lead; y: fr.sub !== "" ? 6 : (parent.height - height) / 2; text: fr.label; color: S.text; font.pixelSize: S.fs; font.bold: true
           width: Math.min(implicitWidth, parent.width - x - 34 - (fr.tip !== "" ? 26 : 0)); elide: Text.ElideRight }
    Text { visible: fr.sub !== ""; x: 12; y: 25; width: parent.width - 24; elide: Text.ElideRight; text: fr.sub; color: S.dim; font.pixelSize: S.fsSmall }
    Text { anchors.right: chev.left; anchors.rightMargin: S.sp2; anchors.verticalCenter: fl.verticalCenter
           width: Math.max(0, chev.x - S.sp2 - fl.x - fl.width - (fr.tip !== "" ? 32 : 10)); horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
           text: fr.value; color: S.dim; font.pixelSize: S.fsSmall }
    Text { id: chev; anchors.right: parent.right; anchors.rightMargin: S.sp3; anchors.verticalCenter: fl.verticalCenter
           text: fr.open ? "▴" : "▾"; color: S.text; font.pixelSize: S.fs }
    MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; enabled: fr.enabledRow; cursorShape: Qt.PointingHandCursor; onClicked: fr.pressed() }
    UiKey { id: rk; enabled: fr.enabledRow; name: fr.label + (fr.value !== "" ? ", " + fr.value : ""); role: fr.role; on: fr.role === Accessible.Button ? (fr.open ? "yes" : "no") : ""; onPress: { fr.byKey = true; fr.pressed(); fr.byKey = false } }
    UiInfo { visible: fr.tip !== ""; x: fl.x + fl.width + 8; anchors.verticalCenter: fl.verticalCenter; tip: fr.tip }
}
