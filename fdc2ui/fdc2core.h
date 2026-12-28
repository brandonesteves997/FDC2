// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// FDC2Core: every car-side service the head unit and the FDC2 Studio share.
// Both apps build one of these, publish it to their QML engine, then load their own window.

#include <QString>
#include <QStringList>
#include <memory>

// Version of this build. Theme packages record the lowest version that can show them.
#define FDC2_HU_VERSION "0.2.0"

class QCoreApplication;
class QCommandLineParser;
class ScreenProfiles;
class VehicleProfiles;
class ThemeImporter;
class StartGuard;
class QQmlContext;
class Config;
class VehicleState;
class ThemeManager;
class CanSource;
class IbusSource;
class LayoutManager;
class BusCommands;
class AudioState;
class AudioSpectrum;
class MediaState;
class TripState;
class LapState;
class Projection;
class CodeWidgets;
class AppLauncher;
class ObdReader;
class Beat;
class Pauses;
class LoadMeter;
class PhoneMotion;
class DriveSim;

struct FDC2Options {
    QStringList canIfaces;      // tried in order
    QStringList ibusPorts;      // tried in order
    QString dataDir;            // holds config.json
    bool dataGiven = false;     // --data was on the command line
    QString themesDir;          // empty = keep the remembered one
    bool startGuard = false;    // the head unit: a theme that stops it twice in a row is swapped for the built-in one
};

// Command-line options shared by both apps (--can, --ibus, --data, --themes).
// An app with options of its own adds them to its parser first and passes it in; it is processed here.
FDC2Options fdc2ParseOptions(QCoreApplication &app, QCommandLineParser *appParser = nullptr);

class FDC2Core {
public:
    explicit FDC2Core(const FDC2Options &opt);
    ~FDC2Core();

    // Puts every service on the QML context under its usual name (Vehicle, Theme, Layouts, Profiles,
    // Vehicles, Packages ...), plus EditorEnabled (false in the head unit, true in the FDC2 Studio),
    // SimW / SimH (FDC2_PROFILE=<profile id> or FDC2_SCREEN=WxH) and ScreenProfileId.
    // modelsDir: where added car models live (empty = <dataDir>/models)
    void publishModels(QQmlContext *ctx, const QString &modelsDir);
    // Copies the scene items that come with the build into <root>/models/model, ground, edging and prop (and moves
    // older layouts there). Each is given once only (listed in that folder's .defaults_given), so one the owner
    // deletes does not come back.
    static void seedSceneFolders(const QString &root);
    // S3v: the widgets' own folders: <root>/widgets/models (the model widget's scene items), widgets/gsensor and
    // widgets/visualiser. An older <root>/models is moved into widgets/ the first time (seedSceneFolders).
    static QString homeData(const QString &sub);       // ~/FDC2-data/<sub>
    static QString modelsDir(const QString &root) { return root + QStringLiteral("/widgets/models"); }
    static QString widgetsDir(const QString &root) { return root + QStringLiteral("/widgets"); }
    static QString codeDir(const QString &root) { return root + QStringLiteral("/widgets/my widgets"); }     // widgets people make: saved from the Studio, and code ones
    // Copies the built-in dial artwork sets (fdc2ui/art) into <root>/artwork/<set>/ once each (listed in
    // artwork/.defaults_given), and publishes ArtFiles: "<set>_<file>" -> the folder's picture, used before the built-in one.
    void publishArtwork(QQmlContext *ctx, const QString &root);
    void publish(QQmlContext *ctx, bool editorEnabled, const QString &modelsDir = QString());

    Config &config() { return *m_config; }
    LayoutManager &layouts() { return *m_layouts; }
    ThemeManager &theme() { return *m_theme; }
    StartGuard *startGuard() { return m_guard.get(); }      // null unless FDC2Options::startGuard
    ScreenProfiles &profiles() { return *m_profiles; }
    LoadMeter &load() { return *m_load; }
    Pauses &pauses() { return *m_pauses; }
    VehicleProfiles &vehicles() { return *m_vehicles; }
    VehicleState &vehicle() { return *m_vehicle; }          // S3: the Studio's Test Drive simulator feeds it
    Projection &projection() { return *m_projection; }

private:
    // declared in construction order, so they are destroyed in reverse
    std::unique_ptr<Config> m_config;
    std::unique_ptr<StartGuard> m_guard;
    std::unique_ptr<VehicleState> m_vehicle;
    std::unique_ptr<ThemeManager> m_theme;
    std::unique_ptr<CanSource> m_can;
    std::unique_ptr<IbusSource> m_ibus;
    std::unique_ptr<LayoutManager> m_layouts;
    std::unique_ptr<BusCommands> m_commands;
    std::unique_ptr<AudioState> m_audio;
    std::unique_ptr<MediaState> m_music;        // the Music player: what is playing
    std::unique_ptr<AudioSpectrum> m_spectrum;  // S3v: the music visualiser's sound
    std::unique_ptr<Projection> m_projection;
    std::unique_ptr<CodeWidgets> m_code;
    std::unique_ptr<ScreenProfiles> m_profiles;
    std::unique_ptr<VehicleProfiles> m_vehicles;
    std::unique_ptr<LapState> m_laps;           // the Lap timer part's stopwatch
    std::unique_ptr<TripState> m_trip;          // the trip and the gear, worked out from speed and rpm
    std::unique_ptr<ThemeImporter> m_importer;
    std::unique_ptr<Pauses> m_pauses;           // when FDC2 stood still, and why (pauses.h)
    int m_pace = 33, m_slowest = 0;
    std::unique_ptr<Beat> m_beat;               // the clock of what moves by itself (beat.h)
    std::unique_ptr<LoadMeter> m_load;          // how hard the screen is to draw (the menu's limit bar)
    std::unique_ptr<ObdReader> m_obd;           // OBD-II adapter (the Android app's "Car data: OBD-II")
    std::unique_ptr<PhoneMotion> m_motion;      // the phone's gyro and accelerometer, with OBD
    std::unique_ptr<DriveSim> m_demo;           // the head unit's 3-minute demo drive (the Studio has its own, "Drive")
    void applyCarData();
    std::unique_ptr<AppLauncher> m_apps;        // Android step 2: apps in the CarPlay box, screen shape
};
