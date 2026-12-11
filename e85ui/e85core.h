#pragma once
// E85Core: every car-side service the head unit and the Theme Studio share.
// Both apps build one of these, publish it to their QML engine, then load their own window.

#include <QString>
#include <QStringList>
#include <memory>

class QCoreApplication;
class QQmlContext;
class Config;
class VehicleState;
class PowerManager;
class ThemeManager;
class CanSource;
class IbusSource;
class LayoutManager;
class BusCommands;
class AudioState;
class Projection;

struct E85Options {
    QStringList canIfaces;      // tried in order
    QStringList ibusPorts;      // tried in order
    QString dataDir;            // holds config.json
    QString themesDir;          // empty = keep the remembered one
    int graceSeconds = -1;      // -1 = from config.json
    bool realPoweroff = false;  // image only
};

// Command-line options shared by both apps (--can, --ibus, --data, --grace, --themes, --real-poweroff).
E85Options e85ParseOptions(QCoreApplication &app);

class E85Core {
public:
    explicit E85Core(const E85Options &opt);
    ~E85Core();

    // Puts every service on the QML context under its usual name (Vehicle, Theme, Layouts ...),
    // plus EditorEnabled (false in the head unit, true in the Theme Studio) and SimW / SimH.
    void publish(QQmlContext *ctx, bool editorEnabled);

    Config &config() { return *m_config; }
    LayoutManager &layouts() { return *m_layouts; }
    ThemeManager &theme() { return *m_theme; }

private:
    // declared in construction order, so they are destroyed in reverse
    std::unique_ptr<Config> m_config;
    std::unique_ptr<VehicleState> m_vehicle;
    std::unique_ptr<PowerManager> m_power;
    std::unique_ptr<ThemeManager> m_theme;
    std::unique_ptr<CanSource> m_can;
    std::unique_ptr<IbusSource> m_ibus;
    std::unique_ptr<LayoutManager> m_layouts;
    std::unique_ptr<BusCommands> m_commands;
    std::unique_ptr<AudioState> m_audio;
    std::unique_ptr<Projection> m_projection;
};
