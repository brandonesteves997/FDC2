import QtQuick
import E85Vis
import "VisDefaults.js" as VD

// S3v: the music visualiser widget. It moves with the music playing on the head unit (or the microphone): bars,
// lines, a terrain or a sphere, flat (2D) or in 3D with depth. The drawing is VisualiserItem (C++); the sound is
// Spectrum (AudioSpectrum, published by the core). Settings are in cfg.cluster, all starting vz_ (VisDefaults.js has
// the standard of each, per style). Several visualisers can be on the screen, each with its own settings.
WidgetBase {
    id: vz
    readonly property var cl: cfg.cluster || ({})
    function g(k) { return VD.get(cl, k) }
    readonly property bool hasSound: typeof Spectrum !== "undefined" && Spectrum !== null
    readonly property string uid: (cfg.id || "vis") + "_" + Math.floor(Math.random() * 1e6)
    readonly property string src: g("src")
    readonly property bool want: visible && width > 4 && height > 4

    function attachNow() {
        if (!hasSound) return
        if (want) Spectrum.attach(uid, src)
        else Spectrum.detach(uid)
    }
    onWantChanged: attachNow()
    onSrcChanged: attachNow()
    Component.onCompleted: attachNow()
    Component.onDestruction: if (hasSound) Spectrum.detach(uid)

    function bandList() {
        if (!g("bands")) return []
        var out = []
        for (var i = 1; i <= 3; ++i)
            out.push({ on: g("b" + i + "on"), from: g("b" + i + "from"), to: g("b" + i + "to"), act: g("b" + i + "act") })
        return out
    }

    VisualiserItem {
        id: art
        anchors.fill: parent
        clip: true                                  // the floor grid can reach past the widget
        spectrum: vz.hasSound ? Spectrum : null
        running: vz.want
        style: vz.g("style")
        variant: vz.g("var")
        threeD: vz.g("3d")
        count: vz.g("count")
        rows: vz.g("rows")
        effectSize: vz.g("size")
        depth: vz.g("depth")
        intensity: vz.g("int")
        smoothing: vz.g("smooth")
        lineWidth: vz.g("lw") * Math.max(0.6, vz.u / 300)
        gap: vz.g("gap")
        yaw: vz.g("yaw")
        pitch: vz.g("pitch")
        zoom: vz.g("zoom")
        spin: vz.g("spin")
        fog: vz.g("fog")
        glow: vz.g("glow")
        speed: vz.g("speed")
        idle: vz.g("idle")
        floor: vz.g("floor")
        mirror: vz.g("mirror")
        hideBehind: vz.g("hide")
        colourBy: vz.g("colby")
        colLow: vz.pc("visLow", "#00E5FF")
        colMid: vz.pc("visMid", "#7C4DFF")
        colHigh: vz.pc("visHigh", "#FF2D95")
        colFloor: vz.pc("visFloor", Qt.rgba(0, 0.9, 1, 0.28))
        colFill: vz.pc("visFill", Qt.rgba(0, 0, 0, 0.9))
        bands: vz.bandList()
        smoothEdges: vz.g("aa")
    }

    // the sound can't be heard: a short line saying why (and what to do), only in the car
    Text {
        visible: vz.hasSound && ["noaccess", "nosound", "failed", "asking"].indexOf(Spectrum.status) >= 0 && vz.height > 60
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: vz.u * 0.03
        width: parent.width * 0.9
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: vz.hasSound ? Spectrum.statusText : ""
        color: vz.dimText
        font.pixelSize: Math.max(10, vz.u * 0.05)
    }
}
