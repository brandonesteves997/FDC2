// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.IBinder;
import android.util.Log;

// S3r: keeps FDC2 running while another app is in front. Head units close apps in the background to save memory,
// so going back to FDC2 meant starting it again from nothing (a long wait). A small "FDC2 is running" notice
// marks FDC2 as in use, which Android and the head unit leave alone.
public class KeepAlive extends Service {
    private static final String CHANNEL = "fdc2_running";

    public static void start(Context ctx) {
        try {
            Intent i = new Intent(ctx, KeepAlive.class);
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i); else ctx.startService(i);
        } catch (Throwable e) {
            Log.w("FDC2-KA", "keep running: " + e);
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        try {
            Notification.Builder b;
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm.getNotificationChannel(CHANNEL) == null)
                    nm.createNotificationChannel(new NotificationChannel(CHANNEL, "FDC2 running", NotificationManager.IMPORTANCE_MIN));
                b = new Notification.Builder(this, CHANNEL);
            } else {
                b = new Notification.Builder(this);
            }
            Notification n = b.setContentTitle("FDC2 is running").setContentText("Ready to show again straight away")
                              .setSmallIcon(android.R.drawable.ic_menu_compass).setOngoing(true).build();
            if (Build.VERSION.SDK_INT >= 34) startForeground(4720, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
            else startForeground(4720, n);
        } catch (Throwable e) {
            Log.w("FDC2-KA", "foreground: " + e);
        }
        return START_STICKY;
    }

    @Override
    public IBinder onBind(Intent intent) { return null; }
}
