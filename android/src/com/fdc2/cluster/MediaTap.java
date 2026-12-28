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
    // a song told by the helper instead (AppWindow.songs): an app Android lists no player for
    private static volatile boolean told, toldPlays;
    private static volatile long toldPos, toldAt;
    private static volatile int news;                            // how often a song or its state has changed while listening
    private static volatile long newsAt;
    private static final java.util.regex.Pattern LINK = java.util.regex.Pattern.compile("carletter|phoneconnect|zjinnova|zlink|tlink|carplay|androidauto|android\\.auto|autokit|carlink|speedplay|easyconn|carbit|hicar|carlife");
    private static boolean link(String p) { return LINK.matcher(p.toLowerCase(java.util.Locale.ROOT)).find(); }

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
            handler.removeCallbacks(check); drop(); now = null; state = null; sessions = null; told = false;
        } });
    }

    public static String status() { return status; }
    public static int stamp() { return stamp; }
    public static byte[] cover() { return cover; }

    // title, artist, album, app, pkg, playing, pos, len, seek (it can be scrubbed) as JSON
    public static String info() {
        JSONObject o = new JSONObject();
        try {
            PlaybackState s = told ? null : state;
            boolean playing = playing();
            long pos = told ? toldPos + (toldPlays ? SystemClock.elapsedRealtime() - toldAt : 0) : s == null ? 0 : s.getPosition();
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
            MediaMetadata m = metaOf(c);
            PlaybackState s = c.getPlaybackState();
            b.append(b.length() > 0 ? "\n" : "").append(c.getPackageName()).append(plays(c) ? ": playing, " : s == null ? ": says nothing, " : ": not playing, ")
             .append(named(c) ? "gives the song" : m == null ? "gives no song" : "gives a song without a name");
        }
        if (told) b.append(b.length() > 0 ? "\n" : "").append(pkg).append(": not on Android's list, read by the helper");
        if (b.length() > 0) b.append("\nChanged ").append(news).append(" times").append(news > 0 ? ", last " + (SystemClock.elapsedRealtime() - newsAt) / 1000 + " s ago" : "")
                             .append(". Buttons: ").append(lastPress.isEmpty() ? "none pressed yet" : lastPress);
        notes = b.toString();
    }
    private static volatile boolean heard;                       // sound comes out of the device (a CarPlay app's own word is often old)
    private static boolean playing() {
        PlaybackState s = state;
        if (link(pkg)) return heard;
        return told ? toldPlays : s != null && (s.getState() == PlaybackState.STATE_PLAYING || s.getState() == PlaybackState.STATE_BUFFERING);
    }

    // what: toggle, next, prev, seek (to ms). Android's own way (0) is enough for a music app. CarPlay and Android Auto apps on head units
    // often leave it out and listen to media keys instead, each in its own way. So a press is followed: did the music stop, or the song
    // change? If it did not the next way is tried, and the one that worked is kept for that app.
    //   0 the player's own controls  1 a media key to that player  2 a media key to Android  3 a media key to the app's own screen (the helper)
    private static final int WAYS = 4;
    private static volatile String lastPress = "";
    private static int pressNo, guess;
    private static android.content.SharedPreferences ways() { return app.getSharedPreferences("music_ways", Context.MODE_PRIVATE); }
    public static void control(final Context ctx, final String what, final long ms) {
        if (app == null) app = ctx.getApplicationContext();
        if (handler == null) { press(what, 2, -1, false, ""); return; }
        handler.post(new Runnable() { public void run() {
            ++pressNo;
            try {
                if (what.equals("seek")) { MediaController c = now; if (c != null && !told) c.getTransportControls().seekTo(ms); return; }
                String who = pkg.isEmpty() ? AppWindow.boxTop() : pkg;
                int known = ways().getInt(who, -1);
                attempt(what, who, known >= 0 ? known : now == null || told ? (link(who) ? 3 : 2) : guess % WAYS, known >= 0, 0, pressNo, !sounding());
            } catch (Throwable e) { Log.w(TAG, what + ": " + e); }
        } });
    }
    private static boolean sounding() {
        try { return ((AudioManager) app.getSystemService(Context.AUDIO_SERVICE)).isMusicActive(); } catch (Throwable e) { return playing(); }
    }
    private static void attempt(final String what, final String who, final int way, final boolean known, final int tried, final int no, final boolean wantOn) {
        final String song = title + "|" + artist;
        final boolean toggle = what.equals("toggle"), did = press(what, way, wantOn ? 1 : 0, now != null && !told, who);
        lastPress = what + " by way " + way;
        // how long until it shows: the sound of a phone comes through a second or so later
        handler.postDelayed(new Runnable() { public void run() {
            if (no != pressNo) return;                            // pressed again meanwhile
            refresh();
            boolean worked = did && (toggle ? sounding() == wantOn || news > 0 && playing() == wantOn : !song.equals(title + "|" + artist));
            lastPress = what + " by way " + way + (worked ? ": worked" : ": nothing seen");
            look();
            Log.i(TAG, lastPress + " (" + who + ")");
            if (worked) { if (!known) ways().edit().putInt(who, way).apply(); return; }
            if (known && toggle) ways().edit().remove(who).apply();
            // a second try only where it can't do harm: not a second skip when this app never tells of a new song
            if (tried < WAYS - 1 && (toggle || what.equals("next") && news > 1 && !known)) attempt(what, who, (way + 1) % WAYS, false, tried + 1, no, wantOn);
            else if (!known) guess = way + 1;                     // the next press goes another way
        } }, toggle ? 2200 : 2600);
    }
    // on: 1 play, 0 pause, -1 whichever
    private static boolean press(String what, int way, int on, boolean has, String who) {
        try {
            MediaController c = now;
            int key = what.equals("next") ? KeyEvent.KEYCODE_MEDIA_NEXT : what.equals("prev") ? KeyEvent.KEYCODE_MEDIA_PREVIOUS
                    : on == 1 ? KeyEvent.KEYCODE_MEDIA_PLAY : on == 0 ? KeyEvent.KEYCODE_MEDIA_PAUSE : KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE;
            if (way == 0) {
                if (!has || c == null) return false;
                MediaController.TransportControls t = c.getTransportControls();
                if (what.equals("next")) t.skipToNext(); else if (what.equals("prev")) t.skipToPrevious(); else if (on == 1) t.play(); else t.pause();
                return true;
            }
            if (way == 1) {
                if (!has || c == null) return false;
                c.dispatchMediaButtonEvent(new KeyEvent(KeyEvent.ACTION_DOWN, key));
                c.dispatchMediaButtonEvent(new KeyEvent(KeyEvent.ACTION_UP, key));
                return true;
            }
            if (way == 3) return AppWindow.mediaKey(who, what.equals("toggle") ? KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE : key);
            AudioManager am = (AudioManager) app.getSystemService(Context.AUDIO_SERVICE);
            am.dispatchMediaKeyEvent(new KeyEvent(KeyEvent.ACTION_DOWN, key));
            am.dispatchMediaKeyEvent(new KeyEvent(KeyEvent.ACTION_UP, key));
            return true;
        } catch (Throwable e) { Log.w(TAG, what + ": " + e); return false; }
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
            handler.removeCallbacks(check);
            handler.postDelayed(check, 1000);
        } catch (SecurityException e) { status = "noaccess"; }
        catch (Throwable e) { status = "failed"; Log.w(TAG, "listen: " + e); }
    }

    // Android says when a song changes, and most apps do it right. Some CarPlay apps take themselves off the list of active players or
    // change the song without a word, and the player here then kept the first song for good. So it is looked up every two seconds as well.
    private static final Runnable check = new Runnable() { public void run() {
        if (status.equals("off") || sessions == null) return;
        try { refresh(); } catch (Throwable e) { Log.w(TAG, "check: " + e); }
        handler.postDelayed(this, 2000);
    } };
    private static int round;
    private static void refresh() {
        if (sessions == null) return;
        if (++round % 2 == 0) try { take(sessions.getActiveSessions(listener(app))); } catch (Throwable e) { Log.w(TAG, "sessions: " + e); }
        if (round % 3 == 0) metas.clear(); else metas.remove(now);
        heard = sounding();
        pick();
        MediaController c = now;
        // nobody here says what plays although something does: ask the helper, which sees every player there is
        boolean blind = c == null || !named(c) || !plays(c);
        if (!blind) told = false;
        else if (round % 2 == 0 && (sounding() || link(AppWindow.boxTop()) || told)) hear(AppWindow.songs());
        if (told || c == null) return;
        MediaMetadata m = metaOf(c);
        if (m != null && (!text(m, MediaMetadata.METADATA_KEY_TITLE, MediaMetadata.METADATA_KEY_DISPLAY_TITLE).equals(title) || cover.length == 0 && round % 3 == 0)) read(m);
    }

    // what each player last said about its song: asking for it brings the whole cover along each time
    private static final java.util.IdentityHashMap<MediaController, MediaMetadata> metas = new java.util.IdentityHashMap<>();
    private static MediaMetadata metaOf(MediaController c) {
        if (!metas.containsKey(c)) metas.put(c, c.getMetadata());
        return metas.get(c);
    }

    private static void hear(String songs) {
        String best = null;
        for (String l : songs.split("\n")) {
            String[] f = l.split("\t", 4);
            if (f.length < 4) continue;
            boolean have = false;                               // a player of our own is as good or better
            for (MediaController c : all) if (c.getPackageName().equals(f[0]) && named(c)) have = true;
            if (have) continue;
            if (f[1].equals("1")) { best = l; break; }
            if (best == null && link(f[0]) && (now == null || !named(now))) best = l;
        }
        if (best == null) { if (told) { told = false; if (now == null && !status.equals("off")) status = "none"; } return; }
        String[] f = best.split("\t", 4);
        // Android joins them with commas: the title, the artist, the album
        String[] t = f[3].split(", ", 3);
        String a = t.length > 1 && !t[1].equals("null") ? t[1] : "";
        boolean on = f[1].equals("1");
        long at = 0;
        try { at = Long.parseLong(f[2]); } catch (Throwable ignored) { }
        if (!told || !t[0].equals(title) || !a.equals(artist) || on != toldPlays) changedNow();
        if (!told || at != toldPos || on != toldPlays) { toldPos = at; toldAt = SystemClock.elapsedRealtime(); }
        toldPlays = on;
        if (!t[0].equals(title) || !a.equals(artist)) { cover = new byte[0]; ++stamp; coverOf = ""; length = 0; }
        title = t[0]; artist = a; album = t.length > 2 && !t[2].equals("null") ? t[2] : ""; pkg = f[0]; label = nameOf(pkg);
        told = true;
        if (!status.equals("off")) status = "on";
        look();
    }
    private static void changedNow() { ++news; newsAt = SystemClock.elapsedRealtime(); }
    private static String nameOf(String p) {
        try { return "" + app.getPackageManager().getApplicationLabel(app.getPackageManager().getApplicationInfo(p, 0)); } catch (Throwable e) { return ""; }
    }

    private static void drop() {
        for (int i = 0; i < all.size(); ++i) try { all.get(i).unregisterCallback(calls.get(i)); } catch (Throwable e) { Log.w(TAG, "drop: " + e); }
        all.clear(); calls.clear(); metas.clear();
    }

    private static boolean has(android.media.session.MediaSession.Token t) {
        for (MediaController c : all) if (c.getSessionToken().equals(t)) return true;
        return false;
    }
    private static void add(final MediaController c) {
        MediaController.Callback b = new MediaController.Callback() {
            @Override public void onPlaybackStateChanged(PlaybackState s) { if (now == c && s != null && (state == null || s.getState() != state.getState())) changedNow(); pick(); }
            @Override public void onMetadataChanged(MediaMetadata m) { metas.put(c, m); if (now == c) read(m); else pick(); }
            @Override public void onSessionDestroyed() { gone(c); pick(); }
        };
        try { c.registerCallback(b, handler); all.add(c); calls.add(b); } catch (Throwable e) { Log.w(TAG, "session: " + e); }
    }
    private static void gone(MediaController c) {
        int i = all.indexOf(c);
        if (i < 0) return;
        try { c.unregisterCallback(calls.get(i)); } catch (Throwable ignored) { }
        all.remove(i); calls.remove(i); metas.remove(c);
        if (now == c) { now = null; state = null; }
    }
    // The active players, in Android's order. One that is no longer active is kept for as long as its app has it: it still tells its songs
    // and takes presses. Then those hanging on a music app's own notice (MediaListener.java)
    private static void take(List<MediaController> list) {
        if (status.equals("off")) return;
        int n = all.size();
        if (list != null) for (MediaController c : list) if (!has(c.getSessionToken())) add(c);
        for (android.media.session.MediaSession.Token t : MediaListener.players()) if (!has(t)) try { add(new MediaController(app, t)); } catch (Throwable e) { Log.w(TAG, "notice: " + e); }
        // two from one app (it made a new one and left the old one lying about): the active one counts
        if (list != null) for (int i = all.size() - 1; i >= 0; --i) {
            MediaController c = all.get(i);
            boolean active = false, other = false;
            for (MediaController l : list) if (l.getPackageName().equals(c.getPackageName())) { other = true; active |= l.getSessionToken().equals(c.getSessionToken()); }
            if (other && !active) gone(c);
        }
        pick();
    }

    private static boolean plays(MediaController c) {
        PlaybackState s = c.getPlaybackState();
        return s != null && (s.getState() == PlaybackState.STATE_PLAYING || s.getState() == PlaybackState.STATE_BUFFERING);
    }

    private static boolean named(MediaController c) {
        MediaMetadata m = metaOf(c);
        return m != null && !text(m, MediaMetadata.METADATA_KEY_TITLE, MediaMetadata.METADATA_KEY_DISPLAY_TITLE).isEmpty();
    }

    // the one that is playing (one that says what, before one that does not: CarPlay apps can have two); else the one that was; else the first Android lists that has a song
    private static void pick() {
        look();
        MediaController best = null;
        for (MediaController c : all) if (plays(c) && named(c)) { best = c; break; }
        if (best == null) for (MediaController c : all) if (plays(c)) { best = c; break; }
        if (best == null && all.contains(now)) best = now;
        if (best == null) for (MediaController c : all) if (metaOf(c) != null) { best = c; break; }
        boolean other = best != now;
        now = best;
        state = best == null ? null : best.getPlaybackState();
        if (best == null) { if (!status.equals("off") && !told) status = "none"; return; }
        if (other) read(metaOf(best));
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
        if (!t.equals(title)) changedNow();
        told = false;
        artist = text(m, MediaMetadata.METADATA_KEY_ARTIST, MediaMetadata.METADATA_KEY_ALBUM_ARTIST, MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE);
        album = text(m, MediaMetadata.METADATA_KEY_ALBUM);
        title = t;
        length = m.getLong(MediaMetadata.METADATA_KEY_DURATION);
        pkg = c.getPackageName();
        label = nameOf(pkg);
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
