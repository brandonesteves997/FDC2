// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// FDC2's screen: Qt's own activity, plus the device's Recents button: an app that was in the app window and is picked there goes
// back into the window (AppWindow.away). The Home button comes in through HomeActivity.

public class MainActivity extends org.qtproject.qt.android.bindings.QtActivity {
    static volatile boolean front = false;       // on the screen, nothing covering it

    @Override protected void onResume() {
        super.onResume();
        if (!front) { AppWindow.cameBack(); hideFromRecents(); }
        front = true;
    }
    @Override protected void onStop() {
        front = false;
        AppWindow.away(this);
        super.onStop();
    }
    @Override protected void onDestroy() {
        front = false;
        super.onDestroy();
    }
    // as the home screen FDC2 is not one of the apps in Recents: closing all of them there must not close it
    private void hideFromRecents() {
        try {
            boolean home = HelperStarter.isHome(this);
            for (android.app.ActivityManager.AppTask t : getSystemService(android.app.ActivityManager.class).getAppTasks())
                t.setExcludeFromRecents(home);
        } catch (Throwable e) {
            android.util.Log.w("FDC2", "recents: " + e);
        }
    }
}
