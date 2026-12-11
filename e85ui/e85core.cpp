#include "e85core.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonObject>
#include <QQmlContext>

#include "audio.h"
#include "buscommands.h"
#include "cansource.h"
#include "config.h"
#include "ibussource.h"
#include "layoutmanager.h"
#include "powermanager.h"
#include "projection.h"
#include "thememanager.h"
#include "vehiclestate.h"

E85Options e85ParseOptions(QCoreApplication &app)
{
    QCommandLineParser parser;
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
    AudioState *audio = m_audio.get();
    QObject::connect(m_projection.get(), &Projection::becameConnected, audio, [audio] { audio->setSource("carplay"); });
}

E85Core::~E85Core() = default;

void E85Core::publish(QQmlContext *ctx, bool editorEnabled)
{
    ctx->setContextProperty("Vehicle", m_vehicle.get());
    ctx->setContextProperty("Power", m_power.get());
    ctx->setContextProperty("Config", m_config.get());
    ctx->setContextProperty("Theme", m_theme.get());
    ctx->setContextProperty("Layouts", m_layouts.get());
    ctx->setContextProperty("Commands", m_commands.get());
    ctx->setContextProperty("Audio", m_audio.get());
    ctx->setContextProperty("Projection", m_projection.get());
    // false in the head unit: no theme editing in the car (spec section "Head Unit runtime")
    ctx->setContextProperty("EditorEnabled", editorEnabled);

    // E85_SCREEN=1920x720 opens the window with that screen's shape (shrunk to fit your monitor, same aspect ratio)
    int simW = 0, simH = 0;
    const QStringList wh = qEnvironmentVariable("E85_SCREEN").toLower().split('x');
    if (wh.size() == 2) { simW = wh[0].trimmed().toInt(); simH = wh[1].trimmed().toInt(); }
    if (simW < 200 || simH < 100) simW = simH = 0;
    ctx->setContextProperty("SimW", simW);
    ctx->setContextProperty("SimH", simH);
}
