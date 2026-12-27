// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
// FDC2 Studio: the theme design app.
// Phase S1: canvas at the true shape of the chosen screen profile, screen picker and new profiles,
// Fit / Real size, Car setting, theme package v2 open / save, converter for old themes, export to a
// USB folder, undo / redo and autosave.
//
// Folders:
//   Studio data (--data, default ~/FDC2-data/studio-data): its own config.json, library/, autosave/, layouts/
//   Head Unit data (--hu-data, default /data or ~/FDC2-data/dev-data): where the old themes are read from
//   Themes folder (colour presets and graphics): the same one the Head Unit uses, unless --themes is given
//
// Command-line tools (no window; run with QT_QPA_PLATFORM=offscreen if there is no display):
//   --convert-to DIR             convert every old theme from the Head Unit data folder into DIR
//   --check-theme FILE           print what a .fdc2theme holds; exit code 1 if the Head Unit cannot use it
//   --install-theme FILE --install-data DIR   unpack FILE exactly as the Head Unit's USB import does
//   --canvas-test FILE           S2: show FILE on the canvas and read it back (day and night); exit 1 if anything drifts
//   --new-theme FILE             S2: write an empty new theme to FILE (what Library > New theme makes)
//   --check-standards FILE       S3: the standards checks that need only the file; exit code 1 if one blocks
//   --drive-test                 S3: play the Redline sweep through the car-data decoder; exit code 1 if it does not arrive
//   --graphics=NAME              how the window is drawn: opengl, d3d11, d3d12, vulkan, or software (no 3D). For a PC where the
//                                window comes up blank; the Windows Start menu has "FDC2 Studio (safe graphics)" for it.
#include <QFontDatabase>
#include <QCommandLineParser>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#ifdef FDC2_HAVE_WIDGETS
#include <QApplication>
#endif
#include "appfont.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTextStream>
#include <QUrl>
#include <QtQml/qqmlextensionplugin.h>
#include <QStandardPaths>
#ifdef Q_OS_WIN
#include <windows.h>
#include <cstdio>
#endif

#include "config.h"
#include "fdc2core.h"
#include "layoutmanager.h"
#include "screenprofiles.h"
#include "thememanager.h"
#include "modeldoc.h"
#include "studiobackend.h"
#include "studiochecks.h"
#include "drivesim.h"
#include "vehiclestate.h"
#include <QTimer>
#include "themepackage.h"

Q_IMPORT_QML_PLUGIN(FDC2Plugin)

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

// S3: the standards checks that need only the theme file (the rendered ones run in the Studio window)
int checkStandards(const QString &path)
{
    QTextStream out(stdout);
    ThemeDoc d;
    QString err;
    if (!ThemePackage::read(path, &d, &err)) {
        out << "FAIL " << path << ": " << err << Qt::endl;
        return 1;
    }
    int blocks = 0;
    for (const QVariant &v : ThemePackage::standardsIssues(d)) {
        const QVariantMap m = v.toMap();
        const QString level = m.value("level").toString();
        blocks += level == QLatin1String("block");
        out << level.toUpper().leftJustified(6) << m.value("check").toString() << ": " << m.value("text").toString() << Qt::endl;
    }
    out << (blocks ? "BLOCKED" : "OK") << Qt::endl;
    return blocks ? 1 : 0;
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
    if (!ThemePackage::install(d, key, dataDir + "/layouts", dataDir, &err)) {
        out << "FAIL: " << err << Qt::endl;
        return 1;
    }
    ThemePackage::installModels(d, FDC2Core::modelsDir(dataDir));
    ThemePackage::installCode(d, FDC2Core::codeDir(dataDir), true);
    out << "Installed as " << dataDir << "/layouts/" << key << ".json" << Qt::endl;
    return 0;
}
} // namespace

#ifdef Q_OS_WIN
// The Windows program is a window app with no console of its own. Started from a terminal it prints there, so its
// messages and the command-line tools (--check-theme ...) can be read; output already redirected is left alone.
static void attachParentConsole()
{
    const HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    if ((out == nullptr || out == INVALID_HANDLE_VALUE) && AttachConsole(ATTACH_PARENT_PROCESS)) {
        FILE *f = nullptr;
        freopen_s(&f, "CONOUT$", "w", stdout);
        freopen_s(&f, "CONOUT$", "w", stderr);
    }
}
#endif

