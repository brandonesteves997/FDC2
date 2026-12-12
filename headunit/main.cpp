// E85 head unit: the in-car app. Theme editing is switched off here (EditorEnabled = false);
// themes are designed in the Theme Studio and copied in by USB.
#include <QGuiApplication>
#include "appfont.h"
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>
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
    return app.exec();
}
