// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// S3v: captures what the head unit is playing for the music visualiser (Android 10+), when Android's Visualizer
// gives nothing. Android only allows this from a foreground service of the "media projection" kind, after the
// user said yes to sharing (AudioTap.CaptureAsk). Only the sound is captured, never the screen, and it never leaves
// FDC2: it becomes the visualiser's spectrum and is thrown away. Apps that don't allow capture stay silent.

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioPlaybackCaptureConfiguration;
import android.media.AudioRecord;
import android.media.projection.MediaProjection;
import android.media.projection.MediaProjectionManager;
import android.os.Build;
import android.os.IBinder;
import android.util.Log;

public class AudioCaptureService extends Service {
    private static final String CHANNEL = "fdc2_audio";
    private MediaProjection projection;

    static void start(Context ctx, int result, Intent data) {
        try {
            Intent i = new Intent(ctx, AudioCaptureService.class).putExtra("result", result).putExtra("data", data);
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i); else ctx.startService(i);
        } catch (Throwable t) {
            AudioTap.captureFailed(String.valueOf(t));
        }
    }

    static void stop(Context ctx) {
        try { ctx.stopService(new Intent(ctx, AudioCaptureService.class)); } catch (Throwable ignored) { }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        try {
            Notification.Builder b;
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm.getNotificationChannel(CHANNEL) == null)
                    nm.createNotificationChannel(new NotificationChannel(CHANNEL, "Music visualiser", NotificationManager.IMPORTANCE_MIN));
                b = new Notification.Builder(this, CHANNEL);
            } else {
                b = new Notification.Builder(this);
            }
            Notification n = b.setContentTitle("FDC2 visualiser").setContentText("Listening to the music for the visualiser")
                              .setSmallIcon(android.R.drawable.ic_media_play).setOngoing(true).build();
            if (Build.VERSION.SDK_INT >= 29) startForeground(4730, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION);
            else startForeground(4730, n);

            if (Build.VERSION.SDK_INT < 29 || intent == null) throw new IllegalStateException("needs Android 10");
            Intent data = intent.getParcelableExtra("data");
            MediaProjectionManager pm = (MediaProjectionManager) getSystemService(Context.MEDIA_PROJECTION_SERVICE);
            projection = pm.getMediaProjection(intent.getIntExtra("result", 0), data);
            if (Build.VERSION.SDK_INT >= 34)            // Android 14: a projection must have a callback before use
                projection.registerCallback(new MediaProjection.Callback() {
                    @Override public void onStop() { AudioTap.captureFailed("sharing stopped"); }
                }, null);
            AudioPlaybackCaptureConfiguration cfg = new AudioPlaybackCaptureConfiguration.Builder(projection)
                .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                .addMatchingUsage(AudioAttributes.USAGE_GAME)
                .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                .build();
            AudioFormat fmt = new AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setSampleRate(44100).setChannelMask(AudioFormat.CHANNEL_IN_MONO).build();
            AudioRecord r = new AudioRecord.Builder().setAudioFormat(fmt).setBufferSizeInBytes(AudioTap.N * 8)
                .setAudioPlaybackCaptureConfig(cfg).build();
            if (r.getState() != AudioRecord.STATE_INITIALIZED) throw new IllegalStateException("recorder not ready");
            AudioTap.captureReady(r);
        } catch (Throwable t) {
            Log.w(AudioTap.TAG, "capture service: " + t);
            AudioTap.captureFailed(String.valueOf(t));
            stopSelf();
        }
        return START_NOT_STICKY;
    }

    @Override
    public void onDestroy() {
        try { if (projection != null) projection.stop(); } catch (Throwable ignored) { }
        projection = null;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) { return null; }
}
