// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "applauncher.h"
#include "pauses.h"

#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QGuiApplication>
#include <QTimer>

#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniEnvironment>
#include <QJniObject>
#include <QtCore/qcoreapplication_platform.h>
static const char *kJavaClass = "com/fdc2/cluster/AppLauncher";
static const char *kWindowClass = "com/fdc2/cluster/AppWindow";
static const char *kStarterClass = "com/fdc2/cluster/HelperStarter";
static const char *kObdLinkClass = "com/fdc2/cluster/ObdLink";
static void tellWantHome(bool on)
{
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kStarterClass, "setWantHome", "(Landroid/content/Context;Z)V", ctx.object(), jboolean(on));
}
#endif

#ifdef Q_OS_ANDROID
static AppLauncher *s_self = nullptr;
// Android calls this on its own thread: hand it over to FDC2's
static void deviceButtonNative(JNIEnv *, jclass, jstring what)
{
    const QString w = QJniObject(what).toString();
    if (AppLauncher *a = s_self)
        QMetaObject::invokeMethod(a, [a, w] { a->deviceButton(w); }, Qt::QueuedConnection);
}
#endif

AppLauncher::AppLauncher(const QString &dataDir, QObject *parent)
    : QObject(parent), m_file(dataDir + "/android.json")
{
    m_worker.setMaxThreadCount(1);
    m_saveTimer.setSingleShot(true);
    m_saveTimer.setInterval(400);
    connect(&m_saveTimer, &QTimer::timeout, this, &AppLauncher::write);
    if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance()))      // put away: don't lose the last change
        connect(app, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) {
            if (s != Qt::ApplicationActive && m_saveTimer.isActive()) { m_saveTimer.stop(); write(); }
        });
    load();
#ifdef Q_OS_ANDROID
    s_self = this;
    {   // the device's own buttons (AppWindow.java > pressed) come in here
        QJniEnvironment env;
        const JNINativeMethod m[] = { { const_cast<char *>("nativePressed"), const_cast<char *>("(Ljava/lang/String;)V"), reinterpret_cast<void *>(deviceButtonNative) } };
        if (!env.registerNativeMethods(kWindowClass, m, 1))
            qWarning("Apps: the device's buttons could not be connected");
    }
    // the whole screen, behind the camera cut-out too, with Android's own bars hidden (themes with no app window too)
    auto *full = new QTimer(this);
    full->setInterval(3000);
    connect(full, &QTimer::timeout, this, [] {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kWindowClass, "keepFullScreen", "(Landroid/content/Context;)V", ctx.object());
    });
    full->start();
    QTimer::singleShot(300, this, [] {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kWindowClass, "keepFullScreen", "(Landroid/content/Context;)V", ctx.object());
    });
#endif
}

AppLauncher::~AppLauncher()
{
#ifdef Q_OS_ANDROID
    s_self = nullptr;
#endif
    m_worker.waitForDone();
    if (m_saveTimer.isActive())
        write();
}

bool AppLauncher::available() const
{
#ifdef Q_OS_ANDROID
    return true;
#else
    static const bool fake = qEnvironmentVariableIsSet("FDC2_FAKE_ANDROID");      // desktop test only: the Android app's menus
    return fake;
#endif
}

void AppLauncher::load()
{
    QFile a(QFileInfo(m_file).absolutePath() + "/apps.json");
    if (a.open(QIODevice::ReadOnly))
        m_apps = QJsonDocument::fromJson(a.readAll()).array().toVariantList();
    QFile f(m_file);
    if (!f.open(QIODevice::ReadOnly))
        return;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    // The screen's shape is taken from the device on every start (the cluster fills it): a shape picked in older
    // versions (Menu > Screen size, now gone) is not used any more.
    m_profile.clear();
    m_w = m_h = 0;
    m_box = o.value("box_app").toObject().toVariantMap();
    m_prev = o.value("prev_app").toObject().toVariantMap();
    m_promptOff = o.value("helper_prompt_off").toBool();
    m_homeSkip = o.value("home_skip").toBool();
    m_setupStep = o.value("setup_step").toString();
    m_menusTurn = o.contains("menus_turn") ? (o.value("menus_turn").toBool() ? 1 : 0) : -1;
    m_appScale = qBound(40, o.value("app_scale").toInt(70), 150);
    m_carData = o.value("car_data").toString() == "obd" ? "obd" : "can";
    {
        const QString l = o.value("obd_link").toString();
        m_obdLink = l == "wifi" ? l : QStringLiteral("bt");      // "usb": never supported yet, not in the menu any more
    }
    m_shapes = o.value("app_shapes").toObject().toVariantMap();
    m_views = o.value("app_views").toObject().toVariantMap();
    m_recent = o.value("recent_apps").toArray().toVariantList();
    m_favs = o.value("app_favourites").toObject().toVariantMap();
    m_obdDev = o.value("obd_bt").toString();
    m_obdDevName = o.value("obd_bt_name").toString();
    m_obdWifi = o.value("obd_wifi").toString();
    m_obdUsb = o.value("obd_usb").toString() == "esp32" ? "esp32" : "std";
}

