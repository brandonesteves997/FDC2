// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Starts FDC2's helper (HelperServer) without Shizuku and without a computer: FDC2 talks to the device's own adb
// over Wireless debugging (Android 11+), the way Shizuku's "Start via Wireless debugging" does, using the
// libadb-android library (Apache-2.0). Steps:
//   1. Pairing, once: Developer options > Wireless debugging > Pair device with pairing code. FDC2 shows a
//      notification with a box for the 6-digit code (the pairing pop-up closes if you leave Settings).
//   2. Start: FDC2 connects to Wireless debugging, runs the helper's start line (HelperServer.java) and lets go.
//      The helper keeps running until the device restarts. It also allows FDC2 to switch Wireless debugging on by
//      itself, so after a restart FDC2 starts the helper on its own: when FDC2 opens, and again whenever Wi-Fi
//      connects (in the car the hotspot usually connects after FDC2 has opened).
//   3. S3r: once connected, FDC2 also switches on adb on 127.0.0.1:5555 (until the head unit restarts), so if the
//      helper stops (some head units stop it when Wi-Fi goes) FDC2 starts it again by itself, with no Wi-Fi. The
//      first time, Android may ask "Allow USB debugging?" for FDC2's key: tick Always allow.
// Fallback: adb over plain TCP on 127.0.0.1:5555 (emulators like BlueStacks, some head units). And from a computer:
//   adb shell sh /sdcard/Android/data/<package>/files/fdc2-helper.sh
// S3v, less to do by hand:
//   - the pairing code goes into FDC2's own number pad floating over Settings (PairPad.java, needs "Display over
//     other apps"); the notification stays as the backup, pinned until the code is in or Cancel is tapped
//   - the first time the helper starts it also gives FDC2 its other permissions (Bluetooth, notifications, files,
//     no battery saving) and makes FDC2 the home screen app (unless the wizard's home screen switch is off)
//   - root: where the head unit has root, FDC2 starts the helper with it (no Wi-Fi, no pairing)
//   - where adb asks before letting anyone in (ro.adb.secure=1), it asks adb to listen on 127.0.0.1:5555 after every
//     restart too (persist.adb.tcp.port), so the helper starts with no Wi-Fi from then on. Many head units refuse
//     this setting; then nothing changes.

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.RemoteInput;
import android.content.BroadcastReceiver;
import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.provider.Settings;
import android.util.Log;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.InetAddress;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.security.spec.PKCS8EncodedKeySpec;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

import io.github.muntashirakon.adb.AbsAdbConnectionManager;
import io.github.muntashirakon.adb.AdbPairingRequiredException;
import io.github.muntashirakon.adb.AdbStream;
import io.github.muntashirakon.adb.android.AdbMdns;

public class HelperStarter {
    private static final String TAG = "FDC2-HS";
    private static final String PREFS = "fdc2_helper";
    private static final String CHANNEL = "fdc2_pair";
    private static final int NOTE_ID = 4714;
    static final String ACTION_PAIR = "com.fdc2.cluster.PAIR_CODE";
    static final String ACTION_AGAIN = "com.fdc2.cluster.HELPER_AGAIN";
    static final String ACTION_CANCEL = "com.fdc2.cluster.PAIR_CANCEL";
    private static final String WSS = "android.permission.WRITE_SECURE_SETTINGS";
    private static final String NOTIFY = "android.permission.POST_NOTIFICATIONS";

    private static Handler work;
    private static volatile boolean busy;
    private static volatile String status = "";     // the last start or pairing result, for the menu
    private static boolean autoTried;
    private static boolean watching;

    public static boolean busy() { return busy; }
    public static String status() { return status; }

    public static boolean paired(Context ctx) {
        return prefs(ctx).getBoolean("paired", false);
    }

    // The start line the helper runs with (also saved as a script, for starting from a computer)
    public static String command(Context ctx) {
        return "CLASSPATH=" + ctx.getApplicationInfo().sourceDir + " setsid app_process /system/bin --nice-name=fdc2_helper "
                + HelperServer.class.getName() + " " + ctx.getPackageName() + " </dev/null >/dev/null 2>&1 &";
    }

    // Where the script for a computer is: adb shell sh <this>
    public static String scriptPath(Context ctx) {
        return "/sdcard/Android/data/" + ctx.getPackageName() + "/files/fdc2-helper.sh";
    }

    public static void writeScript(Context ctx) {
        try {
            File dir = ctx.getExternalFilesDir(null);
            if (dir == null) return;
            try (FileOutputStream o = new FileOutputStream(new File(dir, "fdc2-helper.sh"))) {
                o.write(("#!/system/bin/sh\n# Starts FDC2's helper (apps inside the app window). Run: adb shell sh " + scriptPath(ctx)
                        + "\n" + command(ctx) + "\nsleep 2\necho \"FDC2 helper started\"\n").getBytes(StandardCharsets.UTF_8));
            }
        } catch (Throwable e) {
            Log.w(TAG, "script: " + e);
        }
    }

