// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "config.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QTimer>
#include <QtGlobal>

namespace {
const char *kDefaults = R"({
  "reverse_camera_enabled": false,
  "dual_display_enabled": false,
  "layout_preset": "bmw_cluster",
  "theme": "amber",
  "themes_path": "",
  "sport_theme": "sport_red",
  "sport_layout_preset": "",
  "speed_unit": "mph",
  "screen_rotation": 0
}
)";
}

Config::Config(const QString &dataDir, QObject *parent) : QObject(parent), m_dir(dataDir)
{
    QDir().mkpath(m_dir);
    const QString path = m_dir + "/config.json";
    if (!QFile::exists(path)) {
        QFile f(path);
        if (f.open(QIODevice::WriteOnly))
            f.write(kDefaults);
        qInfo("Config: created default %s", qPrintable(path));
    }
    QFile f(path);
    QJsonParseError err;
    QJsonDocument doc;
    if (f.open(QIODevice::ReadOnly))
        doc = QJsonDocument::fromJson(f.readAll(), &err);
    if (doc.isObject()) {
        m_json = doc.object();
        qInfo("Config: loaded %s", qPrintable(path));
    } else {
        m_json = QJsonDocument::fromJson(kDefaults).object();
        qWarning("Config: could not read %s, using built-in defaults", qPrintable(path));
    }
    m_startRotation = screenRotation();
    m_startDual = dualDisplay();
}

QString Config::themesDir() const
{
    const QString p = m_json.value("themes_path").toString().trimmed();
    return p.isEmpty() ? m_dir + "/themes" : p;
}

void Config::setThemesPath(const QString &path)
{
    if (m_json.value("themes_path").toString() == path)
        return;
    m_json.insert(QStringLiteral("themes_path"), path);
    save();
}

void Config::setLayoutPreset(const QString &key)
{
    if (m_json.value("layout_preset").toString() == key)
        return;
    m_json.insert(QStringLiteral("layout_preset"), key);
    save();
    emit layoutPresetChanged();
}

void Config::setTheme(const QString &key)
{
    if (m_json.value("theme").toString() == key)
        return;
    m_json.insert(QStringLiteral("theme"), key);
    save();
    emit themeChanged();
}

bool Config::save()
{
    QSaveFile f(m_dir + "/config.json");     // atomic: never leaves a half-written file
    if (!f.open(QIODevice::WriteOnly)) {
        qWarning("Config: cannot write %s", qPrintable(m_dir + "/config.json"));
        return false;
    }
    f.write(QJsonDocument(m_json).toJson());
    if (!f.commit()) {
        qWarning("Config: commit failed for %s", qPrintable(m_dir + "/config.json"));
        return false;
    }
    return true;
}

void Config::setScreenRotation(int degrees)
{
    degrees = ((degrees % 360) + 360) % 360;
    if (degrees % 90 != 0)
        degrees = 0;
    if (screenRotation() == degrees)
        return;
    m_json.insert(QStringLiteral("screen_rotation"), degrees);
    save();
    emit displayChanged();
}

void Config::setDualDisplay(bool on)
{
    if (dualDisplay() == on)
        return;
    m_json.insert(QStringLiteral("dual_display_enabled"), on);
    save();
    emit displayChanged();
}

void Config::setSpeedUnit(const QString &unit)
{
    const QString u = (unit == "kmh") ? "kmh" : "mph";
    if (speedUnit() == u)
        return;
    m_json.insert(QStringLiteral("speed_unit"), u);
    save();
    emit settingsChanged();
}

void Config::setReverseCamera(bool on)
{
    if (reverseCameraEnabled() == on)
        return;
    m_json.insert(QStringLiteral("reverse_camera_enabled"), on);
    save();
    emit settingsChanged();
}

// display.env is sourced by /etc/init.d/S90fdc2-ui; kms.json replaces /etc/kms.json when present.
void Config::writeDisplayFiles()
{
    {
        QSaveFile f(m_dir + "/display.env");
        if (f.open(QIODevice::WriteOnly)) {
            f.write(QByteArray("export QT_QPA_EGLFS_ROTATION=") + QByteArray::number(screenRotation()) + "\n");
            f.write("export QT_QPA_EGLFS_KMS_CONFIG=" + m_dir.toUtf8() + "/kms.json\n");
            f.commit();
        }
    }
    {
        QJsonObject o;
        o.insert("hwcursor", false);
        o.insert("pbuffers", true);
        QJsonArray outs;
        QJsonObject a;
        a.insert("name", "HDMI-A-1");
        a.insert("mode", "current");
        QJsonObject b;
        b.insert("name", "HDMI-A-2");
        b.insert("mode", dualDisplay() ? "current" : "off");
        outs.append(a);
        outs.append(b);
        o.insert("outputs", outs);
        QSaveFile f(m_dir + "/kms.json");
        if (f.open(QIODevice::WriteOnly)) {
            f.write(QJsonDocument(o).toJson());
            f.commit();
        }
    }
}