void AppLauncher::write() const
{
    QJsonObject o;
    o.insert("screen_profile", m_profile);
    o.insert("screen_w", m_w);
    o.insert("screen_h", m_h);
    o.insert("box_app", QJsonObject::fromVariantMap(m_box));
    o.insert("prev_app", QJsonObject::fromVariantMap(m_prev));
    o.insert("helper_prompt_off", m_promptOff);
    o.insert("home_skip", m_homeSkip);
    o.insert("setup_step", m_setupStep);
    if (m_menusTurn >= 0) o.insert("menus_turn", m_menusTurn == 1);
    o.insert("app_scale", m_appScale);
    o.insert("car_data", m_carData);
    o.insert("obd_link", m_obdLink);
    o.insert("obd_usb", m_obdUsb);
    o.insert("app_shapes", QJsonObject::fromVariantMap(m_shapes));
    o.insert("app_views", QJsonObject::fromVariantMap(m_views));
    o.insert("recent_apps", QJsonArray::fromVariantList(m_recent));
    o.insert("app_favourites", QJsonObject::fromVariantMap(m_favs));
    o.insert("obd_bt", m_obdDev);
    o.insert("obd_bt_name", m_obdDevName);
    o.insert("obd_wifi", m_obdWifi);
    QSaveFile f(m_file);
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(o).toJson());
        f.commit();
    } else {
        qWarning("Apps: cannot write %s", qPrintable(m_file));
    }
}

void AppLauncher::refresh()
{
#ifdef Q_OS_ANDROID
    if (m_listing || (!m_apps.isEmpty() && m_listed.isValid() && m_listed.elapsed() < 20000))
        return;
    m_listing = true;
    m_worker.start([this] {
        QElapsedTimer t;
        t.start();
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        const QString json = QJniObject::callStaticObjectMethod(kJavaClass, "listApps",
            "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
        const QVariantList apps = QJsonDocument::fromJson(json.toUtf8()).array().toVariantList();
        qInfo("Apps: %d apps, read in %d ms", int(apps.size()), int(t.elapsed()));
        QMetaObject::invokeMethod(this, [this, apps] {
            m_listing = false;
            m_listed.start();
            setApps(apps);
        }, Qt::QueuedConnection);
    });
#else
    // desktop test only: FDC2_FAKE_APPS = a JSON list like the Android one ([{ pkg, cls, label, icon }])
    if (qEnvironmentVariableIsSet("FDC2_FAKE_APPS")) {
        setApps(QJsonDocument::fromJson(qgetenv("FDC2_FAKE_APPS")).array().toVariantList());
    }
#endif
}

void AppLauncher::setApps(const QVariantList &apps)
{
    if (apps.isEmpty() || apps == m_apps)         // empty: Android did not answer, keep the list there is
        return;
    m_apps = apps;
    QSaveFile f(QFileInfo(m_file).absolutePath() + "/apps.json");
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(QJsonArray::fromVariantList(apps)).toJson(QJsonDocument::Compact));
        f.commit();
    }
    emit appsChanged();
}

void AppLauncher::rememberPrev(const QVariantMap &app)
{
    if (!m_box.value("pkg").toString().isEmpty() && m_box.value("pkg") != app.value("pkg"))
        m_prev = m_box;
}

bool AppLauncher::open(const QVariantMap &app, int x, int y, int w, int h)
{
    Pauses::In in("opening an app");
    const QString pkg = app.value("pkg").toString(), cls = app.value("cls").toString();
    if (pkg.isEmpty() || cls.isEmpty())
        return false;
    m_error.clear();
    if (m_inline == "ready") {                    // the app inside the window, at the window's size
#ifdef Q_OS_ANDROID
        QJniObject::callStaticMethod<void>(kWindowClass, "setScale", "(I)V", jint(m_appScale));
        QJniObject::callStaticMethod<void>(kWindowClass, "setShape", "(Ljava/lang/String;)V",
                                           QJniObject::fromString(shapeFor(pkg)).object<jstring>());
        applyView(pkg);
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kWindowClass, "open",
            "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;IIII)V", ctx.object(),
            QJniObject::fromString(pkg).object<jstring>(), QJniObject::fromString(cls).object<jstring>(),
            jint(x), jint(y), jint(w), jint(h));
#endif
        qInfo("Apps: open %s inside the window at %d,%d %dx%d", qPrintable(pkg), x, y, w, h);
        m_inlineUsed = true;
        m_bx = x; m_by = y; m_bw = w; m_bh = h;
        rememberPrev(app);
        m_box = app;
        pushRecent(app);
        save();
        emit boxAppChanged();
        return true;
    }
    // Not set up yet (or the helper is not running): no floating window, no full screen. Keep the choice and let
    // the setup wizard (HelperSetup.qml) take over; the app opens inside the window once the helper runs.
    Q_UNUSED(x) Q_UNUSED(y) Q_UNUSED(w) Q_UNUSED(h)
    qInfo("Apps: %s chosen, the app window is not set up (%s)", qPrintable(pkg), qPrintable(m_inline));
    rememberPrev(app);
    m_box = app;
    save();
    emit boxAppChanged();
    emit setupRequested();
    return true;
}

