// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// The app window, "inside" mode: shows another app inside the theme's app window, at exactly that size.
// FDC2 lays a picture area (TextureView) over the app window. FDC2's helper (HelperServer, started by HelperStarter,
// no Shizuku and no root) creates an invisible screen of the same size that draws into that picture, starts the
// chosen app there, and receives the touches made on the picture and the theme's Back button.
// Needs Android 10 or newer. Called from C++ (fdc2ui/applauncher.cpp). Every call is safe to make when the helper is
// not running: it just reports why.

import android.app.Activity;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PorterDuff;
import android.graphics.PorterDuffXfermode;
import android.graphics.Rect;
import android.graphics.RectF;
import android.graphics.SurfaceTexture;
import android.os.Binder;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.os.Looper;
import android.os.Parcel;
import android.util.Log;
import android.view.MotionEvent;
import android.view.Surface;
import android.view.SurfaceView;
import android.view.TextureView;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;

public class AppWindow {
    private static final String TAG = "FDC2-AW";
    // Handed to the helper: when FDC2's process ends this dies, and the helper hands its Binder over again
    static final Binder TOKEN = new Binder();

    private static final Handler ui = new Handler(Looper.getMainLooper());
    private static Handler work;                    // binder calls that may take a moment (starting an app)
    private static TextureView view;
    private static MaskFrame frame;                 // holds the picture and cuts it to the card's shape and soft edge
    private static Bitmap maskBmp;
    private static Lean lean;                       // round the frame: lays it onto the item's four corners when the item is turned or tilted
    private static float[] quad;                    // those corners in FDC2's screen pixels: top left, top right, bottom right, bottom left; null = straight
    private static int offX, offY;                  // where FDC2's own drawing starts inside the screen's content area                  // the card's shape as a picture (white = shown), from FDC2's screen
    private static Surface surface;
    private static volatile IBinder service;
    private static volatile int displayId = -1;
    private static String pending;                  // "pkg/cls" waiting for the display
    private static int x, y, w, h;
    // The app's own screen inside the box: "fill" (landscape: the box's shape) or "portrait" (taller than wide, in
    // the middle). Then, for each app (App window > Position): zoom makes the app's screen bigger than the box (the
    // box's shape cuts off what falls outside), and it can be moved left/right and up/down (fractions of the box).
    private static volatile String shape = "fill";
    private static volatile float vz = 1f, vx = 0f, vy = 0f;
    private static int dw, dh;                     // the app's screen size (pixels)
    private static int[] appSize(int bw, int bh) {
        int[] d = "portrait".equals(shape) ? new int[] { Math.min(bw, Math.round(bh * 0.8f)), bh } : new int[] { bw, bh };
        return new int[] { Math.round(d[0] * vz), Math.round(d[1] * vz) };
    }
    public static void setShape(String s) {
        final String v = "portrait".equals(s) ? s : "fill";
        if (v.equals(shape)) return;
        shape = v;
        if (appCtx != null) ui.post(() -> { if (view != null && w > 0) place(appCtx, x, y, w, h); });
    }
    public static void setView(float zoom, float moveX, float moveY) {
        final float z = Math.max(1f, Math.min(2.5f, zoom)), mx = Math.max(-1f, Math.min(1f, moveX)), my = Math.max(-1f, Math.min(1f, moveY));
        if (z == vz && mx == vx && my == vy) return;
        vz = z; vx = mx; vy = my;
        if (appCtx != null) ui.post(() -> { if (view != null && w > 0) place(appCtx, x, y, w, h); });
    }

    // Choose app > Close all: these apps are stopped (the helper does it, as Android's recents would)
    public static void stopApps(String list) {
        final IBinder s = service;
        if (s == null || !s.isBinderAlive() || list == null || list.isEmpty()) return;
        work().post(() -> {
            Parcel data = Parcel.obtain();
            data.writeString(list);
            transactOneWay(s, VirtualDisplayService.TX_STOP_APPS, data);
        });
    }
    private static boolean visible = true;
    private static volatile String lastError = "";
    private static Context appCtx;

