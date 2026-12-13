#include "e85core.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonObject>
#include <QJsonDocument>
#include <QJsonArray>
#include <QFile>
#include <QQmlContext>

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
    else o.canIfaces << "can0" << "vcan0";
    if (parser.isSet(ibusOpt)) o.ibusPorts << parser.value(ibusOpt);
    else o.ibusPorts << "/run/ibus" << "/tmp/ibus_head";
    o.dataGiven = parser.isSet(dataOpt);
    if (parser.isSet(dataOpt)) o.dataDir = parser.value(dataOpt);
    else if (QFileInfo::exists("/data/config.json")) o.dataDir = "/data";
    else o.dataDir = QDir::homePath() + "/e85os/dev-data";
    if (parser.isSet(themesOpt)) o.themesDir = parser.value(themesOpt);
    if (parser.isSet(graceOpt)) o.graceSeconds = qBound(1, parser.value(graceOpt).toInt(), 600);
    o.realPoweroff = parser.isSet(realOpt);
    return o;
}

E85Core::E85Core(const E85Options &opt)
{
    // same order as the original main.cpp: the themes path is set before anything reads it
    m_config = std::make_unique<Config>(opt.dataDir);
    if (!opt.themesDir.isEmpty())
        m_config->setThemesPath(opt.themesDir);
    const int grace = opt.graceSeconds > 0 ? opt.graceSeconds : m_config->graceSeconds();

    m_vehicle = std::make_unique<VehicleState>();
    m_power = std::make_unique<PowerManager>(m_vehicle.get(), grace, opt.realPoweroff);
    m_theme = std::make_unique<ThemeManager>(m_vehicle.get(), m_config.get());
    m_can = std::make_unique<CanSource>(m_vehicle.get(), opt.canIfaces);
    m_ibus = std::make_unique<IbusSource>(m_vehicle.get(), opt.ibusPorts);
    m_layouts = std::make_unique<LayoutManager>(m_vehicle.get(), m_config.get(), m_theme.get());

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
    m_projection = std::make_unique<Projection>();
    m_profiles = std::make_unique<ScreenProfiles>(opt.dataDir);
    m_vehicles = std::make_unique<VehicleProfiles>(opt.dataDir);
    m_importer = std::make_unique<ThemeImporter>(m_config.get(), m_layouts.get());
    // S3e: the gauges use the ranges of the car the theme on screen was made for
    VehicleProfiles *vehicles = m_vehicles.get();
    QObject::connect(layouts, &LayoutManager::changed, vehicles, [layouts, vehicles] { vehicles->setThemeCar(layouts->activeCar()); });
    vehicles->setThemeCar(layouts->activeCar());
    AudioState *audio = m_audio.get();
    QObject::connect(m_projection.get(), &Projection::becameConnected, audio, [audio] { audio->setSource("carplay"); });
}

E85Core::~E85Core() = default;

// Solid car models people add: <models folder>/<folder>/model.json with its .bin parts. Read once at start.
static QVariantList carModels(const QString &modelsDir)
{
    const QDir root(modelsDir);

    QVariantList out;
    for (const QString &folder : root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QDir d(root.filePath(folder));
        QFile f(d.filePath("model.json"));
        const QStringList parts = d.entryList({ "*.bin" }, QDir::Files, QDir::Name);
        if (!f.open(QIODevice::ReadOnly) || parts.isEmpty())
            continue;
        const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
        if (o.isEmpty()) {
            qWarning("Car models: %s/model.json is not valid JSON", qPrintable(folder));
            continue;
        }
        QVariantMap m = o.toVariantMap();
        m["id"] = "folder:" + folder;
        m["name"] = o.value("name").toString(folder);
        m["dir"] = d.absolutePath();
        m["parts"] = parts;
        out << m;
    }
    return out;
}

void E85Core::publishModels(QQmlContext *ctx, const QString &modelsDir)
{
    ctx->setContextProperty("CarModels", carModels(modelsDir));
}

void E85Core::publish(QQmlContext *ctx, bool editorEnabled, const QString &modelsDir)
{
#ifdef E85_QUICK3D
    qmlRegisterType<CarMesh>("E85Car3D", 1, 0, "CarMesh");
#endif
    ctx->setContextProperty("Vehicle", m_vehicle.get());
    ctx->setContextProperty("CarModels", carModels(modelsDir.isEmpty() ? m_config->dataDir() + "/models" : modelsDir));
    ctx->setContextProperty("Power", m_power.get());
    ctx->setContextProperty("Config", m_config.get());
    ctx->setContextProperty("Theme", m_theme.get());
    ctx->setContextProperty("Layouts", m_layouts.get());
    ctx->setContextProperty("Commands", m_commands.get());
    ctx->setContextProperty("Audio", m_audio.get());
    ctx->setContextProperty("Projection", m_projection.get());
    // false in the head unit: no theme editing in the car (spec section "Head Unit runtime")
    ctx->setContextProperty("EditorEnabled", editorEnabled);

    ctx->setContextProperty("Profiles", m_profiles.get());
    ctx->setContextProperty("Vehicles", m_vehicles.get());
    ctx->setContextProperty("Packages", m_importer.get());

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
