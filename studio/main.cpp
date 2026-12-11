// E85 Theme Studio: the theme design app (phase S0: an empty window that proves the shared library links).
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
#include <QtQml/qqmlextensionplugin.h>

#include "e85core.h"

Q_IMPORT_QML_PLUGIN(E85Plugin)

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName("e85-studio");

    E85Core core(e85ParseOptions(app));

    QQmlApplicationEngine engine;
    core.publish(engine.rootContext(), true);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/E85Studio/StudioMain.qml")));
    return app.exec();
}
