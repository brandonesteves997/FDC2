// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

// FDC2's own number pad for the Wireless debugging pairing code. It floats over Android's Settings, on one side of
// the screen so the code stays visible, and stays until the code is in (or Cancel). No keyboard and no notification
// to chase: big keys, made for a touch screen in a car.
// It never takes the keyboard focus (FLAG_NOT_FOCUSABLE), so Settings' "Pair device with pairing code" box stays
// open underneath (it closes if Settings loses the screen). Needs "Display over other apps" (the setup wizard's
// number pad step); without it FDC2 uses its notification instead (HelperStarter.notice).
public class PairPad {
    private static final String TAG = "FDC2-PAD";
    private static final Handler main = new Handler(Looper.getMainLooper());
    private static View root;
    private static TextView digitsView, statusView;
    private static Button pairBtn;
    private static final StringBuilder digits = new StringBuilder();
    private static boolean onLeft = false;
    private static Context appCtx;

    public static boolean allowed(Context ctx) {
        return Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(ctx);
    }

    // opens Android's "Display over other apps" switch for FDC2
    public static void askAllowed(Context ctx) {
        try {
            Intent i = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + ctx.getPackageName()));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
        } catch (Throwable e) {
            try {
                Intent i = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(i);
            } catch (Throwable ignored) { }
        }
    }

    public static boolean showing() { return root != null; }

    public static void show(Context ctx) {
        appCtx = ctx.getApplicationContext();
        main.post(() -> {
            if (root != null || !allowed(appCtx)) return;
            try { build(); } catch (Throwable e) { Log.w(TAG, "number pad: " + e); root = null; }
        });
    }

    public static void hide() {
        main.post(() -> {
            if (root == null) return;
            try { ((WindowManager) appCtx.getSystemService(Context.WINDOW_SERVICE)).removeView(root); } catch (Throwable ignored) { }
            root = null;
            digits.setLength(0);
        });
    }

    // what is happening ("Pairing\u2026", "Refused: check the 6 digits"); ok = done, the pad closes by itself shortly
    public static void status(final String text, final boolean ok, final boolean clear) {
        main.post(() -> {
            if (root == null) return;
            if (clear) { digits.setLength(0); refresh(); }
            statusView.setText(text);
            statusView.setTextColor(ok ? Color.rgb(120, 220, 140) : (text.startsWith("Could") || text.contains("efused")
                                    || text.contains("not find") ? Color.rgb(255, 107, 107) : Color.rgb(170, 178, 190)));
            pairBtn.setEnabled(digits.length() == 6 && !HelperStarter.busy());
            if (ok) main.postDelayed(PairPad::hide, 2500);
        });
    }

    private static int dp(float v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, appCtx.getResources().getDisplayMetrics());
    }

    private static GradientDrawable box(int fill, int stroke, float radius) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(fill);
        g.setCornerRadius(dp(radius));
        if (stroke != 0) g.setStroke(dp(1.5f), stroke);
        return g;
    }

    private static final int ACCENT = Color.rgb(61, 139, 255);

    private static Button key(String label, int textSp, View.OnClickListener l) {
        Button b = new Button(appCtx);
        b.setText(label);
        b.setAllCaps(false);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, textSp);
        b.setTextColor(Color.WHITE);
        b.setTypeface(Typeface.DEFAULT_BOLD);
        b.setBackground(box(Color.rgb(34, 39, 48), 0, 10));
        b.setPadding(0, 0, 0, 0);
        b.setOnClickListener(l);
        return b;
    }

    private static void refresh() {
        StringBuilder s = new StringBuilder();
        for (int i = 0; i < 6; ++i) {
            if (i == 3) s.append("  ");
            s.append(i < digits.length() ? digits.charAt(i) : '_').append(i < 5 ? " " : "");
        }
        digitsView.setText(s.toString());
        pairBtn.setEnabled(digits.length() == 6 && !HelperStarter.busy());
        pairBtn.setAlpha(pairBtn.isEnabled() ? 1f : 0.4f);
    }

    private static void build() {
        WindowManager wm = (WindowManager) appCtx.getSystemService(Context.WINDOW_SERVICE);
        android.util.DisplayMetrics m = appCtx.getResources().getDisplayMetrics();
        int shortSide = Math.min(m.widthPixels, m.heightPixels);
        // upright phone: a low pad across the bottom (or top), so the code in the middle stays in view.
        // sideways: a tall pad down one side; on a low screen its keys go four across so it all fits
        boolean upright = m.heightPixels > m.widthPixels, low = !upright && m.heightPixels < dp(480);
        int cols = upright ? 6 : low ? 4 : 3;
        int w = upright ? Math.min((int) (m.widthPixels * 0.96f), dp(520))
                        : Math.max(dp(250), Math.min((int) (m.widthPixels * 0.34f), (int) (shortSide * 0.78f)));
        int keyH = upright || low ? dp(48) : Math.max(dp(48), Math.min(dp(64), (int) (m.heightPixels * 0.11f)));

        LinearLayout col = new LinearLayout(appCtx) {
            @Override protected void onConfigurationChanged(android.content.res.Configuration c) {      // turned: lay it out again
                main.post(() -> { if (root == this) rebuild(); });
            }
        };
        col.setOrientation(LinearLayout.VERTICAL);
        col.setPadding(dp(12), dp(10), dp(12), dp(12));
        col.setBackground(box(Color.argb(245, 14, 17, 22), ACCENT, 14));

        // title row: FDC2 PAIRING CODE  [move to the other side]
        LinearLayout top = new LinearLayout(appCtx);
        top.setGravity(Gravity.CENTER_VERTICAL);
        TextView title = new TextView(appCtx);
        title.setText("FDC2 pairing code");
        title.setTextColor(ACCENT);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
        top.addView(title, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        Button move = key(upright ? (onLeft ? "\u2193" : "\u2191") : (onLeft ? "\u2192" : "\u2190"), 18, v -> { onLeft = !onLeft; rebuild(); });
        move.setContentDescription("Move the number pad");
        top.addView(move, new LinearLayout.LayoutParams(dp(56), dp(48)));
        col.addView(top);

        TextView how = new TextView(appCtx);
        how.setText("Type the 6 digits shown in \"Pair with device\".");
        how.setTextColor(Color.rgb(200, 206, 214));
        how.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        how.setPadding(0, dp(4), 0, dp(6));
        if (!low) col.addView(how);

        digitsView = new TextView(appCtx);
        digitsView.setTextColor(Color.WHITE);
        digitsView.setTypeface(Typeface.MONOSPACE, Typeface.BOLD);
        digitsView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 28);
        digitsView.setGravity(Gravity.CENTER);
        digitsView.setBackground(box(Color.rgb(24, 28, 35), Color.rgb(60, 68, 80), 10));
        digitsView.setPadding(0, dp(6), 0, dp(6));
        col.addView(digitsView, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT));

        GridLayout grid = new GridLayout(appCtx);
        grid.setColumnCount(cols);
        grid.setPadding(0, dp(8), 0, dp(4));
        String[] keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "\u232B", "0", "C" };
        int gap = dp(5);
        int kw = (w - dp(24) - cols * gap) / cols;
        for (String k : keys) {
            Button b = key(k, 22, v -> press(k));
            if (k.equals("C")) b.setContentDescription("Clear");
            if (k.equals("\u232B")) b.setContentDescription("Delete one digit");
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = kw;
            lp.height = keyH;
            lp.setMargins(0, 0, gap, gap);
            grid.addView(b, lp);
        }
        col.addView(grid);

        pairBtn = key("Pair", 18, v -> {
            if (digits.length() == 6) {
                status("Pairing\u2026", false, false);
                HelperStarter.pairWithCode(appCtx, digits.toString());
            }
        });
        pairBtn.setBackground(box(ACCENT, 0, 10));
        Button cancel = key("Cancel", 15, v -> HelperStarter.cancelPairing(appCtx));
        cancel.setBackground(box(Color.TRANSPARENT, Color.rgb(90, 98, 110), 10));
        LinearLayout foot = new LinearLayout(appCtx);
        LinearLayout.LayoutParams one = new LinearLayout.LayoutParams(0, dp(48), 1f), two = new LinearLayout.LayoutParams(0, dp(48), 1.6f);
        two.setMarginStart(dp(8));
        foot.addView(cancel, one);
        foot.addView(pairBtn, two);
        col.addView(foot);

        statusView = new TextView(appCtx);
        statusView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        statusView.setTextColor(Color.rgb(170, 178, 190));
        statusView.setPadding(0, dp(6), 0, dp(6));
        statusView.setText("Keep the pairing code box open while you type.");
        col.addView(statusView);

        int type = Build.VERSION.SDK_INT >= 26 ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                                                 : WindowManager.LayoutParams.TYPE_PHONE;
        WindowManager.LayoutParams lp = new WindowManager.LayoutParams(w, WindowManager.LayoutParams.WRAP_CONTENT, type,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT);
        if (upright) { lp.gravity = (onLeft ? Gravity.TOP : Gravity.BOTTOM) | Gravity.CENTER_HORIZONTAL; lp.y = dp(32); }
        else { lp.gravity = (onLeft ? Gravity.START : Gravity.END) | Gravity.CENTER_VERTICAL; lp.x = dp(8); }
        wm.addView(col, lp);
        root = col;
        refresh();
    }

    private static void rebuild() {
        try { ((WindowManager) appCtx.getSystemService(Context.WINDOW_SERVICE)).removeView(root); } catch (Throwable ignored) { }
        root = null;
        try { build(); } catch (Throwable e) { Log.w(TAG, "number pad: " + e); }
    }

    private static void press(String k) {
        if (k.equals("C")) digits.setLength(0);
        else if (k.equals("\u232B")) { if (digits.length() > 0) digits.setLength(digits.length() - 1); }
        else if (digits.length() < 6) digits.append(k);
        refresh();
        if (digits.length() == 6 && !HelperStarter.busy()) {      // all 6 in: pair straight away
            status("Pairing\u2026", false, false);
            HelperStarter.pairWithCode(appCtx, digits.toString());
        }
    }
}
