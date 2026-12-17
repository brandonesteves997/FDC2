package com.fdc2.cluster;

// The app window, "inside" mode: shows another app inside the theme's app window, at exactly that size.
// FDC2 lays a picture area (TextureView) over the app window. With Shizuku's help, VirtualDisplayService creates an
// invisible screen of the same size that draws into that picture, starts the chosen app there, and receives the touches
// made on the picture. Needs Shizuku running (no root) and Android 10 or newer.
// Called from C++ (e85ui/applauncher.cpp). Every call is safe to make when Shizuku is missing: it just reports why.

import android.app.Activity;
import android.content.ComponentName;
import android.content.Context;
import android.content.ServiceConnection;
import android.content.pm.PackageManager;
import android.graphics.SurfaceTexture;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.os.Looper;
import android.os.Parcel;
import android.util.Log;
import android.view.MotionEvent;
import android.view.Surface;
import android.view.TextureView;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;

import rikka.shizuku.Shizuku;

public class AppWindow {
    private static final String TAG = "FDC2-AW";
    private static final int PERMISSION_CODE = 4712;

    private static final Handler ui = new Handler(Looper.getMainLooper());
    private static Handler work;                    // binder calls that may take a moment (starting an app)
    private static TextureView view;
    private static Surface surface;
    private static IBinder service;
    private static boolean binding;
    private static int displayId = -1;
    private static String pending;                  // "pkg/cls" waiting for the display
    private static int x, y, w, h;
    private static boolean visible = true;
    private static volatile String lastError = "";
    private static Context appCtx;

    // ---- state, for the menu and the app window's message ----
    // "ready", "no-shizuku" (not installed or not started), "no-permission", "old-android", "old-shizuku"
    public static String state(Context ctx) {
        if (Build.VERSION.SDK_INT < 29) return "old-android";
        try {
            if (!Shizuku.pingBinder()) return "no-shizuku";
            if (Shizuku.isPreV11()) return "old-shizuku";
            if (Shizuku.checkSelfPermission() != PackageManager.PERMISSION_GRANTED) return "no-permission";
            return "ready";
        } catch (Throwable e) {
            return "no-shizuku";
        }
    }

    // Shizuku asks "Allow FDC2 to use Shizuku?". Returns "" or why it can't ask.
    public static String requestPermission(Context ctx) {
        try {
            if (!Shizuku.pingBinder()) return "Shizuku is not running";
            if (Shizuku.shouldShowRequestPermissionRationale()) return "denied before: allow FDC2 in the Shizuku app";
            Shizuku.requestPermission(PERMISSION_CODE);
            return "";
        } catch (Throwable e) {
            return e.toString();
        }
    }

    public static String lastError() { return lastError; }
    public static boolean active() { return displayId >= 0; }

    // ---- show an app inside the window at x, y, w x h (screen pixels) ----
    public static void open(Context ctx, String pkg, String cls, int left, int top, int width, int height) {
        appCtx = ctx.getApplicationContext();
        pending = pkg + "/" + cls;
        lastError = "";
        ui.post(() -> {
            place(ctx, left, top, width, height);
            bind(ctx);
            if (service != null && displayId >= 0) launchPending();
        });
    }

    // The app window moved or changed size (screen shape, theme)
    public static void move(Context ctx, int left, int top, int width, int height) {
        ui.post(() -> { if (view != null) place(ctx, left, top, width, height); });
    }

    // Hidden while the side menu covers the window (the picture would sit on top of the menu)
    public static void setVisible(boolean on) {
        visible = on;
        ui.post(() -> { if (view != null) view.setVisibility(on ? View.VISIBLE : View.INVISIBLE); });
    }

    // Take the picture away; the app keeps running on its display until FDC2 closes
    public static void close() {
        ui.post(() -> {
            if (view != null && view.getParent() instanceof ViewGroup) ((ViewGroup) view.getParent()).removeView(view);
            view = null;
        });
    }

    // ---- inside ----
    private static Activity activity(Context ctx) {
        if (ctx instanceof Activity) return (Activity) ctx;
        try {
            return (Activity) Class.forName("org.qtproject.qt.android.QtNative").getMethod("activity").invoke(null);
        } catch (Throwable e) {
            return null;
        }
    }

    private static int dpi(Context ctx) { return ctx.getResources().getDisplayMetrics().densityDpi; }

