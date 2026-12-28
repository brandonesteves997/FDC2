// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Covers the app in the app window for a moment and goes away again. CarPlay and Android Auto apps show a video the phone sends, and the
// phone only sends what changed in the picture. Moved into the window, such an app starts with an empty picture, so only the
// pieces that change turn up and the rest stays black. An app that was covered asks the phone for the whole picture again when it
// comes back. The helper opens this there (VirtualDisplayService.java > refreshLink).

import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;

public class BoxRefresh extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        overridePendingTransition(0, 0);
        new Handler(Looper.getMainLooper()).postDelayed(new Runnable() { public void run() {
            finishAndRemoveTask();
            overridePendingTransition(0, 0);
        } }, 1600);
    }
}
