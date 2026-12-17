package com.fdc2.cluster;

// The app window's helper. Shizuku starts this class in its own small process that runs as Android's "shell" user
// (the same rights as adb, no root). Ordinary apps are not allowed to run other apps on a screen of their own; the
// shell user is. So this helper:
//   1. creates a virtual display exactly the size of the app window, drawing into the Surface FDC2 hands it,
//   2. starts the chosen app on that display, so the app lays itself out for that size,
//   3. passes FDC2's touches on to the display.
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
    static final int TX_LAUNCH = 3;     // in: "pkg/cls"                     out: error text ("" = ok)
    static final int TX_TOUCH = 4;      // in: MotionEvent (one way)
    static final int TX_RELEASE = 5;    // the display is removed (its apps move back to the main screen)
    static final int TX_DESTROY = 16777115;      // Shizuku: "stop", the process must exit (16777114 in aidl terms)
    static final int TX_DESTROY_AIDL = 16777114;

    // VirtualDisplay flags (android.hardware.display.DisplayManager; the hidden ones as bit values)
    static final int F_PUBLIC = 1, F_PRESENTATION = 1 << 1, F_OWN_CONTENT_ONLY = 1 << 3, F_SUPPORTS_TOUCH = 1 << 6,
            F_ROTATES_WITH_CONTENT = 1 << 7, F_TRUSTED = 1 << 10, F_OWN_DISPLAY_GROUP = 1 << 11,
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
            case TX_TOUCH: {
                MotionEvent ev = MotionEvent.CREATOR.createFromParcel(data);
                inject(ev);
                ev.recycle();
                return true;
            }
            case TX_RELEASE:
                release();
                return true;
            case TX_DESTROY:
            case TX_DESTROY_AIDL:
                release();
                System.exit(0);
                return true;
            }
        } catch (Throwable e) {
            Log.w(TAG, "transaction " + code + ": " + e);
            if (reply != null && (code == TX_CREATE)) { reply.writeInt(-1); reply.writeString(e.toString()); return true; }
            if (reply != null && code == TX_LAUNCH) { reply.writeString(e.toString()); return true; }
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
        int flags = F_PUBLIC | F_PRESENTATION | F_OWN_CONTENT_ONLY | F_SUPPORTS_TOUCH | F_ROTATES_WITH_CONTENT;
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
        return "";
    }

    private String launch(String component) throws Exception {
        if (display == null) return "no display yet";
        int id = display.getDisplay().getDisplayId();
        // NEW_TASK | RESET_TASK_IF_NEEDED: an app already open elsewhere is brought onto this display
        java.lang.Process p = Runtime.getRuntime().exec(new String[] {
            "am", "start", "--display", String.valueOf(id), "-f", "0x10200000", "-n", component });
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
        ev.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        setDisplayIdMethod.invoke(ev, display.getDisplay().getDisplayId());
        injectMethod.invoke(inputManager, ev, 0);     // 0 = INJECT_INPUT_EVENT_MODE_ASYNC
    }

    private void release() {
        if (display != null) {
            display.release();
            display = null;
        }
    }

    private static Context systemContext() {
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
