// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <atomic>
// Android step 2: the CarPlay widget's box as a window for other apps (Maps, Spotify ...), and the screen shape.
// Published to QML as "Apps". On the desktop (head unit OS and Studio) `available` is false and nothing here does
// anything, so the CarPlay widget keeps its usual placeholder.
//
// Settings live in <dataDir>/android.json:
//   screen_profile, screen_w, screen_h   the shape the cluster keeps (black bars on other screens); 0 = fill the screen
//   box_app {pkg, cls, label, icon}      the app last opened in the box
//   prev_app                             the app before it (the theme's Recent button swaps back to it)
//   menus_turn                           the menus turn on an upright device (missing = on for phones only)
//   setup_step                           how far the first-boot setup got (FirstRun.qml): "" = not begun, "done"
//   home_skip                            true: the setup wizard's "make FDC2 the home screen" step was skipped
//   helper_prompt_off                    true: don't show the first-time "apps inside the window" prompt again
//   car_data                             where the car data comes from: "can" (CAN bus) or "obd" (OBD-II)
//   obd_link                             OBD adapter: "bt" (ELM327 over Bluetooth) or "usb"
//   app_scale                            the app window's app size, % of normal (smaller fits more in the window)
//   obd_usb                              USB adapter: "std" (standard OBD USB cable) or "esp32" (ESP32 + ELM327, over USB)

#include <QElapsedTimer>
#include <QImage>
#include <QObject>
#include <QString>
#include <QThreadPool>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class AppLauncher : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available CONSTANT)            // true on Android only
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)     // [{pkg, cls, label, icon (file path)}]
    Q_PROPERTY(QVariantMap boxApp READ boxApp NOTIFY boxAppChanged) // the app in the box ({} = none yet)
    Q_PROPERTY(QString lastError READ lastError NOTIFY boxAppChanged)
    Q_PROPERTY(QString screenProfile READ screenProfile NOTIFY screenChanged)
    Q_PROPERTY(int screenW READ screenW NOTIFY screenChanged)
    Q_PROPERTY(int screenH READ screenH NOTIFY screenChanged)
    Q_PROPERTY(QString carData READ carData NOTIFY carDataChanged)   // "can" | "obd"
    Q_PROPERTY(QString obdLink READ obdLink NOTIFY carDataChanged)   // "bt" | "usb"
    Q_PROPERTY(QString obdUsb READ obdUsb NOTIFY carDataChanged)     // "std" | "esp32"
    Q_PROPERTY(QString obdDevice READ obdDevice NOTIFY carDataChanged)     // Bluetooth adapter's address ("" = none chosen)
    Q_PROPERTY(QString obdDeviceName READ obdDeviceName NOTIFY carDataChanged)
    Q_PROPERTY(QString obdWifi READ obdWifi NOTIFY carDataChanged)         // Wi-Fi adapter host:port ("" = 192.168.0.10:35000)
    Q_PROPERTY(int volume READ volume NOTIFY volumeChanged)          // Android media volume, 0..100 %
    Q_PROPERTY(bool volumeMuted READ volumeMuted NOTIFY volumeChanged)
    Q_PROPERTY(QVariantMap prevApp READ prevApp NOTIFY boxAppChanged) // the app before it ({} = none)
    // Apps inside the window (AppWindow.java + FDC2's own helper, no Shizuku): "ready", "starting", "need-pair"
    // (pair with Wireless debugging once), "off" (paired, not running), "pc-only" (Android 10), "old-android";
    // on the desktop always "unavailable". inlineError: why the last try did not work ("" = fine).
    Q_PROPERTY(QString inlineState READ inlineState NOTIFY inlineChanged)
    // apps that left the window by themselves and what was done about it, newest first (Menu > Settings)
    Q_PROPERTY(QString boxNotes READ boxNotes NOTIFY inlineChanged)
    QString boxNotes() const { return m_notes; }
    Q_PROPERTY(QString inlineError READ inlineError NOTIFY inlineChanged)
    // Menu > App window > App size: the app inside the window drawn at this % of normal (50 ... 100)
    Q_PROPERTY(int appScale READ appScale WRITE setAppScale NOTIFY appScaleChanged)
    // the app's own screen inside the box: "fill" (landscape, the standard) | "portrait", kept for each app
    Q_PROPERTY(QString boxShape READ boxShape NOTIFY boxAppChanged)
    // App window > Position, for the app in the box: { zoom 1 .. 2.5, x -1 .. 1, y -1 .. 1 } (x, y: half the box each way)
    Q_PROPERTY(QVariantMap boxView READ boxView NOTIFY boxAppChanged)
    // the apps opened in the box, the latest first ([{ pkg, cls, label, icon }], up to 12)
    Q_PROPERTY(QVariantList recentApps READ recentApps NOTIFY boxAppChanged)
    // app button trays set to Favourites: { "<item id>": [ { pkg, cls, label, icon } or {} per button ] }
    Q_PROPERTY(QVariantMap favourites READ favourites NOTIFY favouritesChanged)
    Q_PROPERTY(QString helperStatus READ helperStatus NOTIFY inlineChanged)   // the last start / pairing result
    Q_PROPERTY(QString helperScript READ helperScript CONSTANT)               // for a computer: adb shell sh <this>
    // The first-time prompt (HelperSetup.qml) was answered "Don't ask again"
    // The first-boot setup (FirstRun.qml): "" (never opened), "allow", "source", "app", "done"
    Q_PROPERTY(QString setupStep READ setupStep WRITE setSetupStep NOTIFY setupStepChanged)
    // The menus and setup pages turn to face you on an upright phone; the theme never does (Turn.java).
    // turn: 0, 90 or 270 degrees clockwise on top of the landscape theme, refreshed by updateTurn()
    Q_PROPERTY(bool menusTurn READ menusTurn WRITE setMenusTurn NOTIFY turnChanged)
    Q_PROPERTY(int turn READ turn NOTIFY turnChanged)
    Q_PROPERTY(qreal cutOut READ cutOut NOTIFY turnChanged)
    Q_PROPERTY(bool homeSkip READ homeSkip WRITE setHomeSkip NOTIFY inlineChanged)   // wizard: home screen step skipped
    Q_PROPERTY(bool helperPromptOff READ helperPromptOff WRITE setHelperPromptOff NOTIFY inlineChanged)
    Q_PROPERTY(bool menuOpen READ menuOpen WRITE setMenuOpen NOTIFY menuOpenChanged)   // the side menu is showing

