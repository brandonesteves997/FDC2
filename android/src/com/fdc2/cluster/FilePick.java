// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Import from storage: Android's own file screen. The person picks theme files there (Downloads, an SD card, a USB stick, a cloud
// drive) and Android hands FDC2 those files and nothing else, so FDC2 needs no permission to read the storage. Each one is copied
// into FDC2's own cache for ThemeImporter to read (fdc2ui/themeimporter.cpp), which asks take() what came of it.

import android.app.Activity;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.util.Log;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.List;

public class FilePick extends Activity {
    private static final String TAG = "FDC2";
    private static final int CODE = 4720;
    private static final long MOST = 300L * 1024 * 1024;       // a theme with several 3D models is about 50 MB
    private static String result = "";                         // "" = still choosing or copying

    // Opens the file screen: "" or what went wrong
    public static synchronized String open(Context ctx) {
        try {
            result = "";
            ctx.startActivity(new Intent(ctx, FilePick.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            return "";
        } catch (Throwable e) {
            Log.w(TAG, "pick: " + e);
            return "Can't open the file screen";
        }
    }

    // Once: "" = not yet, "none" = closed without choosing, "error|<why>", else "ok" and one copied file per line
    public static synchronized String take() {
        String r = result;
        result = "";
        return r;
    }
    private static synchronized void done(String r) { result = r; }

    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        if (saved != null) return;                             // made again behind the file screen: it is still open
        // any kind of file: Android does not know what a .fdc2theme is, and would grey it out
        for (String action : new String[] { Intent.ACTION_OPEN_DOCUMENT, Intent.ACTION_GET_CONTENT }) {
            try {                                              // the second is for head units that only have another file app
                startActivityForResult(new Intent(action).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                                           .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true), CODE);
                return;
            } catch (Throwable e) {
                Log.w(TAG, "pick " + action + ": " + e);
            }
        }
        done("error|Install a file app first");
        finish();
    }

    @Override protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req != CODE) return;
        final List<Uri> files = new ArrayList<>();
        if (res == RESULT_OK && data != null) {
            ClipData many = data.getClipData();
            if (many != null) for (int i = 0; i < many.getItemCount(); ++i) { if (many.getItemAt(i).getUri() != null) files.add(many.getItemAt(i).getUri()); }
            else if (data.getData() != null) files.add(data.getData());
        }
        if (files.isEmpty()) { done("none"); finish(); return; }
        // copied on a thread of its own (a USB stick or a cloud drive can be slow). This screen is see-through; it stays until the
        // copying is done, because the right to read the files goes with it
        new Thread(new Runnable() { @Override public void run() {
            String r;
            try { r = copy(files); } catch (Throwable e) { Log.w(TAG, "pick copy: " + e); r = "error|The file can't be read"; }
            done(r);
            runOnUiThread(new Runnable() { @Override public void run() { finish(); } });
        } }, "fdc2-pick").start();
    }

    private String copy(List<Uri> files) throws Exception {
        File dir = new File(getCacheDir(), "picked");
        clear(dir);
        StringBuilder out = new StringBuilder("ok");
        int n = 0;
        for (Uri u : files) {
            File sub = new File(dir, String.valueOf(n++));     // two files can have the same name
            if (!sub.mkdirs() && !sub.isDirectory()) return "error|No room on this device";
            File to = new File(sub, name(u));
            long all = 0;
            try (InputStream in = getContentResolver().openInputStream(u); OutputStream os = new FileOutputStream(to)) {
                if (in == null) return "error|The file can't be read";
                byte[] b = new byte[65536];
                for (int k; (k = in.read(b)) > 0; ) {
                    all += k;
                    if (all > MOST) return "error|" + to.getName() + " is too big";
                    os.write(b, 0, k);
                }
            }
            out.append('\n').append(to.getAbsolutePath());
        }
        return out.toString();
    }

    // the file's own name, safe to use as one here
    private String name(Uri u) {
        String n = null;
        try (Cursor c = getContentResolver().query(u, new String[] { OpenableColumns.DISPLAY_NAME }, null, null, null)) {
            if (c != null && c.moveToFirst()) n = c.getString(0);
        } catch (Throwable ignored) { }
        n = n == null ? "" : n.replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", "_").trim();
        while (n.startsWith(".")) n = n.substring(1);
        if (n.length() > 80) n = n.substring(n.length() - 80);
        return n.isEmpty() ? "theme.fdc2theme" : n;
    }

    private static void clear(File f) {
        File[] in = f.listFiles();
        if (in != null) for (File x : in) clear(x);
        f.delete();
    }
}