    // ---- state, for the menu and the app window's message ----
    // "ready" (the helper runs), "starting", "need-pair" (pair with Wireless debugging once), "off" (paired, but
    // not running: Wireless debugging off or no Wi-Fi), "pc-only" (Android 10: start it from a computer),
    // "old-android" (Android 9)
    public static String state(Context ctx) {
        keepFullScreen(ctx);
        if (Build.VERSION.SDK_INT < 29) return "old-android";
        checkPicture(ctx);
        if (helperReady()) return "ready";
        HelperStarter.autoStart(ctx);
        HelperStarter.maybeRestart(ctx);       // S3r: the helper went (Wi-Fi off ...): start it again by itself
        if (HelperStarter.busy()) return "starting";
        if (Build.VERSION.SDK_INT < 30) return "pc-only";
        return HelperStarter.paired(ctx) ? "off" : "need-pair";
    }

    // FDC2 fills the whole screen: Android's own navigation buttons and status bar are hidden (a swipe in from the
    // edge shows them for a moment). Done again every few seconds, as Android shows them again after some screens.
    @SuppressWarnings("deprecation")
    private static boolean keepAliveOn;
    private static android.view.Window barsFor;
    public static void keepFullScreen(Context ctx) {
        if (!keepAliveOn) { keepAliveOn = true; KeepAlive.start(ctx.getApplicationContext()); }   // S3r: stays ready in the background
        final Activity a = activity(ctx);
        if (a == null) return;
        ui.post(() -> {
            try {
                android.view.Window win = a.getWindow();
                if (win == null) return;
                // draw behind the camera cut-out too (Android leaves a black strip there otherwise)
                if (Build.VERSION.SDK_INT >= 28) {
                    android.view.WindowManager.LayoutParams lp = win.getAttributes();
                    final int mode = Build.VERSION.SDK_INT >= 30 ? 3 /* ALWAYS */ : 1 /* SHORT_EDGES */;
                    if (lp.layoutInDisplayCutoutMode != mode) {
                        lp.layoutInDisplayCutoutMode = mode;
                        win.setAttributes(lp);
                    }
                }
                // the rest makes Android lay the screen out again, so only when it is needed: the first time on this screen, and when a
                // bar is showing
                if (Build.VERSION.SDK_INT >= 30) {
                    android.view.WindowInsets in = win.getDecorView().getRootWindowInsets();
                    if (barsFor == win && in != null && !in.isVisible(android.view.WindowInsets.Type.navigationBars()) && !in.isVisible(android.view.WindowInsets.Type.statusBars())) return;
                    barsFor = win;
                }
                if (Build.VERSION.SDK_INT >= 30) win.setDecorFitsSystemWindows(false);
                if (Build.VERSION.SDK_INT >= 30) {
                    android.view.WindowInsetsController c = win.getInsetsController();
                    if (c != null) {
                        c.hide(android.view.WindowInsets.Type.navigationBars() | android.view.WindowInsets.Type.statusBars());
                        c.setSystemBarsBehavior(android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                    }
                } else {
                    win.getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                            | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                            | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN);
                }
            } catch (Throwable e) {
                Log.w(TAG, "full screen: " + e);
            }
        });
    }

    // Where FDC2's (Qt's) drawing surface sits inside the content area the picture is added to
    static int[] qtOffset(ViewGroup root) {
        int[] r = new int[2], q = new int[2];
        SurfaceView sv = findSurface(root);
        if (root == null || sv == null) return new int[] { 0, 0 };
        root.getLocationInWindow(r);
        sv.getLocationInWindow(q);
        return new int[] { q[0] - r[0], q[1] - r[1] };
    }
    private static SurfaceView findSurface(View v) {
        if (v == null || v == lean) return null;
        if (v instanceof SurfaceView) return (SurfaceView) v;
        if (v instanceof ViewGroup) {
            ViewGroup g = (ViewGroup) v;
            for (int i = 0; i < g.getChildCount(); ++i) { SurfaceView s = findSurface(g.getChildAt(i)); if (s != null) return s; }
        }
        return null;
    }

    // Called every few seconds (state): if FDC2's screen was rebuilt, put the picture back on the new one
    private static void checkPicture(Context ctx) {
        final Context c = ctx;
        ui.post(() -> {
            if (view == null || w <= 0) return;
            if (view.getContext() != activity(c) || !view.isAttachedToWindow()) {
                Log.i(TAG, "FDC2's screen was rebuilt: new picture");
                place(c, x, y, w, h);
            } else if (lean != null && lean.getParent() instanceof ViewGroup) {
                int[] o = qtOffset((ViewGroup) lean.getParent());
                if (o[0] != offX || o[1] != offY) place(c, x, y, w, h);     // FDC2's screen moved (rotation, bars)
            }
        });
    }

    public static boolean helperReady() {
        IBinder s = service;
        return s != null && s.isBinderAlive();
    }

