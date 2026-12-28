// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// FDC2 head unit: the in-car app. Theme editing is switched off here (EditorEnabled = false);
// themes are designed in the FDC2 Studio and copied in by USB.
#include <QGuiApplication>
#include <memory>
#ifdef Q_OS_ANDROID
#include <QtCore/qcoreapplication_platform.h>
#endif
#include "appfont.h"
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QTimer>
#include <QUrl>
#include <QQuickWindow>
#include <QElapsedTimer>
#include <QFile>
#include <QQmlPropertyMap>
#include <QtQml/qqmlextensionplugin.h>

#include "config.h"
#include "fdc2core.h"
#include "loadmeter.h"
#include "pauses.h"
#include "startguard.h"

Q_IMPORT_QML_PLUGIN(FDC2Plugin)

// How long this process has been running (ms), from Linux's own count: covers the time before main() too (Android
// starting the app, loading its libraries), which a timer started in main() would miss. -1 = can't tell.
static qint64 processAgeMs()
{
    QFile st(QStringLiteral("/proc/self/stat")), up(QStringLiteral("/proc/uptime"));
    if (!st.open(QIODevice::ReadOnly) || !up.open(QIODevice::ReadOnly))
        return -1;
    const QByteArray s = st.readAll();
    const QList<QByteArray> f = s.mid(s.lastIndexOf(')') + 2).split(' ');      // after "(name) "
    if (f.size() < 20)
        return -1;
    const double startS = f.at(19).toDouble() / 100.0;                          // field 22: start time, 1/100 s since boot
    const double nowS = up.readAll().split(' ').value(0).toDouble();
    return qint64((nowS - startS) * 1000.0);
}

int main(int argc, char *argv[])
{
    QElapsedTimer startClock;
    startClock.start();
    QGuiApplication app(argc, argv);
    const qint64 beforeMain = qMax<qint64>(0, processAgeMs());
    app.setApplicationName("fdc2-headunit");
    fdc2InstallAppFont(app);                       // plugin trial: same typeface as the car

    FDC2Options opt = fdc2ParseOptions(app);
    opt.startGuard = true;
    FDC2Core core(opt);

    QQmlApplicationEngine engine;
    core.publish(engine.rootContext(), false);
    // S3r: how long the last start took, for Menu > Settings (finding what is slow on a head unit)
    auto *startup = new QQmlPropertyMap(&app);
    startup->insert(QStringLiteral("text"), QString());
    startup->insert(QStringLiteral("done"), false);         // HeadUnitScreen: every item of the theme is up
    engine.rootContext()->setContextProperty(QStringLiteral("Startup"), startup);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    // Two steps, so something is up as early as can be: the window with a dim picture of how it looked last time (Main.qml), and once
    // that is on the screen the screen itself. The steps are timed apart, which tells what is slow on a head unit:
    //   reading  = loading the program's screens (slow only if they had to be prepared on the device: they are built in ready-made)
    //   screen   = making the screen itself; theme = its dials and other items, one after another
    const qint64 setupMs = startClock.elapsed();
    engine.load(QUrl(QStringLiteral("qrc:/FDC2/Main.qml")));
    const qint64 windowMs = startClock.elapsed() - setupMs;
    if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0))) {
        const QString look = core.config().dataDir() + QStringLiteral("/last_look.png");
        if (QFile::exists(look))
            w->setProperty("lastLook", QUrl::fromLocalFile(look).toString());
        core.load().watch(w);
        core.pauses().watch(w);
        // S3r: coming back to FDC2 is quick: its pictures and drawing stay ready while another app is in front
        w->setPersistentGraphics(true);
        w->setPersistentSceneGraph(true);
        struct Steps { int at = 0; qint64 first = 0, read = 0, build = 0; };
        auto st = std::make_shared<Steps>();
        auto build = [=, &startClock, &engine, &app] {
            if (st->at != 0) return;
            st->at = 1;
            st->first = startClock.elapsed();
            auto *part = new QQmlComponent(&engine, QUrl(QStringLiteral("qrc:/FDC2/HeadUnitScreen.qml")), &app);
            st->read = startClock.elapsed() - st->first;
            if (part->isError())
                for (const QQmlError &e : part->errors()) qWarning("%s", qPrintable(e.toString()));
            w->setProperty("screenPart", QVariant::fromValue(part));
            st->build = startClock.elapsed() - st->first - st->read;
            if (!w->property("ready").toBool()) { QCoreApplication::exit(1); return; }
            st->at = 2;
        };
        QObject::connect(w, &QQuickWindow::frameSwapped, &app, [=, &core]() {
            if (st->at == 0) {
#ifdef Q_OS_ANDROID
                QNativeInterface::QAndroidApplication::hideSplashScreen(150);      // the logo goes once FDC2 has drawn
#endif
                QTimer::singleShot(0, w, build);
                return;
            }
            if (st->at != 2) return;
            st->at = 3;
            core.startGuard()->onScreen();
        }, Qt::QueuedConnection);
        QObject::connect(startup, &QQmlPropertyMap::valueChanged, &app, [=, &startClock](const QString &key) {
            if (key != QLatin1String("done")) return;
            auto s = [](qint64 ms) { return QString::number(ms / 1000.0, 'f', 1); };
            const qint64 all = startClock.elapsed();
            const QString t = QStringLiteral("%1 s, something on the screen after %2 s (loading the app %3, set-up %4, window %5, reading %6, screen %7, theme %8)")
                .arg(s(beforeMain + all), s(beforeMain + st->first), s(beforeMain), s(setupMs), s(windowMs), s(st->read), s(st->build), s(all - st->first - st->read - st->build));
            startup->insert(QStringLiteral("text"), t);
            qInfo("Startup: %s", qPrintable(t));
        });
        // a screen that is off or covered draws nothing: go on without the first picture
        QTimer::singleShot(2500, w, build);
    }
#ifdef Q_OS_ANDROID
    // Android: the whole screen, the camera cut-out and the bars' places included. Qt (6.9 on) keeps a window out of
    // those "safe area" edges unless it is told otherwise, which left a black strip on the camera side and put the
    // app window's picture off by the same amount.
    if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0))) {
#if QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
        w->setFlag(Qt::ExpandedClientAreaHint, true);
#endif
        w->showFullScreen();
    }
#endif
    return app.exec();
}
