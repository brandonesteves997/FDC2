import QtQuick
import FDC2Code

// A widget someone wrote (codewidget.h) on the screen, or a plain word about why it is not showing.
WidgetBase {
    id: cw
    property bool live: false                   // on the screen itself: the button to allow it works
    readonly property var cl: cfg.cluster || ({})
    readonly property string wid: cl.wid || ""
    readonly property var about: { var s = CodeWidgets.stamp; return CodeWidgets.info(wid) }
    readonly property var sets: { var o = {}; for (var k in cl) if (k.indexOf("cw_") === 0) o[k.slice(3)] = cl[k]; return o }
    CodeWidget {
        id: view
        anchors.fill: parent
        wid: cw.wid
        settings: cw.sets
        look: ({ accent: cw.accent, needle: cw.needle, numbers: cw.dialText, text: cw.textColor, dimText: cw.dimText, track: cw.dimColor,
                 danger: cw.redZone, warning: cw.warningZone, night: Theme.night, still: Config.reduceMotion })
    }
    Rectangle {                                  // so the words can be read over a picture
        visible: ask.visible; anchors.centerIn: ask; width: Math.min(cw.width, ask.width + cw.u * 0.08); height: Math.min(cw.height, ask.height + cw.u * 0.08)
        radius: Math.min(16, cw.u * 0.03); color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.94); border.color: Theme.cardBorder
    }
    Column {
        id: ask
        visible: view.state !== "ok"
        anchors.centerIn: parent; width: Math.min(parent.width * 0.9, Math.max(260, cw.u * 0.9)); spacing: cw.u * 0.05
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; font.bold: true
               font.pixelSize: Math.max(8, Math.min(26, cw.u * 0.11)); color: cw.textColor; text: cw.about.name || cw.wid || "Widget" }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
               font.pixelSize: Math.max(7, Math.min(20, cw.u * 0.08)); color: cw.dimText
               text: view.state === "blocked" ? "This widget runs code" + (cw.about.author ? " by " + cw.about.author : "") + ". Only allow it if you trust where it came from."
                   : view.state === "missing" ? "This widget is not on this device" : view.problem }
        ActionButton {
            visible: view.state === "blocked" && cw.live
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, Math.max(140, Math.min(300, cw.u * 0.6))); height: Math.max(48, Math.min(76, cw.u * 0.16))
            label: "Allow it"; highlight: true
            onClicked: CodeWidgets.allow(cw.wid)
        }
    }
}
