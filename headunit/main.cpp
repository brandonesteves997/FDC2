// E85 head unit: the in-car app. Theme editing is switched off here (EditorEnabled = false);
// themes are designed in the FDC2 Studio and copied in by USB.
#include <QGuiApplication>
#include "appfont.h"
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
#include <QQuickWindow>
#include <QtQml/qqmlextensionplugin.h>

#include "e85core.h"

Q_IMPORT_QML_PLUGIN(E85Plugin)

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName("e85-headunit");
    e85InstallAppFont(app);                       // plugin trial: same typeface as the car

    E85Core core(e85ParseOptions(app));

    QQmlApplicationEngine engine;
    core.publish(engine.rootContext(), false);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/E85/Main.qml")));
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
