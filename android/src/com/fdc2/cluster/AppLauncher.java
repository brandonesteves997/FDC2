// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// FDC2 for Android: lists the apps on the device, opens settings screens, volume, storage. Apps inside the app
// window are AppWindow.java's job (FDC2 does not use floating windows). Called from C++ (fdc2ui/applauncher.cpp) through JNI. Every method catches its own errors,
// so a device that refuses something never crashes the cluster.

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.media.AudioManager;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

public class AppLauncher {
    private static final String TAG = "FDC2";
    private static final int ICON_PX = 128;

    // Every app with a launcher icon, except FDC2 itself, sorted by name. JSON: [{pkg, cls, label, icon}], where icon
    // is the path of a 128 px PNG in the app's cache folder (written once per app).
    public static String listApps(Context ctx) {
        JSONArray out = new JSONArray();
        try {
            PackageManager pm = ctx.getPackageManager();
            Intent main = new Intent(Intent.ACTION_MAIN, null);
            main.addCategory(Intent.CATEGORY_LAUNCHER);
            List<ResolveInfo> found = pm.queryIntentActivities(main, 0);
            File dir = new File(ctx.getCacheDir(), "appicons");
            dir.mkdirs();
            final String own = ctx.getPackageName();
            List<JSONObject> rows = new ArrayList<>();
            for (ResolveInfo r : found) {
                if (r.activityInfo == null) continue;
                String pkg = r.activityInfo.packageName;
                if (own.equals(pkg)) continue;
                String cls = r.activityInfo.name;
                File icon = new File(dir, pkg + "_" + Integer.toHexString(cls.hashCode()) + ".png");
                if (!icon.exists()) {
                    try {
                        Drawable d = r.loadIcon(pm);
                        Bitmap b = Bitmap.createBitmap(ICON_PX, ICON_PX, Bitmap.Config.ARGB_8888);
                        Canvas c = new Canvas(b);
                        d.setBounds(0, 0, ICON_PX, ICON_PX);
                        d.draw(c);
                        FileOutputStream f = new FileOutputStream(icon);
                        b.compress(Bitmap.CompressFormat.PNG, 100, f);
                        f.close();
                    } catch (Throwable e) {
                        Log.w(TAG, "icon for " + pkg + ": " + e);
                    }
                }
                JSONObject o = new JSONObject();
                o.put("pkg", pkg);
                o.put("cls", cls);
                o.put("label", String.valueOf(r.loadLabel(pm)));
                o.put("icon", icon.exists() ? icon.getAbsolutePath() : "");
                rows.add(o);
            }
            Collections.sort(rows, new Comparator<JSONObject>() {
                public int compare(JSONObject a, JSONObject b) {
                    return a.optString("label").compareToIgnoreCase(b.optString("label"));
                }
            });
            for (JSONObject o : rows) out.put(o);
        } catch (Throwable e) {
            Log.w(TAG, "listApps: " + e);
        }
        return out.toString();
    }

    // Opens the app full screen (FDC2 does not use floating windows). Returns "" or the error text.
    public static String launch(Context ctx, String pkg, String cls, int left, int top, int right, int bottom) {
        Intent i = new Intent(Intent.ACTION_MAIN);
        i.addCategory(Intent.CATEGORY_LAUNCHER);
        i.setComponent(new ComponentName(pkg, cls));
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
        return start(ctx, i);
    }

    // Android's Bluetooth settings full screen (pair the OBD adapter or a phone), for when the app window's helper
    // is not running: with it, FDC2 opens them inside the app window instead. Returns "" or the error text.
    public static String openBluetooth(Context ctx, int left, int top, int right, int bottom) {
        Intent i = new Intent(Settings.ACTION_BLUETOOTH_SETTINGS);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        return start(ctx, i);
    }

    private static String start(Context ctx, Intent i) {
        try {
            AppWindow.onPurpose();
            AppWindow.wholeScreenIsFine();
            ctx.startActivity(i);
            return "";
        } catch (Throwable e) {
            Log.w(TAG, "start " + i + ": " + e);
            return e.toString();
        }
    }

    // "Exit to head unit": opens the head unit's own home screen, the one FDC2 replaced. Pressing Home brings FDC2
    // back (when FDC2 was chosen as the home app). Returns "" or the error text.
    public static String openOtherHome(Context ctx) {
        try {
            PackageManager pm = ctx.getPackageManager();
            Intent home = new Intent(Intent.ACTION_MAIN);
            home.addCategory(Intent.CATEGORY_HOME);
            List<ResolveInfo> found = pm.queryIntentActivities(home, 0);
            String own = ctx.getPackageName();
            ResolveInfo pick = null;
            for (ResolveInfo r : found) {
                if (r.activityInfo == null) continue;
                String pkg = r.activityInfo.packageName;
                // skip FDC2 and Android's "fallback home" (a blank screen shown only while the phone starts)
                if (own.equals(pkg) || r.activityInfo.name.endsWith("FallbackHome")) continue;
                pick = r;
                break;
            }
            if (pick == null) return "no other home screen found";
            Intent i = new Intent(Intent.ACTION_MAIN);
            i.addCategory(Intent.CATEGORY_HOME);
            i.setComponent(new ComponentName(pick.activityInfo.packageName, pick.activityInfo.name));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            AppWindow.onPurpose();
            ctx.startActivity(i);
            return "";
        } catch (Throwable e) {
            Log.w(TAG, "openOtherHome: " + e);
            return e.toString();
        }
    }

    // ---- Volume: Android's own media volume (what Maps, Spotify and FDC2 play at) ----
    // "level,max,muted" e.g. "9,15,0"
    public static String volumeInfo(Context ctx) {
        try {
            AudioManager am = (AudioManager) ctx.getSystemService(Context.AUDIO_SERVICE);
            int cur = am.getStreamVolume(AudioManager.STREAM_MUSIC);
            int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
            boolean muted = Build.VERSION.SDK_INT >= 23 ? am.isStreamMute(AudioManager.STREAM_MUSIC) : cur == 0;
            return cur + "," + max + "," + (muted ? 1 : 0);
        } catch (Throwable e) {
            Log.w(TAG, "volumeInfo: " + e);
            return "";
        }
    }

    // level: 0..max (see volumeInfo); a negative level only toggles mute
    public static String setVolume(Context ctx, int level) {
        try {
            AudioManager am = (AudioManager) ctx.getSystemService(Context.AUDIO_SERVICE);
            if (level < 0) {
                if (Build.VERSION.SDK_INT >= 23)
                    am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_TOGGLE_MUTE, 0);
                return "";
            }
            int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
            if (Build.VERSION.SDK_INT >= 23 && am.isStreamMute(AudioManager.STREAM_MUSIC))
                am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_UNMUTE, 0);
            am.setStreamVolume(AudioManager.STREAM_MUSIC, Math.max(0, Math.min(max, level)), 0);
            return "";
        } catch (Throwable e) {
            Log.w(TAG, "setVolume: " + e);
            return e.toString();
        }
    }

    // Android's sound settings (ringtone, alarm, media ...) full screen (inside the app window when the helper runs)
    public static String openSoundSettings(Context ctx, int left, int top, int right, int bottom) {
        Intent i = new Intent(Settings.ACTION_SOUND_SETTINGS);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        return start(ctx, i);
    }
}