    // ---- start ----
    // Called when FDC2 starts: if it was paired before, starts the helper with no questions
    public static void autoStart(Context ctx) {
        if (autoTried) return;
        autoTried = true;
        writeScript(ctx);
        watchWifi(ctx);
        if ((paired(ctx) || rootWorked(ctx)) && !AppWindow.helperReady()) start(ctx);
    }

    // S3v: root started the helper before (no pairing needed)
    static boolean rootWorked(Context ctx) { return prefs(ctx).getBoolean("root_ok", false); }

    // S3v: the wizard's "make FDC2 the home screen" switch; the helper does it when it starts
    public static void setWantHome(Context ctx, boolean on) { prefs(ctx).edit().putBoolean("want_home", on).apply(); }

    // S3v: adb listens on 127.0.0.1:5555 after every restart (the helper set it once)
    public static boolean noWifiNeeded(Context ctx) { return rootWorked(ctx) || prefs(ctx).getBoolean("persist_ok", false); }

    // S3r: the helper stopped (on some head units it goes when Wi-Fi does): start it again, at most every 8 s.
    // Without Wi-Fi this goes through adb on 127.0.0.1:5555, which FDC2 switches on the first time each start-up.
    private static long lastTry, lastScan = -1000000;
    private static volatile boolean quiet;
    public static void maybeRestart(Context ctx) {
        if (busy || !(paired(ctx) || rootWorked(ctx)) || AppWindow.helperReady()) return;
        long now = android.os.SystemClock.elapsedRealtime();
        if (now - lastTry < 8000) return;
        lastTry = now;
        quiet = true;                                       // by itself, over and over: a short look, and the ports only every few minutes
        start(ctx);
        quiet = false;
    }

    // Wireless debugging only works on Wi-Fi: each time Wi-Fi connects, start the helper if it isn't running
    private static void watchWifi(Context ctx) {
        if (watching || Build.VERSION.SDK_INT < 30) return;
        watching = true;
        final Context app = ctx.getApplicationContext();
        try {
            ConnectivityManager cm = (ConnectivityManager) app.getSystemService(Context.CONNECTIVITY_SERVICE);
            NetworkRequest req = new NetworkRequest.Builder().addTransportType(NetworkCapabilities.TRANSPORT_WIFI).build();
            cm.registerNetworkCallback(req, new ConnectivityManager.NetworkCallback() {
                @Override public void onAvailable(Network n) {
                    Log.i(TAG, "Wi-Fi connected");
                    work().postDelayed(() -> {
                        if (paired(app) && !AppWindow.helperReady() && !busy) start(app);
                    }, 4000);
                }
            });
        } catch (Throwable e) {
            Log.w(TAG, "Wi-Fi watch: " + e);
        }
    }

    public static void start(Context ctx) {
        final Context app = ctx.getApplicationContext();
        if (Build.VERSION.SDK_INT < 29) { status = "Needs Android 10 or newer"; return; }
        if (AppWindow.helperReady()) { status = ""; return; }
        if (busy) return;
        busy = true;
        final boolean byItself = quiet;
        status = "Starting the helper...";
        work().post(() -> {
            try {
                gently = byItself;
                status = doStart(app);
            } catch (Throwable e) {
                status = "Could not start: " + e.getMessage();
            } finally {
                gently = false;
                busy = false;
            }
            Log.i(TAG, "start: " + (status.isEmpty() ? "ok" : status));
        });
    }

    // S3v: everything the helper sets up as well, run with adb's (or root's) rights just before it starts:
    // FDC2's permissions, no battery saving, the home screen (if wanted), and adb on 127.0.0.1:5555 after restarts
    static String setupLine(Context ctx) {
        String p = ctx.getPackageName();
        StringBuilder b = new StringBuilder();
        for (String perm : new String[] { NOTIFY, "android.permission.BLUETOOTH_CONNECT", "android.permission.BLUETOOTH_SCAN",
                                          "android.permission.ACCESS_FINE_LOCATION", WSS })
            b.append("pm grant ").append(p).append(' ').append(perm).append(" 2>/dev/null; ");
        b.append("appops set ").append(p).append(" SYSTEM_ALERT_WINDOW allow 2>/dev/null; ");
        b.append("appops set ").append(p).append(" RUN_ANY_IN_BACKGROUND allow 2>/dev/null; ");
        b.append("cmd notification allow_listener ").append(p).append("/com.fdc2.cluster.MediaListener >/dev/null 2>&1; ");      // the Music player
        b.append("dumpsys deviceidle whitelist +").append(p).append(" >/dev/null 2>&1; ");
        if (prefs(ctx).getBoolean("want_home", true) && !isHome(ctx))
            b.append("cmd role add-role-holder --user 0 android.app.role.HOME ").append(p).append(" 2>/dev/null || cmd package set-home-activity ")
             .append(p).append("/com.fdc2.cluster.HomeActivity >/dev/null 2>&1; ");
        // only where adb asks before letting anyone in: an open port on a head unit that doesn't ask would let anyone
        // on the same Wi-Fi control it
        b.append("if [ \"$(getprop ro.adb.secure)\" = 1 ]; then setprop persist.adb.tcp.port 5555 2>/dev/null; fi; ");
        b.append("echo FDC2-PERSIST=$(getprop persist.adb.tcp.port); ");
        return b.toString();
    }

