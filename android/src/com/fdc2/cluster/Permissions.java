// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// The first-boot setup's permissions page (fdc2ui/FirstRun.qml, also Menu > Settings > Setup and permissions): which of
// the permissions FDC2 uses this version of Android has, whether each is allowed, and asking for them.
//   near    Nearby devices (Android 12+), or location on older ones: finding and using a Bluetooth OBD adapter
//   notify  notifications (Android 13+): the pairing code, "FDC2 is running"
//   mic     the microphone: the music visualiser
//   files   all files: importing themes from the storage or a USB stick
//   over    display over other apps: the pairing number pad
//   music   notification access: what is playing, for the Music player
// near, notify and mic are Android's own pop-up questions; files, over and music are switches on a Settings screen.

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class Permissions {
    private static final String TAG = "FDC2";
    private static final String NOTIFY = "android.permission.POST_NOTIFICATIONS";
    private static final int CODE = 7320;

    private static boolean has(Context ctx, String p) {
        return Build.VERSION.SDK_INT < 23 || ctx.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED;
    }

    // "near:1,notify:0,mic:0,files:0,over:1": only the ones this device has, 1 = allowed
    public static String state(Context ctx) {
        StringBuilder b = new StringBuilder();
        try {
            add(b, "near", ObdLink.granted(ctx));
            if (Build.VERSION.SDK_INT >= 33) add(b, "notify", has(ctx, NOTIFY));
            add(b, "mic", has(ctx, Manifest.permission.RECORD_AUDIO));
            add(b, "files", AppLauncher.hasStorageAccess(ctx));
            add(b, "over", PairPad.allowed(ctx));
            add(b, "music", MediaTap.allowed(ctx));
        } catch (Throwable e) {
            Log.w(TAG, "permissions: " + e);
        }
        return b.toString();
    }
    private static void add(StringBuilder b, String id, boolean ok) {
        if (b.length() > 0) b.append(',');
        b.append(id).append(ok ? ":1" : ":0");
    }

    // id: one of the above; "popups" = every missing pop-up question in one go; "details" = FDC2's own page in Android's
    // Settings, for a permission Android does not ask about any more (it stops after two refusals)
    public static void ask(Context ctx, String id) {
        try {
            if (id.equals("files")) { AppLauncher.requestStorageAccess(ctx); return; }
            if (id.equals("over")) { PairPad.askAllowed(ctx); return; }
            if (id.equals("music")) { MediaTap.askAllowed(ctx); return; }
            if (id.equals("details")) {
                Intent i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.getPackageName()));
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(i);
                return;
            }
            if (Build.VERSION.SDK_INT < 23) return;
            boolean all = id.equals("popups");
            List<String> want = new ArrayList<>();
            if (all || id.equals("near")) Collections.addAll(want, ObdLink.needed());
            if ((all || id.equals("notify")) && Build.VERSION.SDK_INT >= 33) want.add(NOTIFY);
            if (all || id.equals("mic")) want.add(Manifest.permission.RECORD_AUDIO);
            List<String> missing = new ArrayList<>();
            for (String p : want) if (!has(ctx, p)) missing.add(p);
            Activity a = AppWindow.activity(ctx);
            if (a != null && !missing.isEmpty()) a.requestPermissions(missing.toArray(new String[0]), CODE);
        } catch (Throwable e) {
            Log.w(TAG, "ask " + id + ": " + e);
        }
    }
}
