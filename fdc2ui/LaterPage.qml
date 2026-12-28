// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// A page of the Android app that is not on the screen when FDC2 starts (the set-up wizards, All apps): made a moment after the theme, a
// bit at a time, or at once as soon as something asks for it (get). See HeadUnitScreen.qml > later.
Loader {
    id: lp
    property Item host                         // HeadUnitScreen
    property bool wanted: false
    readonly property bool open: item !== null && item.open
    function close() { if (item) item.close() }
    function get() { wanted = true; return item }
    active: host !== null && host.onAndroid && host.showMenu && !host.previewOnly && (wanted || host.later)
    asynchronous: !wanted
}