    private static void notePersist(Context ctx, String out) {
        boolean ok = out != null && out.contains("FDC2-PERSIST=5555");
        prefs(ctx).edit().putBoolean("persist_ok", ok).apply();
        Log.i(TAG, "adb on 127.0.0.1:5555 after restarts: " + (ok ? "yes" : "no (this head unit doesn't allow it)"));
    }

    // S3v: root, where the head unit has it: starts the helper with no Wi-Fi and no pairing. True if it answered.
    private static boolean rootStart(Context ctx) {
        boolean hasSu = false;
        for (String d : new String[] { "/system/bin/su", "/system/xbin/su", "/sbin/su", "/su/bin/su", "/debug_ramdisk/su",
                                       "/data/adb/magisk/su" })
            if (new File(d).exists()) { hasSu = true; break; }
        if (!hasSu) return false;
        try {
            status = "Starting the helper with root\u2026";
            Process pr = Runtime.getRuntime().exec(new String[] { "su", "-c", setupLine(ctx) + command(ctx) + " sleep 2" });
            boolean done = Build.VERSION.SDK_INT >= 26 ? pr.waitFor(25, TimeUnit.SECONDS) : pr.waitFor() >= 0;
            if (!done) { pr.destroy(); return false; }
            for (int i = 0; i < 40 && !AppWindow.helperReady(); ++i) Thread.sleep(150);
            if (!AppWindow.helperReady()) return false;
            prefs(ctx).edit().putBoolean("root_ok", true).apply();
            Log.i(TAG, "helper started with root");
            return true;
        } catch (Throwable e) {
            Log.i(TAG, "root: " + e);
            return false;
        }
    }

    private static String doStart(Context ctx) throws Exception {
        writeScript(ctx);
        if (rootStart(ctx)) return "";
        boolean turnedOn = wirelessDebugging(ctx, true);
        if (turnedOn) Thread.sleep(2500);                   // give it a moment to come up
        Adb adb = null;
        boolean viaTls = false;
        String why = "", tlsError = "";
        try {
            // S3r: adb on 127.0.0.1:5555 first: there after FDC2 switched it on earlier this start-up (no Wi-Fi needed)
            {
                Adb l = new Adb(ctx);
                try { if (l.connect("127.0.0.1", 5555)) adb = l; } catch (Throwable e) { Log.i(TAG, "no adb on 127.0.0.1:5555 yet: " + e); }
            }
            if (adb == null && Build.VERSION.SDK_INT >= 30) {
                Adb a = new Adb(ctx);
                status = "Connecting to Wireless debugging\u2026";
                try {
                    if (connectWireless(ctx, a)) { adb = a; viaTls = true; }
                    else why = "wifi";
                } catch (AdbPairingRequiredException e) {
                    why = "pair";
                } catch (Throwable e) {
                    why = "wifi";
                    Log.w(TAG, "Wireless debugging connection: " + e);
                    tlsError = e.toString();
                }
            }
            if (adb == null) {                                // plain adb over TCP (emulators, some head units)
                Adb a = new Adb(ctx);
                try {
                    if (a.connect("127.0.0.1", 5555)) adb = a;
                } catch (Throwable e) {
                    Log.i(TAG, "no adb on 127.0.0.1:5555: " + e);
                }
            }
            if (adb == null) {
                if (Build.VERSION.SDK_INT < 30) return "Android 10: start it from a computer (see the right side)";
                if (why.equals("pair") || !paired(ctx)) { setPaired(ctx, false); return "Pair FDC2 with Wireless debugging first"; }
                if (wirelessOff(ctx)) return "Wireless debugging is off. Switch it on again in Developer options, then tap Try again (or Start now in FDC2). The pairing is kept.";
                Log.w(TAG, "no way in: " + tlsError);
                return "FDC2 is paired, but can't reach Wireless debugging. Switch Wireless debugging off and on again, wait five seconds, then tap Try again (or Start now in FDC2).";
            }
            // S3r: switch on adb on 127.0.0.1:5555 too (until the head unit restarts) and start the helper through that.
            // adb restarting (switching modes, or Wi-Fi going away on some head units) stops everything started
            // through it, the helper included; adb on 127.0.0.1 comes back by itself, so FDC2 can start the helper
            // again then with no Wi-Fi. (Before the helper starts: asking adb to switch would stop it.)
            if (viaTls) {
                try {
                    AdbStream t = adb.openStream("tcpip:5555");
                    ByteArrayOutputStream o = new ByteArrayOutputStream();
                    try (InputStream in = t.openInputStream()) {
                        byte[] buf = new byte[256];
                        for (int n; o.size() < 1024 && (n = in.read(buf)) > 0; ) o.write(buf, 0, n);
                    } catch (Throwable ignored) { }
                    Log.i(TAG, "adb on 127.0.0.1:5555: " + o.toString("UTF-8").trim());
                    try { adb.disconnect(); } catch (Throwable ignored) {}
                    adb = null;
                    status = "Connecting to adb on this head unit (tick Always allow if it asks) ...";
                    for (int i = 0; i < 8 && adb == null; ++i) {        // adb restarts; the first time Android asks to allow it
                        Thread.sleep(1500);
                        Adb l = new Adb(ctx);
                        try { if (l.connect("127.0.0.1", 5555)) adb = l; } catch (Throwable e) { Log.i(TAG, "127.0.0.1:5555 not yet: " + e); }
                    }
                } catch (Throwable e) {
                    Log.i(TAG, "adb on 127.0.0.1:5555: " + e);
                }
                if (adb == null) {                                 // no luck: back through Wireless debugging, as before
                    Adb a = new Adb(ctx);
                    if (connectWireless(ctx, a)) adb = a;
                    else return "Almost there: the connection dropped while starting. Tap Try again (or Start now in FDC2).";
                }
            }
            status = "Starting the helper\u2026";
            // sleep 2: the helper must have left this adb session before it closes, or Android stops it with it
            String out = shell(adb, setupLine(ctx) + command(ctx) + " sleep 2; echo FDC2-STARTED; pidof fdc2_helper");
            Log.i(TAG, "shell: " + out.trim());
            notePersist(ctx, out);
            setPaired(ctx, true);

            try { adb.disconnect(); } catch (Throwable ignored) {}
        } finally {
            // S3r: Wireless debugging stays on: switching it off stops the helper too on some head units
        }
        for (int i = 0; i < 40 && !AppWindow.helperReady(); ++i) Thread.sleep(150);
        return AppWindow.helperReady() ? "" : "The helper started but did not answer";
    }