void AppLauncher::forgetBoxApp()
{
    m_box.clear();
    save();
    emit boxAppChanged();
}

void AppLauncher::setScreenShape(const QString &id, int w, int h)
{
    m_profile = id;
    m_w = (id.isEmpty() || w < 100 || h < 100) ? 0 : w;
    m_h = m_w ? h : 0;
    save();
    emit screenChanged();
}

void AppLauncher::setCarData(const QString &source)
{
    const QString v = source == "obd" ? "obd" : "can";
    if (v == m_carData)
        return;
    m_carData = v;
    save();
    qInfo("Apps: car data from %s", v == "obd" ? "OBD-II" : "CAN bus");
    emit carDataChanged();
}

QString AppLauncher::exitToHeadUnit()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString err = QJniObject::callStaticObjectMethod(kJavaClass, "openOtherHome",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
    qInfo("Apps: exit to head unit %s", err.isEmpty() ? "ok" : qPrintable(err));
    return err;
#else
    return QStringLiteral("only on Android");
#endif
}

void AppLauncher::setBoxRect(int x, int y, int w, int h, const QString &lean)
{
    m_bx = x; m_by = y; m_bw = w; m_bh = h;
    if (qEnvironmentVariableIsSet("FDC2_SAY_BOX")) qInfo("Box: %d,%d %dx%d lean %s", x, y, w, h, qPrintable(lean));
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setLean", "(Ljava/lang/String;)V", QJniObject::fromString(lean).object<jstring>());
    if (m_inlineUsed) {                           // the app's picture follows the window (screen shape, theme). Said every time: Android
                                                  // may have missed it the first time (FDC2 was behind the file screen), and then an unseen
                                                  // picture stayed in the old place and took the taps there
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kWindowClass, "move", "(Landroid/content/Context;IIII)V", ctx.object(),
                                           jint(x), jint(y), jint(w), jint(h));
    }
#endif
}

void AppLauncher::saveReport(const QString &own)
{
#ifdef Q_OS_ANDROID
    m_worker.start([this, own] {
        const QString r = QJniObject::callStaticObjectMethod(kWindowClass, "report", "(Ljava/lang/String;)Ljava/lang/String;", QJniObject::fromString(own).object<jstring>()).toString();
        QMetaObject::invokeMethod(this, [this, r] { emit reportSaved(r.startsWith('/') ? r : QString(), r.startsWith('/') ? QString() : r); }, Qt::QueuedConnection);
    });
#else
    qInfo("Report: %s", qPrintable(own));
    emit reportSaved(QStringLiteral("/storage/emulated/0/Download/FDC2-report.txt"), QString());
#endif
}

// The app that really shows in the window: Home inside it can open another one, a link can. The menu, Full screen and Close all go by it
void AppLauncher::boxShows(const QString &pkg)
{
    if (pkg.isEmpty() || pkg == m_box.value("pkg").toString())
        return;
    const QVariantMap app = appByPkg(pkg);
    if (app.isEmpty())
        return;
    qInfo("Apps: the window shows %s now", qPrintable(pkg));
    rememberPrev(app);
    m_box = app;
    pushRecent(app);
    save();
    emit boxAppChanged();
}

// A settings screen inside the app window (true), when the helper runs
bool AppLauncher::settingsInWindow(const char *action)
{
#ifdef Q_OS_ANDROID
    if (m_boxes <= 0 || m_inline != "ready" || m_bw <= 0 || m_bh <= 0)      // S3v: only when this theme has a window
        return false;
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kWindowClass, "openAction",
        "(Landroid/content/Context;Ljava/lang/String;IIII)V", ctx.object(),
        QJniObject::fromString(QString::fromLatin1(action)).object<jstring>(),
        jint(m_bx), jint(m_by), jint(m_bw), jint(m_bh));
    qInfo("Apps: %s inside the window", action);
    return true;
#else
    Q_UNUSED(action)
    return false;
#endif
}

QString AppLauncher::openBluetooth()
{
#ifdef Q_OS_ANDROID
    if (settingsInWindow("android.settings.BLUETOOTH_SETTINGS"))
        return QString();
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString err = QJniObject::callStaticObjectMethod(kJavaClass, "openBluetooth",
        "(Landroid/content/Context;IIII)Ljava/lang/String;", ctx.object(),
        jint(m_bx), jint(m_by), jint(m_bx + m_bw), jint(m_by + m_bh)).toString();
    qInfo("Apps: Bluetooth settings at %d,%d %dx%d %s", m_bx, m_by, m_bw, m_bh, err.isEmpty() ? "ok" : qPrintable(err));
    return err;
#else
    return QStringLiteral("only on Android");
#endif
}

void AppLauncher::setObdLink(const QString &link)
{
    const QString v = (link == "usb" || link == "wifi") ? link : "bt";
    if (v == m_obdLink)
        return;
    m_obdLink = v;
    save();
    qInfo("Apps: OBD adapter %s", v == "usb" ? "USB" : (v == "wifi" ? "ELM327 Wi-Fi" : "ELM327 Bluetooth"));
    emit carDataChanged();
}

