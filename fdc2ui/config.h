// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QJsonArray>
#include <QStringList>
#include <QJsonObject>
#include <QJsonValue>
#include <QObject>
#include <QVariant>
#include <QString>
#include <QtGlobal>

// Loads <dataDir>/config.json (same file the image keeps on /data).
// If the file is missing (PC development), it is created with the same
// defaults as br2-external-fdc2os/.../defaults/config.json.
class Config : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString dataDir READ dataDir CONSTANT)
    Q_PROPERTY(bool shaderMask READ shaderMask CONSTANT)   // true when built with the shape-mask shader
    // cards and pieces made of a material can be drawn: false once this device's graphics chip has turned their shader down (headunit/main.cpp)
    Q_PROPERTY(bool materials READ materials NOTIFY settingsChanged)
    Q_PROPERTY(QString layoutPreset READ layoutPreset NOTIFY layoutPresetChanged)
    Q_PROPERTY(QString theme READ theme NOTIFY themeChanged)
    Q_PROPERTY(QString speedUnit READ speedUnit NOTIFY settingsChanged)
    Q_PROPERTY(bool reverseCameraEnabled READ reverseCameraEnabled NOTIFY settingsChanged)
    Q_PROPERTY(QString sportThemeMode READ sportThemeMode NOTIFY sportChanged)   // mean | preset | off
    Q_PROPERTY(QString sportLayoutKey READ sportLayoutPreset NOTIFY sportChanged) // theme shown in Sport when sport_layout_enabled
    Q_PROPERTY(bool sportShiftLight READ sportShiftLight NOTIFY sportChanged)
    Q_PROPERTY(QString driveMode READ driveMode NOTIFY driveChanged)       // off | comfort | eco (Sport is automatic)
    Q_PROPERTY(QString driveView READ driveView NOTIFY driveChanged)       // full | focus | reduced
    Q_PROPERTY(QString comfortTheme READ comfortTheme NOTIFY driveChanged)
    Q_PROPERTY(QString ecoTheme READ ecoTheme NOTIFY driveChanged)
    Q_PROPERTY(bool shrinkDials READ shrinkDials NOTIFY driveChanged)      // dials shrink while a phone is projecting (default off)
    Q_PROPERTY(bool modeSound READ modeSound NOTIFY driveChanged)          // a short tone when the mode changes (default off)
    Q_PROPERTY(QString sportThemeKey READ sportTheme NOTIFY sportChanged)        // theme used when mode = theme
    Q_PROPERTY(bool sportLayoutEnabled READ sportLayoutEnabled NOTIFY sportChanged)
    Q_PROPERTY(int sportDarkenLevel READ sportDarkenLevel NOTIFY sportChanged)   // 1..3 (no longer used)
    Q_PROPERTY(QString sportTransition READ sportTransition NOTIFY sportChanged)       // off | breathe | swell | sweep
    Q_PROPERTY(QString sportTransitionSpeed READ sportTransitionSpeed NOTIFY sportChanged) // quick | smooth | slow
    Q_PROPERTY(bool cameraGuides READ cameraGuides NOTIFY settingsChanged)   // guide lines on the rear camera
    // S3: the camera button (Controls > Camera): shows the rear camera without reverse. Not saved: off after a restart.
    Q_PROPERTY(bool cameraManual READ cameraManual WRITE setCameraManual NOTIFY cameraChanged)
    Q_PROPERTY(QString menuCorner READ menuCorner NOTIFY settingsChanged)   // theme | tl | tr | bl | br
    Q_PROPERTY(QString menuFrom READ menuFrom NOTIFY settingsChanged)       // theme | left | right | bottom
    Q_PROPERTY(QString menuSide READ menuSide NOTIFY settingsChanged)       // left | right
    Q_PROPERTY(QString zcarStyle READ zcarStyle NOTIFY settingsChanged)     // Z4 graphic: wire | cartoon
    Q_PROPERTY(bool zcarSpeed READ zcarSpeed NOTIFY settingsChanged)        // speed lines
    Q_PROPERTY(bool zcarPosts READ zcarPosts NOTIFY settingsChanged)        // lamp posts
    Q_PROPERTY(bool zcarTrees READ zcarTrees NOTIFY settingsChanged)        // roadside trees
    Q_PROPERTY(bool zcarKerbs READ zcarKerbs NOTIFY settingsChanged)        // kerbs and verge
    Q_PROPERTY(double brightness READ brightness NOTIFY settingsChanged)   // screen dimming 0.15..1 (software dim; real backlight comes with the hardware)
    Q_PROPERTY(double climateTemp READ climateTemp NOTIFY settingsChanged)  // simulated climate controls (real IHKA telegrams not mapped yet)
    Q_PROPERTY(int climateFan READ climateFan NOTIFY settingsChanged)
    Q_PROPERTY(bool climateAc READ climateAc NOTIFY settingsChanged)
    Q_PROPERTY(bool climateRecirc READ climateRecirc NOTIFY settingsChanged)
    Q_PROPERTY(bool climateDefrost READ climateDefrost NOTIFY settingsChanged)
    Q_PROPERTY(QString iconPack READ iconPack NOTIFY settingsChanged)   // oem (FDC2 OEM) | cartoon | realistic | neon | blueprint | retro | glass
    Q_PROPERTY(QString menuLayout READ menuLayout NOTIFY settingsChanged)  // panel | sheet
    Q_PROPERTY(bool menuConnection READ menuConnection NOTIFY settingsChanged)   // the menu's foot: OBD / CAN bus
    Q_PROPERTY(QString obdSpeed READ obdSpeed NOTIFY settingsChanged)            // your car, as last timed: slow | medium | fast
    Q_PROPERTY(bool menuLoad READ menuLoad NOTIFY settingsChanged)               // the menu's foot: the gauge limit bar
    Q_PROPERTY(bool reduceMotion READ reduceMotion NOTIFY settingsChanged)  // stops sweeps, scan lines and play-now runs
    Q_PROPERTY(bool zcarScan READ zcarScan NOTIFY settingsChanged)          // moving scan line across the wireframe car
    Q_PROPERTY(int screenRotation READ screenRotation NOTIFY displayChanged)
    Q_PROPERTY(bool dualDisplay READ dualDisplay NOTIFY displayChanged)
    Q_PROPERTY(bool displayDirty READ displayDirty NOTIFY displayChanged)   // rotation / dual changed since start-up
    // S2: the car's own changes to a theme's animated widgets (Widgets menu), never written into the theme:
    //     { "<theme key>": { "<item id>": { "trees": true, ... } } }
    Q_PROPERTY(QVariantMap widgetOverrides READ widgetOverrides NOTIFY settingsChanged)

