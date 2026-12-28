// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// The app window's helper. HelperServer runs this in FDC2's own small helper process, as Android's "shell" user
// (the same rights as adb, no root). Ordinary apps are not allowed to run other apps on a screen of their own; the
// shell user is. So this helper:
//   1. creates a virtual display exactly the size of the app window, drawing into the Surface FDC2 hands it,
//   2. starts the chosen app on that display, so the app lays itself out for that size,
//   3. passes FDC2's touches on to the display, and the theme's Back button as a Back key.
// Same approach as scrcpy's "--new-display". Talked to through plain Binder transactions (see AppWindow.java).

import android.content.Context;
import android.content.ContextWrapper;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.os.Binder;
import android.os.Build;
import android.os.Parcel;
import android.os.Process;
import android.util.Log;
import android.view.InputDevice;
import android.view.InputEvent;
import android.view.MotionEvent;
import android.view.Surface;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;

public class VirtualDisplayService extends Binder {
    static final String TAG = "FDC2-VD";
    // Binder transaction codes, shared with AppWindow
    static final int TX_CREATE = 1;     // in: Surface, w, h, dpi            out: displayId (-1 = failed), error text
    static final int TX_RESIZE = 2;     // in: w, h, dpi
    static final int TX_LAUNCH = 3;     // in: "pkg/cls" or "action:<intent action>"  out: error text ("" = ok)
    static final int TX_TOUCH = 4;      // in: MotionEvent (one way)
    static final int TX_RELEASE = 5;    // the display is removed (its apps move back to the main screen)
    static final int TX_DETACH = 7;     // FDC2's picture went away (FDC2 in the background): stop drawing into it
    static final int TX_LAUNCH_MAIN = 8; // S3k: in: "pkg/cls"  out: error text: the app moves onto the main screen (Full screen)
    static final int TX_ROTATION_RESTORE = 9;   // the screen turns as it did before Full screen (one way)
    static final int TX_STOP_APPS = 10;         // in: package names, one per line: those apps are stopped (one way)
    static final int TX_WATCH = 11;             // in: FDC2's screen "pkg/cls": an app of the box picked in Recents goes back (one way)
    static final int TX_WATCH_END = 12;         // FDC2 is in front again   out: the app that was put back ("" = none)
    static final int TX_COUNT = 13;             // out: how many apps the box's screen holds (-1 = not known)
    static final int TX_SONGS = 19;             // out: the songs Android knows of (songs())
    static final int TX_MEDIA_KEY = 20;         // in: app, key code (one way)
    static final int TX_REPORT = 18;            // in: what FDC2 has to say itself   out: the report's path, or why there is none
    static final int TX_WHOLE = 17;             // FDC2 opens an app on the whole screen itself: it stays there (one way)
    static final int TX_NOTES = 16;             // out: the last things that happened to apps that left the box, newest first
    static final int TX_THEMES = 14;            // out: the theme files on this device and its USB sticks: "path\tbytes\tchanged (ms)" per line
    static final int TX_OPEN_THEME = 15;        // in: one of those paths   out: 1 and the file, open for reading, or 0
    static final int TX_KEY = 6;        // in: key code, display id (-1 = the app window's display) (one way)
    static final int TX_DESTROY = 16777115;      // "stop": the helper process exits (16777114 in aidl terms)
    static final int TX_DESTROY_AIDL = 16777114;

    // VirtualDisplay flags (android.hardware.display.DisplayManager; the hidden ones as bit values)
    static final int F_PUBLIC = 1, F_PRESENTATION = 1 << 1, F_OWN_CONTENT_ONLY = 1 << 3, F_SUPPORTS_TOUCH = 1 << 6,
            F_ROTATES_WITH_CONTENT = 1 << 7, F_DESTROY_CONTENT_ON_REMOVAL = 1 << 8, F_TRUSTED = 1 << 10, F_OWN_DISPLAY_GROUP = 1 << 11,
            F_ALWAYS_UNLOCKED = 1 << 12, F_TOUCH_FEEDBACK_DISABLED = 1 << 13, F_OWN_FOCUS = 1 << 14,
            F_DEVICE_DISPLAY_GROUP = 1 << 15;

    private final Context ctx;
    private VirtualDisplay display;
    private Object inputManager;
    private Method injectMethod, setDisplayIdMethod;

    public VirtualDisplayService() { this(null); }

    public VirtualDisplayService(Context context) {
        ctx = new ShellContext(context != null ? context : systemContext());
        Log.i(TAG, "helper started, uid " + Process.myUid());
        prepareOnce();
    }

    // Android runs a newly installed app's Java slowly until it has prepared it, some night while the device charges: a head unit that is
    // off with the car never does. So it is asked for once after each install, a minute after the start so it is in nobody's way.
    private static void prepareOnce() {
        new Thread(() -> {
            try {
                Thread.sleep(60000);
                String at = sh("dumpsys package com.fdc2.cluster | grep -m1 lastUpdateTime").trim(), done = "/data/local/tmp/fdc2_prepared";
                if (at.isEmpty() || at.equals(sh("cat " + done + " 2>/dev/null"))) return;
                Log.i(TAG, "preparing FDC2: " + sh("cmd package compile -m speed com.fdc2.cluster"));
                sh("echo '" + at.replaceAll("[^A-Za-z0-9=: -]", "") + "' > " + done);
            } catch (Throwable e) {
                Log.w(TAG, "preparing: " + e);
            }
        }, "fdc2-prepare").start();
    }

