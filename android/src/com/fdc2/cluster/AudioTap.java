// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// S3v: the sound for the music visualiser widget, as a spectrum: how loud each slice of the sound is, from the deepest
// bass to the top. Three ways in:
//   "device"   whatever is playing on the head unit. First Android's Visualizer (reads the output mix; needs the
//              Microphone permission but works with most players). If that stays silent while music is playing, it
//              moves on to capturing the playback (Android 10+): Android asks once each time FDC2 starts, and some
//              apps don't allow their sound to be captured (AudioCaptureService).
//   "mic"      the microphone
// FDC2 (AudioSpectrum.cpp) reads spectrum() about 30 times a second while a visualiser is on the screen and calls
// stop() when none is, so nothing listens when nothing shows it.

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.Visualizer;
import android.os.Build;
import android.util.Log;

public class AudioTap {
    static final String TAG = "FDC2-AUDIO";
    static final int N = 1024;                          // FFT size: bins of rate / 1024 Hz (43 Hz at 44.1 kHz)
    private static final float[] mags = new float[N / 2];
    private static volatile int rate = 44100;
    private static volatile String status = "off";      // off, noaccess, visualiser, capture, asking, mic, nosound, failed
    private static volatile String want = "";           // "", "device" or "mic"
    private static volatile long lastSound;             // when something louder than silence last came in
    private static volatile long started;
    private static Visualizer vis;
    private static AudioRecord rec;
    private static Thread recThread;
    private static volatile boolean recRun;
    private static boolean askedCapture;                // the capture question is asked once a start
    private static Context appCtx;

    // ---- called by FDC2 ----
    public static synchronized void start(Context ctx, String source) {
        appCtx = ctx.getApplicationContext();
        if (source.equals(want) && !status.equals("off") && !status.equals("noaccess") && !status.equals("failed")) return;
        stopInner();
        want = source;
        started = System.currentTimeMillis();
        lastSound = 0;
        if (!micAllowed(ctx)) { status = "noaccess"; askMic(ctx); return; }
        if (source.equals("mic")) startMic();
        else if (!startVisualizer() && !startCapture(ctx)) status = "failed";
    }

    public static synchronized void stop() {
        want = "";
        stopInner();
        status = "off";
    }

    // the spectrum: N/2 values, value i is how loud the sound is around i * rate / N Hz (about 0 .. 1)
    public static float[] spectrum() {
        watch();
        synchronized (mags) { return mags.clone(); }
    }
    public static int rate() { return rate; }
    public static String status() { return status; }

    // the Microphone permission was answered: start again
    public static void retry(Context ctx) {
        String w = want;
        if (!w.isEmpty()) { status = "off"; start(ctx, w); }
    }

    // ---- inside ----
    private static void stopInner() {
        try { if (vis != null) { vis.setEnabled(false); vis.release(); } } catch (Throwable t) { Log.w(TAG, "visualizer stop: " + t); }
        vis = null;
        stopRecorder();
        if (appCtx != null) AudioCaptureService.stop(appCtx);
        synchronized (mags) { java.util.Arrays.fill(mags, 0f); }
    }

    private static void stopRecorder() {
        recRun = false;
        try { if (recThread != null) recThread.join(300); } catch (InterruptedException ignored) { }
        recThread = null;
        try { if (rec != null) { rec.stop(); rec.release(); } } catch (Throwable t) { Log.w(TAG, "recorder stop: " + t); }
        rec = null;
    }

    static boolean micAllowed(Context ctx) {
        return Build.VERSION.SDK_INT < 23 || ctx.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED;
    }
    private static void askMic(Context ctx) {
        try {
            Activity a = AppWindow.activity(ctx);
            if (a != null && Build.VERSION.SDK_INT >= 23) a.requestPermissions(new String[] { Manifest.permission.RECORD_AUDIO }, 7311);
        } catch (Throwable t) {
            Log.w(TAG, "permission: " + t);
        }
    }

    // Android's Visualizer on the output mix (session 0)
    private static boolean startVisualizer() {
        try {
            vis = new Visualizer(0);
            vis.setEnabled(false);
            int[] range = Visualizer.getCaptureSizeRange();
            vis.setCaptureSize(Math.max(range[0], Math.min(range[1], N)));
            vis.setScalingMode(Visualizer.SCALING_MODE_NORMALIZED);
            vis.setDataCaptureListener(new Visualizer.OnDataCaptureListener() {
                @Override public void onWaveFormDataCapture(Visualizer v, byte[] w, int r) { }
                @Override public void onFftDataCapture(Visualizer v, byte[] fft, int samplingRate) { fromVisualizer(fft, samplingRate); }
            }, Visualizer.getMaxCaptureRate(), false, true);
            vis.setEnabled(true);
            status = "visualiser";
            return true;
        } catch (Throwable t) {
            Log.w(TAG, "visualizer: " + t);
            try { if (vis != null) vis.release(); } catch (Throwable ignored) { }
            vis = null;
            return false;
        }
    }

    // fft: [0] the DC part, [1] the top (Nyquist), then real, imaginary pairs for bins 1 .. n/2-1 (bytes, -128 .. 127)
    private static void fromVisualizer(byte[] fft, int samplingRateMilliHz) {
        int n = fft.length;
        rate = samplingRateMilliHz / 1000;
        float loud = 0;
        synchronized (mags) {
            int bins = Math.min(mags.length, n / 2);
            float stretch = (float) mags.length / bins;     // a smaller capture fills the same Hz range
            for (int i = 0; i < mags.length; ++i) {
                int k = Math.min(bins - 1, (int) (i / stretch));
                float re = k == 0 ? fft[0] : fft[2 * k], im = k == 0 ? 0 : fft[2 * k + 1];
                float m = (float) Math.sqrt(re * re + im * im) / 128f;
                mags[i] = m;
                loud = Math.max(loud, m);
            }
        }
        if (loud > 0.004f) lastSound = System.currentTimeMillis();
    }