    // The helper handed over its Binder (HelperProvider, on a binder thread)
    static void helperArrived(IBinder b, int version) {
        if (version != HelperServer.VERSION) {            // an older FDC2's helper: stop it, the next start brings ours
            Log.i(TAG, "helper version " + version + ", stopping it");
            transactOneWay(b, VirtualDisplayService.TX_DESTROY, null);
            lastError = "the helper was from an older FDC2: start it again";
            return;
        }
        IBinder old = service;
        if (old == b) return;
        if (old != null && old.isBinderAlive()) transactOneWay(old, VirtualDisplayService.TX_DESTROY, null);
        try {
            b.linkToDeath(() -> {
                if (service == b) { service = null; displayId = -1; Log.i(TAG, "helper gone"); }
            }, 0);
        } catch (Throwable e) {
            return;
        }
        service = b;
        displayId = -1;
        lastError = "";
        Log.i(TAG, "helper connected");
        ui.post(AppWindow::createDisplay);
    }

    // The theme's Back button: Back for the app inside the window (or the main screen's app without one)
    public static boolean back() {
        IBinder s = service;
        if (s == null) return false;
        final int id = displayId >= 0 ? -1 : 0;
        Parcel data = Parcel.obtain();
        data.writeInt(4 /* KeyEvent.KEYCODE_BACK */);
        data.writeInt(id);
        transactOneWay(s, VirtualDisplayService.TX_KEY, data);
        return true;
    }

    private static void transactOneWay(IBinder b, int code, Parcel data) {
        Parcel d = data != null ? data : Parcel.obtain();
        try {
            b.transact(code, d, null, IBinder.FLAG_ONEWAY);
        } catch (Throwable e) {
            Log.w(TAG, "transaction " + code + ": " + e);
        } finally {
            d.recycle();
        }
    }

    // ---- theme files, through the helper (Import from storage) ----
    // null = the helper is not running, or did not answer
    public static String themeFiles() {
        IBinder s = service;
        if (s == null) return null;
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        try {
            return s.transact(VirtualDisplayService.TX_THEMES, data, reply, 0) ? reply.readString() : null;
        } catch (Throwable e) {
            Log.w(TAG, "theme files: " + e);
            return null;
        } finally {
            data.recycle(); reply.recycle();
        }
    }
    static java.io.InputStream openTheme(String path) {
        IBinder s = service;
        if (s == null) return null;
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        try {
            data.writeString(path);
            if (!s.transact(VirtualDisplayService.TX_OPEN_THEME, data, reply, 0) || reply.readInt() != 1) return null;
            return new android.os.ParcelFileDescriptor.AutoCloseInputStream(android.os.ParcelFileDescriptor.CREATOR.createFromParcel(reply));
        } catch (Throwable e) {
            Log.w(TAG, "theme file: " + e);
            return null;
        } finally {
            data.recycle(); reply.recycle();
        }
    }

    public static String lastError() { return lastError; }
    public static boolean active() { return displayId >= 0; }

    // ---- show an app inside the window at x, y, w x h (screen pixels) ----
    public static void open(Context ctx, String pkg, String cls, int left, int top, int width, int height) {
        openTarget(ctx, pkg + "/" + cls, left, top, width, height);
    }

    // A screen by its intent action (Android's Bluetooth or sound settings), inside the window
    public static void openAction(Context ctx, String action, int left, int top, int width, int height) {
        openTarget(ctx, "action:" + action, left, top, width, height);
    }

    private static void openTarget(Context ctx, String target, int left, int top, int width, int height) {
        appCtx = ctx.getApplicationContext();
        pending = target;
        ++asks; tasks = -1; topPkg = "";
        lastError = "";
        ui.post(() -> {
            place(ctx, left, top, width, height);
            if (service == null) { lastError = "the helper is not running"; return; }
            if (displayId >= 0) launchPending(); else createDisplay();
        });
    }