    @Override
    protected boolean onTransact(int code, Parcel data, Parcel reply, int flags) {
        try {
            switch (code) {
            case TX_CREATE: {
                Surface surface = data.readInt() != 0 ? Surface.CREATOR.createFromParcel(data) : null;
                int w = data.readInt(), h = data.readInt(), dpi = data.readInt();
                String err = create(surface, w, h, dpi);
                if (reply != null) { reply.writeInt(display != null ? display.getDisplay().getDisplayId() : -1); reply.writeString(err); }
                return true;
            }
            case TX_RESIZE: {
                int w = data.readInt(), h = data.readInt(), dpi = data.readInt();
                if (display != null && w > 0 && h > 0) display.resize(w, h, dpi);
                return true;
            }
            case TX_LAUNCH: {
                String err = launch(data.readString());
                if (reply != null) reply.writeString(err);
                return true;
            }
            case TX_LAUNCH_MAIN: {
                String comp = data.readString();
                if (data.dataAvail() >= 4) lockRotation(data.readInt());     // landscape stays landscape on the whole screen
                String err = fullScreen(comp);
                if (reply != null) reply.writeString(err);
                return true;
            }
            case TX_WATCH:
                watch(data.readString());
                return true;
            case TX_WATCH_END: {
                ++watchNo;
                String p = picked;
                picked = "";
                if (reply != null) reply.writeString(p);
                return true;
            }
            case TX_SONGS:
                if (reply != null) reply.writeString(songs());
                return true;
            case TX_MEDIA_KEY: {
                String app = data.readString();
                int k = data.readInt(), at = -1;
                if (!(k == 85 || k == 87 || k == 88 || k == 126 || k == 127)) return true;             // play/pause, next, previous, play, pause
                for (Task t : tasks()) if (at < 0 && t.shown && sameApp(t.pkg, app)) at = t.display;
                key(k, at == 0 ? 0 : -1);
                return true;
            }
            case TX_REPORT:
                if (reply != null) reply.writeString(report(data.readString()));
                return true;
            case TX_WHOLE:
                full("*");
                return true;
            case TX_NOTES:
                if (reply != null) reply.writeString(notes());
                return true;
            case TX_THEMES:
                if (reply != null) reply.writeString(themeFiles());
                return true;
            case TX_OPEN_THEME: {
                String path = data.readString();
                android.os.ParcelFileDescriptor f = null;
                try { if (isTheme(path)) f = android.os.ParcelFileDescriptor.open(new java.io.File(path), android.os.ParcelFileDescriptor.MODE_READ_ONLY); }
                catch (Throwable e) { Log.w(TAG, "theme file: " + e); }
                if (reply != null) {
                    reply.writeInt(f != null ? 1 : 0);
                    if (f != null) f.writeToParcel(reply, android.os.Parcelable.PARCELABLE_WRITE_RETURN_VALUE);
                }
                return true;
            }
            case TX_COUNT:
                if (reply != null) { reply.writeInt(count()); reply.writeString(topOfBox()); reply.writeInt(took); }
                return true;
            case TX_ROTATION_RESTORE:
                restoreRotation();
                return true;
            case TX_STOP_APPS: {             // Choose app > Close all: like swiping them away in Android's recents
                String list = data.readString();
                if (list == null) return true;
                for (String pkg : list.split("\n")) {
                    pkg = pkg.trim();
                    if (pkg.matches("[A-Za-z0-9_.]+") && !pkg.equals("com.fdc2.cluster")) sh("am force-stop " + pkg);
                }
                Log.i(TAG, "stopped: " + list.replace('\n', ' '));
                return true;
            }
            case TX_TOUCH: {
                MotionEvent ev = MotionEvent.CREATOR.createFromParcel(data);
                int act = ev.getActionMasked();
                inject(ev);
                ev.recycle();
                if (act == MotionEvent.ACTION_DOWN) ++focusNo;
                else if (act == MotionEvent.ACTION_UP || act == MotionEvent.ACTION_CANCEL) focusBack(700);
                return true;
            }
            case TX_RELEASE:
                release();
                return true;
            case TX_DETACH:
                if (display != null) display.setSurface(null);
                return true;
            case TX_KEY: {
                int key = data.readInt(), id = data.readInt();
                key(key, id);
                return true;
            }
            case TX_DESTROY:
            case TX_DESTROY_AIDL:
                release();
                System.exit(0);
                return true;
            }
        } catch (Throwable e) {
            Log.w(TAG, "transaction " + code + ": " + e);
            if (reply != null && (code == TX_CREATE)) { reply.writeInt(-1); reply.writeString(e.toString()); return true; }
            if (reply != null && (code == TX_LAUNCH || code == TX_LAUNCH_MAIN)) { reply.writeString(e.toString()); return true; }
        }
        try {
            return super.onTransact(code, data, reply, flags);
        } catch (Throwable e) {
            return false;
        }
    }

