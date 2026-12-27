// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// What Android opens when Home is pressed (FDC2 is the home screen). It shows nothing itself: it brings FDC2's one screen to the
// front. Android keeps a home screen apart from ordinary apps, so with FDC2's own screen as the home screen, Home made a second
// one whenever FDC2 had been opened from its icon, and Qt can only have one: it closed FDC2 and started it again, every time.

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

public class HomeActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        pressed(getIntent());
    }
    @Override protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        pressed(i);
    }
    // Home with FDC2 in front already: the same as the theme's Home button
    private void pressed(Intent i) {
        if (MainActivity.front && i != null && i.hasCategory(Intent.CATEGORY_HOME)) AppWindow.pressed("home");
    }
    @Override protected void onResume() {
        super.onResume();
        try {
            startActivity(new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_ANIMATION));
            overridePendingTransition(0, 0);
        } catch (Throwable e) {
            android.util.Log.w("FDC2", "home: " + e);
        }
    }
}
