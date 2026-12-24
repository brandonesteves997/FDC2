#include "e85core.h"
#include "audiospectrum.h"
#include "visualiseritem.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonObject>
#include <QJsonDocument>
#include <QJsonArray>
#include <QFile>
#include <QQmlContext>
#include <QtQml/qqml.h>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>

#include "applauncher.h"
#include "drivesim.h"
#include "obdreader.h"
#include "phonemotion.h"
#include "audio.h"
#ifdef E85_QUICK3D
#include <QtQml/qqml.h>
#include "carmesh.h"
#endif
#include "buscommands.h"
#include "cansource.h"
#include "config.h"
#include "ibussource.h"
#include "layoutmanager.h"
#include "powermanager.h"
#include "projection.h"
#include "screenprofiles.h"
#include "startguard.h"
#include "themeimporter.h"
#include "thememanager.h"
#include "vehiclestate.h"

E85Options e85ParseOptions(QCoreApplication &app, QCommandLineParser *appParser)
{
    QCommandLineParser own;
    QCommandLineParser &parser = appParser ? *appParser : own;
    parser.addHelpOption();
    QCommandLineOption canOpt("can", "CAN interface (default: try can0, then vcan0).", "name");
    QCommandLineOption ibusOpt("ibus", "I-Bus serial device (default: try /run/ibus, /tmp/ibus_head).", "path");
    QCommandLineOption dataOpt("data", "Data folder holding config.json (default: /data if present, else ~/e85os/dev-data).", "dir");
    QCommandLineOption graceOpt("grace", "Override the shutdown grace timer, in seconds (testing).", "seconds");
    QCommandLineOption themesOpt("themes", "Folder holding the theme folders (remembered in config.json; default <data>/themes).", "dir");
    QCommandLineOption realOpt("real-poweroff", "Really run poweroff when the grace timer ends (image only).");
    parser.addOption(canOpt);
    parser.addOption(dataOpt);
    parser.addOption(graceOpt);
    parser.addOption(realOpt);
    parser.addOption(themesOpt);
    parser.addOption(ibusOpt);
    parser.process(app);

    E85Options o;
    if (parser.isSet(canOpt)) o.canIfaces << parser.value(canOpt);
#ifndef Q_OS_ANDROID
    else o.canIfaces << "can0" << "vcan0";              // Android: no SocketCAN here, the car data comes from the Android sources
#endif
    if (parser.isSet(ibusOpt)) o.ibusPorts << parser.value(ibusOpt);
#ifndef Q_OS_ANDROID
    else o.ibusPorts << "/run/ibus" << "/tmp/ibus_head";
#endif
    o.dataGiven = parser.isSet(dataOpt);
    if (parser.isSet(dataOpt)) o.dataDir = parser.value(dataOpt);
#ifdef Q_OS_ANDROID
    else { o.dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);   // the app's own folder: needs no permission
           QDir().mkpath(o.dataDir); }
#else
    else if (QFileInfo::exists("/data/config.json")) o.dataDir = "/data";
    else o.dataDir = QDir::homePath() + "/e85os/dev-data";
#endif
    if (parser.isSet(themesOpt)) o.themesDir = parser.value(themesOpt);
    if (parser.isSet(graceOpt)) o.graceSeconds = qBound(1, parser.value(graceOpt).toInt(), 600);
    o.realPoweroff = parser.isSet(realOpt);
    return o;
}