    // ---- finding Wireless debugging on this device ----
    // It listens on a port that is another one each time it is switched on, and Android announces that port on the network (mDNS). The
    // announcement often does not come: some phones drop it seconds after pairing, some routers hold it back, and the library looks once and
    // says nothing when that fails. So it is listened for from before the pairing on, looked for again and again, and in the end the
    // port is found without it, by asking this device's own ports which of them is adb.
    private static boolean gently;                      // on the worker thread: this start is one FDC2 tries by itself
    private static volatile String hintHost = "";
    private static volatile int hintPort = -1;
    private static AdbMdns listenForPort(Context ctx) {
        AdbMdns m = new AdbMdns(ctx, AdbMdns.SERVICE_TYPE_TLS_CONNECT, (h, p) -> {
            if (h != null && p > 0) { hintHost = h.getHostAddress(); hintPort = p; Log.i(TAG, "Wireless debugging announced on port " + p); }
            else hintPort = -1;
        });
        try { m.start(); } catch (Throwable e) { Log.w(TAG, "listening for the port: " + e); }
        return m;
    }
    private static boolean tryPort(Adb a, String host, int port) throws AdbPairingRequiredException {
        try { return a.connect(host, port); }
        catch (AdbPairingRequiredException e) { throw e; }
        catch (Throwable e) { Log.i(TAG, host + ":" + port + ": " + e); return false; }
    }
    private static boolean connectWireless(Context ctx, Adb a) throws AdbPairingRequiredException, InterruptedException {
        AdbPairingRequiredException refused = null;
        for (int round = 0; round < (gently ? 1 : 3); ++round) {
            AdbMdns m = listenForPort(ctx);
            try {
                for (int i = 0; i < 25 && hintPort <= 0; ++i) Thread.sleep(200);
                int p = hintPort;
                String h = hintHost;
                try { if (p > 0 && (tryPort(a, "127.0.0.1", p) || tryPort(a, h, p))) return true; }
                catch (AdbPairingRequiredException e) { refused = e; }
            } finally {
                try { m.stop(); } catch (Throwable ignored) { }
            }
            hintPort = -1;
            if (wirelessOff(ctx)) break;
            long now = android.os.SystemClock.elapsedRealtime();
            if (gently && now - lastScan < 180000) break;
            lastScan = now;
            status = "Looking for Wireless debugging\u2026";
            for (int q : adbPorts()) {
                try { if (tryPort(a, "127.0.0.1", q)) return true; }
                catch (AdbPairingRequiredException e) { refused = e; }
            }
            if (refused != null) throw refused;
            Thread.sleep(1500);
        }
        return false;
    }
    // Android says that the switch is off (some do not tell: then this is false)
    private static boolean wirelessOff(Context ctx) {
        try { return Settings.Global.getInt(ctx.getContentResolver(), "adb_wifi_enabled") == 0; } catch (Throwable e) { return false; }
    }
    // This device's own open ports that answer as adb's encrypted door does (it says STLS). Only 127.0.0.1: nothing goes onto the network
    private static java.util.List<Integer> adbPorts() throws InterruptedException {
        final java.util.List<Integer> out = java.util.Collections.synchronizedList(new java.util.ArrayList<>());
        final AtomicInteger next = new AtomicInteger(30000);
        Thread[] t = new Thread[32];
        for (int i = 0; i < t.length; ++i) {
            t[i] = new Thread(() -> {
                for (int p; (p = next.getAndIncrement()) <= 65535; )
                    try (java.net.Socket s = new java.net.Socket()) {
                        s.connect(new java.net.InetSocketAddress("127.0.0.1", p), 250);
                        s.setSoTimeout(1200);
                        s.getOutputStream().write(hello());
                        byte[] b = new byte[4];
                        InputStream in = s.getInputStream();
                        int n = 0;
                        for (int k; n < 4 && (k = in.read(b, n, 4 - n)) > 0; ) n += k;
                        if (n == 4 && new String(b, StandardCharsets.US_ASCII).equals("STLS")) { out.add(p); Log.i(TAG, "adb found on port " + p); }
                    } catch (Throwable ignored) { }
            }, "fdc2-ports");
            t[i].start();
        }
        for (Thread x : t) x.join(25000);
        return new java.util.ArrayList<>(out);
    }
    // adb's own first message: CNXN, protocol version, largest message, "host::"
    static byte[] hello() {
        byte[] d = "host::\0".getBytes(StandardCharsets.US_ASCII);
        int sum = 0;
        for (byte x : d) sum += x & 0xff;
        java.nio.ByteBuffer b = java.nio.ByteBuffer.allocate(24 + d.length).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        b.putInt(0x4e584e43).putInt(0x01000001).putInt(1024 * 1024).putInt(d.length).putInt(sum).putInt(~0x4e584e43).put(d);
        return b.array();
    }