void Config::applyDisplayAndRestart()
{
    writeDisplayFiles();
    qInfo("Config: display settings written, restarting the head unit (exit 42)");
    QCoreApplication::exit(42);
}

void Config::setDrive(const QString &key, const QVariant &value)
{
    static const QStringList known{"drive_mode", "drive_view", "comfort_theme", "eco_theme", "shrink_dials", "mode_sound"};
    if (!known.contains(key))
        return;
    if (key == "shrink_dials" || key == "mode_sound")
        m_json.insert(key, value.toBool());
    else if (!value.toString().isEmpty())
        m_json.insert(key, value.toString());
    else
        return;
    save();
    emit driveChanged();
}

void Config::setSportThemeMode(const QString &mode)
{
    const QString v = mode == "off" ? QString("off") : QString("preset");
    if (sportThemeMode() == v)
        return;
    m_json.insert(QStringLiteral("sport_theme_mode"), v);
    save();
    emit sportChanged();
}

void Config::setSportTransition(const QString &mode)
{
    if (mode != "off" && mode != "breathe" && mode != "swell" && mode != "sweep")
        return;
    if (sportTransition() == mode)
        return;
    m_json.insert(QStringLiteral("sport_transition"), mode);
    save();
    emit sportChanged();
}

void Config::setSportTransitionSpeed(const QString &speed)
{
    if (speed != "quick" && speed != "smooth" && speed != "slow")
        return;
    if (sportTransitionSpeed() == speed)
        return;
    m_json.insert(QStringLiteral("sport_transition_speed"), speed);
    save();
    emit sportChanged();
}

void Config::setSportTheme(const QString &key)
{
    if (key.isEmpty() || sportTheme() == key)
        return;
    m_json.insert(QStringLiteral("sport_theme"), key);
    save();
    emit sportChanged();
}

void Config::setSportLayoutEnabled(bool on)
{
    if (sportLayoutEnabled() == on)
        return;
    m_json.insert(QStringLiteral("sport_layout_enabled"), on);
    save();
    emit sportChanged();
}

void Config::setSportLayoutPreset(const QString &key)
{
    if (key.isEmpty() || sportLayoutPreset() == key)
        return;
    m_json.insert(QStringLiteral("sport_layout_preset"), key);
    save();
    emit sportChanged();
}

void Config::setSportShiftLight(bool on)
{
    if (sportShiftLight() == on)
        return;
    m_json.insert(QStringLiteral("sport_shift_light"), on);
    save();
    emit sportChanged();
}

void Config::setSportDarkenLevel(int level)
{
    level = qBound(1, level, 3);
    if (sportDarkenLevel() == level)
        return;
    m_json.insert(QStringLiteral("sport_darken_level"), level);
    save();
    emit sportChanged();
}

void Config::setMenuCorner(const QString &v)
{
    m_json.insert(QStringLiteral("menu_corner"), v);
    save();
    emit settingsChanged();
}

void Config::setZcarStyle(const QString &v)
{
    m_json.insert(QStringLiteral("zcar_style"), v == "cartoon" ? QStringLiteral("cartoon") : QStringLiteral("wire"));
    save();
    emit settingsChanged();
}

void Config::setZcarFx(const QString &key, bool on)
{
    if (key != "speed_lines" && key != "lamp_posts" && key != "trees" && key != "kerbs" && key != "scan")
        return;
    m_json.insert(QStringLiteral("zcar_") + key, on);
    save();
    emit settingsChanged();
}

void Config::setMenuFrom(const QString &v)
{
    m_json.insert(QStringLiteral("menu_from"), v);
    save();
    emit settingsChanged();
}

void Config::setMenuSide(const QString &v)
{
    m_json.insert(QStringLiteral("menu_side"), v);
    save();
    emit settingsChanged();
}

void Config::setHiddenLayouts(const QStringList &l)
{
    QJsonArray a;
    for (const QString &s : l) a.append(s);
    m_json.insert(QStringLiteral("hidden_layouts"), a);
    save();
    emit settingsChanged();
}

void Config::setBrightness(double v)
{
    m_json.insert(QStringLiteral("brightness"), qBound(0.15, v, 1.0));
    if (!m_saveSoon) {
        m_saveSoon = true;
        QTimer::singleShot(500, this, [this] { m_saveSoon = false; save(); });
    }
    emit settingsChanged();
}

void Config::setClimate(const QString &key, const QVariant &v)
{
    if (key == QLatin1String("temp"))
        m_json.insert(QStringLiteral("climate_temp"), qBound(16.0, v.toDouble(), 28.0));
    else if (key == QLatin1String("fan"))
        m_json.insert(QStringLiteral("climate_fan"), qBound(0, v.toInt(), 7));
    else if (key == QLatin1String("ac") || key == QLatin1String("recirc") || key == QLatin1String("defrost"))
        m_json.insert(QStringLiteral("climate_") + key, v.toBool());
    else
        return;
    save();
    emit settingsChanged();
}