public:
    explicit AppLauncher(const QString &dataDir, QObject *parent = nullptr);
    ~AppLauncher() override;

    bool available() const;
    QVariantList apps() const { return m_apps; }
    QVariantMap boxApp() const { return m_box; }
    QVariantMap prevApp() const { return m_prev; }
    QString lastError() const { return m_error; }
    QString screenProfile() const { return m_profile; }
    int screenW() const { return m_w; }
    int screenH() const { return m_h; }
    QString carData() const { return m_carData; }
    QString obdLink() const { return m_obdLink; }
    QString obdUsb() const { return m_obdUsb; }
    QString obdDevice() const { return m_obdDev; }
    QString obdDeviceName() const { return m_obdDevName; }
    QString obdWifi() const { return m_obdWifi; }
    QString boxShape() const { return shapeFor(m_box.value("pkg").toString()); }
    Q_INVOKABLE void setBoxShape(const QString &shape);
    QString shapeFor(const QString &pkg) const;
    QVariantMap boxView() const { return viewFor(m_box.value("pkg").toString()); }
    QVariantMap viewFor(const QString &pkg) const;
    Q_INVOKABLE void setBoxView(double zoom, double x, double y);
    Q_INVOKABLE void resetBoxView() { setBoxView(1, 0, 0); }
    QVariantList recentApps() const;
    Q_INVOKABLE void openInBox(const QVariantMap &app);     // a recent app or an app button: in the app window,
                                                             // or full screen when the theme has none (S3v)
    Q_INVOKABLE void requestAppsMenu() { emit appsMenuRequested(); }   // S3v: the All apps menu (AppsMenu.qml)
    Q_INVOKABLE void closeAll();                             // stops every app opened in the box, clears the list
    QVariantMap favourites() const { return m_favs; }
    Q_INVOKABLE void setFavourite(const QString &itemId, int slot, const QVariantMap &app);
    Q_INVOKABLE void removeFavourite(const QString &itemId, int slot);
    // what is needed to find a fault on this device, as a text file in Download (the helper collects it): then reportSaved
    Q_INVOKABLE void saveReport(const QString &own);
    Q_INVOKABLE QVariantMap appByPkg(const QString &pkg) const;      // the installed app (with its icon now)
    // an app button's plus: the next app chosen in the menu's app list becomes that favourite
    Q_INVOKABLE void requestFavourite(const QString &itemId, int slot) { emit favouritePickRequested(itemId, slot); }
    // App window > Position: the menu closes and the sliders sit beside the app window, which moves live
    Q_INVOKABLE void requestAdjust() { emit adjustRequested(); }
    Q_INVOKABLE QVariantList obdDevices();                            // paired Bluetooth devices [{ name, address }]
    Q_INVOKABLE void setObdDevice(const QString &address, const QString &name);
    Q_INVOKABLE void setObdWifi(const QString &hostPort);
    // S3v: the OBD setup wizard (ObdSetup.qml). Bluetooth: "none", "noaccess" (Nearby devices not allowed), "off",
    // "on"; asking for access or for Bluetooth on (Android's own questions); a 15 s search for adapters ("" or why
    // not), whether it is still going and its seconds left, and what it found
    // [{ name, address, kind: "ble" | "classic", paired, obd (the name looks like an OBD adapter), rssi }]
    Q_INVOKABLE QString obdBtState() const;
    Q_INVOKABLE void obdRequestAccess();
    Q_INVOKABLE void obdBluetoothOn();
    Q_INVOKABLE QString obdScan();
    Q_INVOKABLE void obdStopScan();
    Q_INVOKABLE int obdScanLeft() const;
    Q_INVOKABLE QVariantList obdFound() const;
    Q_INVOKABLE void requestObdSetup() { emit obdSetupRequested(); }
    int appScale() const { return m_appScale; }
    void setAppScale(int percent);
    int volume() const { return m_volMax > 0 ? qRound(100.0 * m_vol / m_volMax) : 0; }
    bool volumeMuted() const { return m_volMuted; }
    QString inlineState() const { return m_inline; }
    QString inlineError() const { return m_inlineError; }
    QString helperStatus() const { return m_helperStatus; }
    QString helperScript() const;
    bool helperPromptOff() const { return m_promptOff; }
    bool homeSkip() const { return m_homeSkip; }
    QString setupStep() const { return m_setupStep; }
    void setSetupStep(const QString &s) { if (s != m_setupStep) { m_setupStep = s; save(); emit setupStepChanged(); } }
    bool menusTurn() const;
    void setMenusTurn(bool on);
    int turn() const { return m_turn; }
    qreal cutOut() const { return m_cutOut; }
    Q_INVOKABLE void updateTurn();
    Q_INVOKABLE void letWindowTurn(bool on);
    // The permissions FDC2 uses on this Android version [{ id, ok }], and asking for one (Permissions.java)
    Q_INVOKABLE QVariantList permissions() const;
    Q_INVOKABLE void askPermission(const QString &id);
    Q_INVOKABLE void requestFirstRun() { emit firstRunRequested(); }
    void setHomeSkip(bool on);       // S3v: also tells the helper whether to make FDC2 the home screen
    void setHelperPromptOff(bool on) { if (on != m_promptOff) { m_promptOff = on; save(); emit inlineChanged(); } }
    bool menuOpen() const { return m_menuOpen; }
    void setMenuOpen(bool on) { if (on != m_menuOpen) { m_menuOpen = on; emit menuOpenChanged(); } }

    // Re-reads the installed apps on a thread of its own (asking Android for every app's name and icon takes seconds
    // on a head unit); appsChanged() when the list is different. The last list is kept in <dataDir>/apps.json, so
    // names and icons are there as FDC2 opens.
    Q_INVOKABLE void refresh();
    // Opens the app in a window at x, y, w, h (screen pixels) and remembers it as the box's app.
    Q_INVOKABLE bool open(const QVariantMap &app, int x, int y, int w, int h);
    Q_INVOKABLE void forgetBoxApp();
    // id "" = fill the screen (no black bars)
    Q_INVOKABLE void setScreenShape(const QString &id, int w, int h);
    Q_INVOKABLE void setCarData(const QString &source);              // "can" | "obd"
    Q_INVOKABLE void setObdLink(const QString &link);                // "bt" | "usb"
    Q_INVOKABLE void setObdUsb(const QString &kind);                 // "std" | "esp32"
    // Opens the head unit's own home screen (the launcher FDC2 replaced). Returns "" or the error text.
    Q_INVOKABLE QString exitToHeadUnit();
    // The CarPlay box on screen, in screen pixels (AppBox.qml keeps it up to date). Used by openBluetooth().
    // lean: the window's four corners on the screen ("x,y,..." from the top left, clockwise) when its item is turned or tilted, else ""
    Q_INVOKABLE void setBoxRect(int x, int y, int w, int h, const QString &lean = QString());
    // Android's Bluetooth settings in the box (full screen when the theme has no CarPlay box). "" or the error text.
    Q_INVOKABLE QString openBluetooth();
    // Volume (Android's media volume): read it again, one step up/down, a level in %, mute on/off, sound settings
    Q_INVOKABLE void refreshVolume();
    Q_INVOKABLE void nudgeVolume(int dir);
    Q_INVOKABLE void setVolumePercent(int percent);
    Q_INVOKABLE void toggleVolumeMute();
    Q_INVOKABLE QString openSoundSettings();
    // Apps inside the window: check the helper again, start it, pair with Wireless debugging ("" or why not),
    // hide/show the app's picture (hidden while the side menu is over it)
    Q_INVOKABLE void updateInline();
    Q_INVOKABLE QString startHelper();
    Q_INVOKABLE QString pairHelper();
    Q_INVOKABLE void setInlineVisible(bool on);
    // Menu > App window > Choose the app: the app window shows its app list (an app inside it covers the window)
    Q_INVOKABLE void requestPick() { emit pickRequested(); }
    // The setup wizard (HelperSetup.qml): what is done yet {dev, wifi, notify, home, pad} (Developer options on, on
    // Wi-Fi, FDC2's notification allowed, FDC2 is the home screen app, FDC2's number pad may float over Settings),
    // the Settings screens its buttons open ("home", "about", "wifi", "notify", "debug", "pad"),
    // and showing it (the app window was tapped before it was set up, Menu > App window > Set up)
    Q_INVOKABLE QVariantMap setupCheck() const;
    Q_INVOKABLE void openSetting(const QString &what);
    Q_INVOKABLE void requestSetup() { emit setupRequested(); }
    // The theme's Android buttons (Controls.qml, group "android"): "back", "home", "recent", "exit".
    // "" or why it did nothing. The app window (AppBox.qml) handles home and recent, and back while its list shows.
    Q_INVOKABLE QString navigate(const QString &what);
    // Back for the app inside the window (or the main screen's app); false when the helper is not running
    Q_INVOKABLE bool sendBack();
    // AppBox.qml says whether a live app window is on screen (it then gets navRequested)
    // S3v: an app window (AppBox) in the theme on screen comes or goes. When the last goes (a theme with none), the
    // old window's picture and shape are taken away, so nothing opens in a box that is not there any more.
    Q_INVOKABLE void attachBox(bool on);
    // the FDC2 menu button (HeadUnitScreen.qml): the app's picture leaves its place free, as Android draws the picture on top.
    // x, y, w, h in screen pixels (w 0 = nothing to leave free), k: how much of its corners is cut off, in pixels
    // a button of any shape: a picture of it ("" = a corner tab, cut by its outline)
    Q_INVOKABLE void setCutPicture(const QString &path);
    Q_INVOKABLE void setCut(int x, int y, int w, int h, int k);
    // an app's screen is running in the window
    // the app's picture is on the screen now (running, and no menu in front of it)
    Q_PROPERTY(bool boxShown READ boxShown NOTIFY boxActiveChanged)
    bool boxShown() const { return m_boxActive && m_boxOn && m_boxes > 0; }
    Q_PROPERTY(bool boxActive READ boxActive NOTIFY boxActiveChanged)
    bool boxActive() const { return m_boxActive; }
    // Android's own Home button, pressed while FDC2 is in front (from AppWindow.java, on its thread)
    void deviceButton(const QString &what) { emit devicePressed(what); }
    Q_PROPERTY(bool hasBox READ hasBox NOTIFY hasBoxChanged)
    bool hasBox() const { return m_boxes > 0; }
    // The app window's shape: AppBox.qml saves the card's shape and soft edge as a picture (maskPath) and hands it
    // over; the app's picture is then cut to it. "" = no cut (the whole rectangle)
    Q_INVOKABLE QString maskPath() const;
    // S3k: the app in the window opens on the whole screen (the theme's Full screen button); "" = done
    Q_INVOKABLE QString fullScreen();
    Q_INVOKABLE void restoreRotation();
    // is the app window shown at this place of its item (0..1 each way), or cut away there? Read from the same picture as the cut
    Q_INVOKABLE bool maskShows(double x, double y) const;
    Q_INVOKABLE void setMask(const QString &path);