    private static String shell(Adb adb, String cmd) throws Exception {
        AdbStream s = adb.openStream("shell:" + cmd);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (InputStream in = s.openInputStream()) {
            byte[] buf = new byte[1024];
            for (int n; out.size() < 16384 && (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
        } catch (Throwable e) {
            Log.i(TAG, "shell ended: " + e);
        }
        try { s.close(); } catch (Throwable ignored) {}
        return out.toString("UTF-8");
    }

    // Switches Wireless debugging on (when FDC2 may: the helper allowed it the first time). Returns true if it did.
    private static boolean wirelessDebugging(Context ctx, boolean on) {
        if (Build.VERSION.SDK_INT < 30 || ctx.checkSelfPermission(WSS) != PackageManager.PERMISSION_GRANTED) return false;
        try {
            ContentResolver cr = ctx.getContentResolver();
            if (on) {
                if (Settings.Global.getInt(cr, "adb_wifi_enabled", 0) == 1) return false;
                if (Settings.Global.getInt(cr, Settings.Global.ADB_ENABLED, 0) == 0) Settings.Global.putInt(cr, Settings.Global.ADB_ENABLED, 1);
                Settings.Global.putInt(cr, "adb_wifi_enabled", 1);
                return true;
            }
            Settings.Global.putInt(cr, "adb_wifi_enabled", 0);
        } catch (Throwable e) {
            Log.w(TAG, "wireless debugging: " + e);
        }
        return false;
    }

    // ---- the setup wizard (HelperSetup.qml) checks these every second and moves on by itself ----
    // "dev,wifi,notify,home,pad": 1 or 0 each. pad (S3v): FDC2 may show its number pad over Settings.
    // dev: Developer options are on. wifi: joined to a Wi-Fi network (any, no
    // internet needed). notify: FDC2 may show its pairing notification. home: FDC2 is the home screen app.
    public static String setupState(Context ctx) {
        boolean dev = false, wifi = false;
        try {   // USB debugging on means Developer options are on too (some devices only set that one)
            ContentResolver cr = ctx.getContentResolver();
            dev = Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
                  || Settings.Global.getInt(cr, Settings.Global.ADB_ENABLED, 0) == 1;
        } catch (Throwable e) {
            Log.w(TAG, "setup check, Developer options: " + e);
        }
        try {
            ConnectivityManager cm = (ConnectivityManager) ctx.getSystemService(Context.CONNECTIVITY_SERVICE);
            for (Network n : cm.getAllNetworks()) {
                NetworkCapabilities c = cm.getNetworkCapabilities(n);
                if (c != null && c.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) { wifi = true; break; }
            }
        } catch (Throwable e) {
            Log.w(TAG, "setup check, Wi-Fi: " + e);
        }
        boolean notify = Build.VERSION.SDK_INT < 33 || ctx.checkSelfPermission(NOTIFY) == PackageManager.PERMISSION_GRANTED;
        return (dev ? "1" : "0") + "," + (wifi ? "1" : "0") + "," + (notify ? "1" : "0") + "," + (isHome(ctx) ? "1" : "0")
               + "," + (PairPad.allowed(ctx) ? "1" : "0");
    }

    // FDC2 is the default home screen app (Home brings it back, it starts with the head unit)
    public static boolean isHome(Context ctx) {
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                Object rm = ctx.getSystemService(Class.forName("android.app.role.RoleManager"));
                return (Boolean) rm.getClass().getMethod("isRoleHeld", String.class).invoke(rm, "android.app.role.HOME");
            }
            Intent i = new Intent(Intent.ACTION_MAIN);
            i.addCategory(Intent.CATEGORY_HOME);
            android.content.pm.ResolveInfo r = ctx.getPackageManager().resolveActivity(i, PackageManager.MATCH_DEFAULT_ONLY);
            return r != null && r.activityInfo != null && ctx.getPackageName().equals(r.activityInfo.packageName);
        } catch (Throwable e) {
            Log.w(TAG, "home check: " + e);
            return true;                                 // can't tell: don't hold the wizard on it
        }
    }