    // S3k: the theme's Full screen button: the app in the window opens on the whole screen ("" = asked to)
    // The screen stays landscape while the app is on the whole screen: the helper locks it to FDC2's own turn
    // until FDC2 comes back (restoreRotation)
    public static String fullScreen(Context ctx, String pkg, String cls) {
        final IBinder s = service;
        if (s == null || !s.isBinderAlive()) return "the helper is not running";
        onPurpose();
        final String comp = pkg + "/" + cls;
        int rot = 1;
        try {
            Activity a = activity(ctx);
            if (a != null) rot = a.getWindowManager().getDefaultDisplay().getRotation();
        } catch (Throwable ignored) {}
        final int lockTo = rot;
        work().post(() -> {
            Parcel data = Parcel.obtain(), reply = Parcel.obtain();
            try {
                data.writeString(comp);
                data.writeInt(lockTo);
                s.transact(VirtualDisplayService.TX_LAUNCH_MAIN, data, reply, 0);
                String err = reply.readString();
                if (err != null && !err.isEmpty()) lastError = err;
            } catch (Throwable e) {
                lastError = e.toString();
            } finally {
                data.recycle(); reply.recycle();
            }
        });
        return "";
    }

    // FDC2 is back: the screen's turning goes back to how it was before Full screen
    public static void restoreRotation() {
        final IBinder s = service;
        if (s == null || !s.isBinderAlive()) return;
        work().post(() -> transactOneWay(s, VirtualDisplayService.TX_ROTATION_RESTORE, null));
    }

    // The app window moved or changed size (screen shape, theme)
    public static void move(Context ctx, int left, int top, int width, int height) {
        ui.post(() -> {
            // told again every second or so: only when it is not there already
            if (view == null || left == x && top == y && width == w && height == h && lean != null && Math.abs(lean.getX() - (x + offX)) < 1) return;
            place(ctx, left, top, width, height);
        });
    }

    // The item is turned, tilted or laid onto four corners: where the window's corners are ("" = it stands straight). Said before
    // open() and move(), whose left and top are then those of the box round the corners, and width and height the window's own size.
    public static void setLean(String corners) {
        float[] q = null;
        try {
            String[] s = corners == null || corners.isEmpty() ? new String[0] : corners.split(",");
            if (s.length == 8) { q = new float[8]; for (int i = 0; i < 8; ++i) q[i] = Float.parseFloat(s[i]); }
        } catch (Throwable e) { q = null; }
        final float[] nq = q;
        ui.post(() -> {
            if (java.util.Arrays.equals(nq, quad)) return;
            quad = nq;
            if (lean != null && appCtx != null && w > 0) place(appCtx, x, y, w, h);
        });
    }

    // Holds the window's frame. Straight, it is only its place on the screen. Leaned, it is the box round the four corners, the frame (drawn
    // off screen first, so already cut to its shape) is drawn onto them in perspective, and every touch is taken back to where it is in the flat app.
    static class Lean extends FrameLayout {
        private android.graphics.Matrix to, from;
        Lean(Context c) { super(c); setWillNotDraw(false); setClipChildren(false); setClipToPadding(false); }
        void corners(float[] q, int left, int top, int fw, int fh) {
            android.graphics.Matrix m = null, b = null;
            if (q != null) {
                float[] d = new float[8];
                for (int i = 0; i < 8; ++i) d[i] = q[i] - (i % 2 == 0 ? left : top);
                m = new android.graphics.Matrix(); b = new android.graphics.Matrix();
                if (!m.setPolyToPoly(new float[] { 0, 0, fw, 0, fw, fh, 0, fh }, 0, d, 0, 4) || !m.invert(b)) m = b = null;
            }
            to = m; from = b;
            invalidate();
        }
        boolean leaned() { return to != null; }
        @Override protected void dispatchDraw(Canvas c) {
            if (to == null || frame == null) { super.dispatchDraw(c); return; }
            boolean cut = frame.cuts(getWidth(), getHeight());
            int all = cut ? c.saveLayer(0, 0, getWidth(), getHeight(), null) : c.save();
            c.save();
            c.concat(to);
            super.dispatchDraw(c);
            c.restore();
            if (cut) frame.cutTab(c, getWidth(), getHeight());                       // the menu button stands straight
            c.restoreToCount(all);
        }
        private boolean mine;
        @Override public boolean dispatchTouchEvent(MotionEvent ev) {
            if (to == null || frame == null) return super.dispatchTouchEvent(ev);
            int n = ev.getPointerCount(), act = ev.getActionMasked();
            float[] p = new float[] { ev.getX(), ev.getY() };
            if (act == MotionEvent.ACTION_DOWN) {
                boolean tab = frame.onTab(p[0], p[1]);
                from.mapPoints(p);
                mine = !tab && frame.getVisibility() == View.VISIBLE && p[0] >= 0 && p[1] >= 0 && p[0] < w && p[1] < h;
            }
            if (!mine) return false;
            MotionEvent.PointerProperties[] pp = new MotionEvent.PointerProperties[n];
            MotionEvent.PointerCoords[] pc = new MotionEvent.PointerCoords[n];
            for (int i = 0; i < n; ++i) {
                ev.getPointerProperties(i, pp[i] = new MotionEvent.PointerProperties());
                ev.getPointerCoords(i, pc[i] = new MotionEvent.PointerCoords());
                float[] q = new float[] { pc[i].x, pc[i].y };
                from.mapPoints(q);
                pc[i].x = q[0]; pc[i].y = q[1];
            }
            MotionEvent flat = MotionEvent.obtain(ev.getDownTime(), ev.getEventTime(), ev.getAction(), n, pp, pc, ev.getMetaState(), ev.getButtonState(),
                                                  ev.getXPrecision(), ev.getYPrecision(), ev.getDeviceId(), ev.getEdgeFlags(), ev.getSource(), ev.getFlags());
            boolean used = frame.dispatchTouchEvent(flat);
            flat.recycle();
            return used;
        }
    }