void AppLauncher::setObdUsb(const QString &kind)
{
    const QString v = kind == "esp32" ? "esp32" : "std";
    if (v == m_obdUsb)
        return;
    m_obdUsb = v;
    save();
    qInfo("Apps: USB adapter %s", v == "esp32" ? "ESP32 + ELM327" : "standard OBD USB");
    emit carDataChanged();
}

QString AppLauncher::shapeFor(const QString &pkg) const
{
    // landscape (the box's own shape) unless set to portrait for this app
    return m_shapes.value(pkg).toString() == QLatin1String("portrait") ? QStringLiteral("portrait") : QStringLiteral("fill");
}

QVariantMap AppLauncher::viewFor(const QString &pkg) const
{
    const QVariantMap v = m_views.value(pkg).toMap();
    return { { "zoom", v.value("zoom", 1.0) }, { "x", v.value("x", 0.0) }, { "y", v.value("y", 0.0) } };
}

void AppLauncher::applyView(const QString &pkg)
{
#ifdef Q_OS_ANDROID
    const QVariantMap v = viewFor(pkg);
    QJniObject::callStaticMethod<void>(kWindowClass, "setView", "(FFF)V", jfloat(v.value("zoom").toDouble()),
                                       jfloat(v.value("x").toDouble()), jfloat(v.value("y").toDouble()));
#else
    Q_UNUSED(pkg)
#endif
}

void AppLauncher::setBoxView(double zoom, double x, double y)
{
    const QString pkg = m_box.value("pkg").toString();
    if (pkg.isEmpty())
        return;
    zoom = qBound(1.0, zoom, 2.5); x = qBound(-1.0, x, 1.0); y = qBound(-1.0, y, 1.0);
    if (qFuzzyCompare(zoom, 1.0) && qFuzzyIsNull(x) && qFuzzyIsNull(y))
        m_views.remove(pkg);
    else
        m_views.insert(pkg, QVariantMap{ { "zoom", zoom }, { "x", x }, { "y", y } });
    applyView(pkg);
    save();
    emit boxAppChanged();
}

void AppLauncher::pushRecent(const QVariantMap &app)
{
    const QString pkg = app.value("pkg").toString();
    for (int i = m_recent.size() - 1; i >= 0; --i)
        if (m_recent[i].toMap().value("pkg").toString() == pkg) m_recent.removeAt(i);
    m_recent.prepend(QVariantMap{ { "pkg", pkg }, { "cls", app.value("cls") }, { "label", app.value("label") } });
    while (m_recent.size() > 12) m_recent.removeLast();
}

QVariantList AppLauncher::recentApps() const
{
    QVariantList out;
    for (const QVariant &v : m_recent) {           // with the icon as it is now (the icon files are rewritten on refresh)
        const QVariantMap a = appByPkg(v.toMap().value("pkg").toString());
        out << (a.isEmpty() ? v : QVariant(a));
    }
    return out;
}

QVariantMap AppLauncher::appByPkg(const QString &pkg) const
{
    for (const QVariant &v : m_apps)
        if (v.toMap().value("pkg").toString() == pkg) return v.toMap();
    return {};
}

void AppLauncher::openInBox(const QVariantMap &app)
{
    if (app.value("pkg").toString().isEmpty())
        return;
    if (m_boxes > 0) {
        emit openAppRequested(app);
        return;
    }
    // S3v: no app window in this theme: the app opens full screen (Home brings FDC2 back), and it still counts as
    // a recent app for the app buttons
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString err = QJniObject::callStaticObjectMethod(kJavaClass, "launch",
        "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;IIII)Ljava/lang/String;", ctx.object(),
        QJniObject::fromString(app.value("pkg").toString()).object<jstring>(),
        QJniObject::fromString(app.value("cls").toString()).object<jstring>(), jint(0), jint(0), jint(0), jint(0)).toString();
    qInfo("Apps: open %s full screen (no app window in this theme) %s", qPrintable(app.value("pkg").toString()), err.isEmpty() ? "" : qPrintable(err));
#endif
    pushRecent(app);
    save();
    emit boxAppChanged();
}

void AppLauncher::attachBox(bool on)
{
    m_boxes = qMax(0, m_boxes + (on ? 1 : -1));
    emit hasBoxChanged();
    if (m_boxes > 0)
        return;
    // a moment later (a new theme's window can arrive just after the old one went): still none, so the old
    // window's picture and its cut-out shape go, and Settings pages open full screen
    QTimer::singleShot(500, this, [this]() {
        if (m_boxes > 0)
            return;
        m_bw = m_bh = 0;
#ifdef Q_OS_ANDROID
        QJniObject::callStaticMethod<void>(kWindowClass, "setMask", "(Ljava/lang/String;)V", QJniObject::fromString(QString()).object<jstring>());
        QJniObject::callStaticMethod<void>(kWindowClass, "close", "()V");
#endif
        qInfo("Apps: this theme has no app window: Settings and apps open full screen");
    });
}