    private static int homeAsks;

    // Asks Android to make FDC2 the home screen app: its own "Set FDC2 as default home app?" question (Android 10+).
    // Android stops showing that question after it was turned down twice, so from the second tap on this opens
    // Settings' Home app list instead.
    public static void requestHome(Context ctx) {
        try {
            Activity a = AppWindow.activity(ctx);
            if (Build.VERSION.SDK_INT >= 29 && a != null && homeAsks++ == 0) {
                Object rm = ctx.getSystemService(Class.forName("android.app.role.RoleManager"));
                Intent req = (Intent) rm.getClass().getMethod("createRequestRoleIntent", String.class).invoke(rm, "android.app.role.HOME");
                a.startActivityForResult(req, 4715);
                return;
            }
            Intent i = new Intent(Settings.ACTION_HOME_SETTINGS);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
        } catch (Throwable e) {
            Log.w(TAG, "home request: " + e);
        }
    }

    // The wizard's buttons: "about" (Build number, for Developer options), "wifi", "notify" (asks for FDC2's
    // notification), "debug" (Developer options at Wireless debugging)
    public static void openSetting(Context ctx, String what) {
        try {
            if (what.equals("home")) { requestHome(ctx); return; }
            if (what.equals("pad")) { PairPad.askAllowed(ctx); return; }
            if (what.equals("notify")) {
                Activity a = AppWindow.activity(ctx);
                if (a != null && Build.VERSION.SDK_INT >= 33) a.requestPermissions(new String[] { NOTIFY }, 4713);
                return;
            }
            Intent i = new Intent(what.equals("about") ? Settings.ACTION_DEVICE_INFO_SETTINGS
                                  : what.equals("wifi") ? Settings.ACTION_WIFI_SETTINGS
                                  : Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS);
            if (what.equals("debug")) i.putExtra(":settings:fragment_args_key", "toggle_adb_wireless");
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
        } catch (Throwable e) {
            Log.w(TAG, "open " + what + ": " + e);
        }
    }

