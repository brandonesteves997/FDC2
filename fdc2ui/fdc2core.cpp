// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "fdc2core.h"
#include "codewidget.h"
#include "audiospectrum.h"
#include "coveritem.h"
#include "mediastate.h"
#include "tripstate.h"
#include "visualiseritem.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDir>
#include <QDirIterator>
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
#include "beat.h"
#include "pauses.h"
#include "loadmeter.h"
#include "phonemotion.h"
#include "audio.h"
#ifdef FDC2_QUICK3D
#include <QtQml/qqml.h>
#include "carmesh.h"
#endif
#include "buscommands.h"
#include "cansource.h"
#include "config.h"
#include "ibussource.h"
#include "layoutmanager.h"
#include "projection.h"
#include "screenprofiles.h"
#include "startguard.h"
#include "themeimporter.h"
#include "thememanager.h"
#include "vehiclestate.h"

// ~/FDC2-data/<sub>: settings and data on a computer. Until December 2026 this was ~/e85os/<sub>: what is there is
// copied across the first time, and the old folder is left as it is.
QString FDC2Core::homeData(const QString &sub)
{
    const QString to = QDir::homePath() + "/FDC2-data/" + sub, from = QDir::homePath() + "/e85os/" + sub;
    if (!QFileInfo::exists(to) && QFileInfo(from).isDir()) {
        QDirIterator it(from, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString f = it.next();
            const QString out = to + "/" + QDir(from).relativeFilePath(f).replace(QStringLiteral(".e85theme"), QStringLiteral(".fdc2theme"));
            QDir().mkpath(QFileInfo(out).absolutePath());
            QFile::copy(f, out);
        }
        qInfo("Data: %s copied to %s", qPrintable(from), qPrintable(to));
    }
    return to;
}

FDC2Options fdc2ParseOptions(QCoreApplication &app, QCommandLineParser *appParser)
{
    QCommandLineParser own;
    QCommandLineParser &parser = appParser ? *appParser : own;
    parser.addHelpOption();
    QCommandLineOption canOpt("can", "CAN interface (default: try can0, then vcan0).", "name");
    QCommandLineOption ibusOpt("ibus", "I-Bus serial device (default: try /run/ibus, /tmp/ibus_head).", "path");
    QCommandLineOption dataOpt("data", "Data folder holding config.json (default: /data if present, else ~/FDC2-data/dev-data).", "dir");
    QCommandLineOption themesOpt("themes", "Folder holding the theme folders (remembered in config.json; default <data>/themes).", "dir");
    parser.addOption(canOpt);
    parser.addOption(dataOpt);
    parser.addOption(themesOpt);
    parser.addOption(ibusOpt);
    parser.process(app);

    FDC2Options o;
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
    else o.dataDir = FDC2Core::homeData(QStringLiteral("dev-data"));
#endif
    if (parser.isSet(themesOpt)) o.themesDir = parser.value(themesOpt);
    return o;
}


