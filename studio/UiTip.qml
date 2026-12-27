// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// Hover tip: put it inside a control and bind hovered to the control's mouse area. After a short wait a small bubble with text
// appears under the control, over everything else. There are thousands of these, so each is only its words: the one bubble that
// shows them is TipBubble.qml, in the main window.
Item {
    id: tp
    property string text: ""
    property bool hovered: false
    property Item target: parent
    width: 0; height: 0
    onHoveredChanged: { if (!S.tips) return; if (hovered && text !== "") S.tips.begin(tp); else if (!hovered) S.tips.end(tp) }
    onVisibleChanged: if (!visible && S.tips) S.tips.end(tp)
    onTextChanged: if (hovered && S.tips) { if (text === "") S.tips.end(tp); else S.tips.begin(tp) }
    Component.onDestruction: if (S.tips) S.tips.end(tp)
}