signals:
    void boxActiveChanged();
    void reportSaved(const QString &where, const QString &error);
    void boxTasksRead(int n);              // apps on the window's screen (-1 = not known), every few seconds
    void devicePressed(const QString &what);
    void appsChanged();
    void boxAppChanged();
    void favouritesChanged();
    void openAppRequested(const QVariantMap &app);
    void favouritePickRequested(const QString &itemId, int slot);
    void appsMenuRequested();
    void hasBoxChanged();
    void adjustRequested();
    void screenChanged();
    void carDataChanged();
    void volumeChanged();
    void inlineChanged();
    void menuOpenChanged();
    void pickRequested();
    void navRequested(const QString &what);
    void setupRequested();
    void setupStepChanged();
    void turnChanged();
    void firstRunRequested();
    void obdSetupRequested();
    void appScaleChanged();

private:
    void load();
    void save() { m_saveTimer.start(); }        // written a moment later, once: a slider changes this many times a second
    void write() const;
    void setApps(const QVariantList &apps);
    void rememberPrev(const QVariantMap &app);
    bool settingsInWindow(const char *action);   // Bluetooth / sound settings inside the app window    // the app in the box becomes the previous one (Recent button)

    QString m_file;
    QTimer m_saveTimer;
    QThreadPool m_worker;                       // reads the installed apps
    bool m_listing = false;
    QElapsedTimer m_listed;                     // since the last reading
    QVariantList m_apps;
    QVariantMap m_box, m_prev;
    QString m_error, m_profile, m_carData = "can", m_obdLink = "bt", m_obdUsb = "std", m_obdDev, m_obdDevName, m_obdWifi;
    QVariantMap m_shapes;                 // app package -> its shape in the box
    QVariantMap m_views;                  // app package -> { zoom, x, y }
    QVariantList m_recent;                // the apps opened in the box, the latest first
    QVariantMap m_favs;                   // app button trays' favourites
    void pushRecent(const QVariantMap &app);
    void applyView(const QString &pkg);
    int m_w = 0, m_h = 0;
    int m_bx = 0, m_by = 0, m_bw = 0, m_bh = 0;   // the box on screen
    void showVolume(const QString &info);
    std::atomic<bool> m_volAsked{ false };
    int m_vol = 9, m_volMax = 15;                 // media volume in Android's steps (desktop: a pretend value)
    bool m_volMuted = false;
    void setVolumeLevel(int level);               // level < 0: toggle mute
    QString m_inline = "unavailable", m_inlineError, m_helperStatus, m_notes;
    void boxShows(const QString &pkg);
    QImage m_maskImg;
    int m_boxes = 0;
    bool m_boxActive = false, m_boxOn = false;
    bool m_promptOff = false, m_homeSkip = false;
    qint64 m_fakeScanEnds = 0;          // desktop test only: the pretend adapter search
    QString m_setupStep;
    int m_menusTurn = -1;                // -1 = not chosen: on for phones, off for head units
    int m_turn = 0;
    qreal m_cutOut = 0;
    bool m_windowFree = false;
    QStringList m_fakePerms;            // desktop test only
    int m_appScale = 70;
    bool m_inlineUsed = false;
    bool m_menuOpen = false;                    // an app is shown inside the window (its picture follows the box)
};