FDC2Core::FDC2Core(const FDC2Options &opt)
{
    // same order as the original main.cpp: the themes path is set before anything reads it
    m_config = std::make_unique<Config>(opt.dataDir);
    if (!opt.themesDir.isEmpty())
        m_config->setThemesPath(opt.themesDir);
    m_vehicle = std::make_unique<VehicleState>();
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
    m_music = std::make_unique<MediaState>(m_config->dataDir());
    m_projection = std::make_unique<Projection>();
    m_profiles = std::make_unique<ScreenProfiles>(opt.dataDir);
    m_vehicles = std::make_unique<VehicleProfiles>(opt.dataDir);
    m_importer = std::make_unique<ThemeImporter>(m_config.get(), m_layouts.get());
    m_apps = std::make_unique<AppLauncher>(opt.dataDir);
    // where the car data comes from: CAN bus, or an OBD-II adapter with the phone's motion sensors
    m_load = std::make_unique<LoadMeter>();
    m_beat = std::make_unique<Beat>();
    m_pauses = std::make_unique<Pauses>();
    QObject::connect(m_vehicle.get(), &VehicleState::ticked, m_beat.get(), [this] { m_beat->step(); });
    QObject::connect(m_vehicle.get(), &VehicleState::paceChanged, m_beat.get(), [this] { m_beat->setFollow(m_vehicle->easy()); });
    if (qEnvironmentVariableIsSet("FDC2_EASY")) m_vehicle->setPace(33);        // desktop test only: what the Android app does
#ifdef Q_OS_ANDROID
    // each step of a needle draws the whole screen again: 30 a second, and 60 only where that costs next to nothing
    m_vehicle->setPace(33);
    auto pace = [this] {
        const int s = m_load->screen();
        if (!m_load->hold() && s > 0) m_pace = s > 30 ? qMax(33, m_pace) : s < 15 ? qMin(16, m_pace) : m_pace;
        if (m_load->behind()) m_slowest = m_pace >= 33 ? 50 : 33;            // an even 20 a second looks better than 30 with gaps
        m_pace = qMax(m_pace, m_slowest);
        m_load->setPace(m_pace);
        m_vehicle->setPace(m_beat->hold() ? 100 : m_pace);                   // a menu is in front of the needles: it goes first
    };
    QObject::connect(m_load.get(), &LoadMeter::changed, m_vehicle.get(), pace);
    QObject::connect(m_layouts.get(), &LayoutManager::changed, m_vehicle.get(), [this, was = QString()]() mutable {
        if (was != m_layouts->activeKey()) { was = m_layouts->activeKey(); m_slowest = 0; m_pace = 33; }
    });      // another theme may do better
    QObject::connect(m_beat.get(), &Beat::holdChanged, m_vehicle.get(), pace);
#endif
    m_obd = std::make_unique<ObdReader>(m_vehicle.get());
    m_motion = std::make_unique<PhoneMotion>(m_vehicle.get());
    m_demo = std::make_unique<DriveSim>(m_vehicle.get(), m_projection.get());
    QObject::connect(m_apps.get(), &AppLauncher::carDataChanged, m_obd.get(), [this] { applyCarData(); });
    QObject::connect(m_config.get(), &Config::settingsChanged, m_obd.get(), [this] { m_obd->setMetric(m_config->speedUnit() == "kmh"); });
    m_obd->setMetric(m_config->speedUnit() == "kmh");
    QObject::connect(m_obd.get(), &ObdReader::timed, m_config.get(), &Config::setObdSpeed);
    applyCarData();
    // S3e: the gauges use the ranges of the car the theme on screen was made for
    VehicleProfiles *vehicles = m_vehicles.get();
    QObject::connect(layouts, &LayoutManager::changed, vehicles, [layouts, vehicles] { vehicles->setThemeCar(layouts->activeCar()); });
    vehicles->setThemeCar(layouts->activeCar());
    m_laps = std::make_unique<LapState>();
    m_trip = std::make_unique<TripState>(m_vehicle.get(), vehicles, m_config->dataDir());
    AudioState *audio = m_audio.get();
    QObject::connect(m_projection.get(), &Projection::becameConnected, audio, [audio] { audio->setSource("carplay"); });
}

FDC2Core::~FDC2Core() = default;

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

void FDC2Core::seedSceneFolders(const QString &root)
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

