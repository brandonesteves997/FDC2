// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// The Music player widget: what is playing on the device, whichever app plays it (Spotify, YouTube Music, a phone over
// Bluetooth ...): title, artist, album, cover, where it is in the song; and play, pause, skip and scrub.
// It listens to Android's media sessions, which needs notification access (MediaListener.java): FDC2's helper allows it by
// itself, else it is a switch in Android's settings. FDC2 (mediastate.cpp) reads info() while a player is on the screen and
// calls stop() when none is, so nothing listens when nothing shows it.

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.media.AudioManager;
import android.media.MediaMetadata;
import android.media.session.MediaController;
import android.media.session.MediaSessionManager;
import android.media.session.PlaybackState;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.SystemClock;
import android.provider.Settings;
import android.util.Log;
import android.view.KeyEvent;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;

public class MediaTap {
    private static final String TAG = "FDC2-MUSIC";
    private static Handler handler;                              // everything below runs on this one thread
    private static Context app;
    private static volatile String status = "off";               // off, noaccess, none, on, failed
    private static MediaSessionManager sessions;
    private static final List<MediaController> all = new ArrayList<>();
    private static final List<MediaController.Callback> calls = new ArrayList<>();
    private static volatile MediaController now;
    private static volatile PlaybackState state;
    private static volatile String title = "", artist = "", album = "", label = "", pkg = "";
    private static volatile long length;
    private static volatile byte[] cover = new byte[0];
    private static volatile int stamp;                           // goes up with every new cover
    private static String coverOf = "";

    private static ComponentName listener(Context c) { return new ComponentName(c, MediaListener.class); }

    public static boolean allowed(Context ctx) {
        String s = Settings.Secure.getString(ctx.getContentResolver(), "enabled_notification_listeners");
        if (s == null) return false;
        for (String one : s.split(":")) {
            ComponentName c = ComponentName.unflattenFromString(one);
            if (c != null && c.equals(listener(ctx))) return true;
        }
        return false;
    }