    private static void place(Context ctx, int left, int top, int width, int height) {
        if (width < 10 || height < 10) return;
        boolean resized = width != w || height != h;
        x = left; y = top; w = width; h = height;
        if (view == null) {
            Activity a = activity(ctx);
            if (a == null) { lastError = "no screen to draw on"; return; }
            view = new TextureView(a);
            view.setSurfaceTextureListener(new TextureView.SurfaceTextureListener() {
                @Override public void onSurfaceTextureAvailable(SurfaceTexture st, int sw, int sh) {
                    st.setDefaultBufferSize(w, h);
                    surface = new Surface(st);
                    createDisplay();
                }
                @Override public void onSurfaceTextureSizeChanged(SurfaceTexture st, int sw, int sh) {
                    st.setDefaultBufferSize(w, h);
                    resizeDisplay();
                }
                @Override public boolean onSurfaceTextureDestroyed(SurfaceTexture st) {
                    if (surface != null) surface.release();
                    surface = null;
                    return true;
                }
                @Override public void onSurfaceTextureUpdated(SurfaceTexture st) {}
            });
            view.setOnTouchListener((v, ev) -> { sendTouch(ev); return true; });
            ViewGroup root = (ViewGroup) a.findViewById(android.R.id.content);
            root.addView(view, new FrameLayout.LayoutParams(w, h));
            view.setVisibility(visible ? View.VISIBLE : View.INVISIBLE);
        }
        ViewGroup.LayoutParams lp = view.getLayoutParams();
        lp.width = w; lp.height = h;
        view.setLayoutParams(lp);
        view.setX(x);
        view.setY(y);
        if (resized && view.getSurfaceTexture() != null) {
            view.getSurfaceTexture().setDefaultBufferSize(w, h);
            resizeDisplay();
        }
    }

    private static Handler work() {
        if (work == null) {
            HandlerThread t = new HandlerThread("fdc2-appwindow");
            t.start();
            work = new Handler(t.getLooper());
        }
        return work;
    }

    private static void bind(Context ctx) {
        if (service != null || binding) return;
        if (!"ready".equals(state(ctx))) { lastError = "Shizuku is not ready: " + state(ctx); return; }
        try {
            binding = true;
            Shizuku.UserServiceArgs args = new Shizuku.UserServiceArgs(
                    new ComponentName(ctx.getPackageName(), VirtualDisplayService.class.getName()))
                    .daemon(false).processNameSuffix("appwindow").tag("fdc2-appwindow").version(1).debuggable(false);
            Shizuku.bindUserService(args, connection);
        } catch (Throwable e) {
            binding = false;
            lastError = "could not start the helper: " + e;
            Log.w(TAG, lastError);
        }
    }

    private static final ServiceConnection connection = new ServiceConnection() {
        @Override public void onServiceConnected(ComponentName name, IBinder binder) {
            binding = false;
            service = binder;
            Log.i(TAG, "helper connected");
            createDisplay();
        }
        @Override public void onServiceDisconnected(ComponentName name) {
            binding = false;
            service = null;
            displayId = -1;
            Log.i(TAG, "helper gone");
        }
    };

    private static void createDisplay() {
        final IBinder s = service;
        final Surface sf = surface;
        if (s == null || sf == null) return;
        final int cw = w, ch = h, cd = appCtx != null ? dpi(appCtx) : 160;
        work().post(() -> {
            Parcel data = Parcel.obtain(), reply = Parcel.obtain();
            try {
                data.writeInt(1);
                sf.writeToParcel(data, 0);
                data.writeInt(cw); data.writeInt(ch); data.writeInt(cd);
                s.transact(VirtualDisplayService.TX_CREATE, data, reply, 0);
                displayId = reply.readInt();
                String err = reply.readString();
                if (displayId < 0) lastError = "could not make the app window's screen: " + err;
                Log.i(TAG, "display " + displayId + " " + err);
                if (displayId >= 0) launchPending();
            } catch (Throwable e) {
                lastError = e.toString();
            } finally {
                data.recycle(); reply.recycle();
            }
        });
    }

    private static void resizeDisplay() {
        final IBinder s = service;
        if (s == null || displayId < 0) return;
        final int cw = w, ch = h, cd = appCtx != null ? dpi(appCtx) : 160;
        work().post(() -> {
            Parcel data = Parcel.obtain();
            try {
                data.writeInt(cw); data.writeInt(ch); data.writeInt(cd);
                s.transact(VirtualDisplayService.TX_RESIZE, data, null, IBinder.FLAG_ONEWAY);
            } catch (Throwable e) {
                Log.w(TAG, "resize: " + e);
            } finally {
                data.recycle();
            }
        });
    }

    private static void launchPending() {
        final IBinder s = service;
        final String comp = pending;
        if (s == null || comp == null || displayId < 0) return;
        pending = null;
        work().post(() -> {
            Parcel data = Parcel.obtain(), reply = Parcel.obtain();
            try {
                data.writeString(comp);
                s.transact(VirtualDisplayService.TX_LAUNCH, data, reply, 0);
                String err = reply.readString();
                if (err != null && !err.isEmpty()) lastError = "could not start the app: " + err;
            } catch (Throwable e) {
                lastError = e.toString();
            } finally {
                data.recycle(); reply.recycle();
            }
        });
    }

    private static void sendTouch(MotionEvent ev) {
        final IBinder s = service;
        if (s == null || displayId < 0) return;
        Parcel data = Parcel.obtain();
        try {
            ev.writeToParcel(data, 0);                // the picture is the display's size, so x/y need no change
            s.transact(VirtualDisplayService.TX_TOUCH, data, null, IBinder.FLAG_ONEWAY);
        } catch (Throwable e) {
            Log.w(TAG, "touch: " + e);
        } finally {
            data.recycle();
        }
    }
}