    // ---- pairing ----
    // Menu > App window > Pair: shows the code notification and opens Developer options. "" or why not.
    public static String beginPairing(Context ctx) {
        if (Build.VERSION.SDK_INT < 30) return "Wireless debugging needs Android 11; start it from a computer";
        Activity a = AppWindow.activity(ctx);
        boolean pad = PairPad.allowed(ctx);
        if (!pad && Build.VERSION.SDK_INT >= 33 && ctx.checkSelfPermission(NOTIFY) != PackageManager.PERMISSION_GRANTED) {
            if (a != null) a.requestPermissions(new String[] { NOTIFY }, 4713);
            return "Allow FDC2's notifications, then tap Pair again";
        }
        // S3v: FDC2's number pad floats over Settings; the notification stays as the backup, pinned until used
        if (pad) PairPad.show(ctx);
        notice(ctx, "Pair FDC2 with Wireless debugging",
               pad ? "Type the code on FDC2's number pad, or here"
                   : "In Wireless debugging tap \"Pair device with pairing code\", then type the code here", true);
        try {
            Intent i = new Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS);
            i.putExtra(":settings:fragment_args_key", "toggle_adb_wireless");
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
        } catch (Throwable e) {
            return "Open Settings > Developer options > Wireless debugging yourself";
        }
        status = pad ? "Waiting for the pairing code (on FDC2's number pad)" : "Waiting for the pairing code (in the notification)";
        return "";
    }

    // The code typed into the notification (PairReceiver)
    // Pairing, then straight on to starting the helper, all on the one worker thread (busy the whole time, so the
    // setup screen shows each stage instead of offering Start meanwhile)
    static void pairWithCode(Context ctx, String code) {
        final Context app = ctx.getApplicationContext();
        if (busy) return;
        busy = true;
        status = "Looking for the pairing screen\u2026";
        notice(app, "FDC2: pairing\u2026", status, false);
        PairPad.status(status, false, false);
        work().post(() -> {
            String result;
            AdbMdns ahead = null;
            boolean paired = false;
            try {
                hintPort = -1;
                ahead = listenForPort(app);                       // from now on: some phones stop announcing it once the pairing page has closed
                result = doPair(app, code);
                paired = result.isEmpty();
                if (result.isEmpty()) {
                    notice(app, "FDC2: paired", "Starting the helper\u2026", false);
                    PairPad.status("Paired. Starting the app window\u2026", false, false);
                    result = doStart(app);
                    if (result.isEmpty()) result = "Done: apps now open inside the app window";
                }
            } catch (Throwable e) {
                result = (paired ? "Paired, but the app window did not start: " : "Pairing failed: ") + e;
            } finally {
                if (ahead != null) try { ahead.stop(); } catch (Throwable ignored) { }
            }
            Log.i(TAG, "pair: " + result);
            status = result.startsWith("Done") ? "" : result;
            busy = false;
            boolean ok = result.startsWith("Done");
            again = !ok && paired;                                // paired already: the code is not asked for a second time
            notice(app, "FDC2", result, !ok && !paired);
            PairPad.status(result, ok, !ok && (result.contains("6 digits") || result.contains("efused")));
            if (ok) work().postDelayed(() -> backToFdc2(app), 1500);      // S3v: straight back, Settings closes behind
        });
    }

    private static String doPair(Context ctx, String code) throws Exception {
        code = code.replaceAll("[^0-9]", "");
        if (code.length() != 6) return "The pairing code has 6 digits: tap Pair again";
        AtomicReference<InetAddress> host = new AtomicReference<>();
        AtomicInteger port = new AtomicInteger(-1);
        CountDownLatch found = new CountDownLatch(1);
        AdbMdns mdns = new AdbMdns(ctx, AdbMdns.SERVICE_TYPE_TLS_PAIRING, (h, p) -> {
            if (h != null && p > 0) { host.set(h); port.set(p); found.countDown(); }
        });
        mdns.start();
        try {
            if (!found.await(12, TimeUnit.SECONDS)) return "Could not find the pairing screen: keep \"Pair device with pairing code\" open";
        } finally {
            mdns.stop();
        }
        status = "Pairing\u2026";
        Log.i(TAG, "pairing with " + host.get().getHostAddress() + ":" + port.get());
        if (!new Adb(ctx).pair(host.get().getHostAddress(), port.get(), code))
            return "Pairing was refused: check the 6 digits and tap Pair again";
        setPaired(ctx, true);
        return "";
    }

    // S3v: the number pad's or the notification's Cancel
    public static void cancelPairing(Context ctx) {
        PairPad.hide();
        try { ((NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE)).cancel(NOTE_ID); } catch (Throwable ignored) { }
        if (!busy) status = "";
    }

    // brings FDC2 back in front of Settings
    static void backToFdc2(Context ctx) {
        try {
            Intent i = ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName());
            if (i == null) return;
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_REORDER_TO_FRONT);
            ctx.startActivity(i);
        } catch (Throwable e) {
            Log.w(TAG, "back to FDC2: " + e);
        }
    }

    // Try again on the notification: paired, but the helper did not start
    private static volatile boolean again;
    static void tryAgain(Context ctx) {
        final Context app = ctx.getApplicationContext();
        if (busy) return;
        busy = true;
        again = false;
        status = "Connecting to Wireless debugging\u2026";
        notice(app, "FDC2", status, false);
        work().post(() -> {
            String r;
            try { r = AppWindow.helperReady() ? "" : doStart(app); } catch (Throwable e) { r = "Could not start: " + e.getMessage(); }
            status = r;
            busy = false;
            again = !r.isEmpty() && paired(app);
            notice(app, "FDC2", r.isEmpty() ? "Done: apps now open inside the app window" : r, !r.isEmpty() && !paired(app));
            if (r.isEmpty()) work().postDelayed(() -> backToFdc2(app), 1500);
        });
    }

    // ---- the notification (with a box for the code) ----
    static void notice(Context ctx, String title, String text, boolean askCode) {
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            Notification.Builder b = new Notification.Builder(ctx)
                    .setSmallIcon(android.R.drawable.stat_sys_warning)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setStyle(new Notification.BigTextStyle().bigText(text))
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setOngoing(askCode)                       // S3v: pinned at the top until the code is in or Cancel
                    .setOnlyAlertOnce(false)
                    .setAutoCancel(!askCode);
            if (Build.VERSION.SDK_INT >= 26) {               // Android 8+: notifications need a channel
                Class<?> ch = Class.forName("android.app.NotificationChannel");
                Object channel = ch.getConstructor(String.class, CharSequence.class, int.class)
                        .newInstance(CHANNEL, "Pairing", 4 /* IMPORTANCE_HIGH */);
                NotificationManager.class.getMethod("createNotificationChannel", ch).invoke(nm, channel);
                Notification.Builder.class.getMethod("setChannelId", String.class).invoke(b, CHANNEL);
            }
            if (askCode) {
                RemoteInput in = new RemoteInput.Builder("code").setLabel("Pairing code").build();
                Intent i = new Intent(ctx, PairReceiver.class).setAction(ACTION_PAIR);
                int fl = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? 0x02000000 /* FLAG_MUTABLE */ : 0);
                PendingIntent pi = PendingIntent.getBroadcast(ctx, 1, i, fl);
                b.addAction(new Notification.Action.Builder(android.R.drawable.ic_menu_edit, "Enter code", pi).addRemoteInput(in).build());
                PendingIntent cx = PendingIntent.getBroadcast(ctx, 2, new Intent(ctx, PairReceiver.class).setAction(ACTION_CANCEL),
                        PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? 0x04000000 /* FLAG_IMMUTABLE */ : 0));
                b.addAction(new Notification.Action.Builder(android.R.drawable.ic_menu_close_clear_cancel, "Cancel", cx).build());
            }
            if (again && !askCode) {
                PendingIntent ag = PendingIntent.getBroadcast(ctx, 3, new Intent(ctx, PairReceiver.class).setAction(ACTION_AGAIN),
                        PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? 0x04000000 /* FLAG_IMMUTABLE */ : 0));
                b.addAction(new Notification.Action.Builder(android.R.drawable.ic_menu_rotate, "Try again", ag).build());
            }
            nm.notify(NOTE_ID, b.build());
        } catch (Throwable e) {
            Log.w(TAG, "notification: " + e);
        }
    }

    public static class PairReceiver extends BroadcastReceiver {
        @Override public void onReceive(Context ctx, Intent intent) {
            if (ACTION_CANCEL.equals(intent.getAction())) { cancelPairing(ctx); return; }
            if (ACTION_AGAIN.equals(intent.getAction())) { tryAgain(ctx); return; }
            Bundle r = RemoteInput.getResultsFromIntent(intent);
            CharSequence code = r != null ? r.getCharSequence("code") : null;
            if (code != null) pairWithCode(ctx, code.toString());
        }
    }

    // ---- helpers ----
    private static SharedPreferences prefs(Context ctx) { return ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE); }
    private static void setPaired(Context ctx, boolean on) { prefs(ctx).edit().putBoolean("paired", on).apply(); }

    private static byte[] readAll(File f) throws java.io.IOException {
        try (InputStream in = new java.io.FileInputStream(f)) {
            ByteArrayOutputStream o = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            for (int n; (n = in.read(buf)) > 0; ) o.write(buf, 0, n);
            return o.toByteArray();
        }
    }

    private static void writeAll(File f, byte[] data) throws java.io.IOException {
        try (FileOutputStream o = new FileOutputStream(f)) { o.write(data); }
    }

    private static Handler work() {
        if (work == null) {
            HandlerThread t = new HandlerThread("fdc2-helper-start");
            t.start();
            work = new Handler(t.getLooper());
        }
        return work;
    }

    // adb's view of FDC2: a key pair and a certificate made once and kept in FDC2's private files
    static class Adb extends AbsAdbConnectionManager {
        private final PrivateKey key;
        private final Certificate cert;

        Adb(Context ctx) throws Exception {
            setApi(Build.VERSION.SDK_INT);
            setTimeout(15, TimeUnit.SECONDS);
            File kf = new File(ctx.getFilesDir(), "adb_key.der"), cf = new File(ctx.getFilesDir(), "adb_cert.der");
            PrivateKey k = null;
            Certificate c = null;
            if (kf.exists() && cf.exists()) {
                try {
                    k = KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(readAll(kf)));
                    c = CertificateFactory.getInstance("X.509").generateCertificate(new ByteArrayInputStream(readAll(cf)));
                } catch (Throwable e) {
                    k = null;
                }
            }
            if (k == null || c == null) {
                KeyPairGenerator g = KeyPairGenerator.getInstance("RSA");
                g.initialize(2048);
                KeyPair kp = g.generateKeyPair();
                byte[] der = SelfSigned.make(kp, "FDC2");
                k = kp.getPrivate();
                c = CertificateFactory.getInstance("X.509").generateCertificate(new ByteArrayInputStream(der));
                writeAll(kf, k.getEncoded());
                writeAll(cf, der);
            }
            key = k;
            cert = c;
        }

        @Override protected PrivateKey getPrivateKey() { return key; }
        @Override protected Certificate getCertificate() { return cert; }
        @Override protected String getDeviceName() { return "FDC2"; }
    }
}