    // Hidden while the side menu covers the window (the picture would sit on top of the menu)
    public static void setVisible(boolean on) {
        visible = on;
        ui.post(() -> {
            if (frame != null) frame.setVisibility(on ? View.VISIBLE : View.INVISIBLE);
            // tells FDC2 once the screen has been drawn without it (SideMenu.qml waits for that, or it would slide in underneath)
            if (!on) android.view.Choreographer.getInstance().postFrameCallback(t -> android.view.Choreographer.getInstance().postFrameCallback(t2 -> pressed("hidden")));
        });
    }

    // The card's shape with its soft edge, as a picture file (white where the app shows, see-through where it does
    // not). "" = no cut: the whole rectangle shows.
    public static void setMask(String path) {
        Bitmap b = null;
        if (path != null && !path.isEmpty()) {
            try {
                BitmapFactory.Options o = new BitmapFactory.Options();
                o.inPreferredConfig = Bitmap.Config.ARGB_8888;
                b = BitmapFactory.decodeFile(path, o);
            } catch (Throwable e) {
                Log.w(TAG, "mask: " + e);
            }
        }
        final Bitmap nb = b;
        ui.post(() -> { maskBmp = nb; if (frame != null) frame.setMask(nb); });
    }

    // FDC2's menu button, in FDC2's own screen pixels (w 0 = no button there): the app's picture leaves its place free
    private static Bitmap cutBmp;                       // a menu button of the theme's own: its shape, as a picture
    public static void setCutPicture(String path) {
        Bitmap b = null;
        try { if (path != null && !path.isEmpty()) b = BitmapFactory.decodeFile(path); } catch (Throwable e) { Log.w(TAG, "menu button: " + e); }
        final Bitmap nb = b;
        ui.post(() -> { cutBmp = nb; if (frame != null) frame.invalidate(); });
    }
    private static int cutX, cutY, cutW, cutH, cutK;
    public static void setCut(int left, int top, int width, int height, int corner) {
        ui.post(() -> {
            cutX = left; cutY = top; cutW = width; cutH = height; cutK = corner;
            if (frame != null) frame.invalidate();
        });
    }

    // ---- the device's own buttons (MainActivity.java) ----
    static native void nativePressed(String what);       // applauncher.cpp: "home", or "picked:<app>" from Recents
    static void pressed(String what) {
        try { nativePressed(what); } catch (Throwable e) { Log.w(TAG, "button " + what + ": " + e); }     // FDC2 is still starting
    }

    // Another screen covers FDC2. If that is Android's Recents, an app of the window picked there would open on the whole
    // screen: the helper puts it back in the window. Only where FDC2 is the home screen, as otherwise the app may have been
    // opened from another home screen, on purpose; and not after FDC2 itself opened something (onPurpose).
    private static volatile long purposeAt = -100000;
    // FDC2 itself is opening something on the whole screen: the helper leaves it there (it moves apps back that came up by themselves)
    static void wholeScreenIsFine() {
        IBinder s = service;
        if (s != null) transactOneWay(s, VirtualDisplayService.TX_WHOLE, null);
    }
    static void onPurpose() { purposeAt = android.os.SystemClock.uptimeMillis(); }
    static void away(Context ctx) {
        final IBinder s = service;
        if (s == null || displayId < 0 || android.os.SystemClock.uptimeMillis() - purposeAt < 4000 || !HelperStarter.isHome(ctx)) return;
        Parcel data = Parcel.obtain();
        data.writeString(ctx.getPackageName() + "/" + MainActivity.class.getName());
        transactOneWay(s, VirtualDisplayService.TX_WATCH, data);
    }
    static void cameBack() {
        final IBinder s = service;
        if (s == null || !s.isBinderAlive()) return;
        work().post(() -> {
            Parcel data = Parcel.obtain(), reply = Parcel.obtain();
            try {
                s.transact(VirtualDisplayService.TX_WATCH_END, data, reply, 0);
                String p = reply.readString();
                if (p != null && !p.isEmpty()) pressed("picked:" + p);
            } catch (Throwable e) {
                Log.w(TAG, "came back: " + e);
            } finally {
                data.recycle(); reply.recycle();
            }
        });
    }