void Config::setIconPack(const QString &v)
{
    static const QStringList ok = { QStringLiteral("oem"), QStringLiteral("cartoon"), QStringLiteral("realistic"), QStringLiteral("neon"),
                                    QStringLiteral("blueprint"), QStringLiteral("retro"), QStringLiteral("glass") };
    m_json.insert(QStringLiteral("icon_pack"), ok.contains(v) ? v : QStringLiteral("oem"));
    save();
    emit settingsChanged();
}

void Config::setMenuLayout(const QString &v)
{
    m_json.insert(QStringLiteral("menu_layout"), v == QStringLiteral("sheet") ? v : QStringLiteral("panel"));
    save();
    emit settingsChanged();
}

void Config::setReduceMotion(bool on)
{
    m_json.insert(QStringLiteral("reduce_motion"), on);
    save();
    emit settingsChanged();
}

void Config::setMenuConnection(bool on)
{
    m_json.insert(QStringLiteral("menu_connection"), on);
    save();
    emit settingsChanged();
}

// the car's OBD, timed each time it connects: kept, so the menu knows it before the next connection
void Config::setObdSpeed(const QString &kind)
{
    if (kind == obdSpeed()) return;
    m_json.insert(QStringLiteral("obd_speed"), kind);
    save();
    emit settingsChanged();
}

void Config::setMenuLoad(bool on)
{
    m_json.insert(QStringLiteral("menu_load"), on);
    save();
    emit settingsChanged();
}

void Config::putMany(const QJsonObject &kv)
{
    for (auto it = kv.begin(); it != kv.end(); ++it)
        m_json.insert(it.key(), it.value());
    save();
}

void Config::setWidgetOverride(const QString &themeKey, const QString &itemId, const QString &key, const QVariant &value)
{
    if (themeKey.isEmpty() || itemId.isEmpty() || key.isEmpty())
        return;
    QJsonObject all = m_json.value("widget_overrides").toObject();
    QJsonObject theme = all.value(themeKey).toObject();
    QJsonObject item = theme.value(itemId).toObject();
    item.insert(key, QJsonValue::fromVariant(value));
    theme.insert(itemId, item);
    all.insert(themeKey, theme);
    m_json.insert(QStringLiteral("widget_overrides"), all);
    save();
    emit settingsChanged();
}

void Config::clearWidgetOverrides(const QString &themeKey)
{
    QJsonObject all = m_json.value("widget_overrides").toObject();
    if (!all.contains(themeKey))
        return;
    all.remove(themeKey);
    m_json.insert(QStringLiteral("widget_overrides"), all);
    save();
    emit settingsChanged();
}

void Config::setCameraGuides(bool on)
{
    if (cameraGuides() == on)
        return;
    m_json.insert(QStringLiteral("camera_guides"), on);
    save();
    emit settingsChanged();
}

QVariantMap Config::licences() const
{
#if defined(Q_OS_ANDROID)
    const QString here = QStringLiteral("android");
#elif defined(Q_OS_WIN)
    const QString here = QStringLiteral("windows");
#else
    const QString here = QStringLiteral("linux");
#endif
    QFile f(QStringLiteral(":/licences/list.json"));
    if (!f.open(QIODevice::ReadOnly))
        return QVariantMap();
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    QVariantList l;
    for (const QJsonValue &v : o.value("items").toArray()) {
        QVariantMap m = v.toObject().toVariantMap();
        const QString in = m.value("in").toString();
        if (in != QLatin1String("all") && in != here)
            continue;
        if (m.value("name").toString() == QLatin1String("Qt"))
            m["name"] = QStringLiteral("Qt ") + QString::fromLatin1(qVersion());
        if (m.value("name").toString().startsWith(QLatin1String("Qt"))) {        // the source of the very version in here
            const QString v = QString::fromLatin1(qVersion());
            m["web"] = QStringLiteral("https://download.qt.io/archive/qt/") + v.section('.', 0, 1) + '/' + v + '/';
        }
        l << m;
    }
    QString source = o.value("source").toString();
#ifdef FDC2_COMMIT
    source += QStringLiteral("/tree/") + QStringLiteral(FDC2_COMMIT);
#endif
    return QVariantMap{ { "items", l }, { "source", source }, { "version", QCoreApplication::applicationVersion() } };
}

QString Config::licenceText(const QString &file) const
{
    QFile f(QStringLiteral(":/licences/") + QString(file).remove('/'));
    if (!f.open(QIODevice::ReadOnly))
        return QString();
    static const QRegularExpression broken(QStringLiteral("(?<=\\S)\\r?\\n(?=\\S)"));       // lines broken for a wide page run on, so they fit a narrow one
    return QString::fromUtf8(f.readAll()).replace(broken, QStringLiteral(" "));
}