    // The Visualizer gives nothing on some head units (or for some players): after 3 s of silence while music plays,
    // capture the playback instead (asks once).
    private static void watch() {
        if (!"visualiser".equals(status) || !"device".equals(want)) return;
        long now = System.currentTimeMillis();
        if (now - started < 3000 || now - lastSound < 3000) return;
        boolean playing = false;
        try { playing = ((AudioManager) appCtx.getSystemService(Context.AUDIO_SERVICE)).isMusicActive(); } catch (Throwable ignored) { }
        if (!playing) return;
        synchronized (AudioTap.class) {
            if (!"visualiser".equals(status)) return;
            Log.i(TAG, "the Visualizer is silent while music plays: capturing the playback instead");
            try { vis.setEnabled(false); vis.release(); } catch (Throwable ignored) { }
            vis = null;
            if (!startCapture(appCtx)) status = "nosound";
        }
    }

    private static boolean startCapture(Context ctx) {
        if (Build.VERSION.SDK_INT < 29 || askedCapture) return false;
        askedCapture = true;
        status = "asking";
        try {
            Intent i = new Intent(ctx, CaptureAsk.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            ctx.startActivity(i);
            return true;
        } catch (Throwable t) {
            Log.w(TAG, "capture: " + t);
            return false;
        }
    }

    // AudioCaptureService has its playback recorder ready
    static synchronized void captureReady(AudioRecord r) {
        if (!"device".equals(want)) { try { r.release(); } catch (Throwable ignored) { } return; }
        stopRecorder();
        rec = r;
        status = "capture";
        runRecorder();
    }
    static void captureFailed(String why) {
        Log.w(TAG, "capture failed: " + why);
        if ("asking".equals(status)) status = "nosound";
    }

    private static void startMic() {
        try {
            int sr = 44100;
            int min = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            rec = new AudioRecord(MediaRecorder.AudioSource.MIC, sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, N * 4));
            if (rec.getState() != AudioRecord.STATE_INITIALIZED) throw new IllegalStateException("not ready");
            status = "mic";
            runRecorder();
        } catch (Throwable t) {
            Log.w(TAG, "mic: " + t);
            status = "failed";
        }
    }

    // reads the recorder, N samples at a time with half overlap, into the spectrum
    private static void runRecorder() {
        final AudioRecord r = rec;
        rate = r.getSampleRate();
        recRun = true;
        r.startRecording();
        recThread = new Thread(() -> {
            short[] buf = new short[N / 2];
            float[] frame = new float[N], re = new float[N], im = new float[N], win = new float[N];
            for (int i = 0; i < N; ++i) win[i] = 0.5f - 0.5f * (float) Math.cos(2 * Math.PI * i / (N - 1));
            while (recRun) {
                int got = r.read(buf, 0, buf.length);
                if (got <= 0) { if (got < 0) break; continue; }
                System.arraycopy(frame, got, frame, 0, N - got);
                for (int i = 0; i < got; ++i) frame[N - got + i] = buf[i] / 32768f;
                for (int i = 0; i < N; ++i) { re[i] = frame[i] * win[i]; im[i] = 0; }
                fft(re, im);
                float loud = 0;
                synchronized (mags) {
                    for (int i = 0; i < N / 2; ++i) {
                        float m = (float) Math.sqrt(re[i] * re[i] + im[i] * im[i]) / (N / 4f);   // a full-scale sine is 1
                        mags[i] = m;
                        loud = Math.max(loud, m);
                    }
                }
                if (loud > 0.004f) lastSound = System.currentTimeMillis();
            }
        }, "fdc2-audio");
        recThread.start();
    }

    // in-place radix-2 FFT (n a power of two)
    static void fft(float[] re, float[] im) {
        int n = re.length;
        for (int i = 1, j = 0; i < n; ++i) {
            int bit = n >> 1;
            for (; (j & bit) != 0; bit >>= 1) j ^= bit;
            j ^= bit;
            if (i < j) { float t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
        }
        for (int len = 2; len <= n; len <<= 1) {
            double ang = -2 * Math.PI / len;
            float wr = (float) Math.cos(ang), wi = (float) Math.sin(ang);
            for (int i = 0; i < n; i += len) {
                float cr = 1, ci = 0;
                for (int k = 0; k < len / 2; ++k) {
                    int a = i + k, b = a + len / 2;
                    float xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
                    re[b] = re[a] - xr; im[b] = im[a] - xi;
                    re[a] += xr; im[a] += xi;
                    float nr = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = nr;
                }
            }
        }
    }

    // ---- Android's "share the audio" question needs an activity's result: this see-through one asks and closes ----
    public static class CaptureAsk extends Activity {
        @Override protected void onCreate(android.os.Bundle b) {
            super.onCreate(b);
            try {
                android.media.projection.MediaProjectionManager pm =
                    (android.media.projection.MediaProjectionManager) getSystemService(Context.MEDIA_PROJECTION_SERVICE);
                startActivityForResult(pm.createScreenCaptureIntent(), 7312);
            } catch (Throwable t) {
                captureFailed(String.valueOf(t));
                finish();
            }
        }
        @Override protected void onActivityResult(int req, int result, Intent data) {
            super.onActivityResult(req, result, data);
            if (req == 7312 && result == RESULT_OK && data != null) AudioCaptureService.start(this, result, data);
            else captureFailed("not allowed");
            finish();
        }
    }
}
