// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

// Android only tells an app what is playing when it has "notification access", and that needs a service like this one.
// It does nothing itself: FDC2 never reads a notification. MediaTap.java does the work.

import android.service.notification.NotificationListenerService;

public class MediaListener extends NotificationListenerService { }