void AppLauncher::closeAll()
{
    QStringList pkgs;
    for (const QVariant &v : m_recent) pkgs << v.toMap().value("pkg").toString();
    if (!m_box.value("pkg").toString().isEmpty()) pkgs << m_box.value("pkg").toString();
    pkgs.removeDuplicates();
    pkgs.removeAll(QString());
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "stopApps", "(Ljava/lang/String;)V",
                                       QJniObject::fromString(pkgs.join('\n')).object<jstring>());
#endif
    qInfo("Apps: close all (%s)", qPrintable(pkgs.join(' ')));
    m_recent.clear();
    m_prev.clear();
    m_box.clear();
    save();
    emit boxAppChanged();
    if (m_boxes > 0)
        emit navRequested(QStringLiteral("home"));         // the app list, ready for the next one
}

void AppLauncher::setFavourite(const QString &itemId, int slot, const QVariantMap &app)
{
    if (itemId.isEmpty() || slot < 0 || slot > 30)
        return;
    QVariantList l = m_favs.value(itemId).toList();
    while (l.size() <= slot) l << QVariantMap();
    l[slot] = QVariantMap{ { "pkg", app.value("pkg") }, { "cls", app.value("cls") }, { "label", app.value("label") } };
    m_favs.insert(itemId, l);
    save();
    emit favouritesChanged();
}

void AppLauncher::removeFavourite(const QString &itemId, int slot)
{
    QVariantList l = m_favs.value(itemId).toList();
    if (slot < 0 || slot >= l.size())
        return;
    l[slot] = QVariantMap();
    m_favs.insert(itemId, l);
    save();
    emit favouritesChanged();
}

void AppLauncher::setBoxShape(const QString &shape)
{
    const QString pkg = m_box.value("pkg").toString();
    const QString v = shape == "portrait" ? shape : QStringLiteral("fill");
    if (pkg.isEmpty() || v == shapeFor(pkg))
        return;
    m_shapes.insert(pkg, v);
    save();
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setShape", "(Ljava/lang/String;)V", QJniObject::fromString(v).object<jstring>());
#endif
    qInfo("Apps: %s shown %s", qPrintable(pkg), qPrintable(v));
    emit boxAppChanged();
}

QVariantList AppLauncher::obdDevices()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString json = QJniObject::callStaticObjectMethod("com/fdc2/cluster/ObdLink", "paired",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
    return QJsonDocument::fromJson(json.toUtf8()).array().toVariantList();
#else
    return {};
#endif
}

void AppLauncher::setObdDevice(const QString &address, const QString &name)
{
    if (address == m_obdDev && name == m_obdDevName)
        return;
    m_obdDev = address;
    m_obdDevName = name;
    save();
    emit carDataChanged();
}

// ---- S3v: the OBD setup wizard ----
QString AppLauncher::obdBtState() const
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    return QJniObject::callStaticObjectMethod(kObdLinkClass, "btState", "(Landroid/content/Context;)Ljava/lang/String;",
                                              ctx.object()).toString();
#else
    return qEnvironmentVariable("FDC2_FAKE_BT", "on");      // desktop test only: none, noaccess, off, on
#endif
}

void AppLauncher::obdRequestAccess()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kObdLinkClass, "requestAccess", "(Landroid/content/Context;)V", ctx.object());
#endif
}

void AppLauncher::obdBluetoothOn()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kObdLinkClass, "askBluetoothOn", "(Landroid/content/Context;)V", ctx.object());
#endif
}

QString AppLauncher::obdScan()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString e = QJniObject::callStaticObjectMethod(kObdLinkClass, "scan", "(Landroid/content/Context;)Ljava/lang/String;",
                                                         ctx.object()).toString();
    qInfo("Apps: OBD adapter search %s", e.isEmpty() ? "started" : qPrintable(e));
    return e;
#else
    m_fakeScanEnds = QDateTime::currentMSecsSinceEpoch() + 4000;
    return QString();
#endif
}

void AppLauncher::obdStopScan()
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kObdLinkClass, "stopScan", "(Landroid/content/Context;)V", ctx.object());
#else
    m_fakeScanEnds = 0;
#endif
}

int AppLauncher::obdScanLeft() const
{
#ifdef Q_OS_ANDROID
    return QJniObject::callStaticMethod<jint>(kObdLinkClass, "scanLeft", "()I");
#else
    return int(qMax<qint64>(0, m_fakeScanEnds - QDateTime::currentMSecsSinceEpoch()) / 1000);
#endif
}

QVariantList AppLauncher::obdFound() const
{
#ifdef Q_OS_ANDROID
    const QString json = QJniObject::callStaticObjectMethod(kObdLinkClass, "found", "()Ljava/lang/String;").toString();
    return QJsonDocument::fromJson(json.toUtf8()).array().toVariantList();
#else
    // desktop test only: FDC2_FAKE_OBD_FOUND = a JSON list like the Android one
    return QJsonDocument::fromJson(qgetenv("FDC2_FAKE_OBD_FOUND")).array().toVariantList();
#endif
}

void AppLauncher::setObdWifi(const QString &hostPort)
{
    if (hostPort == m_obdWifi)
        return;
    m_obdWifi = hostPort.trimmed();
    save();
    emit carDataChanged();
}