// --graphics=NAME has to be known before the application object exists (Qt reads these settings as it starts)
static void applyGraphicsArgument(int argc, char *argv[])
{
    for (int i = 1; i < argc; ++i) {
        const QByteArray a(argv[i]);
        if (!a.startsWith("--graphics="))
            continue;
        const QByteArray v = a.mid(int(sizeof("--graphics=")) - 1).toLower();
        if (v == "software")
            qputenv("QT_QUICK_BACKEND", "software");      // no Qt Quick 3D with this one: the Z4 widget stays empty
        else if (v == "opengl" || v == "d3d11" || v == "d3d12" || v == "vulkan" || v == "metal")
            qputenv("QSG_RHI_BACKEND", v);
    }
}

int main(int argc, char *argv[])
{
#ifdef Q_OS_WIN
    attachParentConsole();
#endif
    applyGraphicsArgument(argc, argv);
#ifdef FDC2_HAVE_WIDGETS
    QApplication app(argc, argv);                 // S3g: lets the Studio open a file picker
#else
    QGuiApplication app(argc, argv);
#endif
    app.setApplicationName("fdc2-studio");
#ifdef FDC2_VERSION_TEXT
    app.setApplicationVersion(FDC2_VERSION_TEXT);
#endif
    fdc2InstallAppFont(app);                       // plugin trial: same typeface as the car
    for (const QFileInfo &f : QDir(QStringLiteral(":/studiofonts")).entryInfoList(QDir::Files))          // the selection to pick from (StudioFonts.js)
        QFontDatabase::addApplicationFont(f.absoluteFilePath());

    QCommandLineParser parser;
    QCommandLineOption huOpt("hu-data", "Head Unit data folder to read old themes from (default /data or ~/FDC2-data/dev-data).", "dir");
    QCommandLineOption convOpt("convert-to", "Convert every old theme into this folder, then exit.", "dir");
    QCommandLineOption checkOpt("check-theme", "Check a .fdc2theme file, then exit.", "file");
    QCommandLineOption instOpt("install-theme", "Unpack a .fdc2theme like the Head Unit's USB import, then exit.", "file");
    QCommandLineOption instDataOpt("install-data", "Data folder for --install-theme.", "dir");
    QCommandLineOption graphicsOpt("graphics", "How the window is drawn: opengl, d3d11, d3d12, vulkan or software (no 3D).", "name");
    parser.addOption(graphicsOpt);
    parser.addOption(huOpt);
    parser.addOption(convOpt);
    parser.addOption(checkOpt);
    parser.addOption(instOpt);
    parser.addOption(instDataOpt);
    QCommandLineOption canvasOpt("canvas-test", "Show a .fdc2theme on the canvas, read it back and check nothing drifts, then exit.", "file");
    QCommandLineOption newOpt("new-theme", "Write an empty new theme to this file, then exit.", "file");
    parser.addOption(canvasOpt);
    parser.addOption(newOpt);
    QCommandLineOption stdOpt("check-standards", "Run the standards checks that need only the file, then exit.", "file");
    QCommandLineOption driveOpt("drive-test", "Play the Redline sweep through the car-data decoder, then exit.");
    parser.addOption(stdOpt);
    parser.addOption(driveOpt);
    FDC2Options opt = fdc2ParseOptions(app, &parser);

    if (parser.isSet(checkOpt))
        return checkTheme(parser.value(checkOpt));
    if (parser.isSet(stdOpt))
        return checkStandards(parser.value(stdOpt));
    if (parser.isSet(instOpt)) {
        if (!parser.isSet(instDataOpt)) {
            QTextStream(stderr) << "--install-theme needs --install-data DIR" << Qt::endl;
            return 2;
        }
        return installTheme(parser.value(instOpt), parser.value(instDataOpt));
    }

    QString huData = parser.value(huOpt);
    if (huData.isEmpty())
        huData = QFileInfo::exists("/data/config.json") ? QStringLiteral("/data") : FDC2Core::homeData(QStringLiteral("dev-data"));
    if (!opt.dataGiven) {
#ifdef Q_OS_WIN
        // the Windows app keeps its settings and autosave in %LOCALAPPDATA%\\FDC2 Studio (the uninstaller offers to remove
        // them); the themes and parts folder is never touched
        const QString local = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
        opt.dataDir = (local.isEmpty() ? QDir::homePath() + "/AppData/Local" : local) + "/FDC2 Studio";
#else
        opt.dataDir = FDC2Core::homeData(QStringLiteral("studio-data"));      // the Studio never changes the Head Unit's own settings
#endif
    }
    if (opt.themesDir.isEmpty())
        opt.themesDir = headUnitThemesDir(huData);                     // same colour presets and graphics as the car
    // S3g: the colour palettes are files in the themes and parts folder, in a folder of their own
    // ("colour palettes"), next to themes; nothing else of the Studio's goes there
    if (!parser.isSet("themes"))
        opt.themesDir = StudioBackend::libraryRootFor(opt.dataDir) + QStringLiteral("/colour palettes");

    FDC2Core core(opt);

    if (parser.isSet(canvasOpt))
        return StudioBackend::canvasRoundTrip(core, parser.value(canvasOpt));
    if (parser.isSet(newOpt)) {
        const ThemeDoc d = ThemePackage::newBlank(QStringLiteral("New theme"), core.profiles().get(ScreenProfiles::defaultId()),
                                                  VehicleProfiles::defaultId(), core.theme().presetTheme(QStringLiteral("amber")));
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

    if (parser.isSet(driveOpt)) {
        // the sweep's top (5 s in) must reach the decoded, smoothed car data as about 7000 rpm and 155 mph
        DriveSim sim(&core.vehicle(), &core.projection());
        sim.load(QStringLiteral("sweep"));
        sim.seek(5.0);
        sim.setActive(true);
        int code = 1;
        QTimer::singleShot(1500, &app, [&] {
            const VehicleState &v = core.vehicle();
            QTextStream out(stdout);
            out << "Decoded: " << int(v.rpm()) << " rpm, " << int(v.speedMph()) << " mph, CAN "
                << (v.canStale() ? "stale" : "live") << ", I-Bus " << (v.ibusStale() ? "stale" : "live") << Qt::endl;
            const bool ok = qAbs(v.rpm() - 7000) < 60 && qAbs(v.speedMph() - 155) < 2 && !v.canStale() && !v.ibusStale();
            out << (ok ? "OK" : "FAIL") << Qt::endl;
            code = ok ? 0 : 1;
            app.quit();
        });
        app.exec();
        return code;
    }

    StudioBackend studio(core, opt.dataDir, huData);
    DriveSim drive(&core.vehicle(), &core.projection());       // S3: Test Drive simulator
    StudioChecks checks(studio);                                // S3: standards checks
    studio.setChecks(&checks);
    ModelDoc models(StudioBackend::libraryRootFor(opt.dataDir), opt.dataDir + "/autosave/models", [] { return StudioBackend::python(); });      // the Model editor
    QObject::connect(&models, &ModelDoc::saved, &studio, &StudioBackend::modelsChanged);
    QObject::connect(&studio, &StudioBackend::filesChanged, &models, [&] { models.setRoot(StudioBackend::libraryRootFor(opt.dataDir)); });
    QQmlApplicationEngine engine;
    // the shared module "FDC2" lives at qrc:/FDC2 (its qmldir lists HeadUnitScreen etc.); Qt 6.4 does not search qrc:/ by itself
    engine.addImportPath(QStringLiteral("qrc:/"));
    core.publish(engine.rootContext(), true, FDC2Core::modelsDir(StudioBackend::libraryRootFor(opt.dataDir)));
    QObject::connect(&studio, &StudioBackend::modelsChanged, &engine, [&] {
        core.publishModels(engine.rootContext(), FDC2Core::modelsDir(StudioBackend::libraryRootFor(opt.dataDir)));
    });
    engine.rootContext()->setContextProperty("Studio", &studio);
    engine.rootContext()->setContextProperty("Drive", &drive);
    engine.rootContext()->setContextProperty("Checks", &checks);
    engine.rootContext()->setContextProperty("ModelEd", &models);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl(QStringLiteral("qrc:/FDC2Studio/StudioMain.qml")));
    return app.exec();
}