    // How many apps are on the window's screen (-1 = not known). Gives the last answer and asks again in the background
    private static volatile int tasks = -1;
    private static volatile String topPkg = "", notes = "";
    public static String boxTop() { return topPkg; }                // the app that shows in the window ("" = not known)
    private static volatile int lastTook = 0;                       // how many apps the helper has put in the window by itself
    // Menu > Settings > Save a report: the file's path, or why not
    public static String report(String own) {
        IBinder s = service;
        if (s == null) return "the app window's helper is not running";
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        try {
            data.writeString(own);
            s.transact(VirtualDisplayService.TX_REPORT, data, reply, 0);
            String r = reply.readString();
            return r == null || r.isEmpty() ? "no answer" : r;
        } catch (Throwable e) {
            return e.toString();
        } finally {
            data.recycle(); reply.recycle();
        }
    }
    // The songs Android knows of, playing or not: "app\tplaying (1/0)\tplace (ms)\ttitle, artist, album" per line (MediaTap.java)
    static String songs() {
        IBinder s = service;
        if (s == null || !s.isBinderAlive()) return "";
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        try { String r = s.transact(VirtualDisplayService.TX_SONGS, data, reply, 0) ? reply.readString() : ""; return r == null ? "" : r; }
        catch (Throwable e) { return ""; }
        finally { data.recycle(); reply.recycle(); }
    }
    // A media key as if pressed in that app's own screen, wherever it shows. CarPlay apps listen for the steering wheel's keys there
    static boolean mediaKey(String app, int key) {
        IBinder s = service;
        if (s == null || !s.isBinderAlive()) return false;
        Parcel data = Parcel.obtain();
        data.writeString(app); data.writeInt(key);
        transactOneWay(s, VirtualDisplayService.TX_MEDIA_KEY, data);
        return true;
    }
    public static String notes() { return notes; }                  // apps that left the window by themselves, and what was done
    private static volatile int asks = 0;               // counted up when an app is opened: an answer from before it is dropped
    public static int boxTasks() {
        final IBinder s = service;
        if (s == null || displayId < 0) return -1;
        final int mine = asks;
        work().post(() -> {
            Parcel data = Parcel.obtain(), reply = Parcel.obtain();
            try {
                s.transact(VirtualDisplayService.TX_COUNT, data, reply, 0);
                int n = reply.readInt();
                String top = reply.readString();
                if (mine == asks) { tasks = n; topPkg = top == null ? "" : top; }
                int took = reply.readInt();
                if (took != lastTook) { boolean more = took > lastTook; lastTook = took; if (more) pressed("took"); }
                Parcel d2 = Parcel.obtain(), r2 = Parcel.obtain();
                try { if (s.transact(VirtualDisplayService.TX_NOTES, d2, r2, 0)) { String t = r2.readString(); notes = t == null ? "" : t; } }
                finally { d2.recycle(); r2.recycle(); }
            } catch (Throwable e) {
                tasks = -1;
            } finally {
                data.recycle(); reply.recycle();
            }
        });
        return tasks;
    }

