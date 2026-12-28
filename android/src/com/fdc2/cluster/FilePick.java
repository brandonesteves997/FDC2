// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Import from storage: Android's own file screen. The person picks theme files there (Downloads, an SD card, a USB stick, a cloud
// drive) and Android hands FDC2 those files and nothing else, so FDC2 needs no permission to read the storage. Each one is copied
// into FDC2's own cache for ThemeImporter to read (fdc2ui/themeimporter.cpp), which asks take() what came of it.
//
// Many head units answer with a file app of their own, which closes without handing anything over. So:
//   - Android's own file screen (DocumentsUI) is asked for by name first, where the device has it
//   - with FDC2's helper running the menu lists the theme files itself and none of this is needed (fetch)
//   - a theme file opened in any file app can be opened with FDC2 (Take, below)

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
    private static boolean waiting = false;                    // something will come

    // Opens the file screen: "" or what went wrong
    public static synchronized String open(Context ctx) {
        try {
            result = ""; waiting = true;
            ctx.startActivity(new Intent(ctx, FilePick.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            return "";
        } catch (Throwable e) {
            Log.w(TAG, "pick: " + e);
            waiting = false;
            return "Can't open the file screen";
        }
    }

    // Once: "idle" = nothing was asked for, "" = not yet, "none" = closed without choosing, "error|<why>", else "ok" and one copied file per line
    public static synchronized String take() {
        String r = result;
        result = "";
        if (r.isEmpty()) return waiting ? "" : "idle";
        waiting = false;
        return r;
    }
    private static synchronized void done(String r) { result = r; waiting = true; }

    // A theme file the helper found, copied for ThemeImporter: its new path, or "error|<why>"
    public static String fetch(Context ctx, String path) {
        try (InputStream in = AppWindow.openTheme(path)) {
            if (in == null) return "error|The file can't be read. Is the USB stick still in?";
            File sub = new File(new File(ctx.getCacheDir(), "picked"), "h" + System.nanoTime());
            if (!sub.mkdirs()) return "error|No room on this device";
            File to = new File(sub, new File(path).getName());
            String e = write(in, to);
            return e.isEmpty() ? to.getAbsolutePath() : "error|" + e;
        } catch (Throwable e) {
            Log.w(TAG, "fetch: " + e);
            return "error|The file can't be read";
        }
    }
    private static String write(InputStream in, File to) throws Exception {
        long all = 0;
        try (OutputStream os = new FileOutputStream(to)) {
            byte[] b = new byte[65536];
            for (int k; (k = in.read(b)) > 0; ) {
                all += k;
                if (all > MOST) return to.getName() + " is too big";
                os.write(b, 0, k);
            }
        }
        return "";
    }

    // "Open with" or "Share" in any file app: the same as choosing the file here (the manifest names .fdc2theme files)
    public static class Take extends FilePick {
        @Override protected void begin() {
            Intent i = getIntent();
            List<Uri> files = new ArrayList<>();
            if (i != null && i.getData() != null) files.add(i.getData());
            else if (i != null) files.addAll(uris(i));
            synchronized (FilePick.class) { result = ""; waiting = true; }
            bring(files);
            startActivity(new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        }
    }

    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        if (saved != null) return;                             // made again behind the file screen: it is still open
        begin();
    }
    protected void begin() {
        // any kind of file: Android does not know what a .fdc2theme is, and would grey it out
        List<Intent> tries = new ArrayList<>();
        for (String own : new String[] { "com.google.android.documentsui", "com.android.documentsui" })
            tries.add(new Intent(Intent.ACTION_OPEN_DOCUMENT).setPackage(own));
        tries.add(new Intent(Intent.ACTION_OPEN_DOCUMENT));
        tries.add(new Intent(Intent.ACTION_GET_CONTENT));      // head units that only have another file app
        for (Intent i : tries) {
            try {
                startActivityForResult(i.addCategory(Intent.CATEGORY_OPENABLE).setType("*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true), CODE);
                return;
            } catch (Throwable e) {
                Log.w(TAG, "pick " + i + ": " + e);
            }
        }
        done("error|Install a file app first");
        finish();
    }

    // every file in an answer: several, one, or (some file apps) one among its extras, as an address or a plain path
    static List<Uri> uris(Intent data) {
        List<Uri> out = new ArrayList<>();
        ClipData many = data.getClipData();
        if (many != null) for (int i = 0; i < many.getItemCount(); ++i) if (many.getItemAt(i).getUri() != null) out.add(many.getItemAt(i).getUri());
        if (out.isEmpty() && data.getData() != null) out.add(data.getData());
        if (out.isEmpty() && data.getExtras() != null)
            for (String k : data.getExtras().keySet()) {
                Object v = data.getExtras().get(k);
                if (v instanceof Uri) out.add((Uri) v);
                else if (v instanceof String && ((String) v).startsWith("/")) out.add(Uri.fromFile(new File((String) v)));
                else if (v instanceof ArrayList) for (Object o : (ArrayList<?>) v) {
                    if (o instanceof Uri) out.add((Uri) o);
                    else if (o instanceof String && ((String) o).startsWith("/")) out.add(Uri.fromFile(new File((String) o)));
                }
            }
        return out;
    }

    @Override protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req != CODE) return;
        Log.i(TAG, "pick: answer " + res + " " + data);
        bring(data != null ? uris(data) : new ArrayList<Uri>());
    }
    protected void bring(final List<Uri> files) {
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
            try (InputStream in = open(u)) {
                if (in == null) return "error|The file can't be read";
                String e = write(in, to);
                if (!e.isEmpty()) return "error|" + e;
            }
            out.append('\n').append(to.getAbsolutePath());
        }
        return out.toString();
    }

    // a plain path is not FDC2's to read: the helper may, where it is running
    private InputStream open(Uri u) throws Exception {
        try {
            return getContentResolver().openInputStream(u);
        } catch (Exception e) {
            if (!"file".equals(u.getScheme()) || u.getPath() == null) throw e;
            return AppWindow.openTheme(u.getPath().replaceFirst("^/(sdcard|mnt/sdcard)/", "/storage/emulated/0/"));
        }
    }

    // the file's own name, safe to use as one here
    private String name(Uri u) {
        String n = null;
        try (Cursor c = getContentResolver().query(u, new String[] { OpenableColumns.DISPLAY_NAME }, null, null, null)) {
            if (c != null && c.moveToFirst()) n = c.getString(0);
        } catch (Throwable ignored) { }
        if (n == null) n = u.getLastPathSegment();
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