    private String create(Surface surface, int w, int h, int dpi) throws Exception {
        if (surface == null || w <= 0 || h <= 0) return "no picture surface";
        if (display != null) {                       // new surface (the window was rebuilt): keep the apps, swap the picture
            display.setSurface(surface);
            display.resize(w, h, dpi);
            return "";
        }
        // DESTROY_CONTENT_ON_REMOVAL: when the helper stops, the app closes instead of jumping onto the main screen
        int flags = F_PUBLIC | F_PRESENTATION | F_OWN_CONTENT_ONLY | F_SUPPORTS_TOUCH | F_ROTATES_WITH_CONTENT
                | F_DESTROY_CONTENT_ON_REMOVAL;
        if (Build.VERSION.SDK_INT >= 33) {
            flags |= F_TRUSTED | F_OWN_DISPLAY_GROUP | F_ALWAYS_UNLOCKED | F_TOUCH_FEEDBACK_DISABLED;
            if (Build.VERSION.SDK_INT >= 34) flags |= F_OWN_FOCUS | F_DEVICE_DISPLAY_GROUP;
        }
        // DisplayManager(Context) is hidden; built with a context that says "com.android.shell", like scrcpy does
        Constructor<DisplayManager> c = DisplayManager.class.getDeclaredConstructor(Context.class);
        c.setAccessible(true);
        DisplayManager dm = c.newInstance(ctx);
        display = dm.createVirtualDisplay("FDC2 app window", w, h, dpi, surface, flags);
        Log.i(TAG, "display " + display.getDisplay().getDisplayId() + " " + w + "x" + h + "/" + dpi);
        keyboardOnMainScreen(display.getDisplay().getDisplayId());
        return "";
    }

    // S3k: the on-screen keyboard for an app in the window shows on the main screen, full width along the bottom,
    // over everything (a screen of its own would get no keyboard at all, or a tiny one inside the window)
    private void keyboardOnMainScreen(int id) {
        try {
            Class<?> sm = Class.forName("android.os.ServiceManager");
            android.os.IBinder b = (android.os.IBinder) sm.getMethod("getService", String.class).invoke(null, "window");
            Object wm = Class.forName("android.view.IWindowManager$Stub").getMethod("asInterface", android.os.IBinder.class).invoke(null, b);
            if (Build.VERSION.SDK_INT >= 31)
                wm.getClass().getMethod("setDisplayImePolicy", int.class, int.class).invoke(wm, id, 1 /* DISPLAY_IME_POLICY_FALLBACK_DISPLAY */);
            else
                wm.getClass().getMethod("setShouldShowIme", int.class, boolean.class).invoke(wm, id, false);   // false: on the main screen
            Log.i(TAG, "keyboard for display " + id + " on the main screen");
        } catch (Throwable e) {
            Log.w(TAG, "keyboard policy: " + e);
        }
    }

