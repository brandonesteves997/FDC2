// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S

// A group in the settings panel: a solid row (UiFoldRow). Open, the row turns blue and its settings sit under it in a panel
// of their own with a blue edge, so it is plain which group is open and where it ends. Hidden when it has nothing to show
// (shown: false). A tab's main group starts open (open: true).
Item {
    id: sec
    property string title: ""
    property bool open: false            // starts closed, except a tab's main group
    property bool shown: true
    property string note: ""                 // small text right of the title
    property string tip: ""                  // (i) beside the title
    property bool canBeOn: false             // an effect: a dot on the row shows that it is on
    default property alias content: body.data
    visible: shown
    width: parent ? parent.width : 300
    height: open ? head.height + body.height + S.sp4 : head.height + S.sp2
    Rectangle { visible: sec.open; x: 8; width: parent.width - 16; height: head.height + body.height; radius: S.radius; color: S.panel2; border.color: S.accent }
    UiFoldRow { id: head; x: 8; width: parent.width - 16; label: sec.title; value: sec.note; tip: sec.tip; open: sec.open; canBeOn: sec.canBeOn; onPressed: { sec.open = !sec.open; if (sec.open) head.reveal(sec) } }
    Column {
        id: body
        visible: sec.open
        x: 18; y: head.height; width: parent.width - 36
        spacing: S.sp3
        topPadding: S.sp3
        bottomPadding: S.sp4
    }
}