void AppLauncher::refreshVolume()
{
#ifdef Q_OS_ANDROID
    // asked on the side: Android can take its time, and the menu must not wait for it
    if (m_volAsked.exchange(true)) return;
    m_worker.start([this] {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        const QString s = QJniObject::callStaticObjectMethod(kJavaClass, "volumeInfo", "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
        m_volAsked = false;
        QMetaObject::invokeMethod(this, [this, s] { showVolume(s); }, Qt::QueuedConnection);
    });
#else
    emit volumeChanged();
#endif
}

void AppLauncher::showVolume(const QString &info)
{
    const QStringList v = info.split(',');
    if (v.size() != 3) return;
    const int level = v[0].toInt(), max = qMax(1, v[1].toInt());
    const bool muted = v[2] == QLatin1String("1");
    if (level == m_vol && max == m_volMax && muted == m_volMuted) return;
    m_vol = level; m_volMax = max; m_volMuted = muted;
    emit volumeChanged();
}

void AppLauncher::setVolumeLevel(int level)
{
    Pauses::In in("setting the volume");
#ifdef Q_OS_ANDROID
    if (level >= 0) { m_vol = qBound(0, level, m_volMax); m_volMuted = false; emit volumeChanged(); }      // shown at once
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticObjectMethod(kJavaClass, "setVolume", "(Landroid/content/Context;I)Ljava/lang/String;",
                                       ctx.object(), jint(level));
#else
    if (level < 0) m_volMuted = !m_volMuted;
    else { m_vol = qBound(0, level, m_volMax); m_volMuted = false; }
#endif
    refreshVolume();
}

void AppLauncher::nudgeVolume(int dir)
{
    refreshVolume();
    setVolumeLevel(qBound(0, m_vol + (dir > 0 ? 1 : -1), m_volMax));
}

void AppLauncher::setVolumePercent(int percent)
{
    refreshVolume();
    setVolumeLevel(qRound(qBound(0, percent, 100) * m_volMax / 100.0));
}

void AppLauncher::toggleVolumeMute()
{
    setVolumeLevel(-1);
}

QString AppLauncher::openSoundSettings()
{
#ifdef Q_OS_ANDROID
    if (settingsInWindow("android.settings.SOUND_SETTINGS"))
        return QString();
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    return QJniObject::callStaticObjectMethod(kJavaClass, "openSoundSettings",
        "(Landroid/content/Context;IIII)Ljava/lang/String;", ctx.object(),
        jint(m_bx), jint(m_by), jint(m_bx + m_bw), jint(m_by + m_bh)).toString();
#else
    return QStringLiteral("only on Android");
#endif
}

void AppLauncher::updateInline()
{
    Pauses::In in("the app window's state");
    QString st = QStringLiteral("unavailable"), err, hs;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    st = QJniObject::callStaticObjectMethod(kWindowClass, "state", "(Landroid/content/Context;)Ljava/lang/String;",
                                            ctx.object()).toString();
    err = QJniObject::callStaticObjectMethod(kWindowClass, "lastError", "()Ljava/lang/String;").toString();
    hs = QJniObject::callStaticObjectMethod(kStarterClass, "status", "()Ljava/lang/String;").toString();
#else
    if (qEnvironmentVariableIsSet("FDC2_FAKE_INLINE"))         // desktop test only
        st = qEnvironmentVariable("FDC2_FAKE_INLINE");
    hs = qEnvironmentVariable("FDC2_FAKE_HELPER_STATUS");
#endif
#ifdef Q_OS_ANDROID
    const bool act = QJniObject::callStaticMethod<jboolean>(kWindowClass, "active", "()Z");
    emit boxTasksRead(QJniObject::callStaticMethod<jint>(kWindowClass, "boxTasks", "()I"));
    boxShows(QJniObject::callStaticObjectMethod(kWindowClass, "boxTop", "()Ljava/lang/String;").toString());
    const QString notes = QJniObject::callStaticObjectMethod(kWindowClass, "notes", "()Ljava/lang/String;").toString();
#else
    const QString notes = qEnvironmentVariable("FDC2_FAKE_NOTES");
#endif
    if (notes != m_notes) { m_notes = notes; emit inlineChanged(); }
#ifdef Q_OS_ANDROID
#else
    const bool act = qEnvironmentVariableIsSet("FDC2_FAKE_BOX");
#endif
    if (act != m_boxActive) { m_boxActive = act; emit boxActiveChanged(); }
    if (st != m_inline || err != m_inlineError || hs != m_helperStatus) {
        if (st != m_inline) qInfo("Apps: inside the window: %s", qPrintable(st));
        m_inline = st;
        m_inlineError = err;
        m_helperStatus = hs;
        emit inlineChanged();
    }
}

void AppLauncher::setHomeSkip(bool on)
{
    if (on == m_homeSkip)
        return;
    m_homeSkip = on;
    save();
#ifdef Q_OS_ANDROID
    tellWantHome(!on);
#endif
    emit inlineChanged();
}

QString AppLauncher::startHelper()
{
#ifdef Q_OS_ANDROID
    tellWantHome(!m_homeSkip);
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kStarterClass, "start", "(Landroid/content/Context;)V", ctx.object());
    updateInline();
    return QString();
#else
    return QStringLiteral("only on Android");
#endif
}

