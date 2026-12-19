import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// S3k: a part's layer inside its gauge: where it is now, and Bring forward / Send back (one step each press,
// past the next part that is switched on). insp is the Inspector.
Column {
    id: ls
    property var insp
    property string part: ""
    property string label: "Layer"
    width: parent ? parent.width : 280
    spacing: S.sp1
    readonly property string where: insp && insp.item ? insp.layerNote(part) : ""
    Text { text: ls.label + (ls.where !== "" ? "  ·  " + ls.where : ""); color: S.text; font.pixelSize: S.fs }
    Row {
        spacing: S.sp2
        UiButton { icon: "\u25B2"; label: "Bring forward"; tip: H.tip("partlayer"); enabled: ls.where !== "On top"; onClicked: ls.insp.layerMove(ls.part, 1) }
        UiButton { icon: "\u25BC"; label: "Send back"; tip: H.tip("partlayer"); enabled: ls.where !== "At the back"; onClicked: ls.insp.layerMove(ls.part, -1) }
    }
}
