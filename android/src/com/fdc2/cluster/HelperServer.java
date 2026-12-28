// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// FDC2's own helper process (replaces Shizuku). It runs as Android's "shell" user, the same rights adb has (no root),
// started with:  CLASSPATH=<FDC2's apk> app_process /system/bin --nice-name=fdc2_helper com.fdc2.cluster.HelperServer <package>
// Who runs that line: FDC2 itself over Wireless debugging (HelperStarter.java), or a computer with adb.
//
// The helper hands its Binder (VirtualDisplayService: the app window's screen, touches, keys) to FDC2 through
// FDC2's HelperProvider. FDC2 answers with a token; when FDC2's process ends the token dies, and the helper hands
// its Binder over again (that also starts FDC2's process if Android stopped it). It stops when FDC2 is uninstalled,
// when FDC2 tells it to (a newer helper took over), or when the device restarts.

import android.content.Context;
import android.os.Binder;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.Process;
import android.util.Log;

import java.lang.reflect.Method;

public class HelperServer {
    static final String TAG = "FDC2-HS";
    // Bumped when the helper's transactions change; FDC2 stops a helper with another version
    public static final int VERSION = 14;     // 14: CarPlay on the whole screen stays there, songs and media keys. 13: CarPlay shows its whole picture, a quicker report. 12: apps that open another app (CarPlay), the report. 11: theme files, apps kept in the box for as long as they are open. 10: the device's buttons go to FDC2 again after a touch in the box
    // (9: apps picked in Recents go back into the box, how many apps the box holds)
    // (8: apps that jump to the main screen are moved back into the box)
    // (7: Close all, stopping apps)
    // (6: the screen's turn locked and restored for Full screen)      // 5: Full screen, keyboard on the main screen

    private static String pkg;
    private static Handler handler;
    private static VirtualDisplayService service;
    private static Context sys;
    private static int fails;

    public static void main(String[] args) {
        if (args.length < 1) { System.err.println("usage: HelperServer <package>"); System.exit(2); }
        pkg = args[0];
        Looper.prepareMainLooper();
        handler = new Handler(Looper.myLooper());
        service = new VirtualDisplayService();
        sys = VirtualDisplayService.systemContext();
        Log.i(TAG, "FDC2 helper " + VERSION + " for " + pkg + ", uid " + Process.myUid());
        System.out.println("FDC2 helper started (uid " + Process.myUid() + ")");
        handler.post(HelperServer::send);
        Looper.loop();
    }

    private static void send() {
        try {
            IBinder token = sendBinder();
            if (token != null && token.isBinderAlive()) {
                fails = 0;
                Log.i(TAG, "FDC2 has the helper");
                token.linkToDeath(() -> handler.postDelayed(HelperServer::send, 1500), 0);
                return;
            }
        } catch (Throwable e) {
            Log.w(TAG, "could not reach FDC2: " + e);
        }
        if (!installed()) {
            Log.i(TAG, pkg + " is not installed any more, stopping");
            System.exit(0);
        }
        fails++;
        handler.postDelayed(HelperServer::send, Math.min(30000, 1000L * fails));
    }

    private static boolean installed() {
        try {
            if (sys != null) sys.getPackageManager().getApplicationInfo(pkg, 0);
            return true;
        } catch (Throwable e) {
            return !(e instanceof android.content.pm.PackageManager.NameNotFoundException);
        }
    }

    // ---- hand the Binder to FDC2's HelperProvider (the way Shizuku's server does it) ----
    private static IBinder sendBinder() throws Exception {
        final String auth = pkg + ".helper";
        Object am = Class.forName("android.app.ActivityManager").getMethod("getService").invoke(null);
        int user = currentUser();
        IBinder token = new Binder();
        Object holder = null;
        for (Method m : am.getClass().getMethods()) {
            if (!m.getName().equals("getContentProviderExternal")) continue;
            int n = m.getParameterTypes().length;
            if (n == 4) holder = m.invoke(am, auth, user, token, auth);           // Android 10+: name, user, token, tag
            else if (n == 3) holder = m.invoke(am, auth, user, token);            // older
            else continue;
            break;
        }
        if (holder == null) return null;
        Object provider = holder.getClass().getField("provider").get(holder);
        if (provider == null) return null;
        Bundle extras = new Bundle();
        extras.putBinder("binder", service);
        extras.putInt("v", VERSION);
        Bundle reply;
        try {
            reply = call(provider, auth, "sendBinder", extras);
        } finally {
            removeProvider(am, auth, token, user);
        }
        return reply != null ? reply.getBinder("token") : null;
    }

    // IContentProvider.call has a different list of arguments in each Android version
    private static Bundle call(Object provider, String auth, String method, Bundle extras) throws Exception {
        for (Method m : provider.getClass().getMethods()) {
            if (!m.getName().equals("call")) continue;
            Class<?>[] p = m.getParameterTypes();
            if (p.length == 5 && p[0].getName().equals("android.content.AttributionSource"))       // Android 12+
                return (Bundle) m.invoke(provider, shellAttribution(), auth, method, null, extras);
            if (p.length == 6 && p[0] == String.class)                                             // Android 11
                return (Bundle) m.invoke(provider, "com.android.shell", null, auth, method, null, extras);
            if (p.length == 5 && p[0] == String.class && p[4] == Bundle.class)                     // Android 10
                return (Bundle) m.invoke(provider, "com.android.shell", auth, method, null, extras);
        }
        throw new NoSuchMethodException("IContentProvider.call");
    }

    private static Object shellAttribution() throws Exception {
        Class<?> b = Class.forName("android.content.AttributionSource$Builder");
        Object builder = b.getConstructor(int.class).newInstance(Process.myUid());
        b.getMethod("setPackageName", String.class).invoke(builder, "com.android.shell");
        return b.getMethod("build").invoke(builder);
    }

    private static void removeProvider(Object am, String auth, IBinder token, int user) {
        try {
            for (Method m : am.getClass().getMethods()) {
                if (m.getName().equals("removeContentProviderExternalAsUser") && m.getParameterTypes().length == 3) {
                    m.invoke(am, auth, token, user);
                    return;
                }
            }
            for (Method m : am.getClass().getMethods()) {
                if (m.getName().equals("removeContentProviderExternal") && m.getParameterTypes().length == 2) {
                    m.invoke(am, auth, token);
                    return;
                }
            }
        } catch (Throwable e) {
            Log.w(TAG, "remove provider: " + e);
        }
    }

    private static int currentUser() {
        try {
            return (Integer) Class.forName("android.app.ActivityManager").getMethod("getCurrentUser").invoke(null);
        } catch (Throwable e) {
            return 0;
        }
    }
}
