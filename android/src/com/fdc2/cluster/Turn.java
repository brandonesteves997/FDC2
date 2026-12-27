// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// The theme is always landscape. When the phone is held upright, FDC2's menus and setup pages turn to face you and the
// theme stays where it is (HeadUnitScreen.qml). This says how far they turn, from the device's own tilt sensor.

import android.app.Activity;
import android.content.Context;
import android.content.pm.ActivityInfo;
import android.graphics.Point;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Display;
import android.view.OrientationEventListener;
import android.view.WindowInsets;
import android.view.WindowManager;

public class Turn {
    private static final String TAG = "FDC2";
    private static OrientationEventListener ear;
    private static volatile int held = -1;        // how the content must be turned to face you, from the device's natural way up
    private static int land = -1;                 // the same for the landscape the theme is drawn in
    private static int last = 0;
    private static final Handler main = new Handler(Looper.getMainLooper());

    // the tilt sensor, only while FDC2 is in front
    public static void listen(final Context ctx, final boolean on) {
        main.post(() -> {
            try {
                if (ear == null) ear = new OrientationEventListener(ctx.getApplicationContext()) {
                    @Override public void onOrientationChanged(int deg) {
                        if (deg == ORIENTATION_UNKNOWN) return;                   // lying flat: keep the last one
                        int q = ((deg + 45) / 90 % 4) * 90, off = Math.abs(deg - (q == 0 && deg > 180 ? 360 : q));
                        if (off <= 32 || held < 0) held = (360 - q) % 360;       // in between: keep the last one
                    }
                };
                if (on && ear.canDetectOrientation()) ear.enable(); else ear.disable();
            } catch (Throwable e) { Log.w(TAG, "turn: " + e); }
        });
    }

    private static Display display(Context ctx) {
        Activity a = AppWindow.activity(ctx);
        return a == null ? null : a.getWindowManager().getDefaultDisplay();
    }

    // Phones are upright by nature, head units and most tablets are not: there it starts switched off (some head units'
    // sensors are mounted sideways)
    public static boolean phone(Context ctx) {
        try {
            Display d = display(ctx);
            if (d == null) return false;
            Point p = new Point();
            d.getRealSize(p);
            return (d.getRotation() % 2 == 0) == (p.y > p.x);
        } catch (Throwable e) { return false; }
    }

    // 0, 90 or 270: how far clockwise the menus turn on top of the landscape theme
    public static int now(Context ctx) {
        try {
            Display d = display(ctx);
            if (d == null) return last;
            Point p = new Point();
            d.getRealSize(p);
            if (p.x > p.y) land = d.getRotation() * 90;
            if (land < 0 || held < 0) return last;
            if (held == 180 && phone(ctx)) return last;                          // upside down
            int t = (held - land + 360) % 360;
            last = t == 180 ? 0 : t;                                             // the other landscape: Android turns the lot
        } catch (Throwable e) { Log.w(TAG, "turn: " + e); }
        return last;
    }

    // While a setup page is open the window itself may turn too, so Android's own questions face you as well
    public static void window(final Context ctx, final boolean free) {
        final Activity a = AppWindow.activity(ctx);
        if (a == null) return;
        a.runOnUiThread(() -> {
            try {
                WindowManager.LayoutParams lp = a.getWindow().getAttributes();
                lp.rotationAnimation = WindowManager.LayoutParams.ROTATION_ANIMATION_JUMPCUT;
                a.getWindow().setAttributes(lp);
                a.setRequestedOrientation(free ? ActivityInfo.SCREEN_ORIENTATION_SENSOR : ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
            } catch (Throwable e) { Log.w(TAG, "turn the window: " + e); }
        });
    }

    // the camera cut-out's depth (pixels), which is at the top when a phone is upright
    public static int cutOut(Context ctx) {
        try {
            Activity a = AppWindow.activity(ctx);
            if (a == null || Build.VERSION.SDK_INT < 28 || !phone(ctx)) return 0;
            WindowInsets in = a.getWindow().getDecorView().getRootWindowInsets();
            if (in == null || in.getDisplayCutout() == null) return 0;
            android.view.DisplayCutout c = in.getDisplayCutout();
            return Math.max(Math.max(c.getSafeInsetLeft(), c.getSafeInsetRight()), Math.max(c.getSafeInsetTop(), c.getSafeInsetBottom()));
        } catch (Throwable e) { return 0; }
    }
}