public:
    explicit Config(const QString &dataDir, QObject *parent = nullptr);

    QString dataDir() const { return m_dir; }
    // S3g: where installed themes keep their own pictures (<root>/packages/<key>): the data folder, apart from
    // the colour palettes folder, so working copies never show in a folder people browse
    QString packagesRoot() const { const QString p = m_json.value("packages_path").toString().trimmed(); return p.isEmpty() ? m_dir : p; }
    bool shaderMask() const {
#ifdef FDC2_SHADERS
        // on by default (true transparent clip to the shape). Start with  FDC2_SHADER_MASK=0 ./fdc2-headunit  to fall back to the opaque cover.
        return !qEnvironmentVariableIsSet("FDC2_SHADER_MASK") || qEnvironmentVariableIntValue("FDC2_SHADER_MASK") != 0;
#else
        return false;
#endif
    }
    bool materials() const { return shaderMask() && !m_noMaterials; }
    void setNoMaterials(bool no) { if (no != m_noMaterials) { m_noMaterials = no; emit settingsChanged(); } }
    QString layoutPreset() const { return m_json.value("layout_preset").toString("bmw_cluster"); }
    // Folder holding the theme folders. config.json "themes_path" (empty = <dataDir>/themes).
    QString themesDir() const;
    void setThemesPath(const QString &path);       // remembered in config.json
    QString theme() const { return m_json.value("theme").toString("amber"); }
    QString sportTheme() const { return m_json.value("sport_theme").toString("sport_red"); }
    QString sportLayoutPreset() const { return m_json.value("sport_layout_preset").toString(""); }
    QJsonObject json() const { return m_json; }
    QJsonValue value(const QString &key, const QJsonValue &def) const { return m_json.contains(key) ? m_json.value(key) : def; }
    void putMany(const QJsonObject &kv);          // set several keys, one save (used by Audio)
    QString speedUnit() const { return m_json.value("speed_unit").toString("mph"); }
    bool reverseCameraEnabled() const { return m_json.value("reverse_camera_enabled").toBool(false); }

    // Sport mode (the car's Sport flag). What it changes is chosen in the settings screen:
    //   sport_theme_mode  "theme"  = switch to sport_theme (any theme, saved ones too)
    //                     (old "darken" mode removed: it is now treated as "preset")
    //                     "off"    = the theme never changes
    //   sport_layout_enabled  true = also switch to the sport layout preset
    // preset = switch to one ready-made colour preset       (old name "theme")
    QString driveMode() const { const QString v = m_json.value("drive_mode").toString("off"); return (v == "comfort" || v == "eco") ? v : QString("off"); }
    QString driveView() const { const QString v = m_json.value("drive_view").toString("full"); return (v == "focus" || v == "reduced") ? v : QString("full"); }
    QString comfortTheme() const { return m_json.value("comfort_theme").toString("amber"); }
    QString ecoTheme() const { return m_json.value("eco_theme").toString("electric_blue"); }
    bool shrinkDials() const { return m_json.value("shrink_dials").toBool(false); }
    bool modeSound() const { return m_json.value("mode_sound").toBool(false); }
    QString sportThemeMode() const {                        // preset | off (the old "mean"/"darken" mode is gone)
        return m_json.value("sport_theme_mode").toString("preset") == "off" ? QString("off") : QString("preset");
    }
    QString sportTransition() const {
        const QString v = m_json.value("sport_transition").toString("breathe");
        return (v == "off" || v == "swell" || v == "sweep") ? v : QString("breathe");
    }
    QString sportTransitionSpeed() const {
        const QString v = m_json.value("sport_transition_speed").toString("smooth");
        return (v == "quick" || v == "slow") ? v : QString("smooth");
    }
    bool sportShiftLight() const { return m_json.value("sport_shift_light").toBool(true); }
    bool sportLayoutEnabled() const { return m_json.value("sport_layout_enabled").toBool(true); }
    int sportDarkenLevel() const { return qBound(1, m_json.value("sport_darken_level").toInt(2), 3); }
    bool cameraGuides() const { return m_json.value("camera_guides").toBool(true); }
    QString menuCorner() const { return m_json.value("menu_corner").toString("theme"); }
    // where the menu comes from: "theme" (as the theme has it) | left | right | bottom. Older settings kept it as a side and a layout
    QString menuFrom() const {
        const QString f = m_json.value("menu_from").toString();
        return !f.isEmpty() ? f : m_json.value("menu_layout").toString() == QLatin1String("sheet") ? QStringLiteral("bottom") : m_json.value("menu_side").toString(QStringLiteral("theme"));
    }
    QString menuSide() const { return m_json.value("menu_side").toString("left"); }
    QString zcarStyle() const { return m_json.value("zcar_style").toString("wire") == "cartoon" ? "cartoon" : "wire"; }
    bool zcarSpeed() const { return m_json.value("zcar_speed_lines").toBool(false); }
    bool zcarPosts() const { return m_json.value("zcar_lamp_posts").toBool(false); }
    bool zcarTrees() const { return m_json.value("zcar_trees").toBool(false); }
    bool zcarKerbs() const { return m_json.value("zcar_kerbs").toBool(true); }
    double brightness() const { return m_json.value("brightness").toDouble(1.0); }
    double climateTemp() const { return m_json.value("climate_temp").toDouble(21.0); }
    int climateFan() const { return m_json.value("climate_fan").toInt(2); }
    bool climateAc() const { return m_json.value("climate_ac").toBool(true); }
    bool climateRecirc() const { return m_json.value("climate_recirc").toBool(false); }
    bool climateDefrost() const { return m_json.value("climate_defrost").toBool(false); }
    QString iconPack() const { return m_json.value("icon_pack").toString("oem"); }
    QString menuLayout() const { return m_json.value("menu_layout").toString("panel"); }
    bool menuConnection() const { return m_json.value("menu_connection").toBool(true); }
    QString obdSpeed() const { return m_json.value("obd_speed").toString(); }
    bool menuLoad() const { return m_json.value("menu_load").toBool(true); }
    Q_INVOKABLE void setMenuConnection(bool on);
    Q_INVOKABLE void setMenuLoad(bool on);
    void setObdSpeed(const QString &kind);
    bool reduceMotion() const { return m_json.value("reduce_motion").toBool(false); }
    bool zcarScan() const { return m_json.value("zcar_scan").toBool(false); }
    Q_INVOKABLE void setMenuCorner(const QString &v);
    Q_INVOKABLE void setMenuFrom(const QString &v);
    Q_INVOKABLE void setMenuSide(const QString &v);
    Q_INVOKABLE void setMenuLayout(const QString &v);
    Q_INVOKABLE void setIconPack(const QString &v);
    Q_INVOKABLE void setBrightness(double v);
    Q_INVOKABLE void setClimate(const QString &key, const QVariant &v);      // temp | fan | ac | recirc | defrost
    QStringList hiddenLayouts() const { QStringList l; for (const QJsonValue &v : m_json.value("hidden_layouts").toArray()) l << v.toString(); return l; }
    void setHiddenLayouts(const QStringList &l);
    Q_INVOKABLE QVariantMap licences() const;                        // About and licences: what FDC2 is built with, on this kind of device
    Q_INVOKABLE QString licenceText(const QString &file) const;
    Q_INVOKABLE void setReduceMotion(bool on);
    Q_INVOKABLE void setZcarStyle(const QString &v);                 // wire | cartoon
    Q_INVOKABLE void setZcarFx(const QString &key, bool on);         // speed_lines | lamp_posts | trees | kerbs | scan
    Q_INVOKABLE void setCameraGuides(bool on);
    QVariantMap widgetOverrides() const { return m_json.value("widget_overrides").toObject().toVariantMap(); }
    Q_INVOKABLE void setWidgetOverride(const QString &themeKey, const QString &itemId, const QString &key, const QVariant &value);
    Q_INVOKABLE void clearWidgetOverrides(const QString &themeKey);    // Widgets menu > Back to theme default
    Q_INVOKABLE void setSportThemeMode(const QString &mode);
    Q_INVOKABLE void setDrive(const QString &key, const QVariant &value);   // drive_mode | drive_view | comfort_theme | eco_theme | shrink_dials | mode_sound
    Q_INVOKABLE void setSportTheme(const QString &key);
    Q_INVOKABLE void setSportLayoutEnabled(bool on);
    Q_INVOKABLE void setSportLayoutPreset(const QString &key);
    Q_INVOKABLE void setSportShiftLight(bool on);
    Q_INVOKABLE void setSportDarkenLevel(int level);
    Q_INVOKABLE void setSportTransition(const QString &mode);
    Q_INVOKABLE void setSportTransitionSpeed(const QString &speed);

    int screenRotation() const { return m_json.value("screen_rotation").toInt(0); }
    bool dualDisplay() const { return m_json.value("dual_display_enabled").toBool(false); }
    bool displayDirty() const { return screenRotation() != m_startRotation || dualDisplay() != m_startDual; }

    // Touch settings screen (each one is saved to config.json straight away).
    Q_INVOKABLE void setScreenRotation(int degrees);        // 0, 90, 180 or 270
    Q_INVOKABLE void setDualDisplay(bool on);
    Q_INVOKABLE void setSpeedUnit(const QString &unit);     // "mph" or "kmh"
    Q_INVOKABLE void setReverseCamera(bool on);
    // Writes display.env + kms.json next to config.json, then quits with exit code 42.
    // On the image, S90fdc2-ui sees 42, re-reads those files and starts the head unit again.
    // On the PC the window just closes - start it again by hand.
    Q_INVOKABLE void applyDisplayAndRestart();

    // Remembers the user's chosen layout preset (saved to config.json).
    void setLayoutPreset(const QString &key);
    // Remembers the user's chosen colour theme (saved to config.json).
    void setTheme(const QString &key);

    bool cameraManual() const { return m_cameraManual; }
    void setCameraManual(bool on) { if (on != m_cameraManual) { m_cameraManual = on; emit cameraChanged(); } }
    Q_INVOKABLE void toggleCamera() { setCameraManual(!m_cameraManual); }

signals:
    void cameraChanged();
    void layoutPresetChanged();
    void themeChanged();
    void settingsChanged();
    void sportChanged();
    void driveChanged();
    void displayChanged();

private:
    bool m_cameraManual = false;
    bool save();
    bool m_saveSoon = false;                 // a slider (brightness): written once, a moment later
    void writeDisplayFiles();
    QString m_dir;
    int m_startRotation = 0;
    bool m_startDual = false;
    bool m_noMaterials = false;
    QJsonObject m_json;
};
