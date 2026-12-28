// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Android only tells an app what is playing when it has "notification access", and that needs a service like this one.
// FDC2 never reads what a notification says. The one thing taken from one is the link to its player (the media session) that a music app
// hangs on its own "now playing" notice: some CarPlay apps take themselves off Android's list of players, and this is the way back to
// them. MediaTap.java does the work.

import android.app.Notification;
import android.media.session.MediaSession;
import android.service.notification.NotificationListenerService;
import android.service.notification.StatusBarNotification;

import java.util.ArrayList;
import java.util.List;

public class MediaListener extends NotificationListenerService {
    private static volatile MediaListener on;
    @Override public void onListenerConnected() { on = this; }
    @Override public void onListenerDisconnected() { on = null; }
    @Override public void onDestroy() { on = null; super.onDestroy(); }

    @SuppressWarnings("deprecation")
    static List<MediaSession.Token> players() {
        List<MediaSession.Token> out = new ArrayList<>();
        MediaListener l = on;
        if (l == null) return out;
        try {
            StatusBarNotification[] all = l.getActiveNotifications();
            if (all != null) for (StatusBarNotification n : all) {
                android.os.Bundle b = n.getNotification().extras;
                Object t = b == null ? null : b.getParcelable(Notification.EXTRA_MEDIA_SESSION);
                if (t instanceof MediaSession.Token) out.add((MediaSession.Token) t);
            }
        } catch (Throwable ignored) { }
        return out;
    }
}
