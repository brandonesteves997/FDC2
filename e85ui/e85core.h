#pragma once
// E85Core: every car-side service the head unit and the FDC2 Studio share.
// Both apps build one of these, publish it to their QML engine, then load their own window.

#include <QString>
#include <QStringList>
#include <memory>

// Version of this build. Theme packages record the lowest version that can show them.
#define E85_VERSION "0.2.0"

class QCoreApplication;
class QCommandLineParser;
class ScreenProfiles;
class VehicleProfiles;
class ThemeImporter;
class StartGuard;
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
class AudioSpectrum;
class Projection;
class AppLauncher;
class ObdReader;
class PhoneMotion;
class DriveSim;

struct E85Options {
    QStringList canIfaces;      // tried in order
    QStringList ibusPorts;      // tried in order
    QString dataDir;            // holds config.json
    bool dataGiven = false;     // --data was on the command line
    QString themesDir;          // empty = keep the remembered one
    int graceSeconds = -1;      // -1 = from config.json
    bool realPoweroff = false;  // image only
    bool startGuard = false;    // the head unit: a theme that stops it twice in a row is swapped for the built-in one
};

// Command-line options shared by both apps (--can, --ibus, --data, --grace, --themes, --real-poweroff).
// An app with options of its own adds them to its parser first and passes it in; it is processed here.
E85Options e85ParseOptions(QCoreApplication &app, QCommandLineParser *appParser = nullptr);

class E85Core {
public:
    explicit E85Core(const E85Options &opt);
    ~E85Core();

    // Puts every service on the QML context under its usual name (Vehicle, Theme, Layouts, Profiles,
    // Vehicles, Packages ...), plus EditorEnabled (false in the head unit, true in the FDC2 Studio),
    // SimW / SimH (E85_PROFILE=<profile id> or E85_SCREEN=WxH) and ScreenProfileId.
    // modelsDir: where added car models live (empty = <dataDir>/models)
    void publishModels(QQmlContext *ctx, const QString &modelsDir);
    // Copies the scene items that come with the build into <root>/models/model, ground, edging and prop (and moves
    // older layouts there). Each is given once only (listed in that folder's .defaults_given), so one the owner
    // deletes does not come back.
    static void seedSceneFolders(const QString &root);
    // S3v: the widgets' own folders: <root>/widgets/models (the model widget's scene items), widgets/gsensor and
    // widgets/visualiser. An older <root>/models is moved into widgets/ the first time (seedSceneFolders).
    static QString modelsDir(const QString &root) { return root + QStringLiteral("/widgets/models"); }
    static QString widgetsDir(const QString &root) { return root + QStringLiteral("/widgets"); }
    // Copies the built-in dial artwork sets (e85ui/art) into <root>/artwork/<set>/ once each (listed in
    // artwork/.defaults_given), and publishes ArtFiles: "<set>_<file>" -> the folder's picture, used before the built-in one.
    static void seedArtwork(const QString &root);
    void publishArtwork(QQmlContext *ctx, const QString &root);
    void publish(QQmlContext *ctx, bool editorEnabled, const QString &modelsDir = QString());

    Config &config() { return *m_config; }
    LayoutManager &layouts() { return *m_layouts; }
    ThemeManager &theme() { return *m_theme; }
    StartGuard *startGuard() { return m_guard.get(); }      // null unless E85Options::startGuard
    ScreenProfiles &profiles() { return *m_profiles; }
    VehicleProfiles &vehicles() { return *m_vehicles; }
    VehicleState &vehicle() { return *m_vehicle; }          // S3: the Studio's Test Drive simulator feeds it
    Projection &projection() { return *m_projection; }

private:
    // declared in construction order, so they are destroyed in reverse
    std::unique_ptr<Config> m_config;
    std::unique_ptr<StartGuard> m_guard;
    std::unique_ptr<VehicleState> m_vehicle;
    std::unique_ptr<PowerManager> m_power;
    std::unique_ptr<ThemeManager> m_theme;
    std::unique_ptr<CanSource> m_can;
    std::unique_ptr<IbusSource> m_ibus;
    std::unique_ptr<LayoutManager> m_layouts;
    std::unique_ptr<BusCommands> m_commands;
    std::unique_ptr<AudioState> m_audio;
    std::unique_ptr<AudioSpectrum> m_spectrum;  // S3v: the music visualiser's sound
    std::unique_ptr<Projection> m_projection;
    std::unique_ptr<ScreenProfiles> m_profiles;
    std::unique_ptr<VehicleProfiles> m_vehicles;
    std::unique_ptr<ThemeImporter> m_importer;
    std::unique_ptr<ObdReader> m_obd;           // OBD-II adapter (the Android app's "Car data: OBD-II")
    std::unique_ptr<PhoneMotion> m_motion;      // the phone's gyro and accelerometer, with OBD
    std::unique_ptr<DriveSim> m_demo;           // the head unit's 3-minute demo drive (the Studio has its own, "Drive")
    void applyCarData();
    std::unique_ptr<AppLauncher> m_apps;        // Android step 2: apps in the CarPlay box, screen shape
};
