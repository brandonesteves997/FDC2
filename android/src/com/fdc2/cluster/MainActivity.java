// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// FDC2's screen. Qt's own activity, plus the device's Home and Recents buttons:
//   Home while FDC2 is already in front: does what the theme's Home button does (AppBox.qml, HeadUnitScreen.qml).
//   Home from another app: Android brings FDC2 back, nothing more.
//   Recents: an app that was in the app window and is picked there goes back into the window (AppWindow.away).

import android.content.Intent;

public class MainActivity extends org.qtproject.qt.android.bindings.QtActivity {
    private boolean stopped = true;       // another screen has covered FDC2 since it was last in front

    @Override protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (!stopped && i != null && Intent.ACTION_MAIN.equals(i.getAction()) && i.hasCategory(Intent.CATEGORY_HOME))
            AppWindow.pressed("home");
    }
    @Override protected void onResume() {
        super.onResume();
        if (stopped) AppWindow.cameBack();
        stopped = false;
    }
    @Override protected void onStop() {
        stopped = true;
        AppWindow.away(this);
        super.onStop();
    }
}
