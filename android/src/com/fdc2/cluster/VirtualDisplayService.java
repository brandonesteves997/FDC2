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
                String err = launchOn(0, comp);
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
            case TX_COUNT:
                if (reply != null) reply.writeInt(count());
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
        if (err.isEmpty() && !component.startsWith("action:")) keepInBox(component.split("/")[0], id);
        return err;
    }

    // S3r: some apps (CarPlay / Android Auto apps on head units especially) open their own screen on the main
    // display straight after starting, taking it over. For a few seconds after an app starts in the box, any task of
    // that app that turns up on the main display is moved back onto the box's display (at most twice: an app that
    // insists on the main screen is left there).
    private void keepInBox(final String pkg, final int boxId) {
        new Thread(() -> {
            int moved = 0;
            try {
                Object atm = Class.forName("android.app.ActivityTaskManager").getMethod("getService").invoke(null);
                for (int i = 0; i < 16 && moved < 2; ++i) {
                    Thread.sleep(400);
                    if (display == null) return;
                    java.util.List<?> tasks;
                    boolean newApi = true;
                    try { tasks = (java.util.List<?>) atm.getClass().getMethod("getAllRootTaskInfos").invoke(atm); }      // Android 12+
                    catch (NoSuchMethodException e) { newApi = false; tasks = (java.util.List<?>) atm.getClass().getMethod("getAllStackInfos").invoke(atm); }
                    for (Object t : tasks) {
                        int disp = t.getClass().getField("displayId").getInt(t);
                        if (disp != 0) continue;
                        android.content.ComponentName top = null, base = null;
                        try { top = (android.content.ComponentName) t.getClass().getField("topActivity").get(t); } catch (Throwable ignored) { }
                        try { base = (android.content.ComponentName) t.getClass().getField("baseActivity").get(t); } catch (Throwable ignored) { }
                        boolean ours = (top != null && pkg.equals(top.getPackageName())) || (base != null && pkg.equals(base.getPackageName()));
                        if (!ours) continue;
                        int tid = t.getClass().getField(newApi ? "taskId" : "stackId").getInt(t);
                        if (newApi) atm.getClass().getMethod("moveRootTaskToDisplay", int.class, int.class).invoke(atm, tid, boxId);
                        else atm.getClass().getMethod("moveStackToDisplay", int.class, int.class).invoke(atm, tid, boxId);
                        ++moved;
                        Log.i(TAG, pkg + " opened on the main screen: moved back into the box (" + tid + ")");
                    }
                }
            } catch (Throwable e) {
                Log.w(TAG, "keeping " + pkg + " in the box: " + e);
            }
        }, "fdc2-keep").start();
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
                        if (t.display != 0 || !t.shown || !boxPkgs.contains(t.pkg) || homes().contains(t.pkg)) continue;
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
