// E85 Theme Studio: the theme design app.
// Phase S1: canvas at the true shape of the chosen screen profile, screen picker and new profiles,
// Fit / Real size, Car setting, theme package v2 open / save, converter for old themes, export to a
// USB folder, undo / redo and autosave.
//
// Folders:
//   Studio data (--data, default ~/e85os/studio-data): its own config.json, library/, autosave/, layouts/
//   Head Unit data (--hu-data, default /data or ~/e85os/dev-data): where the old themes are read from
//   Themes folder (colour presets and graphics): the same one the Head Unit uses, unless --themes is given
//
// Command-line tools (no window; run with QT_QPA_PLATFORM=offscreen if there is no display):
//   --convert-to DIR             convert every old theme from the Head Unit data folder into DIR
//   --check-theme FILE           print what a .e85theme holds; exit code 1 if the Head Unit cannot use it
//   --install-theme FILE --install-data DIR   unpack FILE exactly as the Head Unit's USB import does
//   --canvas-test FILE           S2: show FILE on the canvas and read it back (day and night); exit 1 if anything drifts
//   --new-theme FILE             S2: write an empty new theme to FILE (what Library > New theme makes)
#include <QCommandLineParser>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTextStream>
#include <QUrl>
#include <QtQml/qqmlextensionplugin.h>

#include "config.h"
#include "e85core.h"
#include "layoutmanager.h"
#include "screenprofiles.h"
#include "thememanager.h"
#include "studiobackend.h"
#include "themepackage.h"

Q_IMPORT_QML_PLUGIN(E85Plugin)

namespace {
QString headUnitThemesDir(const QString &huData)
{
    QFile f(huData + "/config.json");
    if (f.open(QIODevice::ReadOnly)) {
        const QString p = QJsonDocument::fromJson(f.readAll()).object().value("themes_path").toString().trimmed();
        if (!p.isEmpty())
            return p;
    }
    return huData + "/themes";
}

int checkTheme(const QString &path)
{
    QTextStream out(stdout);
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        out << "FAIL " << path << ": " << err << Qt::endl;
        return 1;
    }
    out << "Theme:        " << d.name() << Qt::endl
        << "Format:       " << d.manifest.value("format_version").toInt() << Qt::endl
        << "Designed for: " << d.manifest.value("designed_for").toString() << Qt::endl
        << "Car:          " << d.manifest.value("vehicle").toString() << Qt::endl
        << "Items:        " << d.layout.value("items").toArray().size() << Qt::endl
        << "Night colours:" << (d.palettes.value("night").isObject() ? " yes" : " MISSING") << Qt::endl
        << "Other files:  " << d.files.keys().join(", ") << Qt::endl;
    out << "Mode:         " << (ThemePackage::themeMode(d) == QLatin1String("cluster") ? "Cluster" : "Head unit") << Qt::endl;
    if (ThemePackage::themeMode(d) == QLatin1String("cluster"))
        for (const QString &s : ThemePackage::clusterMissing(d))
            out << "CLUSTER MODE NEEDS: " << s << " (the Studio will not save it)" << Qt::endl;
    const QStringList p = ThemePackage::problems(d);
    for (const QString &s : p)
        out << "PROBLEM: " << s << Qt::endl;
    out << (p.isEmpty() ? "OK" : "FAIL") << Qt::endl;
    return p.isEmpty() ? 0 : 1;
}

int installTheme(const QString &path, const QString &dataDir)
{
    QTextStream out(stdout);
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        out << "FAIL: " << err << Qt::endl;
        return 1;
    }
    const QString key = "pkg_" + ThemePackage::slug(d.id().isEmpty() ? d.name() : d.id());
    if (!ThemePackage::install(d, key, dataDir + "/layouts", dataDir + "/themes", &err)) {
        out << "FAIL: " << err << Qt::endl;
        return 1;
    }
    out << "Installed as " << dataDir << "/layouts/" << key << ".json" << Qt::endl;
    return 0;
}
} // namespace

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName("e85-studio");

    QCommandLineParser parser;
    QCommandLineOption huOpt("hu-data", "Head Unit data folder to read old themes from (default /data or ~/e85os/dev-data).", "dir");
    QCommandLineOption convOpt("convert-to", "Convert every old theme into this folder, then exit.", "dir");
    QCommandLineOption checkOpt("check-theme", "Check a .e85theme file, then exit.", "file");
    QCommandLineOption instOpt("install-theme", "Unpack a .e85theme like the Head Unit's USB import, then exit.", "file");
    QCommandLineOption instDataOpt("install-data", "Data folder for --install-theme.", "dir");
    parser.addOption(huOpt);
    parser.addOption(convOpt);
    parser.addOption(checkOpt);
    parser.addOption(instOpt);
    parser.addOption(instDataOpt);
    QCommandLineOption canvasOpt("canvas-test", "Show a .e85theme on the canvas, read it back and check nothing drifts, then exit.", "file");
    QCommandLineOption newOpt("new-theme", "Write an empty new theme to this file, then exit.", "file");
    parser.addOption(canvasOpt);
    parser.addOption(newOpt);
    E85Options opt = e85ParseOptions(app, &parser);

    if (parser.isSet(checkOpt))
        return checkTheme(parser.value(checkOpt));
    if (parser.isSet(instOpt)) {
        if (!parser.isSet(instDataOpt)) {
            QTextStream(stderr) << "--install-theme needs --install-data DIR" << Qt::endl;
            return 2;
        }
        return installTheme(parser.value(instOpt), parser.value(instDataOpt));
    }

    QString huData = parser.value(huOpt);
    if (huData.isEmpty())
        huData = QFileInfo::exists("/data/config.json") ? QStringLiteral("/data") : QString(QDir::homePath() + "/e85os/dev-data");
    if (!opt.dataGiven)
        opt.dataDir = QDir::homePath() + "/e85os/studio-data";      // the Studio never changes the Head Unit's own settings
    if (opt.themesDir.isEmpty())
        opt.themesDir = headUnitThemesDir(huData);                     // same colour presets and graphics as the car

    E85Core core(opt);

    if (parser.isSet(canvasOpt))
        return StudioBackend::canvasRoundTrip(core, parser.value(canvasOpt));
    if (parser.isSet(newOpt)) {
        const ThemeDoc d = ThemePackage::newBlank(QStringLiteral("New theme"), core.profiles().get(ScreenProfiles::defaultId()),
                                                  VehicleProfiles::defaultId(), core.theme().presetTheme(QStringLiteral("ember")));
        QString err;
        if (!ThemePackage::write(parser.value(newOpt), d, &err)) {
            QTextStream(stdout) << "FAIL: " << err << Qt::endl;
            return 1;
        }
        QTextStream(stdout) << "Wrote " << parser.value(newOpt) << Qt::endl;
        return 0;
    }

    if (parser.isSet(convOpt)) {
        int n = 0;
        const QString r = StudioBackend::convertFolder(core, huData, parser.value(convOpt), true, &n);
        QTextStream(stdout) << "Old themes from " << huData << "/layouts: " << r << Qt::endl;
        return n > 0 ? 0 : 1;
    }

    StudioBackend studio(core, opt.dataDir, huData);
    QQmlApplicationEngine engine;
    // the shared module "E85" lives at qrc:/E85 (its qmldir lists HeadUnitScreen etc.); Qt 6.4 does not search qrc:/ by itself
    engine.addImportPath(QStringLiteral("qrc:/"));
    core.publish(engine.rootContext(), true);
    engine.rootContext()->setContextProperty("Studio", &studio);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/E85Studio/StudioMain.qml")));
    return app.exec();
}
