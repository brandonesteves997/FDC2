// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H

// Under a choice that can have your own (materials, scenes, cogs, lettering, icons): add one, open its folder, and what is wrong
// with any that cannot be used.
Column {
    id: op
    property string kind: ""                    // the folder
    property string add: "Add your own"
    property string what: ""                    // one of them, in a word
    signal added()                              // one was chosen from the computer
    width: parent ? parent.width : 280
    spacing: S.sp1
    Flow {
        width: parent.width; spacing: S.sp1
        UiButton { visible: Studio.canBrowse && op.kind !== "scenes" && op.kind !== "icons"; icon: "+"; label: op.add; tip: H.tip("ownparts"); onClicked: if (Studio.addFromComputer(op.kind) !== "") op.added() }
        UiButton { label: "Open the folder"; tip: H.tip("ownparts"); onClicked: Studio.openFolder(op.kind) }
        UiButton { label: "Look again"; tip: H.tip("ownparts"); onClicked: Studio.rescanAssets() }
    }
    Repeater {
        model: (Studio.assets[op.kind] || []).filter(function (a) { return (a.problem || "") !== "" })
        Text { required property var modelData; width: op.width; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall; text: modelData.name + ": " + modelData.problem }
    }
}