#ifdef Q_OS_ANDROID
// Android: the themes that come with the app (the repo's themes folder, built into the APK as :/themes-builtin) are
// copied into the themes folder once, the first time the folder is empty. Your own themes go in the same folder.
static void seedBuiltinThemes(const QString &themesDir)
{
    QDir().mkpath(themesDir);
    if (!QDir(themesDir).entryList(QDir::Dirs | QDir::NoDotAndDotDot).isEmpty())
        return;
    const QDir res(":/themes-builtin");
    for (const QString &name : res.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        QDir().mkpath(themesDir + "/" + name);
        for (const QString &f : QDir(res.filePath(name)).entryList(QDir::Files)) {
            const QString out = themesDir + "/" + name + "/" + f;
            if (QFile::copy(res.filePath(name) + "/" + f, out))
                QFile::setPermissions(out, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
        }
    }
    qInfo("Android: copied the built-in themes into %s", qPrintable(themesDir));
}
#endif

E85Core::E85Core(const E85Options &opt)
{
    // same order as the original main.cpp: the themes path is set before anything reads it
    m_config = std::make_unique<Config>(opt.dataDir);
    if (!opt.themesDir.isEmpty())
        m_config->setThemesPath(opt.themesDir);
#ifdef Q_OS_ANDROID
    seedBuiltinThemes(m_config->themesDir());
#endif
    const int grace = opt.graceSeconds > 0 ? opt.graceSeconds : m_config->graceSeconds();

    m_vehicle = std::make_unique<VehicleState>();
    m_power = std::make_unique<PowerManager>(m_vehicle.get(), grace, opt.realPoweroff);
    m_theme = std::make_unique<ThemeManager>(m_vehicle.get(), m_config.get());
    m_can = std::make_unique<CanSource>(m_vehicle.get(), opt.canIfaces);
    m_ibus = std::make_unique<IbusSource>(m_vehicle.get(), opt.ibusPorts);
    if (opt.startGuard) {                          // before the theme is loaded
        m_guard = std::make_unique<StartGuard>(m_config.get());
        m_guard->beforeStart();
    }
    m_layouts = std::make_unique<LayoutManager>(m_vehicle.get(), m_config.get(), m_theme.get());
    if (m_guard)
        m_guard->watch(m_layouts.get());

    LayoutManager *layouts = m_layouts.get();
    ThemeManager *theme = m_theme.get();
    // step 18: the active layout (= Theme) feeds the colours; colour picks / edits flow back into it
    QObject::connect(layouts, &LayoutManager::themeDataChanged, theme, &ThemeManager::setLayoutTheme);
    QObject::connect(theme, &ThemeManager::presetPicked, layouts,
                     [layouts](const QString &key) { layouts->onPresetPicked(key); });
    QObject::connect(theme, &ThemeManager::colourEdited, layouts,
                     [layouts](const QJsonObject &b, const QString &k) { layouts->onColourEdited(b, k); });
    theme->setLayoutTheme(layouts->themeObject(), layouts->activeName());

    m_commands = std::make_unique<BusCommands>(m_ibus.get());
    m_audio = std::make_unique<AudioState>(m_vehicle.get(), m_config.get());
    m_spectrum = std::make_unique<AudioSpectrum>();
    m_projection = std::make_unique<Projection>();
    m_profiles = std::make_unique<ScreenProfiles>(opt.dataDir);
    m_vehicles = std::make_unique<VehicleProfiles>(opt.dataDir);
    m_importer = std::make_unique<ThemeImporter>(m_config.get(), m_layouts.get());
    m_apps = std::make_unique<AppLauncher>(opt.dataDir);
    // where the car data comes from: CAN bus, or an OBD-II adapter with the phone's motion sensors
    m_obd = std::make_unique<ObdReader>(m_vehicle.get());
    m_motion = std::make_unique<PhoneMotion>(m_vehicle.get());
    m_demo = std::make_unique<DriveSim>(m_vehicle.get(), m_projection.get());
    QObject::connect(m_apps.get(), &AppLauncher::carDataChanged, m_obd.get(), [this] { applyCarData(); });
    QObject::connect(m_config.get(), &Config::settingsChanged, m_obd.get(), [this] { m_obd->setMetric(m_config->speedUnit() == "kmh"); });
    m_obd->setMetric(m_config->speedUnit() == "kmh");
    applyCarData();
    // S3e: the gauges use the ranges of the car the theme on screen was made for
    VehicleProfiles *vehicles = m_vehicles.get();
    QObject::connect(layouts, &LayoutManager::changed, vehicles, [layouts, vehicles] { vehicles->setThemeCar(layouts->activeCar()); });
    vehicles->setThemeCar(layouts->activeCar());
    AudioState *audio = m_audio.get();
    QObject::connect(m_projection.get(), &Projection::becameConnected, audio, [audio] { audio->setSource("carplay"); });
}

E85Core::~E85Core() = default;

// The 3D scene's items: <models folder>/<kind>/<item>/model.json with its .bin parts (kind: model, ground, edging, prop, fx).
// Read at start, and again after an upload in the Studio.
static QVariantList sceneItems(const QString &modelsDir, const QString &kind)
{
    const QDir root(modelsDir + "/" + kind);

    QVariantList out;
    for (const QString &folder : root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QDir d(root.filePath(folder));
        QFile f(d.filePath("model.json"));
        const QStringList parts = d.entryList({ "*.bin" }, QDir::Files, QDir::Name);
        if (!f.open(QIODevice::ReadOnly) || parts.isEmpty())
            continue;
        const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
        if (o.isEmpty()) {
            qWarning("Scene: widgets/models/%s/%s/model.json is not valid JSON", qPrintable(kind), qPrintable(folder));
            continue;
        }
        QVariantMap m = o.toVariantMap();
        m["id"] = "folder:" + folder;
        m["kind"] = kind;
        m["name"] = o.value("name").toString(folder);
        m["dir"] = d.absolutePath();
        m["parts"] = parts;
        out << m;
    }
    return out;
}

// Moves a folder's contents into another folder (same drive: a rename), leaving out what is already there.
static void moveInto(const QString &from, const QString &to)
{
    QDir().mkpath(to);
    for (const QString &name : QDir(from).entryList(QDir::Dirs | QDir::NoDotAndDotDot))
        if (!QFileInfo::exists(to + "/" + name))
            QDir().rename(from + "/" + name, to + "/" + name);
}

void E85Core::seedSceneFolders(const QString &root)
{
    // Everything for the 3D scene lives under <root>/widgets/models: model (what drives), ground, edging, prop and fx.
    // S3v: models sat straight in <root>/models before the widgets folder: moved across once, the user's files too
    const QString scene = modelsDir(root);
    if (QFileInfo(root + "/models").isDir() && !QFileInfo::exists(scene)) {
        QDir().mkpath(widgetsDir(root));
        if (QDir().rename(root + "/models", scene))
            qInfo("Scene: %s/models moved to %s", qPrintable(root), qPrintable(scene));
    } else if (QFileInfo(root + "/models").isDir()) {             // both there: what is only in the old one goes across
        for (const QString &kind : QDir(root + "/models").entryList(QDir::Dirs | QDir::NoDotAndDotDot))
            moveInto(root + "/models/" + kind, scene + "/" + kind);
        QFile::remove(root + "/models/README.txt");
        for (const QString &kind : QDir(root + "/models").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            QFile::remove(root + "/models/" + kind + "/README.txt");
            QFile::remove(root + "/models/" + kind + "/.defaults_given");
            QDir().rmdir(root + "/models/" + kind);
        }
        if (!QDir().rmdir(root + "/models"))
            qInfo("Scene: %s/models still has files of yours: they belong in widgets/models now", qPrintable(root));
    }
    QDir().mkpath(scene);
    for (const QString &w : { QStringLiteral("gsensor"), QStringLiteral("visualiser") })     // the other widgets' folders
        QDir().mkpath(widgetsDir(root) + "/" + w);
    const QStringList kinds{ "model", "ground", "edging", "prop", "fx" };

    // Older layouts: models straight in <root>/models, and <root>/grounds, edgings, props beside it
    for (const QString &name : QDir(scene).entryList(QDir::Dirs | QDir::NoDotAndDotDot))
        if (!kinds.contains(name) && QFileInfo::exists(scene + "/" + name + "/model.json")) {
            QDir().mkpath(scene + "/model");
            if (!QFileInfo::exists(scene + "/model/" + name))
                QDir().rename(scene + "/" + name, scene + "/model/" + name);
        }
    const QStringList oldTop{ "grounds", "edgings", "props" };
    for (int k = 0; k < oldTop.size(); ++k) {
        const QString old = root + "/" + oldTop[k];
        if (!QFileInfo::exists(old))
            continue;
        const QString to = scene + "/" + kinds[k + 1];
        moveInto(old, to);
        if (!QFileInfo::exists(to + "/.defaults_given"))
            QFile::rename(old + "/.defaults_given", to + "/.defaults_given");
        QFile::remove(old + "/.defaults_given");
        QFile::remove(old + "/README.txt");
        if (!QDir().rmdir(old))
            qInfo("Scene: %s still has files of yours: they now belong in widgets/models/%s", qPrintable(old), qPrintable(kinds[k + 1]));
    }
    // models' own "given" list from the older layout
    if (QFileInfo::exists(scene + "/.defaults_given") && !QFileInfo::exists(scene + "/model/.defaults_given")) {
        QDir().mkpath(scene + "/model");
        QFile::rename(scene + "/.defaults_given", scene + "/model/.defaults_given");
    }

    for (const QString &kind : kinds) {
        const QString dir = scene + "/" + kind;
        QDir().mkpath(dir);
        QFile mark(dir + "/.defaults_given");
        QStringList given;
        if (mark.open(QIODevice::ReadOnly)) {
            given = QString::fromUtf8(mark.readAll()).split('\n', Qt::SkipEmptyParts);
            mark.close();
        }
        bool changed = false;
        const QDir res(":/scene/" + kind);
        for (const QString &name : res.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
            if (given.contains(name))
                continue;
            given << name;
            changed = true;
            const QString to = dir + "/" + name;
            if (QFileInfo::exists(to))                    // already there (copied by hand): leave it as it is
                continue;
            QDir().mkpath(to);
            for (const QString &f : QDir(res.filePath(name)).entryList(QDir::Files)) {
                const QString out = to + "/" + f;
                if (QFile::copy(res.filePath(name) + "/" + f, out))     // copies of built-in files are read-only: make them normal files
                    QFile::setPermissions(out, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
            }
            qInfo("Scene: added widgets/models/%s/%s", qPrintable(kind), qPrintable(name));
        }
        if (changed && mark.open(QIODevice::WriteOnly | QIODevice::Truncate))
            mark.write(given.join('\n').toUtf8() + '\n');
    }
}

// Built-in artwork is named <set>_<face|lit|arc|needle>[_...].png; in the folder it is <set>/<face|lit|arc|needle>[_...].png
static bool splitArt(const QString &file, QString &set, QString &rest)
{
    static const QRegularExpression re(QStringLiteral("^(.*?)_((?:face|lit|arc|needle)(?:_.*)?\\.png)$"));
    const QRegularExpressionMatch m = re.match(file);
    if (!m.hasMatch())
        return false;
    set = m.captured(1);
    rest = m.captured(2);
    return true;
}

void E85Core::seedArtwork(const QString &root)
{
    const QString dir = root + "/artwork";
    QDir().mkpath(dir);
    QFile mark(dir + "/.defaults_given");
    QStringList given;
    if (mark.open(QIODevice::ReadOnly)) {
        given = QString::fromUtf8(mark.readAll()).split('\n', Qt::SkipEmptyParts);
        mark.close();
    }
    QStringList added;
    const QDir res(QStringLiteral(":/E85/art"));
    for (const QString &f : res.entryList({ "*.png" }, QDir::Files, QDir::Name)) {
        QString set, rest;
        if (!splitArt(f, set, rest) || given.contains(set))
            continue;
        if (!added.contains(set))
            added << set;
        const QString to = dir + "/" + set;
        QDir().mkpath(to);
        const QString out = to + "/" + rest;
        if (!QFileInfo::exists(out) && QFile::copy(res.filePath(f), out))
            QFile::setPermissions(out, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
    }
    if (!added.isEmpty()) {
        qInfo("Artwork: added %lld sets to %s", qlonglong(added.size()), qPrintable(dir));
        if (mark.open(QIODevice::WriteOnly | QIODevice::Truncate))
            mark.write((given + added).join('\n').toUtf8() + '\n');
    }
}

void E85Core::publishArtwork(QQmlContext *ctx, const QString &root)
{
    QVariantMap files;
    const QDir dir(root + "/artwork");
    for (const QString &set : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        for (const QFileInfo &fi : QDir(dir.filePath(set)).entryInfoList({ "*.png" }, QDir::Files))
            files.insert(set + "_" + fi.completeBaseName(), QString::fromUtf8(QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded()));
    ctx->setContextProperty("ArtFiles", files);
}

void E85Core::applyCarData()
{
    QString source = QStringLiteral("can"), link, target;
    bool app = false;
#ifdef Q_OS_ANDROID
    app = true;
#else
    app = qEnvironmentVariableIsSet("FDC2_FAKE_ANDROID") && !qEnvironmentVariableIsSet("E85_OBD_TCP");     // desktop test of the app
#endif
    if (app) {
        source = m_apps->carData();
        link = m_apps->obdLink();
        target = link == QLatin1String("wifi") ? m_apps->obdWifi() : m_apps->obdDevice();
    } else {
        // on a computer: E85_OBD_TCP=host:port reads an OBD adapter (or tools/fake_elm327.py) over the network
        const QString tcp = qEnvironmentVariable("E85_OBD_TCP");
        if (!tcp.isEmpty()) { source = QStringLiteral("obd"); link = QStringLiteral("wifi"); target = tcp; }
    }
    if (m_vehicle->source() == QLatin1String("all"))      // the Studio shows everything, whatever the setting
        return;
    m_vehicle->setSource(source);
    if (source == QLatin1String("obd")) {
        m_obd->start(link, target);
        m_motion->setOn(true);
    } else {
        m_obd->stop();
        m_motion->setOn(false);
    }
}

void E85Core::publishModels(QQmlContext *ctx, const QString &modelsDir)
{
    ctx->setContextProperty("CarModels", sceneItems(modelsDir, "model"));       // what drives along
    ctx->setContextProperty("SceneGrounds", sceneItems(modelsDir, "ground"));
    ctx->setContextProperty("SceneEdgings", sceneItems(modelsDir, "edging"));
    ctx->setContextProperty("SceneProps", sceneItems(modelsDir, "prop"));
    ctx->setContextProperty("SceneFx", sceneItems(modelsDir, "fx"));           // scan line, speed lines ...
}

void E85Core::publish(QQmlContext *ctx, bool editorEnabled, const QString &modelsDir)
{
    qmlRegisterType<VisualiserItem>("E85Vis", 1, 0, "VisualiserItem");     // S3v: the music visualiser's drawing
#ifdef E85_QUICK3D
    qmlRegisterType<CarMesh>("E85Car3D", 1, 0, "CarMesh");
#endif
    ctx->setContextProperty("Vehicle", m_vehicle.get());
    if (modelsDir.isEmpty()) {                     // the head unit: its own data folder gets the scene items and artwork that come with the build
        seedSceneFolders(m_config->dataDir());
        seedArtwork(m_config->dataDir());
    }
    publishArtwork(ctx, modelsDir.isEmpty() ? m_config->dataDir() : QFileInfo(modelsDir).absolutePath());
    publishModels(ctx, modelsDir.isEmpty() ? E85Core::modelsDir(m_config->dataDir()) : modelsDir);
    ctx->setContextProperty("Power", m_power.get());
    ctx->setContextProperty("Config", m_config.get());
    ctx->setContextProperty("Theme", m_theme.get());
    ctx->setContextProperty("Layouts", m_layouts.get());
    ctx->setContextProperty("Commands", m_commands.get());
    ctx->setContextProperty("Audio", m_audio.get());
    ctx->setContextProperty("Spectrum", m_spectrum.get());   // S3v: the music visualiser's sound
    ctx->setContextProperty("Projection", m_projection.get());
    // false in the head unit: no theme editing in the car (spec section "Head Unit runtime")
    ctx->setContextProperty("EditorEnabled", editorEnabled);

    ctx->setContextProperty("Profiles", m_profiles.get());
    ctx->setContextProperty("Vehicles", m_vehicles.get());
    ctx->setContextProperty("Packages", m_importer.get());
    if (m_guard)
        ctx->setContextProperty("StartGuard", m_guard.get());
    if (modelsDir.isEmpty())                       // the head unit: a theme that brings its own 3D models shows them straight away
        QObject::connect(m_importer.get(), &ThemeImporter::modelsAdded, ctx, [this, ctx] { publishModels(ctx, E85Core::modelsDir(m_config->dataDir())); });
    ctx->setContextProperty("Apps", m_apps.get());           // Android step 2 (does nothing on the desktop)
    ctx->setContextProperty("Obd", m_obd.get());
    if (modelsDir.isEmpty())
        ctx->setContextProperty("Demo", m_demo.get());       // the head unit's demo drive (menu: Demo drive)
    else
        m_vehicle->setSource(QStringLiteral("all"));         // the Studio: every item shows

    // E85_PROFILE=<id> opens the window with that screen profile's shape (spec: sim backend for the display);
    // E85_SCREEN=1920x720 still works. Shrunk to fit your monitor, same aspect ratio.
    int simW = 0, simH = 0;
    QString profileId;
    const QString pid = qEnvironmentVariable("E85_PROFILE").trimmed();
    if (!pid.isEmpty()) {
        const QVariantMap p = m_profiles->get(pid);
        if (p.isEmpty()) {
            qWarning("E85_PROFILE: no screen profile '%s'", qPrintable(pid));
        } else {
            simW = p.value("width_px").toInt();
            simH = p.value("height_px").toInt();
            profileId = pid;
            qInfo("Screen profile: %s (%d x %d)", qPrintable(pid), simW, simH);
        }
    }
    if (simW == 0) {
        const QStringList wh = qEnvironmentVariable("E85_SCREEN").toLower().split('x');
        if (wh.size() == 2) { simW = wh[0].trimmed().toInt(); simH = wh[1].trimmed().toInt(); }
    }
    if (simW < 200 || simH < 100) simW = simH = 0;
    ctx->setContextProperty("SimW", simW);
    ctx->setContextProperty("SimH", simH);
    ctx->setContextProperty("ScreenProfileId", profileId);
}