void FDC2Core::publishArtwork(QQmlContext *ctx, const QString &root)
{
    QVariantMap files;
    const QDir dir(root + "/artwork");
    for (const QString &set : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        for (const QFileInfo &fi : QDir(dir.filePath(set)).entryInfoList({ "*.png" }, QDir::Files))
            files.insert(set + "_" + fi.completeBaseName(), QString::fromUtf8(QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded()));
    ctx->setContextProperty("ArtFiles", files);
}

void FDC2Core::applyCarData()
{
    QString source = QStringLiteral("can"), link, target;
    bool app = false;
#ifdef Q_OS_ANDROID
    app = true;
#else
    app = qEnvironmentVariableIsSet("FDC2_FAKE_ANDROID") && !qEnvironmentVariableIsSet("FDC2_OBD_TCP");     // desktop test of the app
#endif
    if (app) {
        source = m_apps->carData();
        link = m_apps->obdLink();
        target = link == QLatin1String("wifi") ? m_apps->obdWifi() : m_apps->obdDevice();
    } else {
        // on a computer: FDC2_OBD_TCP=host:port reads an OBD adapter (or tools/fake_elm327.py) over the network
        const QString tcp = qEnvironmentVariable("FDC2_OBD_TCP");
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

void FDC2Core::publishModels(QQmlContext *ctx, const QString &modelsDir)
{
    ctx->setContextProperty("CarModels", sceneItems(modelsDir, "model"));       // what drives along
    ctx->setContextProperty("SceneGrounds", sceneItems(modelsDir, "ground"));
    ctx->setContextProperty("SceneEdgings", sceneItems(modelsDir, "edging"));
    ctx->setContextProperty("SceneProps", sceneItems(modelsDir, "prop"));
    ctx->setContextProperty("SceneFx", sceneItems(modelsDir, "fx"));           // scan line, speed lines ...
}

void FDC2Core::publish(QQmlContext *ctx, bool editorEnabled, const QString &modelsDir)
{
    qmlRegisterType<CodeWidget>("FDC2Code", 1, 0, "CodeWidget");            // widgets people write (codewidget.h)
    qmlRegisterType<VisualiserItem>("FDC2Vis", 1, 0, "VisualiserItem");     // S3v: the music visualiser's drawing
#ifdef FDC2_QUICK3D
    qmlRegisterType<CarMesh>("FDC2Car3D", 1, 0, "CarMesh");
#endif
    ctx->setContextProperty("Vehicle", m_vehicle.get());
    if (modelsDir.isEmpty()) {                     // the head unit: its own data folder gets the scene items that come with the build
        seedSceneFolders(m_config->dataDir());
    }
    publishArtwork(ctx, modelsDir.isEmpty() ? m_config->dataDir() : QFileInfo(modelsDir).absolutePath());
    publishModels(ctx, modelsDir.isEmpty() ? FDC2Core::modelsDir(m_config->dataDir()) : modelsDir);
    ctx->setContextProperty("Config", m_config.get());
    ctx->setContextProperty("Theme", m_theme.get());
    ctx->setContextProperty("Layouts", m_layouts.get());
    ctx->setContextProperty("Commands", m_commands.get());
    ctx->setContextProperty("Audio", m_audio.get());
    qmlRegisterType<CoverItem>("FDC2Vis", 1, 0, "CoverItem");               // the Music player's album cover
    ctx->setContextProperty("Music", m_music.get());
    if (!modelsDir.isEmpty()) m_trip->setPretend(true);      // the Studio: nothing learned from a pretend drive
    ctx->setContextProperty("Laps", m_laps.get());
    ctx->setContextProperty("Trip", m_trip.get());
    ctx->setContextProperty("Spectrum", m_spectrum.get());   // S3v: the music visualiser's sound
    ctx->setContextProperty("Projection", m_projection.get());
    m_code = std::make_unique<CodeWidgets>(codeDir(modelsDir.isEmpty() ? m_config->dataDir() : QFileInfo(QFileInfo(modelsDir).absolutePath()).absolutePath()),
                                           m_config->dataDir() + "/widgets_allowed.txt", m_vehicle.get(), m_config.get());
    ctx->setContextProperty("CodeWidgets", m_code.get());
    // false in the head unit: no theme editing in the car (spec section "Head Unit runtime")
    ctx->setContextProperty("EditorEnabled", editorEnabled);

    ctx->setContextProperty("Profiles", m_profiles.get());
    ctx->setContextProperty("Vehicles", m_vehicles.get());
    ctx->setContextProperty("Packages", m_importer.get());
    if (m_guard)
        ctx->setContextProperty("StartGuard", m_guard.get());
    if (modelsDir.isEmpty())                       // the head unit: a theme that brings its own 3D models shows them straight away
        QObject::connect(m_importer.get(), &ThemeImporter::modelsAdded, ctx, [this, ctx] { publishModels(ctx, FDC2Core::modelsDir(m_config->dataDir())); m_code->rescan(); });
    ctx->setContextProperty("Apps", m_apps.get());           // Android step 2 (does nothing on the desktop)
    ctx->setContextProperty("Obd", m_obd.get());
    ctx->setContextProperty("Load", m_load.get());
    ctx->setContextProperty("Pauses", m_pauses.get());       // when FDC2 stood still, and why
    ctx->setContextProperty("Beat", m_beat.get());           // the one clock for what keeps moving
    if (modelsDir.isEmpty())
        ctx->setContextProperty("Demo", m_demo.get());       // the head unit's demo drive (menu: Demo drive)
    else
        m_vehicle->setSource(QStringLiteral("all"));         // the Studio: every item shows

    // FDC2_PROFILE=<id> opens the window with that screen profile's shape (spec: sim backend for the display);
    // FDC2_SCREEN=1920x720 still works. Shrunk to fit your monitor, same aspect ratio.
    int simW = 0, simH = 0;
    QString profileId;
    const QString pid = qEnvironmentVariable("FDC2_PROFILE").trimmed();
    if (!pid.isEmpty()) {
        const QVariantMap p = m_profiles->get(pid);
        if (p.isEmpty()) {
            qWarning("FDC2_PROFILE: no screen profile '%s'", qPrintable(pid));
        } else {
            simW = p.value("width_px").toInt();
            simH = p.value("height_px").toInt();
            profileId = pid;
            qInfo("Screen profile: %s (%d x %d)", qPrintable(pid), simW, simH);
        }
    }
    if (simW == 0) {
        const QStringList wh = qEnvironmentVariable("FDC2_SCREEN").toLower().split('x');
        if (wh.size() == 2) { simW = wh[0].trimmed().toInt(); simH = wh[1].trimmed().toInt(); }
    }
    if (simW < 200 || simH < 100) simW = simH = 0;
    ctx->setContextProperty("SimW", simW);
    ctx->setContextProperty("SimH", simH);
    ctx->setContextProperty("ScreenProfileId", profileId);
}
