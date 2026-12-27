// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick

// Runs something 30 times a second, on the same beat as everything else that moves (beat.h). dt: seconds since the last time
Item {
    id: ob
    property bool running: false
    signal tick(real dt)
    property bool held: false
    function sync(on) { if (on !== held) { held = on; Beat.use(on ? 1 : -1) } }
    onRunningChanged: sync(running)
    Component.onCompleted: sync(running)
    Component.onDestruction: sync(false)
    Connections { target: ob.running ? Beat : null; function onTick(dt) { ob.tick(dt) } }
}
