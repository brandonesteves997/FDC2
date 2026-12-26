import QtQuick
import "Fonts.js" as Fonts

// Text that shrinks to fit the box it is given (no hard-coded pixel sizes).
// offX / offY nudge it (the text-position setting). Inside a mirrored (inverted) gauge it counter-mirrors itself so it stays readable.
Text {
    id: ft
    property real offX: 0
    property real offY: 0
    property bool isLabel: false              // the gauge's label: can be drawn as an icon (label setting Text / Icon / Off)
    function upProp(name) {
        var it = ft.parent
        while (it) {
            if (it[name] !== undefined) return it[name]
            it = it.parent
        }
        return undefined
    }
    readonly property real labRatio: isLabel ? (upProp("labScale") / upProp("tScale")) : 1     // label size relative to the size the value text uses
    readonly property bool showIcon: isLabel && upProp("labelIcon") === true
    MenuIcon {
        visible: ft.showIcon
        name: ft.showIcon ? ft.upProp("iconNm") : ""
        color: ft.color
        lineW: 1.6                              // S3: thinner, clearer gauge icons
        // no taller than the text it stands in for: the space left for it is one letter wide, so a taller one covers the number
        height: Math.min(ft.height * 0.85, ft.text.trim() === "" ? ft.height : ft.fontInfo.pixelSize)
        width: height
        y: (ft.height - height) / 2
        x: ft.horizontalAlignment === Text.AlignRight ? ft.width - ft.paintedWidth : (ft.horizontalAlignment === Text.AlignHCenter ? (ft.width - ft.paintedWidth) / 2 : 0)
    }
    function mirrorOf(axis) {
        var it = ft.parent
        while (it) {
            if (it.mirrorX !== undefined) return axis === 0 ? it.mirrorX : it.mirrorY
            it = it.parent
        }
        return 1
    }
    // layer: the gauge says where its text sits (zText), so the layer arrows can put it in front of or behind the bar / dial
    function layerOf() {
        var it = ft.parent
        while (it) {
            if (it.zText !== undefined) return it.zText
            it = it.parent
        }
        return 0
    }
    z: layerOf()
    function bodyOf(axis) {                // how far the gauge's shape was slid: the text cancels it so it stays put
        var it = ft.parent
        while (it) {
            if (it.bodyX !== undefined) return axis === 0 ? it.bodyX : it.bodyY
            it = it.parent
        }
        return 0
    }
    readonly property real pop: isLabel ? 1 : (upProp("popK") || 1)      // near the limit the number can grow
    readonly property real mx: mirrorOf(0)
    readonly property real my: mirrorOf(1)
    font.pixelSize: Math.max(8, height)
    font.family: Fonts.of(ft.parent) || Qt.application.font.family      // the item's own lettering (Style > Lettering)
    fontSizeMode: Text.Fit
    minimumPixelSize: 6
    wrapMode: Text.NoWrap
    elide: Text.ElideNone
    verticalAlignment: Text.AlignVCenter
    // S3k: a gauge draws its text as a layer of its own (its text loader); in the drawing itself the text is hidden
    readonly property real passK: upProp("textPass") === false ? 0 : 1
    transform: [
        Scale { origin.x: ft.width / 2; origin.y: ft.height / 2; xScale: ft.passK; yScale: ft.passK },
        Scale { origin.x: ft.width / 2; origin.y: ft.height / 2; xScale: ft.isLabel ? ft.labRatio : 1; yScale: ft.isLabel ? ft.labRatio : 1 },
        Scale { origin.x: ft.width / 2; origin.y: ft.height / 2; xScale: ft.pop; yScale: ft.pop },
        Scale { origin.x: ft.width / 2; origin.y: ft.height / 2; xScale: ft.mx; yScale: ft.my },
        Translate { x: ft.offX; y: ft.offY },
        Translate { x: -ft.bodyOf(0) * ft.mx; y: -ft.bodyOf(1) * ft.my },
        Translate { x: ft.isLabel ? (ft.upProp("labDx") - ft.upProp("valDx")) : 0; y: ft.isLabel ? (ft.upProp("labDy") - ft.upProp("valDy")) : 0 }
    ]
}
