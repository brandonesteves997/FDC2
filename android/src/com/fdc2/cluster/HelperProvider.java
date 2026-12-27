// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// FDC2's helper (HelperServer, running as the shell user) hands FDC2 its Binder through this. Only the shell user
// (adb) or root may: anything else gets nothing. Declared in AndroidManifest.xml as <package>.helper.

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;
import android.os.Binder;
import android.os.Bundle;
import android.os.IBinder;

public class HelperProvider extends ContentProvider {
    @Override public boolean onCreate() { return true; }

    @Override
    public Bundle call(String method, String arg, Bundle extras) {
        int uid = Binder.getCallingUid();
        if (uid != 2000 && uid != 0) return null;              // 2000: shell, 0: root
        if (!"sendBinder".equals(method) || extras == null) return null;
        IBinder b = extras.getBinder("binder");
        if (b == null) return null;
        AppWindow.helperArrived(b, extras.getInt("v", 0));
        Bundle reply = new Bundle();
        reply.putBinder("token", AppWindow.TOKEN);
        return reply;
    }

    @Override public Cursor query(Uri u, String[] p, String s, String[] a, String o) { return null; }
    @Override public String getType(Uri u) { return null; }
    @Override public Uri insert(Uri u, ContentValues v) { return null; }
    @Override public int delete(Uri u, String s, String[] a) { return 0; }
    @Override public int update(Uri u, ContentValues v, String s, String[] a) { return 0; }
}