    // Android's page with the switch: FDC2's own on Android 11 and up, the list before that. Some head units have neither.
    public static void askAllowed(Context ctx) {
        Intent[] ways = {
            new Intent("android.settings.NOTIFICATION_LISTENER_DETAIL_SETTINGS")
                .putExtra("android.provider.extra.NOTIFICATION_LISTENER_COMPONENT_NAME", listener(ctx).flattenToString()),
            new Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS"),
            new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.getPackageName())) };
        for (int i = Build.VERSION.SDK_INT >= 30 ? 0 : 1; i < ways.length; ++i) {
            try { ctx.startActivity(ways[i].addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return; }
            catch (Throwable e) { Log.w(TAG, "settings: " + e); }
        }
    }

    // ---- called by FDC2 ----
    public static synchronized void start(Context ctx) {
        app = ctx.getApplicationContext();
        if (!allowed(app)) { status = "noaccess"; return; }
        if (status.equals("on") || status.equals("none")) return;
        if (handler == null) {
            HandlerThread t = new HandlerThread("fdc2-music");
            t.start();
            handler = new Handler(t.getLooper());
        }
        status = "none";
        handler.post(new Runnable() { public void run() { listen(); } });
    }

    public static synchronized void stop() {
        status = "off";
        if (handler == null) return;
        handler.post(new Runnable() { public void run() {
            try { if (sessions != null) sessions.removeOnActiveSessionsChangedListener(changed); } catch (Throwable e) { Log.w(TAG, "stop: " + e); }
            drop(); now = null; state = null; sessions = null;
        } });
    }

    public static String status() { return status; }
    public static int stamp() { return stamp; }
    public static byte[] cover() { return cover; }

    // title, artist, album, app, pkg, playing, pos, len, seek (it can be scrubbed) as JSON
    public static String info() {
        JSONObject o = new JSONObject();
        try {
            PlaybackState s = state;
            boolean playing = s != null && (s.getState() == PlaybackState.STATE_PLAYING || s.getState() == PlaybackState.STATE_BUFFERING);
            long pos = s == null ? 0 : s.getPosition();
            if (s != null && s.getState() == PlaybackState.STATE_PLAYING && s.getLastPositionUpdateTime() > 0)
                pos += (long) ((SystemClock.elapsedRealtime() - s.getLastPositionUpdateTime()) * s.getPlaybackSpeed());
            o.put("title", title); o.put("artist", artist); o.put("album", album); o.put("app", label); o.put("pkg", pkg);
            o.put("playing", playing); o.put("len", Math.max(0, length)); o.put("pos", Math.max(0, length > 0 ? Math.min(pos, length) : pos));
            o.put("seek", length > 0 && s != null && (s.getActions() & PlaybackState.ACTION_SEEK_TO) != 0);
        } catch (Throwable e) { Log.w(TAG, "info: " + e); }
        return o.toString();
    }

    // Menu > Settings: every app Android knows music from, and what it says about it. Head units differ, CarPlay apps above all
    public static String seen() {
        StringBuilder b = new StringBuilder(notes);
        return b.length() == 0 ? (status.equals("noaccess") ? "FDC2 may not see what is playing yet" : "No app tells Android that it plays something") : b.toString();
    }
    private static volatile String notes = "";
    private static void look() {
        StringBuilder b = new StringBuilder();
        for (MediaController c : all) {
            MediaMetadata m = c.getMetadata();
            PlaybackState s = c.getPlaybackState();
            b.append(b.length() > 0 ? "\n" : "").append(c.getPackageName()).append(plays(c) ? ": playing, " : s == null ? ": says nothing, " : ": not playing, ")
             .append(named(c) ? "gives the song" : m == null ? "gives no song" : "gives a song without a name");
        }
        notes = b.toString();
    }

    // what: toggle, next, prev, seek (to ms)
    public static void control(Context ctx, String what, long ms) {
        try {
            MediaController c = now;
            if (c != null) {
                MediaController.TransportControls t = c.getTransportControls();
                PlaybackState s = state;
                if (what.equals("next")) t.skipToNext();
                else if (what.equals("prev")) t.skipToPrevious();
                else if (what.equals("seek")) t.seekTo(ms);
                else if (s != null && s.getState() == PlaybackState.STATE_PLAYING) t.pause();
                else t.play();
                return;
            }
            // nothing is open: the media key wakes the app that played last, where that app allows it
            int key = what.equals("next") ? KeyEvent.KEYCODE_MEDIA_NEXT : what.equals("prev") ? KeyEvent.KEYCODE_MEDIA_PREVIOUS
                    : what.equals("toggle") ? KeyEvent.KEYCODE_MEDIA_PLAY : 0;
            if (key == 0) return;
            AudioManager am = (AudioManager) ctx.getSystemService(Context.AUDIO_SERVICE);
            am.dispatchMediaKeyEvent(new KeyEvent(KeyEvent.ACTION_DOWN, key));
            am.dispatchMediaKeyEvent(new KeyEvent(KeyEvent.ACTION_UP, key));
        } catch (Throwable e) { Log.w(TAG, what + ": " + e); }
    }

    // Likes the song that is playing, in the app that plays it (YouTube Music, Spotify ...). Android has no one way for it: some apps take
    // a rating, others offer a button of their own beside the song. "liked", "already", or "no" (this app has neither)
    public static String like() {
        try {
            MediaController c = now;
            PlaybackState s = c == null ? null : c.getPlaybackState();
            if (s == null) return "no";
            boolean undo = false;
            for (PlaybackState.CustomAction a : s.getCustomActions()) {
                String w = (a.getAction() + " " + a.getName()).toLowerCase(java.util.Locale.ROOT).replace('_', ' ').replace('-', ' ');
                if (w.matches(".*(dislike|thumbs? ?down|not interested|\\bhate\\b|\\bban\\b).*")) continue;
                if (!w.matches(".*(like|thumbs? ?up|heart|favou?rite|love|(add|save).*(collection|library|song)).*")) continue;
                if (w.matches(".*(unlike|undo|remove|unfavou?rite|unheart|unlove|liked).*") && !w.matches(".*(add|save).*")) { undo = true; continue; }
                Log.i(TAG, "like: " + a.getAction() + " (" + a.getName() + ")");
                c.getTransportControls().sendCustomAction(a, null);
                return "liked";
            }
            if (undo) return "already";
            int kind = c.getRatingType();
            MediaMetadata m = c.getMetadata();
            android.media.Rating had = m == null ? null : m.getRating(MediaMetadata.METADATA_KEY_USER_RATING);
            android.media.Rating to = null;
            if (kind == android.media.Rating.RATING_HEART) { if (had != null && had.isRated() && had.hasHeart()) return "already"; to = android.media.Rating.newHeartRating(true); }
            else if (kind == android.media.Rating.RATING_THUMB_UP_DOWN) { if (had != null && had.isRated() && had.isThumbUp()) return "already"; to = android.media.Rating.newThumbRating(true); }
            else if (kind >= android.media.Rating.RATING_3_STARS && kind <= android.media.Rating.RATING_5_STARS) to = android.media.Rating.newStarRating(kind, kind);
            if (to != null && (s.getActions() & PlaybackState.ACTION_SET_RATING) != 0) {
                Log.i(TAG, "like: rating " + kind);
                c.getTransportControls().setRating(to);
                return "liked";
            }
            StringBuilder b = new StringBuilder();
            for (PlaybackState.CustomAction a : s.getCustomActions()) b.append(a.getAction()).append(" (").append(a.getName()).append(") ");
            Log.i(TAG, "like: " + c.getPackageName() + " offers no way. Rating " + kind + ", buttons: " + b);
        } catch (Throwable e) { Log.w(TAG, "like: " + e); }
        return "no";
    }

    // the device's own music app, when no song has been seen yet
    public static String musicApp(Context ctx) {
        try {
            Intent i = Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_MUSIC);
            android.content.pm.ResolveInfo r = ctx.getPackageManager().resolveActivity(i, 0);
            if (r != null && r.activityInfo != null && !r.activityInfo.packageName.equals("android")) return r.activityInfo.packageName;
        } catch (Throwable e) { Log.w(TAG, "music app: " + e); }
        return "";
    }

    // ---- on the music thread ----
    private static final MediaSessionManager.OnActiveSessionsChangedListener changed = new MediaSessionManager.OnActiveSessionsChangedListener() {
        public void onActiveSessionsChanged(List<MediaController> list) { take(list); }
    };

    private static void listen() {
        try {
            sessions = (MediaSessionManager) app.getSystemService(Context.MEDIA_SESSION_SERVICE);
            sessions.addOnActiveSessionsChangedListener(changed, listener(app), handler);
            take(sessions.getActiveSessions(listener(app)));
        } catch (SecurityException e) { status = "noaccess"; }
        catch (Throwable e) { status = "failed"; Log.w(TAG, "listen: " + e); }
    }

    private static void drop() {
        for (int i = 0; i < all.size(); ++i) try { all.get(i).unregisterCallback(calls.get(i)); } catch (Throwable e) { Log.w(TAG, "drop: " + e); }
        all.clear(); calls.clear();
    }

    private static void take(List<MediaController> list) {
        if (status.equals("off")) return;
        drop();
        if (list != null) for (final MediaController c : list) {
            MediaController.Callback b = new MediaController.Callback() {
                @Override public void onPlaybackStateChanged(PlaybackState s) { pick(); }
                @Override public void onMetadataChanged(MediaMetadata m) { if (now == c) read(m); else pick(); }
            };
            try { c.registerCallback(b, handler); all.add(c); calls.add(b); } catch (Throwable e) { Log.w(TAG, "session: " + e); }
        }
        pick();
    }

    private static boolean plays(MediaController c) {
        PlaybackState s = c.getPlaybackState();
        return s != null && (s.getState() == PlaybackState.STATE_PLAYING || s.getState() == PlaybackState.STATE_BUFFERING);
    }

    private static boolean named(MediaController c) {
        MediaMetadata m = c.getMetadata();
        return m != null && !text(m, MediaMetadata.METADATA_KEY_TITLE, MediaMetadata.METADATA_KEY_DISPLAY_TITLE).isEmpty();
    }

    // the one that is playing (one that says what, before one that does not: CarPlay apps can have two); else the one that was; else the first Android lists that has a song
    private static void pick() {
        look();
        MediaController best = null;
        for (MediaController c : all) if (plays(c) && named(c)) { best = c; break; }
        if (best == null) for (MediaController c : all) if (plays(c)) { best = c; break; }
        if (best == null && all.contains(now)) best = now;
        if (best == null) for (MediaController c : all) if (c.getMetadata() != null) { best = c; break; }
        boolean other = best != now;
        now = best;
        state = best == null ? null : best.getPlaybackState();
        if (best == null) { if (!status.equals("off")) status = "none"; return; }
        if (other) read(best.getMetadata());
    }

    private static String text(MediaMetadata m, String... keys) {
        for (String k : keys) { CharSequence s = m.getText(k); if (s != null && s.length() > 0) return s.toString(); }
        return "";
    }

    private static void read(MediaMetadata m) {
        MediaController c = now;
        if (m == null || c == null) return;
        String t = text(m, MediaMetadata.METADATA_KEY_TITLE, MediaMetadata.METADATA_KEY_DISPLAY_TITLE);
        if (t.isEmpty()) return;                                 // between two songs some apps send an empty one
        artist = text(m, MediaMetadata.METADATA_KEY_ARTIST, MediaMetadata.METADATA_KEY_ALBUM_ARTIST, MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE);
        album = text(m, MediaMetadata.METADATA_KEY_ALBUM);
        title = t;
        length = m.getLong(MediaMetadata.METADATA_KEY_DURATION);
        pkg = c.getPackageName();
        try { label = "" + app.getPackageManager().getApplicationLabel(app.getPackageManager().getApplicationInfo(pkg, 0)); } catch (Throwable e) { label = ""; }
        if (!status.equals("off")) status = "on";
        art(m, pkg + "|" + title + "|" + artist);
    }

    private static void art(MediaMetadata m, String song) {
        Bitmap b = null;
        try {
            for (String k : new String[] { MediaMetadata.METADATA_KEY_ALBUM_ART, MediaMetadata.METADATA_KEY_ART, MediaMetadata.METADATA_KEY_DISPLAY_ICON })
                if (b == null) b = m.getBitmap(k);
            if (b == null) for (String k : new String[] { MediaMetadata.METADATA_KEY_ALBUM_ART_URI, MediaMetadata.METADATA_KEY_ART_URI, MediaMetadata.METADATA_KEY_DISPLAY_ICON_URI }) {
                String u = m.getString(k);
                if (b == null && u != null && u.startsWith("content:")) {
                    InputStream in = app.getContentResolver().openInputStream(Uri.parse(u));
                    if (in != null) { b = BitmapFactory.decodeStream(in); in.close(); }
                }
            }
        } catch (Throwable e) { Log.w(TAG, "cover: " + e); }
        byte[] out = new byte[0];
        if (b != null) try {
            int w = b.getWidth(), h = b.getHeight(), big = Math.max(w, h);
            if (big > 640) b = Bitmap.createScaledBitmap(b, Math.max(1, w * 640 / big), Math.max(1, h * 640 / big), true);
            ByteArrayOutputStream o = new ByteArrayOutputStream();
            b.compress(Bitmap.CompressFormat.JPEG, 90, o);
            out = o.toByteArray();
        } catch (Throwable e) { Log.w(TAG, "cover: " + e); }
        // the picture often comes a moment after the name: until then the new song has none, never the last song's
        if (out.length == 0 && song.equals(coverOf)) return;
        coverOf = song;
        if (!java.util.Arrays.equals(out, cover)) { cover = out; ++stamp; }
    }
}