    // Cuts what it holds to the mask (DST_IN keeps only what lies under the mask's white), and lets touches on the
    // cut-away parts through to FDC2's screen underneath (the gauges beside the window).
    static class MaskFrame extends FrameLayout {
        private Bitmap mask;
        private final Paint paint = new Paint(Paint.FILTER_BITMAP_FLAG | Paint.ANTI_ALIAS_FLAG);
        private final Rect src = new Rect();
        private final RectF dst = new RectF();
        private boolean passing;
        MaskFrame(Context c) {
            super(c);
            setWillNotDraw(false);
            setLayerType(View.LAYER_TYPE_HARDWARE, null);
            paint.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.DST_IN));
        }
        // The menu button's place (setCut): nothing of the app is drawn there, so FDC2's button shows
        private final Path tab = new Path();
        private final Paint clear = new Paint(Paint.ANTI_ALIAS_FLAG), out = new Paint(Paint.FILTER_BITMAP_FLAG);
        boolean cuts(int bw, int bh) { return cutW > 0 && cutX - x + cutW > 0 && cutY - y + cutH > 0 && cutX - x < bw && cutY - y < bh; }
        void cutTab(Canvas c, int bw, int bh) {
            if (!cuts(bw, bh)) return;
            float l = cutX - x, t = cutY - y, r = l + cutW, b = t + cutH, k = cutK;
            if (cutBmp != null) {               // three times over, so that a button that is a little see-through is still seen clearly
                out.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.DST_OUT));
                dst.set(l, t, r, b);
                for (int i = 0; i < 3; ++i) c.drawBitmap(cutBmp, null, dst, out);
                return;
            }
            clear.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.CLEAR));
            tab.reset();
            tab.moveTo(l + k, t); tab.lineTo(r, t); tab.lineTo(r, b - k); tab.lineTo(r - k, b); tab.lineTo(l, b); tab.lineTo(l, t + k);
            tab.close();
            c.drawPath(tab, clear);
        }
        boolean onTab(float px, float py) {
            return cutW > 0 && px >= cutX - x && px < cutX - x + cutW && py >= cutY - y && py < cutY - y + cutH;
        }
        boolean drawn;                                  // the app has drawn into the picture since it was made
        void setMask(Bitmap b) { mask = b; invalidate(); }
        @Override protected void dispatchDraw(Canvas c) {
            boolean straight = lean == null || !lean.leaned();
            if (mask == null) { super.dispatchDraw(c); if (straight) cutTab(c, getWidth(), getHeight()); return; }
            // this frame is already drawn off screen (its hardware layer), so the cut is made straight on it
            super.dispatchDraw(c);
            src.set(0, 0, mask.getWidth(), mask.getHeight());
            dst.set(0, 0, getWidth(), getHeight());
            c.drawBitmap(mask, src, dst, paint);
            if (straight) cutTab(c, getWidth(), getHeight());
        }
        private int alphaAt(float px, float py) {
            if (mask == null || getWidth() <= 0 || getHeight() <= 0) return 255;
            int mx = Math.max(0, Math.min(mask.getWidth() - 1, (int) (px * mask.getWidth() / getWidth())));
            int my = Math.max(0, Math.min(mask.getHeight() - 1, (int) (py * mask.getHeight() / getHeight())));
            return Color.alpha(mask.getPixel(mx, my));
        }
        @Override public boolean dispatchTouchEvent(MotionEvent ev) {
            // with no picture yet there is nothing here to touch: it goes to what FDC2 shows in this place
            if (ev.getActionMasked() == MotionEvent.ACTION_DOWN) passing = !drawn || (lean == null || !lean.leaned()) && onTab(ev.getX(), ev.getY()) || alphaAt(ev.getX(), ev.getY()) < 110;
            if (passing) return false;
            return super.dispatchTouchEvent(ev);
        }
    }

    // Take the picture away; the app keeps running on its display until FDC2 closes
    public static void close() {
        ui.post(() -> {
            dropPicture();
        });
    }

    // ---- inside ----
    static Activity activity(Context ctx) {
        if (ctx instanceof Activity) return (Activity) ctx;
        try {
            return (Activity) Class.forName("org.qtproject.qt.android.QtNative").getMethod("activity").invoke(null);
        } catch (Throwable e) {
            return null;
        }
    }

    // The app window's density: FDC2's own, times the "App size" setting (Menu > App window). Smaller = the app draws
    // everything smaller and fits more in the window.
    private static volatile int scale = 70;
    private static int dpi(Context ctx) {
        return Math.max(72, ctx.getResources().getDisplayMetrics().densityDpi * scale / 100);
    }

    public static void setScale(int percent) {
        int p = Math.max(40, Math.min(150, percent));
        if (p == scale) return;
        scale = p;
        ui.post(AppWindow::resizeDisplay);          // the app redraws at the new size
    }

    private static void dropPicture() {
        if (lean != null && lean.getParent() instanceof ViewGroup) ((ViewGroup) lean.getParent()).removeView(lean);
        lean = null;
        frame = null;
        view = null;
    }

    private static void place(Context ctx, int left, int top, int width, int height) {
        if (width < 10 || height < 10) return;
        x = left; y = top; w = width; h = height;
        final int[] d = appSize(w, h);
        boolean resized = d[0] != dw || d[1] != dh;
        dw = d[0]; dh = d[1];
        Activity a = activity(ctx);
        // FDC2's screen was rebuilt (Android recreated it, after Back or Home): the old picture belongs to the old
        // screen, so start a new one there (the app keeps running on its display meanwhile)
        if (view != null && (view.getContext() != a || !view.isAttachedToWindow())) {
            dropPicture();
        }
        if (view == null) {
            if (a == null) { lastError = "no screen to draw on"; return; }
            view = new TextureView(a);
            view.setSurfaceTextureListener(new TextureView.SurfaceTextureListener() {
                @Override public void onSurfaceTextureAvailable(SurfaceTexture st, int sw, int sh) {
                    if (frame != null) frame.drawn = false;
                    st.setDefaultBufferSize(dw, dh);
                    surface = new Surface(st);
                    createDisplay();
                }
                @Override public void onSurfaceTextureSizeChanged(SurfaceTexture st, int sw, int sh) {
                    st.setDefaultBufferSize(dw, dh);
                    resizeDisplay();
                }
                @Override public boolean onSurfaceTextureDestroyed(SurfaceTexture st) {
                    detachDisplay();                         // the app's screen stops drawing into this picture
                    if (surface != null) surface.release();
                    surface = null;
                    return true;
                }
                @Override public void onSurfaceTextureUpdated(SurfaceTexture st) { if (frame != null) frame.drawn = true; }
            });
            view.setOnTouchListener((v, ev) -> { sendTouch(ev); return true; });
            ViewGroup root = (ViewGroup) a.findViewById(android.R.id.content);
            frame = new MaskFrame(a);
            frame.addView(view, new FrameLayout.LayoutParams(dw, dh, android.view.Gravity.CENTER));
            frame.setMask(maskBmp);
            lean = new Lean(a);
            lean.addView(frame, new FrameLayout.LayoutParams(w, h));
            root.addView(lean, new FrameLayout.LayoutParams(w, h));
            frame.setVisibility(visible ? View.VISIBLE : View.INVISIBLE);
        }
        ViewGroup.LayoutParams lp = frame.getLayoutParams();
        lp.width = w; lp.height = h;
        frame.setLayoutParams(lp);
        int bw = w, bh = h;                        // the box round the four corners
        if (quad != null) {
            bw = (int) Math.ceil(Math.max(Math.max(quad[0], quad[2]), Math.max(quad[4], quad[6])) - x) + 1;
            bh = (int) Math.ceil(Math.max(Math.max(quad[1], quad[3]), Math.max(quad[5], quad[7])) - y) + 1;
        }
        ViewGroup.LayoutParams blp = lean.getLayoutParams();
        blp.width = Math.max(1, bw); blp.height = Math.max(1, bh);
        lean.setLayoutParams(blp);
        lean.corners(quad, x, y, w, h);
        FrameLayout.LayoutParams vlp = (FrameLayout.LayoutParams) view.getLayoutParams();     // the app's screen, in the middle
        if (vlp.width != dw || vlp.height != dh) {
            vlp.width = dw; vlp.height = dh; vlp.gravity = android.view.Gravity.CENTER;
            view.setLayoutParams(vlp);
        }
        view.setTranslationX(vx * w * 0.5f);       // Position: left/right and up/down, up to half the box each way
        view.setTranslationY(vy * h * 0.5f);
        // FDC2's own drawing may start inside the screen's edge (a phone's status bar or camera cutout): the box's
        // place is measured from there, so the picture is moved by the same amount
        int[] o = qtOffset((ViewGroup) lean.getParent());
        offX = o[0]; offY = o[1];
        lean.setX(x + offX);
        lean.setY(y + offY);
        if (resized && view.getSurfaceTexture() != null) {
            view.getSurfaceTexture().setDefaultBufferSize(dw, dh);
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

    private static void createDisplay() {
        final IBinder s = service;
        final Surface sf = surface;
        if (s == null || sf == null) return;
        final int cw = dw, ch = dh, cd = appCtx != null ? dpi(appCtx) : 160;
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

    private static void detachDisplay() {
        final IBinder s = service;
        if (s == null || displayId < 0) return;
        transactOneWay(s, VirtualDisplayService.TX_DETACH, null);
    }

    private static void resizeDisplay() {
        final IBinder s = service;
        if (s == null || displayId < 0) return;
        final int cw = dw, ch = dh, cd = appCtx != null ? dpi(appCtx) : 160;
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
