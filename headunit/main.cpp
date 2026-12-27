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
#include <QQmlContext>
#include <QUrl>
#include <QQuickWindow>
#include <QElapsedTimer>
#include <QFile>
#include <QQmlPropertyMap>
#include <QtQml/qqmlextensionplugin.h>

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
    engine.rootContext()->setContextProperty(QStringLiteral("Startup"), startup);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    const qint64 setupMs = startClock.elapsed();
    engine.load(QUrl(QStringLiteral("qrc:/FDC2/Main.qml")));
    const qint64 loadMs = startClock.elapsed() - setupMs;
    if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0))) {
        core.load().watch(w);
        core.pauses().watch(w);
        // S3r: coming back to FDC2 is quick: its pictures and drawing stay ready while another app is in front
        w->setPersistentGraphics(true);
        w->setPersistentSceneGraph(true);
        auto shown = std::make_shared<bool>(false);
        QObject::connect(w, &QQuickWindow::frameSwapped, &app, [=, &startClock, &core]() {
            if (*shown) return;
            *shown = true;
            const qint64 firstMs = startClock.elapsed() - setupMs - loadMs;
            const QString t = QStringLiteral("%1 s (loading the app %2 s, set-up %3 s, theme %4 s, first picture %5 s)")
                .arg((beforeMain + startClock.elapsed()) / 1000.0, 0, 'f', 1).arg(beforeMain / 1000.0, 0, 'f', 1)
                .arg(setupMs / 1000.0, 0, 'f', 1).arg(loadMs / 1000.0, 0, 'f', 1).arg(firstMs / 1000.0, 0, 'f', 1);
            startup->insert(QStringLiteral("text"), t);
            qInfo("Startup: %s", qPrintable(t));
            core.startGuard()->onScreen();
#ifdef Q_OS_ANDROID
            QNativeInterface::QAndroidApplication::hideSplashScreen(250);      // the logo goes once FDC2 has drawn
#endif
        }, Qt::QueuedConnection);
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