QString AppLauncher::pairHelper()
{
#ifdef Q_OS_ANDROID
    tellWantHome(!m_homeSkip);
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString err = QJniObject::callStaticObjectMethod(kStarterClass, "beginPairing",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
    updateInline();
    return err;
#else
    return QStringLiteral("only on Android");
#endif
}

QString AppLauncher::helperScript() const
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    return QJniObject::callStaticObjectMethod(kStarterClass, "scriptPath",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
#else
    return QStringLiteral("/sdcard/Android/data/com.fdc2.cluster/files/fdc2-helper.sh");
#endif
}

void AppLauncher::setAppScale(int percent)
{
    percent = qBound(40, percent, 150);
    if (percent == m_appScale)
        return;
    m_appScale = percent;
    save();
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setScale", "(I)V", jint(m_appScale));
#endif
    qInfo("Apps: app size %d%%", m_appScale);
    emit appScaleChanged();
}

QVariantMap AppLauncher::setupCheck() const
{
    QVariantMap m;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString r = QJniObject::callStaticObjectMethod(kStarterClass, "setupState",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
    static QString last;
    if (r != last) { qInfo("Apps: setup check (developer, Wi-Fi, notification): %s", qPrintable(r)); last = r; }
    if (r.isEmpty()) {          // the check itself failed: don't hold the wizard on a step it can't see
        m["dev"] = true; m["wifi"] = true; m["notify"] = true; m["home"] = true; m["pad"] = false;
        return m;
    }
    const QStringList f = r.split(',');
    m["dev"] = f.value(0) == "1";
    m["wifi"] = f.value(1) == "1";
    m["notify"] = f.value(2) == "1";
    m["home"] = f.value(3) != "0";
    m["pad"] = f.value(4) == "1";
#else
    // desktop test only: FDC2_FAKE_SETUP="dev,wifi,notify,home,pad", for example "1,0,1,0,0"
    const QStringList f = qEnvironmentVariable("FDC2_FAKE_SETUP", "0,0,0,1,0").split(',');
    m["dev"] = f.value(0) == "1";
    m["wifi"] = f.value(1) == "1";
    m["notify"] = f.value(2) == "1";
    m["home"] = f.value(3) != "0";
    m["pad"] = f.value(4) == "1";
#endif
    return m;
}

bool AppLauncher::menusTurn() const
{
    if (m_menusTurn >= 0) return m_menusTurn == 1;
#ifdef Q_OS_ANDROID
    static int phone = -1;
    if (phone < 0) {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        phone = QJniObject::callStaticMethod<jboolean>("com/fdc2/cluster/Turn", "phone", "(Landroid/content/Context;)Z", ctx.object()) ? 1 : 0;
    }
    return phone == 1;
#else
    return qEnvironmentVariableIsSet("FDC2_FAKE_TURN");         // desktop test only
#endif
}

void AppLauncher::setMenusTurn(bool on)
{
    if (on == menusTurn()) return;
    m_menusTurn = on ? 1 : 0;
    save();
    updateTurn();
    emit turnChanged();
}

void AppLauncher::updateTurn()
{
    Pauses::In in("which way up the device is");
    int t = 0;
    qreal cut = 0;
    if (menusTurn()) {
#ifdef Q_OS_ANDROID
        static bool listening = false;
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        if (!listening) {
            listening = true;
            auto listen = [](Qt::ApplicationState s) {
                QJniObject c = QNativeInterface::QAndroidApplication::context();
                QJniObject::callStaticMethod<void>("com/fdc2/cluster/Turn", "listen", "(Landroid/content/Context;Z)V", c.object(),
                                                   jboolean(s == Qt::ApplicationActive));
            };
            connect(qApp, &QGuiApplication::applicationStateChanged, this, listen);
            listen(QGuiApplication::applicationState());
        }
        t = QJniObject::callStaticMethod<jint>("com/fdc2/cluster/Turn", "now", "(Landroid/content/Context;)I", ctx.object());
        if (t != 0)
            cut = QJniObject::callStaticMethod<jint>("com/fdc2/cluster/Turn", "cutOut", "(Landroid/content/Context;)I", ctx.object())
                  / qMax(1.0, qApp->devicePixelRatio());
#else
        t = qEnvironmentVariableIntValue("FDC2_FAKE_TURN");     // desktop test only: 0, 90 or 270
#endif
    }
    if (t == m_turn && qFuzzyCompare(cut + 1, m_cutOut + 1)) return;
    m_turn = t;
    m_cutOut = cut;
    emit turnChanged();
}

void AppLauncher::letWindowTurn(bool on)
{
    on = on && menusTurn();
    if (on == m_windowFree) return;
    m_windowFree = on;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>("com/fdc2/cluster/Turn", "window", "(Landroid/content/Context;Z)V", ctx.object(), jboolean(on));
#endif
}

QVariantList AppLauncher::permissions() const
{
    QString s;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    s = QJniObject::callStaticObjectMethod("com/fdc2/cluster/Permissions", "state",
        "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
#else
    for (const char *id : { "near", "notify", "mic", "over", "music" })      // desktop test only: allowed once asked for
        s += QStringLiteral("%1:%2,").arg(QLatin1String(id)).arg(m_fakePerms.contains(QLatin1String(id)) ? 1 : 0);
#endif
    QVariantList out;
    for (const QString &p : s.split(',', Qt::SkipEmptyParts))
        out << QVariantMap{ { "id", p.section(':', 0, 0) }, { "ok", p.section(':', 1, 1) == QLatin1String("1") } };
    return out;
}

void AppLauncher::askPermission(const QString &id)
{
    qInfo("Apps: ask for %s", qPrintable(id));
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>("com/fdc2/cluster/Permissions", "ask", "(Landroid/content/Context;Ljava/lang/String;)V",
        ctx.object(), QJniObject::fromString(id).object<jstring>());
#else
    if (id == QLatin1String("popups")) m_fakePerms << "near" << "notify";       // the microphone is "refused"
    else m_fakePerms << id;
#endif
}

void AppLauncher::openSetting(const QString &what)
{
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kStarterClass, "openSetting", "(Landroid/content/Context;Ljava/lang/String;)V",
        ctx.object(), QJniObject::fromString(what).object<jstring>());
#else
    Q_UNUSED(what)
#endif
}

QString AppLauncher::navigate(const QString &what)
{
    qInfo("Apps: theme button %s", qPrintable(what));
    if (what == "exit")
        return exitToHeadUnit();
    if (m_boxes > 0) {                            // the app window handles it (its list, the previous app ...)
        emit navRequested(what);
        return QString();
    }
    if (what == "back")
        return sendBack() ? QString() : QStringLiteral("Back needs the app window: Menu > Apps");
    return QStringLiteral("This theme has no app window");
}

bool AppLauncher::sendBack()
{
#ifdef Q_OS_ANDROID
    return QJniObject::callStaticMethod<jboolean>(kWindowClass, "back", "()Z");
#else
    return false;
#endif
}

void AppLauncher::setInlineVisible(bool on)
{
    if (on != m_boxOn) { m_boxOn = on; emit boxActiveChanged(); }
    Pauses::In in("showing the app window");
#ifdef Q_OS_ANDROID
    if (m_inlineUsed)
        QJniObject::callStaticMethod<void>(kWindowClass, "setVisible", "(Z)V", jboolean(on));
#else
    if (!on) QTimer::singleShot(40, this, [this] { emit devicePressed(QStringLiteral("hidden")); });     // as Android answers
#endif
}

// ---- the app window's shape (AppBox.qml) ----
QString AppLauncher::maskPath() const
{
    return QFileInfo(m_file).absolutePath() + QStringLiteral("/appwindow_mask.png");
}

void AppLauncher::setCutPicture(const QString &path)
{
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setCutPicture", "(Ljava/lang/String;)V", QJniObject::fromString(path).object<jstring>());
#else
    qInfo("Apps: the menu button's shape %s", qPrintable(path));
#endif
}

void AppLauncher::setCut(int x, int y, int w, int h, int k)
{
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setCut", "(IIIII)V", jint(x), jint(y), jint(w), jint(h), jint(k));
#else
    qInfo("Apps: the menu button's place %d,%d %dx%d", x, y, w, h);
#endif
}

bool AppLauncher::maskShows(double x, double y) const
{
    if (m_maskImg.isNull()) return true;
    const int px = qBound(0, int(x * m_maskImg.width()), m_maskImg.width() - 1), py = qBound(0, int(y * m_maskImg.height()), m_maskImg.height() - 1);
    return qAlpha(m_maskImg.pixel(px, py)) >= 110;                     // as MaskFrame in AppWindow.java
}

void AppLauncher::setMask(const QString &path)
{
    m_maskImg = path.isEmpty() ? QImage() : QImage(path);
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "setMask", "(Ljava/lang/String;)V",
                                       QJniObject::fromString(path).object<jstring>());
#else
    Q_UNUSED(path)
#endif
}

// S3k: the theme's Full screen button: the app in the window moves onto the whole screen. Coming back to FDC2
// (AppBox.qml) puts it back in the window.
QString AppLauncher::fullScreen()
{
#ifdef Q_OS_ANDROID
    const QString pkg = m_box.value("pkg").toString(), cls = m_box.value("cls").toString();
    if (pkg.isEmpty())
        return QStringLiteral("no app in the window");
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QString err = QJniObject::callStaticObjectMethod(kWindowClass, "fullScreen",
        "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;", ctx.object(),
        QJniObject::fromString(pkg).object<jstring>(), QJniObject::fromString(cls).object<jstring>()).toString();
    qInfo("Apps: full screen %s %s", qPrintable(pkg), err.isEmpty() ? "ok" : qPrintable(err));
    return err;
#else
    return QStringLiteral("only on Android");
#endif
}

// FDC2 is back after Full screen: the screen turns as it did before
void AppLauncher::restoreRotation()
{
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kWindowClass, "restoreRotation", "()V");
#endif
}