    // Locking the screen's turn for Full screen, and putting the phone's own setting back afterwards
    private String savedAuto = null, savedRot = null;
    private static String sh(String cmd) {
        try {
            java.lang.Process p = Runtime.getRuntime().exec(new String[] { "sh", "-c", cmd });
            BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()));
            StringBuilder out = new StringBuilder();
            for (String line; (line = r.readLine()) != null; ) out.append(line);
            p.waitFor();
            return out.toString().trim();
        } catch (Throwable e) {
            return "";
        }
    }
    private void lockRotation(int rot) {
        if (savedAuto == null) {
            savedAuto = sh("settings get system accelerometer_rotation");
            savedRot = sh("settings get system user_rotation");
        }
        sh("settings put system accelerometer_rotation 0; settings put system user_rotation " + Math.max(0, Math.min(3, rot)));
        Log.i(TAG, "screen locked to turn " + rot + " (was auto " + savedAuto + ", turn " + savedRot + ")");
    }
    private void restoreRotation() {
        if (savedAuto == null) return;
        String a = savedAuto.matches("[01]") ? savedAuto : "1", r = savedRot.matches("[0-3]") ? savedRot : "0";
        sh("settings put system user_rotation " + r + "; settings put system accelerometer_rotation " + a);
        Log.i(TAG, "screen turning restored (auto " + a + ", turn " + r + ")");
        savedAuto = null; savedRot = null;
    }

    private String launch(String component) throws Exception {
        if (display == null) return "no display yet";
        int id = display.getDisplay().getDisplayId();
        if (!component.startsWith("action:")) { boxPkg = component.split("/")[0]; boxPkgs.add(boxPkg); }
        else boxPkg = "";
        String err = launchOn(id, component);
        focusBack(1500);
        if (err.isEmpty()) { launchedAt = android.os.SystemClock.elapsedRealtime(); fullPkg = ""; pulls.remove(boxPkg); startGuard(); }
        return err;
    }

    // Some apps (CarPlay and Android Auto apps on head units above all) open screens of their own on the main display, taking it over:
    // straight after starting, or minutes later, when the phone connects. So for as long as the box is there, a screen of an app opened
    // in the box that comes up over FDC2 by itself is moved back into the box. Left alone:
    //   - an app put on the whole screen with the theme's Full screen button (fullPkg)
    //   - an app opened from another home screen: FDC2 was not what was showing just before
    //   - one that will not have it: moved back four times in fifteen seconds
    // The last few things that happened are kept for the menu (TX_NOTES): apps like that differ from head unit to head unit.
    private volatile String fullPkg = "";                      // "*" = anything
    private volatile long fullAt = 0;
    private void full(String pkg) { fullAt = android.os.SystemClock.elapsedRealtime(); fullPkg = pkg; }
    private volatile long launchedAt = 0;
    private Thread guard;
    private final java.util.Map<String, java.util.ArrayDeque<Long>> pulls = new java.util.concurrent.ConcurrentHashMap<>();
    private final java.util.ArrayDeque<String> notes = new java.util.ArrayDeque<>();
    private void note(String s) {
        Log.i(TAG, s);
        synchronized (notes) {
            if (!notes.isEmpty() && notes.peekFirst().endsWith("  " + s)) return;
            notes.addFirst(new java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.ROOT).format(new java.util.Date()) + "  " + s);
            while (notes.size() > 6) notes.removeLast();
        }
    }
    private String notes() { synchronized (notes) { return android.text.TextUtils.join("\n", notes); } }

    // the same app, or a part of it with a package of its own (com.zjinnova.zlink, com.zjinnova.zlinkcar). Not for Android's and
    // Google's: those share a name and are separate apps
    static boolean sameApp(String a, String b) {
        if (a.equals(b)) return true;
        String[] x = a.split("\\."), y = b.split("\\.");
        if (x.length < 3 || y.length < 3 || !x[0].equals(y[0]) || !x[1].equals(y[1])) return false;
        return !x[1].equals("android") && !x[1].equals("google") && !x[1].equals("fdc2");
    }
    private volatile int took = 0;
    // Apps that show the phone's own screen (CarPlay, Android Auto): they come up when the phone connects, whatever is showing
    private static final java.util.regex.Pattern LINK = java.util.regex.Pattern.compile(
        "carletter|phoneconnect|zjinnova|zlink|tlink|carplay|androidauto|android\\.auto|autokit|carlink|phonemirror|speedplay|easyconn|carbit|hicar|carlife");
    static boolean isLink(String pkg) { return LINK.matcher(pkg.toLowerCase(java.util.Locale.ROOT)).find(); }
    // Android's own questions and the car's own pictures (reversing camera, video in) stay on the whole screen
    private static boolean neverBox(String pkg) {
        String p = pkg.toLowerCase(java.util.Locale.ROOT);
        return p.startsWith("com.android.") || p.equals("android") || p.contains("permission") || p.contains("installer") || p.contains("fdc2")
            || p.contains("camera") || p.contains("backcar") || p.contains("reverse") || p.contains("avin") || p.contains("radar");
    }
    // An icon can be a small app that only opens the real one (this is how CarPlay starts on many head units: com.imotor.phoneconnect opens
    // com.carletter.car). What comes up over FDC2 in the seconds after an app was opened in the box belongs with it.
    private boolean joins(String pkg, long now) {
        if (homes().contains(pkg) || neverBox(pkg) || !(now - launchedAt < 20000 || isLink(pkg))) return false;
        boxPkgs.add(pkg);
        note(pkg + (isLink(pkg) ? " shows the phone: it goes in the app window" : " was opened by the app in the window: it goes with it"));
        return true;
    }

    // An app on the whole screen on purpose: it, and what belongs to it (the icon's own small app and the CarPlay app it opens)
    private boolean isFull(String pkg) {
        String f = fullPkg;
        return !f.isEmpty() && (f.equals("*") || sameApp(f, pkg) || isLink(f) && isLink(pkg));
    }

    // Android's own list of media sessions, also those whose app says they are not active: other apps are not told of these
    private static final java.util.regex.Pattern STATE = java.util.regex.Pattern.compile("state=PlaybackState \\{state=(?:[A-Z_]+\\()?(\\d+)\\)?, position=(-?\\d+)");
    private static String songs() {
        StringBuilder out = new StringBuilder();
        String pkg = "", state = "0", at = "0";
        for (String l : cut("", "dumpsys -t 3 media_session | grep -E 'package=|state=PlaybackState|metadata:'", 24000).split("\n")) {
            l = l.trim();
            if (l.startsWith("package=")) { pkg = l.substring(8).trim(); state = "0"; at = "0"; continue; }
            java.util.regex.Matcher m = STATE.matcher(l);
            if (m.find()) { state = m.group(1); at = m.group(2); continue; }
            int d = l.indexOf("description=");
            if (l.startsWith("metadata:") && d > 0 && !pkg.isEmpty()) {
                String t = l.substring(d + 12).trim();
                if (!t.isEmpty() && !t.startsWith("null"))
                    out.append(pkg).append('\t').append(state.equals("3") || state.equals("6") ? 1 : 0).append('\t').append(at).append('\t').append(t).append('\n');
            }
        }
        return out.toString();
    }

    // ---- the whole picture for CarPlay and Android Auto (BoxRefresh.java says why) ----
    private String linkIn = "";                                // the phone-link app last seen in the box, and when
    private long linkAt = 0, linkDue = 0;
    private void refreshLink(java.util.List<Task> list, long now) {
        int box = display.getDisplay().getDisplayId();
        String in = "";
        for (Task t : list) if (t.display == box && t.shown && isLink(t.pkg)) { in = t.pkg; break; }
        if (!in.isEmpty()) {
            if (!in.equals(linkIn) || now - linkAt > 7000) linkDue = now + 1200;          // it has just come in; covered by us it is away for 2 s
            linkIn = in; linkAt = now;
        }
        if (linkDue == 0 || now < linkDue) return;
        linkDue = 0;
        if (in.isEmpty()) return;
        try {
            int r = cover(box);
            linkAt = android.os.SystemClock.elapsedRealtime();
            note(r == 0 ? "asked " + in + " for its whole picture" : "could not refresh " + in);
            focusBack(2200);
        } catch (Throwable e) { note("could not refresh " + in + ": " + e); }
    }

    private static int cover(int screen) throws Exception {
        return Runtime.getRuntime().exec(new String[] { "am", "start", "--display", String.valueOf(screen), "-f", "0x18810000",     // new, multiple, not in Recents, no animation
            "-n", "com.fdc2.cluster/com.fdc2.cluster.BoxRefresh" }).waitFor();
    }
    // the same on the whole screen, once it has settled there
    private void coverFull(final String pkg) {
        linkIn = ""; linkDue = 0;
        if (!isLink(pkg)) return;
        new Thread(() -> {
            try {
                Thread.sleep(1200);
                for (Task t : tasks()) if (t.display == 0 && t.shown && isLink(t.pkg)) { cover(0); note(t.pkg + " on the whole screen, asked for its whole picture"); return; }
            } catch (Throwable e) { note("could not refresh " + pkg + ": " + e); }
        }, "fdc2-cover").start();
    }

    // ---- the report (Menu > Settings > Save a report) ----
    // What this device is, what the phone-link apps are made of, and which music is known to Android: head units differ in all of it.
    // Nothing from messages, contacts or accounts. It stays on the device until the person sends it.
    private static String cut(String title, String cmd, int most) {
        String t = "";
        try {
            java.lang.Process p = Runtime.getRuntime().exec(new String[] { "sh", "-c", "(" + cmd + ") 2>&1 | timeout 7 head -c " + most });
            java.io.InputStream in = p.getInputStream();
            java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream();
            byte[] b = new byte[16384];
            for (int n; (n = in.read(b)) > 0; ) o.write(b, 0, n);
            t = o.toString("UTF-8");
        } catch (Throwable e) { t = "" + e; }
        return "\n===== " + title + "\n" + t + "\n";
    }
    // written after every part: what is there is kept even if the rest never comes
    private String report(String own) {
        String path = "/storage/emulated/0/Download/FDC2-report.txt";
        long until = android.os.SystemClock.elapsedRealtime() + 25000;
        StringBuilder r = new StringBuilder("FDC2 report, " + new java.util.Date() + "\n" + own + "\nApp window:\n" + notes() + "\n");
        String bad = put(path, r);
        if (!bad.isEmpty()) return bad;
        String links = "", all = cut("", "pm list packages", 60000);
        for (String l : all.split("\n")) {
            String p = l.startsWith("package:") ? l.substring(8).trim() : "";
            if (p.matches("[A-Za-z0-9_.]+") && isLink(p)) links += " " + p;
        }
        java.util.List<String[]> parts = new java.util.ArrayList<>();
        parts.add(new String[] { "music known to Android", "dumpsys -t 4 media_session", "24000" });
        parts.add(new String[] { "device", "getprop | grep -E 'ro.product.(model|board|name)|ro.board.platform|ro.hardware|ro.build.version.(release|sdk)|ro.product.cpu.abilist'; head -3 /proc/meminfo; cat /proc/loadavg", "4000" });
        parts.add(new String[] { "phone-link apps", "echo" + links + "; pm list packages | grep -iE 'imotor|music|bt|radio'", "4000" });
        parts.add(new String[] { "screens", "dumpsys -t 4 activity activities | grep -E 'Display #|Task\\{|Hist |topResumed|mResumed'", "14000" });
        int n = 0;
        for (String p : links.trim().split(" ")) if (!p.isEmpty() && n++ < 4) {
            parts.add(new String[] { "what " + p + " answers to", "dumpsys -t 4 package " + p + " | sed -n '1,/^Packages:/p'", "12000" });
            parts.add(new String[] { "the notice " + p + " shows", "dumpsys -t 4 notification --noredact | grep -A 45 'NotificationRecord.*pkg=" + p + "'", "8000" });
        }
        parts.add(new String[] { "messages between apps", "dumpsys -t 4 activity broadcasts | grep -iE 'carletter|imotor|zlink|music|media|metadata|playstate|nowplaying' | grep -oE '(act|cmp|pkg)=[^ }]+' | sort | uniq -c | sort -rn", "9000" });
        parts.add(new String[] { "log", "logcat -d -t 4000 | grep -iE 'fdc2|carletter|imotor|phoneconnect|shader|mali' | tail -300", "50000" });
        for (String[] p : parts) {
            if (android.os.SystemClock.elapsedRealtime() > until) { r.append("\n(the rest took too long)\n"); break; }
            r.append(cut(p[0], p[1], Integer.parseInt(p[2])));
            put(path, r);
        }
        put(path, r);
        return path;
    }
    private static String put(String path, StringBuilder r) {
        try (java.io.FileOutputStream o = new java.io.FileOutputStream(path)) { o.write(r.toString().getBytes("UTF-8")); return ""; }
        catch (Throwable e) { return "" + e; }
    }

    private boolean ofBox(String pkg) {
        if (homes().contains(pkg)) return false;
        synchronized (boxPkgs) { for (String p : boxPkgs) if (sameApp(p, pkg)) return true; }
        return false;
    }
    private synchronized void startGuard() {
        if (guard != null && guard.isAlive()) return;
        guard = new Thread(() -> {
            long fdcAt = 0;                                    // when FDC2 was last what showed
            String over = "";
            while (display != null) {
                try {
                    long now = android.os.SystemClock.elapsedRealtime();
                    Thread.sleep(now - launchedAt < 15000 || now - fdcAt < 3000 && fdcAt > 0 && !over.isEmpty() ? 350 : 800);
                    if (display == null) return;
                    now = android.os.SystemClock.elapsedRealtime();
                    Task top = null, fdc = null;
                    java.util.List<Task> list = tasks();
                    refreshLink(list, now);
                    for (Task t : list) {
                        if (t.display != 0 || !t.shown) continue;
                        if ("com.fdc2.cluster.MainActivity".equals(t.cls)) fdc = t;
                        else if (top == null && !t.pkg.equals("com.fdc2.cluster") && !t.pkg.equals("com.android.systemui")) top = t;
                    }
                    boolean here = fdcAt > 0 && now - fdcAt < 3000 && !fullPkg.equals("*") && now - fullAt > 5000;          // FDC2 was what showed until just now
                    if (top == null || !isFull(top.pkg) && !(ofBox(top.pkg) || here && joins(top.pkg, now))) {
                        if (fdc != null) { fdcAt = now; if (top == null && now - fullAt > 5000) fullPkg = ""; }
                        if (top != null && now - fdcAt < 3000 && !top.pkg.equals(over)) note(top.pkg + "/" + top.cls + " came up over FDC2");
                        over = top == null ? "" : top.pkg;
                        continue;
                    }
                    over = top.pkg;
                    if (isFull(top.pkg)) continue;
                    if (now - fdcAt > 3000) continue;                                      // opened from somewhere else
                    java.util.ArrayDeque<Long> q = pulls.get(top.pkg);
                    if (q == null) pulls.put(top.pkg, q = new java.util.ArrayDeque<>());
                    while (!q.isEmpty() && now - q.peekFirst() > 15000) q.pollFirst();
                    if (q.size() >= 4) { note(top.pkg + " keeps opening on the whole screen, left there"); full(top.pkg); continue; }
                    // moved as it is, and if that does not hold it is opened in the box from the start
                    int box = display.getDisplay().getDisplayId();
                    String how = "moved back", bad = "";
                    if (q.size() % 2 == 0) move(top.id, box);
                    else { bad = launchOn(box, top.pkg + "/" + top.cls); how = "opened again in the window"; }
                    q.addLast(now);
                    ++took;
                    note(top.pkg + "/" + top.cls + " opened on the whole screen, " + how + (bad.isEmpty() ? "" : " (" + bad + ")"));
                    boxPkg = top.pkg;
                    launchOn(0, "com.fdc2.cluster/com.fdc2.cluster.MainActivity");
                    fdcAt = android.os.SystemClock.elapsedRealtime();
                } catch (InterruptedException e) {
                    return;
                } catch (Throwable e) {
                    note("could not move it back: " + (e.getCause() != null ? e.getCause() : e));
                    try { Thread.sleep(3000); } catch (InterruptedException x) { return; }
                }
            }
        }, "fdc2-keep");
        guard.start();
    }

    // ---- theme files (Import from storage) ----
    // FDC2 may not look through the storage itself, and many head units' own file apps never hand a file back. This helper may read it.
    private static boolean isTheme(String p) {
        if (p == null || !p.startsWith("/storage/") || p.contains("/../")) return false;
        String l = p.toLowerCase(java.util.Locale.ROOT);
        return l.endsWith(".fdc2theme") || l.endsWith(".e85theme");
    }
    private static String themeFiles() {
        java.util.ArrayDeque<java.io.File> todo = new java.util.ArrayDeque<>();
        java.util.Map<java.io.File, Integer> deep = new java.util.HashMap<>();
        java.io.File own = new java.io.File("/storage/emulated/0");
        todo.add(own); deep.put(own, 0);
        java.io.File[] sticks = new java.io.File("/storage").listFiles();
        if (sticks != null) for (java.io.File s : sticks)
            if (!s.getName().equals("self") && !s.getName().equals("emulated")) { todo.add(s); deep.put(s, 0); }
        StringBuilder out = new StringBuilder();
        long until = android.os.SystemClock.elapsedRealtime() + 4000;
        int found = 0;
        while (!todo.isEmpty() && found < 200 && android.os.SystemClock.elapsedRealtime() < until) {
            java.io.File d = todo.poll();
            int k = deep.remove(d);
            java.io.File[] in = d.listFiles();
            if (in == null) continue;
            for (java.io.File f : in) {
                String n = f.getName();
                if (n.startsWith(".")) continue;
                if (isTheme(f.getPath()) && f.isFile()) {
                    out.append(f.getPath()).append('\t').append(f.length()).append('\t').append(f.lastModified()).append('\n');
                    ++found;
                } else if (k < 4 && !(k == 0 && n.equals("Android")) && f.isDirectory()) { todo.add(f); deep.put(f, k + 1); }
            }
        }
        return out.toString();
    }

    // ---- what is on which screen ----
    private final java.util.Set<String> boxPkgs = java.util.Collections.synchronizedSet(new java.util.HashSet<String>());    // opened in the box
    private volatile String boxPkg = "";              // the last one
    private volatile String picked = "";
    private volatile int watchNo = 0;

    private static class Task { int id, display; String pkg, cls; boolean shown; }
    private Object atm;
    private boolean newApi = true;                    // Android 12+: root tasks, before: stacks
    private java.util.List<Task> tasks() throws Exception {
        if (atm == null) atm = Class.forName("android.app.ActivityTaskManager").getMethod("getService").invoke(null);
        java.util.List<?> l;
        try { l = (java.util.List<?>) atm.getClass().getMethod("getAllRootTaskInfos").invoke(atm); newApi = true; }
        catch (NoSuchMethodException e) { newApi = false; l = (java.util.List<?>) atm.getClass().getMethod("getAllStackInfos").invoke(atm); }
        java.util.List<Task> out = new java.util.ArrayList<>();
        for (Object t : l) {
            Task k = new Task();
            k.display = t.getClass().getField("displayId").getInt(t);
            k.id = t.getClass().getField(newApi ? "taskId" : "stackId").getInt(t);
            android.content.ComponentName c = null;
            try { c = (android.content.ComponentName) t.getClass().getField("baseActivity").get(t); } catch (Throwable ignored) { }
            if (c == null) try { c = (android.content.ComponentName) t.getClass().getField("topActivity").get(t); } catch (Throwable ignored) { }
            if (c == null) continue;                  // an empty holder of Android's own
            k.pkg = c.getPackageName(); k.cls = c.getClassName();
            if (k.cls.endsWith(".BoxRefresh")) continue;
            try { k.shown = t.getClass().getField("visible").getBoolean(t); } catch (Throwable ignored) { }
            out.add(k);
        }
        return out;
    }
    private void move(int task, int screen) throws Exception {
        atm.getClass().getMethod(newApi ? "moveRootTaskToDisplay" : "moveStackToDisplay", int.class, int.class).invoke(atm, task, screen);
    }

    // Home screens and Android's own pages: never pulled into the box, and not counted as an app left in it
    private java.util.Set<String> homes;
    private java.util.Set<String> homes() {
        if (homes != null) return homes;
        java.util.Set<String> s = new java.util.HashSet<>(java.util.Arrays.asList("com.android.systemui", "com.android.settings"));
        try {
            android.content.Intent i = new android.content.Intent(android.content.Intent.ACTION_MAIN).addCategory(android.content.Intent.CATEGORY_HOME);
            for (android.content.pm.ResolveInfo r : ctx.getPackageManager().queryIntentActivities(i, 0)) s.add(r.activityInfo.packageName);
        } catch (Throwable e) {
            Log.w(TAG, "home screens: " + e);
        }
        return homes = s;
    }

    // Android sends the device's Home, Back and Recents buttons to the screen touched last. After a touch in the box that was the box,
    // where Home does nothing at all. So a moment after the finger is lifted FDC2 is made the one that gets them again, unless the
    // keyboard is up: the app in the box is being typed in then.
    private volatile int focusNo = 0;
    private void focusBack(final int ms) {
        final int mine = ++focusNo;
        new Thread(() -> {
            try {
                Thread.sleep(ms);
                if (mine != focusNo || display == null) return;
                if (!sh("dumpsys input_method | grep -m1 'mInputShown=true'").isEmpty()) return;
                Task f = null;
                for (Task t : tasks()) if (t.display == 0 && t.shown && "com.fdc2.cluster.MainActivity".equals(t.cls)) f = t;
                if (f == null || mine != focusNo) return;                 // FDC2 is not in front
                atm.getClass().getMethod("setFocusedTask", int.class).invoke(atm, f.id);
            } catch (Throwable e) {
                Log.w(TAG, "buttons back to FDC2: " + e);
            }
        }, "fdc2-focus").start();
    }

    // The app that shows in the box now: not always the one FDC2 opened there (Home inside it, a link that opens another app)
    private Task boxTop() throws Exception {
        if (display == null) return null;
        int id = display.getDisplay().getDisplayId();
        for (Task t : tasks()) if (t.display == id && t.shown && (t.pkg.equals(boxPkg) || !homes().contains(t.pkg))) return t;
        return null;
    }
    private String topOfBox() {
        try { Task t = boxTop(); return t == null ? "" : t.pkg; } catch (Throwable e) { return ""; }
    }
    // the app that shows goes onto the whole screen as it is; comp is the one FDC2 thinks is there
    private String fullScreen(String comp) throws Exception {
        String want = comp.split("/")[0];
        Task t = boxTop();
        full(t != null ? t.pkg : want);
        ++focusNo;                                              // a touch in the box just before: the screen is not given back to FDC2 now
        note((t != null ? t.pkg : want) + " put on the whole screen");
        coverFull(t != null ? t.pkg : want);
        if (t == null || !isLink(t.pkg) && sameApp(t.pkg, want)) return launchOn(0, comp);
        boxPkgs.add(t.pkg);
        move(t.id, 0);
        atm.getClass().getMethod("setFocusedTask", int.class).invoke(atm, t.id);
        return "";
    }

    private int count() {
        if (display == null) return -1;
        try {
            int id = display.getDisplay().getDisplayId(), n = 0;
            for (Task t : tasks()) if (t.display == id && (t.pkg.equals(boxPkg) || boxPkg.isEmpty() || !homes().contains(t.pkg))) ++n;
            return n;
        } catch (Throwable e) {
            return -1;
        }
    }

    // FDC2 is covered: for a minute, an app of the box that shows on the main screen is put back in the box and FDC2 comes to
    // the front. (Full screen moves an app out on purpose: FDC2 does not ask for this then.)
    private void watch(final String fdc2) {
        final int mine = ++watchNo;
        picked = "";
        if (fdc2 == null || display == null) return;
        new Thread(() -> {
            try {
                for (int i = 0; i < 150 && mine == watchNo && display != null; ++i) {
                    Thread.sleep(400);
                    for (Task t : tasks()) {
                        if (mine != watchNo || display == null) return;
                        if (t.display != 0 || !t.shown || !boxPkgs.contains(t.pkg) || homes().contains(t.pkg) || isFull(t.pkg)) continue;
                        picked = t.pkg;
                        move(t.id, display.getDisplay().getDisplayId());
                        Log.i(TAG, t.pkg + " was picked in Recents: back in the box");
                        launchOn(0, fdc2);
                        return;
                    }
                }
            } catch (Throwable e) {
                Log.w(TAG, "watching Recents: " + e);
            }
        }, "fdc2-recents").start();
    }

    private String launchOn(int id, String component) throws Exception {
        // NEW_TASK | RESET_TASK_IF_NEEDED: an app already open elsewhere is brought onto this display
        // "action:..." opens a screen by its intent action (Android's Bluetooth or sound settings)
        boolean action = component.startsWith("action:");
        java.lang.Process p = Runtime.getRuntime().exec(new String[] {
            "am", "start", "--display", String.valueOf(id), "-f", "0x10200000",
            action ? "-a" : "-n", action ? component.substring(7) : component });
        StringBuilder out = new StringBuilder();
        BufferedReader r = new BufferedReader(new InputStreamReader(p.getErrorStream()));
        for (String line; (line = r.readLine()) != null; ) out.append(line).append('\n');
        r = new BufferedReader(new InputStreamReader(p.getInputStream()));
        for (String line; (line = r.readLine()) != null; ) if (line.startsWith("Error")) out.append(line).append('\n');
        p.waitFor();
        // "Warning: Activity not started, intent has been delivered to currently running top-most instance": it was open already, so all is well
        String[] said = out.toString().split("\n");
        out.setLength(0);
        for (String l : said) if (!l.trim().isEmpty() && !l.startsWith("Warning: Activity not started")) out.append(l).append('\n');
        Log.i(TAG, "start " + component + " on " + id + ": " + out);
        return out.toString().trim();
    }

    private void inject(MotionEvent ev) throws Exception {
        if (display == null) return;
        inputSetup();
        ev.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        setDisplayIdMethod.invoke(ev, display.getDisplay().getDisplayId());
        injectMethod.invoke(inputManager, ev, 0);     // 0 = INJECT_INPUT_EVENT_MODE_ASYNC
    }

    private void inputSetup() throws Exception {
        if (injectMethod == null) {
            try {                                     // Android 14+
                Class<?> g = Class.forName("android.hardware.input.InputManagerGlobal");
                inputManager = g.getMethod("getInstance").invoke(null);
                injectMethod = g.getMethod("injectInputEvent", InputEvent.class, int.class);
            } catch (Throwable e) {                   // Android 10-13
                Class<?> m = Class.forName("android.hardware.input.InputManager");
                inputManager = m.getMethod("getInstance").invoke(null);
                injectMethod = m.getMethod("injectInputEvent", InputEvent.class, int.class);
            }
            setDisplayIdMethod = MotionEvent.class.getMethod("setDisplayId", int.class);
        }
    }

    // A key press (down and up) on a display: the app window's (id -1) or the main screen's (0)
    private void key(int keyCode, int id) throws Exception {
        if (id < 0) {
            if (display == null) return;
            id = display.getDisplay().getDisplayId();
        }
        inputSetup();
        long now = android.os.SystemClock.uptimeMillis();
        for (int action = 0; action < 2; ++action) {             // KeyEvent.ACTION_DOWN, ACTION_UP
            android.view.KeyEvent ev = new android.view.KeyEvent(now, now, action, keyCode, 0, 0,
                    -1 /* KeyCharacterMap.VIRTUAL_KEYBOARD */, 0, 0, InputDevice.SOURCE_KEYBOARD);
            android.view.KeyEvent.class.getMethod("setDisplayId", int.class).invoke(ev, id);
            injectMethod.invoke(inputManager, ev, 0);
        }
    }

    private void release() {
        if (display != null) {
            display.release();
            display = null;
        }
    }

    static Context systemContext() {
        try {
            Class<?> at = Class.forName("android.app.ActivityThread");
            Object thread = at.getMethod("currentActivityThread").invoke(null);
            if (thread == null) thread = at.getMethod("systemMain").invoke(null);
            return (Context) at.getMethod("getSystemContext").invoke(thread);
        } catch (Throwable e) {
            Log.w(TAG, "system context: " + e);
            return null;
        }
    }

    // A context that tells Android it is the shell (the user this process runs as), or the display call is refused
    static class ShellContext extends ContextWrapper {
        ShellContext(Context base) { super(base); }
        @Override public String getPackageName() { return "com.android.shell"; }
        // Context methods that are public from Android 10 / 12 (no @Override so older SDKs still compile)
        public String getOpPackageName() { return "com.android.shell"; }
        @Override public Context getApplicationContext() { return this; }
        public android.content.AttributionSource getAttributionSource() {
            return new android.content.AttributionSource.Builder(2000 /* shell uid */).setPackageName("com.android.shell").build();
        }
    }
}
