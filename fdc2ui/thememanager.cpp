// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include <vector>
#include <cmath>
#include "thememanager.h"
#include "config.h"
#include "vehiclestate.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFontDatabase>
#include <QHash>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QUrl>

namespace {
const QColor kAmber("#FF6B00");

struct Builtin { const char *file; const char *json; };
// The ready-made colour sets, named after what they look like, in the order they are listed. The first is the one used when
// nothing else is chosen; "sport_red" is only used automatically while the car's Sport flag is on.
const Builtin kBuiltins[] = {
    { "amber", R"({"name": "Amber", "accent": "#FF8C1A", "needle": "#FFC24D", "backlight": "#FF8C1A", "text": "#F7F5F3", "dim_text": "#B0A296", "bg": "#0B0805", "bg2": "#1C130B", "card": "#1D150F", "card_border": "#4E3C2C", "track": "#3C2D20", "button": "#2A1F16", "panel": "#F2150F0A", "viewport": "#0A0705", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.0, "secondary": "#FFD9A0", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "electric_blue", R"({"name": "Electric blue", "accent": "#2E9BFF", "needle": "#FFFFFF", "backlight": "#2E9BFF", "text": "#F3F4F7", "dim_text": "#96A1B0", "bg": "#05080B", "bg2": "#0B121C", "card": "#0F151D", "card_border": "#2C3A4E", "track": "#202C3C", "button": "#161E2A", "panel": "#F20A0E15", "viewport": "#05070A", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.8, "secondary": "#7FD4FF", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "signal_red", R"({"name": "Signal red", "accent": "#FF3B3B", "needle": "#FFFFFF", "backlight": "#FF3B3B", "text": "#F6F4F3", "dim_text": "#AC9B9A", "bg": "#0A0606", "bg2": "#190E0D", "card": "#1B1111", "card_border": "#493331", "track": "#382624", "button": "#271A19", "panel": "#F2130C0C", "viewport": "#0A0606", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.5, "secondary": "#FFB3A8", "red_zone": "#FF5A4D", "warning_zone": "#FFB020"})" },
    { "neon_pink", R"({"name": "Neon pink", "accent": "#FF4FB0", "needle": "#38E1FF", "backlight": "#FF4FB0", "text": "#F6F3F7", "dim_text": "#AA95B1", "bg": "#0A050B", "bg2": "#180A1D", "card": "#190E1D", "card_border": "#472A50", "track": "#351F3D", "button": "#25152B", "panel": "#F2120915", "viewport": "#09050B", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.0, "secondary": "#38E1FF", "red_zone": "#FF4D6D", "warning_zone": "#FFD24D"})" },
    { "violet", R"({"name": "Violet", "accent": "#A874FF", "needle": "#E8D6FF", "backlight": "#A874FF", "text": "#F4F3F7", "dim_text": "#A096B0", "bg": "#07050B", "bg2": "#110B1C", "card": "#140F1D", "card_border": "#392C4E", "track": "#2A203C", "button": "#1D162A", "panel": "#F20E0A15", "viewport": "#07050A", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.4, "secondary": "#FF8FD6", "red_zone": "#FF4D6D", "warning_zone": "#FFD24D"})" },
    { "teal", R"({"name": "Teal", "accent": "#1FD1C1", "needle": "#FF8A5C", "backlight": "#1FD1C1", "text": "#F3F7F7", "dim_text": "#95AFB1", "bg": "#050B0B", "bg2": "#0A1B1D", "card": "#0E1C1D", "card_border": "#2A4E50", "track": "#1F3B3D", "button": "#152A2B", "panel": "#F2091415", "viewport": "#050A0B", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.2, "secondary": "#8AF0E4", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "lime_green", R"({"name": "Lime green", "accent": "#A6E22E", "needle": "#FFFFFF", "backlight": "#A6E22E", "text": "#F5F6F3", "dim_text": "#A2AC9A", "bg": "#080A06", "bg2": "#12190D", "card": "#151B11", "card_border": "#3B4931", "track": "#2C3824", "button": "#1F2719", "panel": "#F20F130C", "viewport": "#070A06", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.6, "secondary": "#E6F59A", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "forest_green", R"({"name": "Forest green", "accent": "#4FC97A", "needle": "#F2D06B", "backlight": "#4FC97A", "text": "#F3F7F4", "dim_text": "#96B0A1", "bg": "#050B08", "bg2": "#0B1C12", "card": "#0F1D15", "card_border": "#2C4E3A", "track": "#203C2C", "button": "#162A1E", "panel": "#F20A150E", "viewport": "#050A07", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.2, "secondary": "#F2D06B", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "gold", R"({"name": "Gold", "accent": "#E6B94A", "needle": "#FFF3D1", "backlight": "#E6B94A", "text": "#F6F5F3", "dim_text": "#ACA79A", "bg": "#0A0906", "bg2": "#19160D", "card": "#1B1811", "card_border": "#494231", "track": "#383224", "button": "#272319", "panel": "#F213110C", "viewport": "#0A0806", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.8, "secondary": "#F7DFA0", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "copper", R"({"name": "Copper", "accent": "#E08A5B", "needle": "#FFE0CC", "backlight": "#E08A5B", "text": "#F6F4F3", "dim_text": "#AD9F99", "bg": "#0A0706", "bg2": "#1A100C", "card": "#1B1310", "card_border": "#4B382F", "track": "#392923", "button": "#281D18", "panel": "#F2140E0B", "viewport": "#0A0706", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 1.4, "secondary": "#7FC8BE", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "ice_white", R"({"name": "Ice white", "accent": "#DCEBFA", "needle": "#FF5247", "backlight": "#DCEBFA", "text": "#F4F5F6", "dim_text": "#9BA3AB", "bg": "#06080A", "bg2": "#0E1318", "card": "#12161A", "card_border": "#333D47", "track": "#262E36", "button": "#1A2026", "panel": "#F20C0F13", "viewport": "#060809", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.6, "secondary": "#8FC4F2", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "graphite", R"({"name": "Graphite", "accent": "#C9CDD3", "needle": "#FF6A3D", "backlight": "#C9CDD3", "text": "#F4F5F5", "dim_text": "#A1A2A6", "bg": "#080809", "bg2": "#111315", "card": "#141517", "card_border": "#3A3C41", "track": "#2B2D31", "button": "#1E1F22", "panel": "#F20E0F10", "viewport": "#070708", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.4, "secondary": "#9BA3AE", "red_zone": "#FF3B30", "warning_zone": "#FFB020"})" },
    { "daylight", R"({"name": "Daylight", "light": true, "night_theme": "graphite", "accent": "#1463B8", "needle": "#D92D20", "backlight": "#1463B8", "text": "#111A24", "dim_text": "#53616F", "bg": "#E9EEF3", "bg2": "#D7E0E8", "card": "#FFFFFF", "card_border": "#2B000000", "shadow": "#22102030", "track": "#CBD6E0", "button": "#DDE5EC", "panel": "#F7FFFFFF", "viewport": "#FFFFFF", "on_accent": "#FFFFFF", "good": "#007545", "radius": 1.6, "secondary": "#0B7F8C", "red_zone": "#D92D20", "warning_zone": "#B25E00"})" },
    { "warm_paper", R"({"name": "Warm paper", "light": true, "night_theme": "copper", "accent": "#9A4A17", "needle": "#B3261E", "backlight": "#9A4A17", "text": "#2A2018", "dim_text": "#6B5B4B", "bg": "#F3ECDF", "bg2": "#E6DAC6", "card": "#FFFBF3", "card_border": "#2B000000", "shadow": "#22102030", "track": "#DDCFB8", "button": "#EBE0CE", "panel": "#F7FFFBF3", "viewport": "#FFFBF3", "on_accent": "#FFFFFF", "good": "#007545", "radius": 1.4, "secondary": "#3E6B4F", "red_zone": "#D92D20", "warning_zone": "#B25E00"})" },
    { "sport_red", R"({"name": "Sport red", "accent": "#FF2F1F", "needle": "#FFFFFF", "backlight": "#FF2F1F", "text": "#F6F4F4", "dim_text": "#A89F9F", "bg": "#090707", "bg2": "#161110", "card": "#181413", "card_border": "#433837", "track": "#332A29", "button": "#231D1C", "panel": "#F2110E0D", "viewport": "#090707", "on_accent": "#0A0A0A", "good": "#46C98F", "radius": 0.3, "secondary": "#FFC400", "red_zone": "#FF2F1F", "warning_zone": "#FFC400", "shift_light": true})" },
};
// The sets that came before December 2026: a settings file that still names one gets the nearest of the new ones
const struct { const char *was; const char *now; } kRenamed[] = {
    { "ember", "amber" },
    { "gta6_vice", "neon_pink" },
    { "forza_horizon", "electric_blue" },
    { "nfs_heat", "gold" },
    { "audi_red", "signal_red" },
    { "ferrari_giallo", "gold" },
    { "lambo_verde", "lime_green" },
    { "arcade_dusk", "neon_pink" },
    { "tape_deck", "copper" },
    { "bavarian_blue", "electric_blue" },
    { "tri_stripe", "electric_blue" },
    { "sport", "sport_red" },
    { "ultraviolet", "violet" },
    { "glacier", "daylight" },
    { "ink", "graphite" },
    { "forest_lime", "lime_green" },
    { "bmw_amber", "amber" },
};
// ... and their folders are taken out of the colour palettes folder, if the file in them was never changed (its MD5 is one of these)
const char *kRetired[] = { "arcade_dusk", "audi_red", "bavarian_blue", "bmw_amber", "bmw_purist", "carbon_red", "cortana_ai", "dusk_lilac", "ember", "ferrari_giallo", "forest_lime", "forza_horizon", "glacier", "gta6_vice", "heritage_cream", "ice_blue", "ink", "lambo_verde", "midnight_gold", "mono_light", "moodboard_dark", "moodboard_light", "nfs_heat", "racing_green", "sage_sand", "signal_yellow", "sport", "stealth", "sunset_drive", "tape_deck", "teal_digital", "tri_stripe", "ultraviolet" };
const char *kRetiredSums[] = {
    "01add5aad80c7441124427bbe284e47c",
    "01fbfb4d05ecd34398900310f686ccd3",
    "0423e2db059c257bc6ab8ae6ac8916aa",
    "046bd4ae507be0f5a917b21eedc5c171",
    "17a6f143044fe8cf782fc177cc3e331d",
    "26ce6fdc34b2cc2b911efd58ac5b31b3",
    "2cff4c35099a581e6b07bd81635db189",
    "37f0303265470212853ec4bb5b26ccad",
    "451b557a2a43350e6a8034c39325104a",
    "4b7881184f2535875bf58213f55541e4",
    "4e165aea1836f6c3e6ed62006e66a1ab",
    "532f207f3bb9056e4720e82b31b10da5",
    "56e7f8d041be695f241fb6fdbf5bdc28",
    "576aa2a7c436b80939b17ff8f59d9b1b",
    "5fcbe42e9ff274071795377bb13b4d0a",
    "6b4709c35ac54d43a135530f4229f7d3",
    "6c4e808c479b9d319f2e15da5645c8c5",
    "79cc06172ae4482041d909b8fa49dfae",
    "8bc98fdd1842cad751af7dfc0f3b2a3c",
    "920f6e7f30abdeade839853203ac08c7",
    "98952f137d830cc023397e56ed6f8032",
    "9c51c25cae977d92d5cc245f81cf04ba",
    "9cbb96b2a441d51e8a29858b54759d77",
    "a3de3ac8649465c68dcabcb681d1d154",
    "a51529f7b3af2d1b17900a423c9d8834",
    "a723ccb6343288b71a4ee0c99e440f50",
    "c18428b7c96e5e5e223603db1098992a",
    "c3793878c129d4aa1774f72ed690b735",
    "c7a03248c7456cdca99129c407516a34",
    "cee822d5f46ed99d0a998f012214a93a",
    "d119dbbefb97079f8df61248a7ee8c09",
    "d3a422a133dec838f769d19da0a6277f",
    "d9923e33afa02289d3b990c71b086b61",
    "e4f501321b3f9df413c0fd18c575e8de",
    "e6fdf2029191f9a8432a6fe2bb4b4c9a",
    "eb752c8439b07de2a6c62e8824b7e032",
    "f9ee78c207a11ae21ea28e10f1efb57c",
};
const char *kSavedDir = "saved themes";      // your own copies live in <themes>/saved themes/<key>/
const char *kGauges[] = { "default", "rpm", "speed", "coolant", "oil", "fuel", "volt", "throttle" };
const char *kCycle[] = { "amber", "electric_blue", "signal_red", "neon_pink", "violet", "teal", "lime_green", "forest_green", "gold", "copper", "ice_white", "graphite", "daylight", "warm_paper" };
}

namespace {
// Colour roles: new meaningful name <-> old key (nullptr = new role). Both spellings are read from files.
struct RoleDef { const char *nw; const char *old; };
const RoleDef kRoles[] = {
    { "background", "bg" }, { "background_glow", "bg2" }, { "surface", "card" }, { "surface_outline", "card_border" },
    { "menu_panel", "panel" }, { "media_area", "viewport" }, { "shadow", "shadow" }, { "scrim", "veil" },
    { "primary", "accent" }, { "on_primary", "on_accent" }, { "secondary", nullptr }, { "backlight", "backlight" },
    { "text", "text" }, { "text_secondary", "dim_text" }, { "text_on_gauges", "dial_text" },
    { "button", "button" }, { "button_outline", "outline" }, { "icon", nullptr },
    { "needle", "needle" }, { "scale_marks", nullptr }, { "scale_track", "track" },
    { "red_zone", nullptr }, { "warning_zone", nullptr },
    { "success", "good" }, { "warning", nullptr }, { "error", nullptr }, { "info", nullptr },
    { "car_lines", nullptr }, { "car_highlight", nullptr }, { "lamp_off", nullptr },
    { "carplay_frame", nullptr }, { "roof_panel", nullptr },
    { "needle_hub", nullptr },
    { "infill", nullptr },
    { "gauge_labels", nullptr },
    { "car_roof", nullptr },
    { "car_wheels", nullptr },
    { "car_fault", nullptr },
    { "car_glass", nullptr },
    { "car_headlights", nullptr },
    { "car_taillights", nullptr },
    { "car_signal", nullptr },
    { "car_highbeam", nullptr },
    { "car_reverse", nullptr },
    { "lamp_signal", nullptr },
    { "lamp_beam", nullptr },
    { "lamp_high", nullptr },
    { "lamp_alert", nullptr },
    { "lamp_info", nullptr },
    { "car_paint", nullptr },
    { "solid_paint", nullptr },
    { "solid_roof", nullptr },
    { "solid_wheels", nullptr },
    { "solid_tyres", nullptr },
    { "solid_brakes", nullptr },
    { "solid_glass", nullptr },
    { "solid_interior", nullptr },
    { "solid_seats", nullptr },
    { "solid_trim", nullptr },
    { "solid_chrome", nullptr },
    { "solid_exhaust", nullptr },
    { "solid_mirrors", nullptr },
    { "car_ink", nullptr },
    { "road_marks", nullptr },
};
// settings that live in the theme's "look" object
const char *kLookKeys[] = { "radius", "outlines", "shift_light", "clock_style", "obc_style", "light", "night_theme", "icon_pack",   // icon_pack: S2
                             "bg_picture", "bg_pic_place" };   // S3g: a picture behind everything (Colours > Background) and how it sits

struct EditDef { const char *key; const char *label; const char *group; QColor ThemeManager::Look::*col; };
// flat key (old key where the role has one), name shown in the menu, group heading
const EditDef kEdit[] = {
    { "bg", "Background", "Surfaces", &ThemeManager::Look::bg },
    { "bg2", "Background glow", "Surfaces", &ThemeManager::Look::bg2 },
    { "card", "Cards", "Surfaces", &ThemeManager::Look::card },
    { "card_border", "Card outline", "Surfaces", &ThemeManager::Look::cardBorder },
    { "panel", "Menu panel", "Surfaces", &ThemeManager::Look::panel },
    { "viewport", "Media area", "Surfaces", &ThemeManager::Look::viewport },
    { "carplay_frame", "App window", "Surfaces", &ThemeManager::Look::carplayFrame },
    { "accent", "Primary (buttons, selected)", "Brand", &ThemeManager::Look::accent },
    { "on_accent", "Text on primary", "Brand", &ThemeManager::Look::onAccent },
    { "secondary", "Secondary highlight", "Brand", &ThemeManager::Look::secondary },
    { "backlight", "Backlight glow", "Brand", &ThemeManager::Look::backlight },
    { "text", "Text", "Text", &ThemeManager::Look::text },
    { "dim_text", "Secondary text", "Text", &ThemeManager::Look::dimText },
    { "dial_text", "Gauge numbers", "Text", &ThemeManager::Look::dialText },
    { "gauge_labels", "Gauge labels", "Text", &ThemeManager::Look::gaugeLabels },
    { "icon", "Icons", "Text", &ThemeManager::Look::icon },
    { "button", "Buttons", "Controls", &ThemeManager::Look::button },
    { "outline", "Button outline", "Controls", &ThemeManager::Look::outline },
    { "roof_panel", "Roof and window buttons", "Controls", &ThemeManager::Look::roofPanel },
    { "needle", "Needle", "Gauges", &ThemeManager::Look::needle },
    { "needle_hub", "Needle hub", "Gauges", &ThemeManager::Look::needleHub },
    { "track", "Dial sweep (empty part)", "Gauges", &ThemeManager::Look::track },
    { "infill", "Dial infill (lit part)", "Gauges", &ThemeManager::Look::infill },
    { "red_zone", "Red zone", "Gauges", &ThemeManager::Look::redZone },
    { "warning_zone", "Warning zone", "Gauges", &ThemeManager::Look::warningZone },
    { "car_lines", "Model lines", "Model", &ThemeManager::Look::carLines },
    { "car_roof", "Roof lines", "Model", &ThemeManager::Look::carRoof },
    { "car_wheels", "Wheel lines", "Model", &ThemeManager::Look::carWheels },
    { "car_glass", "Glass lines", "Model", &ThemeManager::Look::carGlass },
    { "car_paint", "Edging stripe", "Model", &ThemeManager::Look::carPaint },
    { "solid_paint", "Paint", "MODEL (SOLID)", &ThemeManager::Look::solidPaint },
    { "solid_roof", "Soft top", "MODEL (SOLID)", &ThemeManager::Look::solidRoof },
    { "solid_wheels", "Wheels", "MODEL (SOLID)", &ThemeManager::Look::solidWheels },
    { "solid_tyres", "Tyres", "MODEL (SOLID)", &ThemeManager::Look::solidTyres },
    { "solid_brakes", "Brakes", "MODEL (SOLID)", &ThemeManager::Look::solidBrakes },
    { "solid_glass", "Glass", "MODEL (SOLID)", &ThemeManager::Look::solidGlass },
    { "solid_interior", "Interior", "MODEL (SOLID)", &ThemeManager::Look::solidInterior },
    { "solid_seats", "Seats", "MODEL (SOLID)", &ThemeManager::Look::solidSeats },
    { "solid_trim", "Trim and grille", "MODEL (SOLID)", &ThemeManager::Look::solidTrim },
    { "solid_chrome", "Chrome", "MODEL (SOLID)", &ThemeManager::Look::solidChrome },
    { "solid_exhaust", "Exhaust", "MODEL (SOLID)", &ThemeManager::Look::solidExhaust },
    { "solid_mirrors", "Mirror strip", "MODEL (SOLID)", &ThemeManager::Look::solidMirrors },
    { "road_marks", "Road lines", "Model", &ThemeManager::Look::roadMarks },
    { "car_highlight", "Scan line", "Model", &ThemeManager::Look::carHighlight },
    { "car_fault", "Brake glow", "Model", &ThemeManager::Look::carFault },
    { "car_headlights", "Headlights", "Model", &ThemeManager::Look::carHeadlights },
    { "car_highbeam", "High beam", "Model", &ThemeManager::Look::carHighbeam },
    { "car_taillights", "Tail lights", "Model", &ThemeManager::Look::carTaillights },
    { "car_signal", "Indicators", "Model", &ThemeManager::Look::carSignal },
    { "car_reverse", "Reverse light", "Model", &ThemeManager::Look::carReverse },
    { "lamp_off", "Lamp off", "Warning lamps", &ThemeManager::Look::lampOff },
    { "lamp_signal", "Turn signals", "Warning lamps", &ThemeManager::Look::lampSignal },
    { "lamp_beam", "Beams and cruise", "Warning lamps", &ThemeManager::Look::lampBeam },
    { "lamp_high", "High beam", "Warning lamps", &ThemeManager::Look::lampHigh },
    { "lamp_alert", "Brake, doors, Sport", "Warning lamps", &ThemeManager::Look::lampAlert },
    { "lamp_info", "Lock and reverse", "Warning lamps", &ThemeManager::Look::lampInfo },
    { "good", "Success", "Status", &ThemeManager::Look::good },
    { "warning", "Warning", "Status", &ThemeManager::Look::warning },
    { "error", "Error", "Status", &ThemeManager::Look::error },
    { "info", "Info", "Status", &ThemeManager::Look::info },
};

QString slug(const QString &name)
{
    QString s = name.toLower();
    s.replace(QRegularExpression("[^a-z0-9]+"), "_");
    while (s.startsWith('_')) s.remove(0, 1);
    while (s.endsWith('_')) s.chop(1);
    return s.isEmpty() ? QString("theme") : s;
}

void copyDir(const QString &from, const QString &to)
{
    const QDir src(from);
    if (!src.exists())
        return;
    QDir().mkpath(to);
    const QFileInfoList list = src.entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QFileInfo &fi : list) {
        const QString dst = to + "/" + fi.fileName();
        if (fi.isDir()) {
            copyDir(fi.filePath(), dst);
        } else {
            QFile::remove(dst);
            QFile::copy(fi.filePath(), dst);
        }
    }
}
}

ThemeManager::ThemeManager(VehicleState *vehicle, Config *config, QObject *parent)
    : QObject(parent), m_v(vehicle), m_cfg(config)
{
    seedDefaults();
    connect(&m_timer, &QTimer::timeout, this, &ThemeManager::update);
    m_fadeTimer.setInterval(33);
    connect(&m_fadeTimer, &QTimer::timeout, this, &ThemeManager::fadeTick);
    m_timer.start(100);
    update();
}

void ThemeManager::seedDefaults()
{
    const QString root = m_cfg->themesDir();
    QDir().mkpath(root + "/" + kSavedDir);
    qInfo("Themes: folder is %s", qPrintable(root));
    for (const char *k : kRetired) {                     // the old ready-made sets go; one you changed is yours and stays
        QFile f(root + "/" + k + "/theme.json");
        if (!f.open(QIODevice::ReadOnly))
            continue;
        const QByteArray sum = QCryptographicHash::hash(f.readAll(), QCryptographicHash::Md5).toHex();
        f.close();
        for (const char *m : kRetiredSums)
            if (sum == m) {
                f.remove();
                QDir().rmdir(root + "/" + k);            // only when nothing else is in it
                break;
            }
    }
    for (const Builtin &b : kBuiltins) {
        const QString folder = root + "/" + b.file;
        if (QFile::exists(folder + "/theme.json") || QFile::exists(folder + ".json"))
            continue;                                    // already there (yours wins)
        QDir().mkpath(folder);                           // S3g: just the palette file (its dials / needles folders are optional)
        QFile f(folder + "/theme.json");
        if (f.open(QIODevice::WriteOnly))
            f.write(QJsonDocument(QJsonDocument::fromJson(b.json).object()).toJson(QJsonDocument::Indented));
    }
}

// Theme (cached): <themes>/<key>/theme.json, else the older flat <themes>/<key>.json,
// else the built-in copy; empty object if none exists. Remembers the theme's folder.
QJsonObject ThemeManager::info(const QString &key)
{
    auto it = m_cache.constFind(key);
    if (it != m_cache.constEnd())
        return it.value();
    const QString root = m_cfg->themesDir();
    auto readFile = [](const QString &path) {
        QJsonObject obj;
        QFile f(path);
        if (f.open(QIODevice::ReadOnly)) {
            const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
            if (d.isObject())
                obj = d.object();
        }
        return obj;
    };
    QString folder;
    QJsonObject o;
    if (key.startsWith(QStringLiteral("packages/"))) {   // S3g: an installed theme's pictures live under the data folder
        o = readFile(m_cfg->packagesRoot() + "/" + key + "/theme.json");
        if (!o.isEmpty())
            folder = m_cfg->packagesRoot() + "/" + key;
    }
    if (o.isEmpty()) o = readFile(root + "/" + key + "/theme.json");
    if (!o.isEmpty() && folder.isEmpty())
        folder = root + "/" + key;
    else
        o = readFile(root + "/" + key + ".json");
    if (o.isEmpty()) {
        for (const Builtin &b : kBuiltins)
            if (key == b.file)
                o = QJsonDocument::fromJson(b.json).object();
        if (o.isEmpty())
            for (const auto &r : kRenamed)
                if (key == QLatin1String(r.was))
                    return info(QString::fromLatin1(r.now));
    }
    m_cache.insert(key, o);
    m_folders.insert(key, folder);
    return o;
}

// Which graphics exist: <folder>/<sub>/<gauge>.svg for each gauge name (and "default").
QVariantMap ThemeManager::scanGraphics(const QString &folder, const QString &sub) const
{
    QVariantMap found;
    if (folder.isEmpty())
        return found;
    for (const char *g : kGauges) {
        const QString path = folder + "/" + sub + "/" + g + ".svg";
        if (QFileInfo::exists(path))
            found.insert(g, QString::fromUtf8(QUrl::fromLocalFile(path).toEncoded()));
    }
    // S3g: pictures for one item (item_<id>.svg / .png) and any other named picture, by file name without its ending
    const QStringList exts{ "svg", "png", "jpg", "jpeg" };
    for (const QFileInfo &fi : QDir(folder + "/" + sub).entryInfoList(QDir::Files, QDir::Name)) {
        if (!exts.contains(fi.suffix().toLower()) || found.contains(fi.completeBaseName()))
            continue;
        found.insert(fi.completeBaseName(), QString::fromUtf8(QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded()));
    }
    return found;
}

// the theme's own lettering: fonts/<name>.ttf, each loaded once for as long as the program runs
QVariantMap ThemeManager::scanFonts(const QString &folder) const
{
    static QHash<QString, QString> loaded;                    // the file and its size -> its family
    QVariantMap found;
    if (folder.isEmpty())
        return found;
    for (const QFileInfo &fi : QDir(folder + "/fonts").entryInfoList({ "*.ttf", "*.otf" }, QDir::Files, QDir::Name)) {
        if (fi.size() > 6 * 1024 * 1024)
            continue;
        const QString k = fi.fileName() + "|" + QString::number(fi.size());
        if (!loaded.contains(k)) {
            const QStringList fam = QFontDatabase::applicationFontFamilies(QFontDatabase::addApplicationFont(fi.absoluteFilePath()));
            loaded.insert(k, fam.value(0));
        }
        if (!loaded.value(k).isEmpty())
            found.insert(QStringLiteral("own_") + fi.completeBaseName(), loaded.value(k));
    }
    return found;
}

// info/ pictures: <folder>/info/clock.svg, obc.svg, default.svg (also .png / .jpg)
QVariantMap ThemeManager::scanInfo(const QString &folder) const
{
    QVariantMap found;
    if (folder.isEmpty())
        return found;
    static const char *names[] = { "default", "clock", "obc" };
    static const char *exts[] = { "svg", "png", "jpg" };
    for (const char *n : names)
        for (const char *e : exts) {
            const QString path = folder + "/info/" + n + "." + e;
            if (QFileInfo::exists(path)) {
                found.insert(n, QString::fromUtf8(QUrl::fromLocalFile(path).toEncoded()));
                break;
            }
        }
    return found;
}

QStringList ThemeManager::keys(bool withSport)
{
    QStringList list;
    for (const char *k : kCycle)
        list << k;
    const QString root = m_cfg->themesDir();
    auto add = [&](const QString &key) {
        if (!key.isEmpty() && (withSport || key != "sport_red") && !list.contains(key))
            list << key;
    };
    // your own theme folders (and older flat .json files) are added to the end of the cycle
    const QDir top(root);
    for (const QString &d : top.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        if (d != kSavedDir && QFile::exists(root + "/" + d + "/theme.json"))
            add(d);
    for (const QString &fn : top.entryList(QStringList() << "*.json", QDir::Files, QDir::Name))
        add(fn.left(fn.size() - 5));
    const QDir saved(root + "/" + kSavedDir);
    for (const QString &d : saved.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
        if (QFile::exists(saved.filePath(d) + "/theme.json"))
            add(QString(kSavedDir) + "/" + d);
    return list;
}

void ThemeManager::cycle()
{
    const QStringList k = keys();
    if (k.isEmpty())
        return;
    const int i = k.indexOf(m_cfg->theme());
    const QString next = k.at((i + 1) % k.size());
    qInfo("Theme: user chose '%s'", qPrintable(next));
    m_cfg->setTheme(next);
    emit presetPicked(next);
    update();
}

QVariantList ThemeManager::buildList(const QStringList &keyList, const QString &cur)
{
    QVariantList out;
    for (const QString &k : keyList) {
        const QJsonObject o = info(k);
        QVariantMap e;
        e.insert("key", k);
        e.insert("name", o.value("name").toString(k));
        e.insert("accent", o.value("accent").toString("#FF6B00"));
        e.insert("bg", o.value("bg").toString("#101010"));
        e.insert("light", o.value("light").toBool(false));
        e.insert("saved", k.startsWith(QString(kSavedDir) + "/"));
        e.insert("current", k == cur);
        out << e;
    }
    return out;
}

QVariantMap ThemeManager::presetColors(const QString &key)
{
    const Look l = lookFrom(info(key), key, m_folders.value(key));
    auto pick = [](const QColor &a, const QColor &b) { return a.isValid() ? a : b; };
    QVariantMap r;
    r["accent"] = pick(l.accent, QColor("#FF6B00"));
    r["needle"] = pick(l.needle, r["accent"].value<QColor>());
    r["dialText"] = pick(l.dialText, r["needle"].value<QColor>());
    r["text"] = pick(l.text, QColor("#FFFFFF"));
    r["dimText"] = pick(l.dimText, QColor("#888888"));
    r["track"] = pick(l.track, QColor("#363636"));
    r["redZone"] = pick(l.redZone, QColor("#FF2020"));
    r["warningZone"] = pick(l.warningZone, QColor("#FFB000"));
    r["scaleMarks"] = pick(l.scaleMarks, r["text"].value<QColor>());
    r["infill"] = pick(l.infill, r["accent"].value<QColor>());
    r["needleHub"] = pick(l.needleHub, r["needle"].value<QColor>());
    r["gaugeLabels"] = pick(l.gaugeLabels, r["dimText"].value<QColor>());
    // Z4 car and warning-lamp colours, for the per-item colour strip
    r["warning"] = pick(l.warning, QColor("#FFB000"));
    r["carLines"] = pick(l.carLines, QColor("#808080"));
    r["carRoof"] = pick(l.carRoof, QColor("#808080"));
    r["carWheels"] = pick(l.carWheels, QColor("#808080"));
    r["carGlass"] = pick(l.carGlass, QColor("#808080"));
    r["carPaint"] = pick(l.carPaint, QColor("#808080"));
    r["solidPaint"] = pick(l.solidPaint, QColor("#b9bfc9"));
    r["solidRoof"] = pick(l.solidRoof, QColor("#141518"));
    r["solidWheels"] = pick(l.solidWheels, QColor("#111214"));
    r["solidTyres"] = pick(l.solidTyres, QColor("#08080a"));
    r["solidBrakes"] = pick(l.solidBrakes, QColor("#55585e"));
    r["solidGlass"] = pick(l.solidGlass, QColor("#8fa6bb"));
    r["solidInterior"] = pick(l.solidInterior, QColor("#1b1c1f"));
    r["solidSeats"] = pick(l.solidSeats, QColor("#242529"));
    r["solidTrim"] = pick(l.solidTrim, QColor("#0d0e10"));
    r["solidChrome"] = pick(l.solidChrome, QColor("#c3cad1"));
    r["solidExhaust"] = pick(l.solidExhaust, QColor("#4a4b50"));
    r["solidMirrors"] = pick(l.solidMirrors, QColor("#b9bfc9"));
    r["roadMarks"] = pick(l.roadMarks, QColor("#808080"));
    r["carHighlight"] = pick(l.carHighlight, QColor("#808080"));
    r["carFault"] = pick(l.carFault, QColor("#808080"));
    r["carHeadlights"] = pick(l.carHeadlights, QColor("#808080"));
    r["carHighbeam"] = pick(l.carHighbeam, QColor("#808080"));
    r["carTaillights"] = pick(l.carTaillights, QColor("#808080"));
    r["carSignal"] = pick(l.carSignal, QColor("#808080"));
    r["carReverse"] = pick(l.carReverse, QColor("#808080"));
    r["lampOff"] = pick(l.lampOff, QColor("#808080"));
    r["lampSignal"] = pick(l.lampSignal, QColor("#808080"));
    r["lampBeam"] = pick(l.lampBeam, QColor("#808080"));
    r["lampHigh"] = pick(l.lampHigh, QColor("#808080"));
    r["lampAlert"] = pick(l.lampAlert, QColor("#808080"));
    r["lampInfo"] = pick(l.lampInfo, QColor("#808080"));
    return r;
}

QVariantList ThemeManager::themeList() { return buildList(keys(false), m_cfg->theme()); }
QVariantList ThemeManager::sportThemeList() { return buildList(keys(true), m_cfg->sportTheme()); }

QString ThemeManager::themeName(const QString &key)
{
    return info(key).value("name").toString(key);
}

void ThemeManager::setSportPreview(bool on)
{
    if (m_previewSport == on)
        return;
    m_previewSport = on;
    update();
}

void ThemeManager::selectSport(const QString &key)
{
    if (key.isEmpty())
        return;
    qInfo("Theme: Sport theme set to '%s'", qPrintable(key));
    m_cfg->setSportTheme(key);
    update();
}

void ThemeManager::select(const QString &key)
{
    if (key.isEmpty())
        return;
    qInfo("Theme: user picked '%s'", qPrintable(key));
    m_cfg->setTheme(key);
    emit presetPicked(key);                      // the active Theme copies this preset's colours
    update();
}

ThemeManager::Look ThemeManager::lookFrom(const QJsonObject &o, const QString &name, const QString &folder) const
{
    Look L;
    // a role is read under its new name first, then under its old key
    auto get = [&o](const char *nw, const char *old) {
        QColor c(o.value(nw).toString());
        if (!c.isValid() && old)
            c = QColor(o.value(old).toString());
        return c;
    };
    auto col = [&get](const char *nw, const char *old, const QColor &def) {
        const QColor c = get(nw, old);
        return c.isValid() ? c : def;
    };
    L.light = o.value("light").toBool(false);
    L.name = o.value("name").toString(name);
    L.accent = col("primary", "accent", kAmber);
    L.needle = col("needle", "needle", kAmber);
    L.backlight = col("backlight", "backlight", kAmber);
    L.text = col("text", "text", QColor("#FFFFFF"));
    L.dimText = col("text_secondary", "dim_text", L.light ? QColor("#767676") : L.text.darker(180));
    L.bg = col("background", "bg", QColor("#101010"));
    L.bg2 = get("background_glow", "bg2");                       // invalid -> derived in update()
    L.card = col("surface", "card", QColor("#14FFFFFF"));
    L.cardBorder = col("surface_outline", "card_border", QColor("#22FFFFFF"));
    L.shadow = col("shadow", "shadow", QColor("#00000000"));
    L.track = col("scale_track", "track", QColor("#363636"));
    L.button = col("button", "button", QColor("#262626"));
    L.panel = col("menu_panel", "panel", QColor("#E6101010"));
    L.viewport = col("media_area", "viewport", QColor("#0B0B0B"));
    L.onAccent = col("on_primary", "on_accent", QColor("#000000"));
    L.good = col("success", "good", QColor("#40FF40"));
    L.outline = get("button_outline", "outline");                // invalid -> derived in update()
    L.veil = get("scrim", "veil");                               // invalid -> derived in update()
    L.radius = qBound(0.0, o.value("radius").toDouble(1.0), 3.0);
    L.shift = o.value("shift_light").toBool(false);
    L.dials = scanGraphics(folder, "dials");
    L.pictures = scanGraphics(folder, "pictures");            // S3g: Picture items
    L.needles = scanGraphics(folder, "needles");
    L.fonts = scanFonts(folder);
    L.infoArt = scanInfo(folder);
    L.dialText = col("text_on_gauges", "dial_text", L.needle);
    L.outlines = o.value("outlines").toBool(true);
    {
        L.bgPicture = o.value("bg_picture").toString();                  // S3g
        L.bgPicPlace = o.value("bg_pic_place").toObject().toVariantMap();
        const QString cs = o.value("clock_style").toString("stacked");
        L.clockStyle = (cs == "big" || cs == "inline") ? cs : QString("stacked");
        const QString os = o.value("obc_style").toString("list");
        L.obcStyle = (os == "columns") ? os : QString("list");
    }
    // roles that did not exist before step 18: the defaults reproduce the old fixed colours
    L.secondary = col("secondary", nullptr, L.accent);
    L.icon = col("icon", nullptr, L.text);
    L.scaleMarks = col("scale_marks", nullptr, L.needle);
    L.redZone = col("red_zone", nullptr, QColor("#FF2020"));
    L.warningZone = col("warning_zone", nullptr, QColor("#FFB000"));
    L.warning = col("warning", nullptr, QColor("#FFB000"));
    L.error = col("error", nullptr, QColor("#FF2020"));
    L.info = col("info", nullptr, QColor("#4080FF"));
    L.carLines = col("car_lines", nullptr, L.accent);
    L.carHighlight = col("car_highlight", nullptr, QColor("#FFB000"));
    L.lampOff = col("lamp_off", nullptr, L.text);
    L.carplayFrame = col("carplay_frame", nullptr, QColor("#05070B"));
    L.roofPanel = col("roof_panel", nullptr, L.button);
    // step 18o: every part has its own colour; the defaults reproduce the old look
    L.infill = col("infill", nullptr, L.scaleMarks);
    L.needleHub = col("needle_hub", nullptr, L.needle);
    L.gaugeLabels = col("gauge_labels", nullptr, L.dimText);
    L.carRoof = col("car_roof", nullptr, L.carLines);
    L.carWheels = col("car_wheels", nullptr, L.carLines);
    L.carFault = col("car_fault", nullptr, L.error);
    L.carGlass = col("car_glass", nullptr, L.carLines);
    L.carHeadlights = col("car_headlights", nullptr, QColor("#e8f4ff"));
    L.carTaillights = col("car_taillights", nullptr, QColor("#ff2020"));
    L.carSignal = col("car_signal", nullptr, QColor("#ffa000"));
    L.carHighbeam = col("car_highbeam", nullptr, QColor("#60a0ff"));
    L.carReverse = col("car_reverse", nullptr, QColor("#ffffff"));
    L.lampSignal = col("lamp_signal", nullptr, L.good);
    L.lampBeam = col("lamp_beam", nullptr, L.good);
    L.lampHigh = col("lamp_high", nullptr, L.info);
    L.lampAlert = col("lamp_alert", nullptr, L.error);
    L.lampInfo = col("lamp_info", nullptr, L.text);
    L.carPaint = col("car_paint", nullptr, QColor("#b9bfc9"));
    L.solidPaint = col("solid_paint", nullptr, QColor("#b9bfc9"));
    L.solidRoof = col("solid_roof", nullptr, QColor("#141518"));
    L.solidWheels = col("solid_wheels", nullptr, QColor("#111214"));
    L.solidTyres = col("solid_tyres", nullptr, QColor("#08080a"));
    L.solidBrakes = col("solid_brakes", nullptr, QColor("#55585e"));
    L.solidGlass = col("solid_glass", nullptr, QColor("#8fa6bb"));
    L.solidInterior = col("solid_interior", nullptr, QColor("#1b1c1f"));
    L.solidSeats = col("solid_seats", nullptr, QColor("#242529"));
    L.solidTrim = col("solid_trim", nullptr, QColor("#0d0e10"));
    L.solidChrome = col("solid_chrome", nullptr, QColor("#c3cad1"));
    L.solidExhaust = col("solid_exhaust", nullptr, QColor("#4a4b50"));
    L.solidMirrors = col("solid_mirrors", nullptr, QColor("#b9bfc9"));
    L.carInk = col("car_ink", nullptr, QColor("#14161c"));
    L.roadMarks = col("road_marks", nullptr, L.carLines);
    L.nightTheme = o.value("night_theme").toString();
    return L;
}

void ThemeManager::load(const QString &file)
{
    QJsonObject o = info(file);
    if (o.isEmpty()) {
        qWarning("Theme: cannot read '%s', using built-in amber", qPrintable(file));
        o = QJsonDocument::fromJson(kBuiltins[0].json).object();
    }
    m_base = lookFrom(o, file, m_folders.value(file));
    m_loaded = file;
    qInfo("Theme: loaded '%s' (%d dial, %d needle graphics)", qPrintable(file), int(m_base.dials.size()), int(m_base.needles.size()));
}

// ------------------------------------------------------------------ theme blocks (step 18)
// A theme block is what a layout file stores: every colour role (new names) + the look settings.

QJsonObject ThemeManager::blockFromLook(const Look &L) const
{
    auto hex = [](const QColor &c) { return c.name(c.alpha() == 255 ? QColor::HexRgb : QColor::HexArgb); };
    QColor bg2 = L.bg2.isValid() ? L.bg2 : L.backlight.darker(700);
    QColor outline = L.outline;
    if (!outline.isValid()) { outline = L.text; outline.setAlpha(70); }
    const QColor veil = L.veil.isValid() ? L.veil : (L.light ? QColor("#B8FFFFFF") : QColor("#99000000"));
    QJsonObject c;
    c.insert("background", hex(L.bg));       c.insert("background_glow", hex(bg2));
    c.insert("surface", hex(L.card));        c.insert("surface_outline", hex(L.cardBorder));
    c.insert("menu_panel", hex(L.panel));    c.insert("media_area", hex(L.viewport));
    c.insert("shadow", hex(L.shadow));       c.insert("scrim", hex(veil));
    c.insert("primary", hex(L.accent));      c.insert("on_primary", hex(L.onAccent));
    c.insert("secondary", hex(L.secondary)); c.insert("backlight", hex(L.backlight));
    c.insert("text", hex(L.text));           c.insert("text_secondary", hex(L.dimText));
    c.insert("text_on_gauges", hex(L.dialText));
    c.insert("button", hex(L.button));       c.insert("button_outline", hex(outline));
    c.insert("icon", hex(L.icon));
    c.insert("needle", hex(L.needle));       c.insert("scale_marks", hex(L.scaleMarks));
    c.insert("scale_track", hex(L.track));
    c.insert("red_zone", hex(L.redZone));    c.insert("warning_zone", hex(L.warningZone));
    c.insert("success", hex(L.good));        c.insert("warning", hex(L.warning));
    c.insert("error", hex(L.error));         c.insert("info", hex(L.info));
    c.insert("car_lines", hex(L.carLines));  c.insert("car_highlight", hex(L.carHighlight));
    c.insert("lamp_off", hex(L.lampOff));
    c.insert("carplay_frame", hex(L.carplayFrame));
    c.insert("roof_panel", hex(L.roofPanel));
    c.insert("needle_hub", hex(L.needleHub));
    c.insert("infill", hex(L.infill));
    c.insert("gauge_labels", hex(L.gaugeLabels));
    c.insert("car_roof", hex(L.carRoof));
    c.insert("car_wheels", hex(L.carWheels));
    c.insert("car_fault", hex(L.carFault));
    c.insert("car_glass", hex(L.carGlass));
    c.insert("car_headlights", hex(L.carHeadlights));
    c.insert("car_taillights", hex(L.carTaillights));
    c.insert("car_signal", hex(L.carSignal));
    c.insert("car_highbeam", hex(L.carHighbeam));
    c.insert("car_reverse", hex(L.carReverse));
    c.insert("lamp_signal", hex(L.lampSignal));
    c.insert("lamp_beam", hex(L.lampBeam));
    c.insert("lamp_high", hex(L.lampHigh));
    c.insert("lamp_alert", hex(L.lampAlert));
    c.insert("lamp_info", hex(L.lampInfo));
    c.insert("car_paint", hex(L.carPaint));
    c.insert("solid_paint", hex(L.solidPaint));
    c.insert("solid_roof", hex(L.solidRoof));
    c.insert("solid_wheels", hex(L.solidWheels));
    c.insert("solid_tyres", hex(L.solidTyres));
    c.insert("solid_brakes", hex(L.solidBrakes));
    c.insert("solid_glass", hex(L.solidGlass));
    c.insert("solid_interior", hex(L.solidInterior));
    c.insert("solid_seats", hex(L.solidSeats));
    c.insert("solid_trim", hex(L.solidTrim));
    c.insert("solid_chrome", hex(L.solidChrome));
    c.insert("solid_exhaust", hex(L.solidExhaust));
    c.insert("solid_mirrors", hex(L.solidMirrors));
    c.insert("car_ink", hex(L.carInk));
    c.insert("road_marks", hex(L.roadMarks));
    QJsonObject look;
    look.insert("radius", L.radius);
    look.insert("outlines", L.outlines);
    look.insert("shift_light", L.shift);
    look.insert("clock_style", L.clockStyle);
    if (!L.bgPicture.isEmpty()) look.insert("bg_picture", L.bgPicture);       // S3g
    if (!L.bgPicPlace.isEmpty()) look.insert("bg_pic_place", QJsonObject::fromVariantMap(L.bgPicPlace));
    look.insert("obc_style", L.obcStyle);
    look.insert("light", L.light);
    look.insert("night_theme", L.nightTheme);
    QJsonObject b;
    b.insert("version", 1);
    b.insert("colours", c);
    b.insert("look", look);
    b.insert("night_tint", "auto");
    return b;
}

// A theme block as an ordinary theme.json-style object (old key names where an old key exists), so
// the loader, the editor and the "night_theme" twin logic keep working unchanged.
QJsonObject ThemeManager::flatFromBlock(const QJsonObject &block) const
{
    QJsonObject flat;
    const QJsonObject c = block.value("colours").toObject();
    for (const RoleDef &r : kRoles) {
        const QString v = c.value(r.nw).toString();
        if (!v.isEmpty())
            flat.insert(r.old ? r.old : r.nw, v);
    }
    const QJsonObject look = block.value("look").toObject();
    for (const char *k : kLookKeys)
        if (look.contains(k))
            flat.insert(k, look.value(k));
    return flat;
}

QJsonObject ThemeManager::blockFromFlat(const QJsonObject &flat) const
{
    QJsonObject c;
    for (const RoleDef &r : kRoles) {
        QString v = flat.value(r.nw).toString();
        if (v.isEmpty() && r.old)
            v = flat.value(r.old).toString();
        if (!v.isEmpty())
            c.insert(r.nw, v);
    }
    QJsonObject look;
    for (const char *k : kLookKeys)
        if (flat.contains(k))
            look.insert(k, flat.value(k));
    QJsonObject b = m_layoutBlock;          // keeps preset / graphics / night_tint
    b.insert("colours", c);
    b.insert("look", look);
    return b;
}

QString ThemeManager::iconPack() const
{
    const QString p = m_layoutBlock.value("look").toObject().value("icon_pack").toString();
    return p.isEmpty() ? m_cfg->iconPack() : p;
}

void ThemeManager::setLookValue(const QString &key, const QVariant &value)
{
    if (!m_haveLayout || key.isEmpty())
        return;
    QJsonObject b = m_layoutBlock;
    QJsonObject look = b.value("look").toObject();
    const QJsonValue v = QJsonValue::fromVariant(value);
    if (look.value(key) == v)
        return;
    look.insert(key, v);
    b.insert("look", look);
    emit colourEdited(b, QString());             // LayoutManager stores it in the active theme and hands it back
}

QJsonObject ThemeManager::presetTheme(const QString &key)
{
    QJsonObject o = info(key);
    if (o.isEmpty())
        o = QJsonDocument::fromJson(kBuiltins[0].json).object();
    QJsonObject b = blockFromLook(lookFrom(o, key, QString()));
    b.insert("preset", key);
    b.insert("graphics", key);           // the preset's folder keeps supplying dial / needle / info pictures
    return b;
}

void ThemeManager::setLayoutTheme(const QJsonObject &block, const QString &name)
{
    if (block.isEmpty())
        return;
    QJsonObject flat = flatFromBlock(block);
    flat.insert("name", name);
    const QString g = block.value("graphics").toString();
    if (!g.isEmpty())
        info(g);                                         // makes sure its folder is known
    m_cache.insert("__layout__", flat);
    m_folders.insert("__layout__", g.isEmpty() ? QString() : m_folders.value(g));
    // S2: a theme package brings its own night palette (palettes.json "night", written into the layout file
    // as "night_colours" when the package is installed). Without one the old night rules apply.
    const QJsonObject nightCols = block.value("night_colours").toObject();
    m_haveLayoutNight = !nightCols.isEmpty();
    if (m_haveLayoutNight) {
        QJsonObject nb = block;
        nb.insert("colours", nightCols);
        QJsonObject nflat = flatFromBlock(nb);
        nflat.insert("name", name);
        nflat.remove("night_theme");
        m_cache.insert("__layout_night__", nflat);
        m_folders.insert("__layout_night__", m_folders.value("__layout__"));
    } else {
        m_cache.remove("__layout_night__");
    }
    m_layoutBlock = block;
    m_haveLayout = true;
    if (m_editing)
        return;
    m_loaded.clear();                                    // force load() of the new colours
    m_stateKey.clear();
    update();
}

void ThemeManager::update()
{
    // Stale CAN must not leave the Sport theme stuck on.
    // While the colour editor is open the draft is shown as it is (no Sport / night swapping).
    const QString sportMode = m_cfg->sportThemeMode();                 // preset | off
    const bool sportFlag = !m_editing && ((m_v->sport() && !m_v->canStale()) || m_previewSport);
    const bool sport = sportFlag && sportMode == "preset";             // switch to the sport colour preset
    const bool night = !m_editing && !m_v->ibusStale() && m_v->dimmer() > 0;
    // step 18: the colours belong to the active Theme (layout file); the config \"theme\" is only
    // used until the first theme block has arrived
    const QString user = m_haveLayout ? QString("__layout__") : m_cfg->theme();
    QString want = m_editing ? QString("__draft__") : (sport ? m_cfg->sportTheme() : user);
    if (!m_editing && !sport && m_cfg->driveMode() != "off") {          // Comfort / Eco colours (Sport has its own)
        const QString dk = m_cfg->driveMode() == "eco" ? m_cfg->ecoTheme() : m_cfg->comfortTheme();
        if (!info(dk).isEmpty())
            want = dk;
    }
    bool ownNight = false;                       // S2: the theme's own night palette (it already holds the night backlight)
    if (!sport && night) {
        if (want == QLatin1String("__layout__") && m_haveLayoutNight) {
            want = QStringLiteral("__layout_night__");
            ownNight = true;
        } else {
            // light themes name a dark twin for night driving
            const QString n = info(want).value("night_theme").toString();
            if (!n.isEmpty() && n != want && !info(n).isEmpty())
                want = n;
        }
    }
    if (want != m_loaded)
        load(want);

    const QString choice = info(user).value("name").toString(user);
    const QString state = m_loaded + "|" + (sport ? "S" : "-") + (night ? "N" : "-")
                          + (sportFlag ? "P" : "-") + (m_cfg->sportShiftLight() ? "L" : "l") + "|" + choice;
    if (state == m_stateKey)
        return;
    m_stateKey = state;
    const bool wasSport = m_sport;
    const Look prev = m;                         // what is on screen now (for the transition)
    m_sport = sport;
    m_night = night;
    m_choiceName = choice;

    m = m_base;
    if (night && !sport && !ownNight)
        m.backlight = kAmber;                        // classic BMW amber night illumination
    if (!m.bg2.isValid())
        m.bg2 = m.backlight.darker(700);             // faint glow of the backlight colour
    if (sportFlag && m_cfg->sportShiftLight())
        m.shift = true;                              // RPM flashes near the limit in Sport
    if (!m.outline.isValid()) {
        m.outline = m.text;
        m.outline.setAlpha(70);
    }
    if (!m.veil.isValid())
        m.veil = m.light ? QColor("#B8FFFFFF") : QColor("#99000000");
    const QString mode = m_cfg->sportTransition();
    if (m_fadeReady && !m_editing && sport != wasSport && mode != "off") {
        startFade(prev, mode, sport);
    } else {
        m_fadeTimer.stop();
        if (m_sweep >= 0) { m_sweep = -1; emit sweepChanged(); }
        emit changed();
    }
    m_fadeReady = true;
}

// ------------------------------------------------------------------ Sport colour transition

static QColor mix(const QColor &a, const QColor &b, qreal t)
{
    if (!a.isValid() || !b.isValid())
        return t < 0.5 ? a : b;
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t, a.alphaF() + (b.alphaF() - a.alphaF()) * t);
}

ThemeManager::Look ThemeManager::blend(const Look &a, const Look &b, qreal t)
{
    static QColor Look::*const kCols[] = {
        &Look::accent, &Look::needle, &Look::backlight, &Look::text, &Look::dimText, &Look::bg, &Look::bg2,
        &Look::card, &Look::cardBorder, &Look::shadow, &Look::track, &Look::button, &Look::panel, &Look::viewport,
        &Look::onAccent, &Look::good, &Look::outline, &Look::veil, &Look::secondary, &Look::icon, &Look::scaleMarks,
        &Look::redZone, &Look::warningZone, &Look::warning, &Look::error, &Look::info, &Look::carLines,
        &Look::carHighlight, &Look::lampOff, &Look::carplayFrame, &Look::roofPanel, &Look::needleHub, &Look::infill,
        &Look::gaugeLabels, &Look::carRoof, &Look::carWheels, &Look::carFault, &Look::carGlass, &Look::carHeadlights,
        &Look::carTaillights, &Look::carSignal, &Look::carHighbeam, &Look::carReverse, &Look::lampSignal,
        &Look::lampBeam, &Look::lampHigh, &Look::lampAlert, &Look::lampInfo, &Look::dialText, &Look::carPaint,
        &Look::carInk, &Look::roadMarks,
        &Look::solidPaint, &Look::solidRoof, &Look::solidWheels, &Look::solidTyres, &Look::solidBrakes, &Look::solidGlass, &Look::solidInterior, &Look::solidSeats, &Look::solidTrim, &Look::solidChrome, &Look::solidExhaust, &Look::solidMirrors };
    Look r = b;                                   // graphics, names and flags switch straight away
    for (QColor Look::*p : kCols)
        r.*p = mix(a.*p, b.*p, t);
    return r;
}

void ThemeManager::startFade(const Look &from, const QString &mode, bool entering)
{
    m_from = from;
    m_to = m;
    m_fadeMode = mode;
    const QString sp = m_cfg->sportTransitionSpeed();
    m_fadeMs = sp == "quick" ? 450 : (sp == "slow" ? 1600 : 900);
    if (!entering)
        m_fadeMs = m_fadeMs * 14 / 10;            // coming back out of Sport is a little slower
    m_fadeClock.restart();
    m_fadeTimer.start();
    fadeTick();
}

void ThemeManager::fadeTick()
{
    qreal t = qBound<qreal>(0, m_fadeClock.elapsed() / qreal(m_fadeMs), 1);
    const qreal e = (1 - std::cos(t * M_PI)) / 2;        // ease in and out
    m = blend(m_from, m_to, e);
    if (m_fadeMode == "swell" && t < 1) {
        // the lit colours swell towards Sport red part-way through, then settle on the final look
        const qreal p = std::sin(t * M_PI) * 0.35;
        const QColor red("#E4202B");
        QColor *lit[] = { &m.accent, &m.needle, &m.backlight, &m.scaleMarks, &m.carLines, &m.secondary,
                          &m.infill, &m.needleHub, &m.carHighlight };
        for (QColor *c : lit)
            if (c->isValid())
                *c = mix(*c, red, p);
    }
    if (m_fadeMode == "sweep") {
        m_sweep = t < 1 ? t : -1;
        emit sweepChanged();
    }
    if (t >= 1) {
        m_fadeTimer.stop();
        m = m_to;
        if (m_sweep >= 0) { m_sweep = -1; emit sweepChanged(); }
    }
    emit changed();
}

// ------------------------------------------------------------------ colour editor

QColor ThemeManager::fieldColor(const QString &k) const
{
    for (const EditDef &d : kEdit)
        if (k == d.key)
            return m.*(d.col);
    return QColor("#808080");
}

QVariantList ThemeManager::editRows() const
{
    QVariantList out;
    for (const EditDef &d : kEdit) {
        QVariantMap r;
        r.insert("key", d.key);
        r.insert("label", d.label);
        r.insert("group", d.group);
        out.append(r);
    }
    return out;
}

QColor ThemeManager::editValue(const QString &key) const
{
    return fieldColor(key);
}

void ThemeManager::refreshDraft()
{
    m_cache.insert("__draft__", m_draft);
    m_loaded.clear();                 // force load() of the draft
    m_stateKey.clear();               // force the look to be rebuilt
    update();
}

void ThemeManager::startEdit()
{
    if (m_editing)
        return;
    m_editKey = m_haveLayout ? QString("__layout__") : m_cfg->theme();
    QJsonObject o = info(m_editKey);                 // also fills m_folders for this theme
    if (o.isEmpty())
        o = QJsonDocument::fromJson(kBuiltins[0].json).object();
    m_draft = o;
    m_folders.insert("__draft__", m_folders.value(m_editKey));   // so its dial / needle graphics still show
    m_editing = true;
    qInfo("Theme editor: editing '%s'", qPrintable(m_editKey));
    refreshDraft();
    emit editingChanged();
}

QVariantMap ThemeManager::editColor(const QString &key)
{
    const QColor c = fieldColor(key);
    QVariantMap r;
    r.insert("h", qMax(0.0, double(c.hsvHueF())));
    r.insert("s", double(c.hsvSaturationF()));
    r.insert("v", double(c.valueF()));
    r.insert("a", double(c.alphaF()));
    return r;
}

void ThemeManager::setEditColor(const QString &key, qreal h, qreal s, qreal v, qreal a)
{
    if (!m_editing)
        return;
    bool known = false;
    for (const EditDef &d : kEdit)
        if (key == d.key)
            known = true;
    if (!known)
        return;
    QColor c = QColor::fromHsvF(qBound(0.0, double(h), 1.0), qBound(0.0, double(s), 1.0), qBound(0.0, double(v), 1.0));
    c.setAlphaF(qBound(0.0, double(a), 1.0));
    m_draft.insert(key, c.name(QColor::HexArgb));
    refreshDraft();
}

void ThemeManager::setEditRadius(qreal r)
{
    if (!m_editing)
        return;
    m_draft.insert("radius", qBound(0.0, double(r), 3.0));
    refreshDraft();
}

void ThemeManager::setEditOutlines(bool on)
{
    if (!m_editing)
        return;
    m_draft.insert("outlines", on);
    refreshDraft();
}

void ThemeManager::setEditClockStyle(const QString &style)
{
    if (!m_editing || (style != "stacked" && style != "big" && style != "inline"))
        return;
    m_draft.insert("clock_style", style);
    refreshDraft();
}

// S3g: the screen's background picture (a picture the theme carries, by name; "" = none) and its placement
void ThemeManager::setEditBgPicture(const QString &name, const QVariantMap &place)
{
    if (!m_editing)
        return;
    if (name.isEmpty()) { m_draft.remove("bg_picture"); m_draft.remove("bg_pic_place"); }
    else {
        m_draft.insert("bg_picture", name);
        if (place.isEmpty()) m_draft.remove("bg_pic_place");
        else m_draft.insert("bg_pic_place", QJsonObject::fromVariantMap(place));
    }
    refreshDraft();
}

void ThemeManager::setEditObcStyle(const QString &style)
{
    if (!m_editing || (style != "list" && style != "columns"))
        return;
    m_draft.insert("obc_style", style);
    refreshDraft();
}

bool ThemeManager::writeTheme(const QString &folder, const QJsonObject &obj)
{
    QDir().mkpath(folder);
    QSaveFile f(folder + "/theme.json");
    if (!f.open(QIODevice::WriteOnly)) {
        qWarning("Theme editor: cannot write %s", qPrintable(folder + "/theme.json"));
        return false;
    }
    f.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
    return f.commit();
}

void ThemeManager::startEditNew()
{
    if (m_editing)
        return;
    m_editNew = true;
    startEdit();
}

void ThemeManager::finishEdit()
{
    m_editing = false;
    m_editNew = false;
    m_draft = QJsonObject();
    m_cache.remove("__draft__");
    m_folders.remove("__draft__");
    m_loaded.clear();
    m_stateKey.clear();
    update();
    emit editingChanged();
}

bool ThemeManager::saveEdit()
{
    if (!editIsSaved())
        return false;
    if (m_editKey == "__layout__") {                 // store the colours in the active Theme
        const QJsonObject block = blockFromFlat(m_draft);
        qInfo("Theme editor: colours stored in the active theme");
        finishEdit();
        emit colourEdited(block, QString());
        return true;
    }
    const QString file = m_cfg->themesDir() + "/" + m_editKey + "/theme.json";
    if (!m_editKey.startsWith("saved themes/") && !QFile::exists(file + ".original"))
        QFile::copy(file, file + ".original");          // keeps the first version of a built-in
    if (!writeTheme(m_cfg->themesDir() + "/" + m_editKey, m_draft))
        return false;
    m_cache.remove(m_editKey);
    m_folders.remove(m_editKey);
    qInfo("Theme editor: saved '%s'", qPrintable(m_editKey));
    const QString key = m_editKey;
    finishEdit();
    emit colourEdited(presetTheme(key), key);        // show the saved colours on the current theme
    return true;
}

bool ThemeManager::saveEditAsNew(const QString &wanted)
{
    if (!m_editing)
        return false;
    const QString root = m_cfg->themesDir();
    QString base = m_draft.value("name").toString(m_editKey);
    base.remove(QRegularExpression("\\s*\\(mine( \\d+)?\\)$"));
    QString name, key;
    const QString typed = wanted.simplified().left(32);
    int n = 1;
    do {
        if (typed.isEmpty())
            name = base + (n == 1 ? QString(" (mine)") : QString(" (mine %1)").arg(n));
        else
            name = n == 1 ? typed : typed + QString(" %1").arg(n);
        key = QString(kSavedDir) + "/" + slug(name);
        ++n;
    } while (QFileInfo::exists(root + "/" + key) && n < 500);

    QJsonObject o = m_draft;
    o.insert("name", name);
    const QString folder = root + "/" + key;
    if (!writeTheme(folder, o))
        return false;
    const QString src = m_folders.value("__draft__");        // original theme folder: copy its graphics
    if (!src.isEmpty()) {
        copyDir(src + "/dials", folder + "/dials");
        copyDir(src + "/needles", folder + "/needles");
        copyDir(src + "/info", folder + "/info");
    }
    m_cache.remove(key);
    m_folders.remove(key);
    m_cfg->setTheme(key);
    qInfo("Theme editor: saved new colour preset '%s'", qPrintable(key));
    const QJsonObject block = blockFromFlat(o);       // the active Theme gets these colours too
    finishEdit();
    emit colourEdited(block, key);
    return true;
}

void ThemeManager::cancelEdit()
{
    if (!m_editing)
        return;
    finishEdit();
}

void ThemeManager::deleteEdited()
{
    if (!editCanDelete())
        return;
    const QString key = m_editKey;
    QDir(m_cfg->themesDir() + "/" + key).removeRecursively();
    m_cache.remove(key);
    m_folders.remove(key);
    m_cfg->setTheme("amber");
    qInfo("Theme editor: deleted '%s'", qPrintable(key));
    finishEdit();
}

void ThemeManager::startEditPreset(const QString &key)
{
    if (m_editing || key.isEmpty())
        return;
    const QJsonObject o = info(key);
    if (o.isEmpty())
        return;
    m_editKey = key;
    m_draft = o;
    m_folders.insert("__draft__", m_folders.value(key));
    m_editing = true;
    refreshDraft();
    emit editingChanged();
}

void ThemeManager::deletePreset(const QString &key)
{
    if (m_editing || !key.startsWith("saved themes/") || key.contains(".."))
        return;
    QDir(m_cfg->themesDir() + "/" + key).removeRecursively();
    m_cache.remove(key);
    m_folders.remove(key);
    update();
}

// ===================================================================== cluster designer parts
// Every part category the designer can browse. Each item belongs to a style FAMILY (for the sub-groups in
// the menu); the Gauge draws the part whatever family it came from, so parts can be mixed freely.
namespace {
struct PartItem { const char *key, *label, *family; };
struct PartCat { const char *key, *label; std::vector<PartItem> items; };
struct Group { const char *key, *label; };
struct Design { const char *key, *label, *family, *colours, *parts; };
const std::vector<Group> &groups()
{
    static const std::vector<Group> g = {
        { "retro80", "Retro digital 80s" }, { "jdm", "Japanese sports digital" }, { "cockpit", "Virtual cockpit" },
        { "curved", "Curved modern" }, { "future", "Futuristic / cyberpunk" }, { "race", "Race / bike" },
        { "headunit", "Android head-unit" }, { "classic", "Classic analogue" } };
    return g;
}
const std::vector<PartCat> &partCats()
{
    static const std::vector<PartCat> c = {
        { "dialv", "Artwork", {
            { "round", "Round dial", "classic" }, { "wing", "Wing", "curved" },
            { "arc", "Open arc", "future" }, { "twin", "Twin side arcs", "jdm" },
            { "step", "Angled path", "race" }, { "path", "Drawn shape", "" } } },
        { "dialf", "Dial style", {
            { "full", "Full sweep", "" }, { "half", "Half sweep", "" }, { "quarter", "Quarter sweep", "" }, { "ring", "Filled ring", "" }, { "marker", "Arrow, no needle", "" }, { "ringblocks", "Ring of blocks", "" }, { "ringfins", "Ring of fins", "" }, { "ringfade", "Fading ring", "" }, { "ringdots", "Ring of dots", "" } } },
        { "wingv", "Wing style", {
            { "solid", "Thickening", "" }, { "even", "Even band", "" }, { "blocks", "Blocks", "" }, { "ticks", "Fine ticks", "" }, { "line", "Line and marker", "" },
            { "dots", "Dots", "" }, { "chev", "Chevrons", "" }, { "dbl", "Double line", "" }, { "outline", "Outlined", "" }, { "fins", "Fins", "" }, { "pills", "Capsules", "" }, { "fade", "Fading band", "" }, { "rail", "Twin rails", "" } } },
        { "pathv", "Line style", {
            { "round", "Round ends", "" }, { "even", "Square ends", "" }, { "point", "Pointed ends", "" }, { "slash", "Slanted ends", "" }, { "blocks", "Blocks", "" }, { "ticks", "Fine ticks", "" }, { "taper", "Tapered", "" },
            { "line", "Line and marker", "" }, { "dots", "Dots", "" }, { "chev", "Chevrons", "" }, { "dbl", "Double line", "" }, { "outline", "Outlined", "" }, { "hexes", "Hexagons", "" },
            { "fins", "Fins", "" }, { "pills", "Capsules", "" }, { "fade", "Fading band", "" }, { "rail", "Twin rails", "" } } },
        { "arcv", "Arc style", {
            { "solid", "Round ends", "" }, { "even", "Square ends", "" }, { "blocks", "Blocks", "" }, { "ticks", "Fine ticks", "" }, { "taper", "Tapered", "" },
            { "line", "Line and marker", "" }, { "dots", "Dots", "" }, { "chev", "Chevrons", "" }, { "dbl", "Double line", "" }, { "outline", "Outlined", "" }, { "hexes", "Hexagons", "" }, { "fins", "Fins", "" }, { "pills", "Capsules", "" }, { "fade", "Fading band", "" }, { "rail", "Twin rails", "" } } },
        { "twinv", "Twin arc style", {
            { "solid", "Round ends", "" }, { "oppose", "Opposite ways", "" }, { "blocks", "Blocks", "" }, { "ticks", "Fine ticks", "" }, { "taper", "Tapered", "" },
            { "line", "Line and marker", "" }, { "dots", "Dots", "" }, { "dbl", "Double line", "" }, { "outline", "Outlined", "" }, { "fins", "Fins", "" }, { "pills", "Capsules", "" }, { "fade", "Fading band", "" }, { "rail", "Twin rails", "" } } },
        { "graphv", "Graph style", {
            { "line", "Line", "" }, { "area", "Filled area", "" }, { "bars", "Bars", "" }, { "dots", "Dots", "" }, { "steps", "Steps", "" }, { "mirror", "Mirrored wave", "" },
            { "band", "Line with normal range", "" }, { "heat", "Heat strip", "" }, { "stems", "Dots on stems", "" }, { "fan", "Fading bars", "" } } },
        { "minv", "Minimal style", {
            { "under", "Underline", "" }, { "side", "Side line", "" }, { "corner", "Corner brackets", "" }, { "dot", "Dot on a line", "" }, { "tape", "Moving tape", "" }, { "blocks", "Blocks under it", "" }, { "frame", "Frame that fills", "" }, { "scale", "Scale and pointer", "" } } },
        { "barv", "Bar style", {
            { "flat", "Flat bar", "classic" }, { "slant", "Slanted bar", "race" }, { "ramp", "Rising ramp", "retro80" },
            { "line", "Hairline and marker", "cockpit" }, { "blocks", "LED blocks", "jdm" },
            { "hex", "Hexagon ends", "" }, { "tube", "Tube", "" }, { "tacho", "Race tacho", "" }, { "chev", "Chevrons", "" }, { "dots", "Dots", "" }, { "therm", "Thermometer", "" },
            { "pointer", "Pointer and normal range", "" }, { "centre", "From the middle", "" }, { "fins", "Fins", "" }, { "pills", "Capsules", "" }, { "fade", "Fading band", "" }, { "rail", "Twin rails", "" } } },
        { "barmarks", "Bar scale marks", {
            { "none", "None", "classic" }, { "ticks", "Tick marks", "cockpit" }, { "numbers", "Ticks and numbers", "retro80" } } },
        { "bartrack", "Bar outline", {
            { "filled", "Filled", "classic" }, { "outline", "Outline only", "future" } } },
        { "digv", "Digital style", {
            { "plain", "Plain", "classic" }, { "boxed", "Boxed LCD", "headunit" }, { "ghost", "Ghost digits", "retro80" },
            { "split", "Big value, small unit", "race" }, { "seven", "Seven segment", "" }, { "tiles", "Digit tiles", "" }, { "roll", "Rolling counter", "" }, { "hollow", "Outline", "" }, { "frame", "Framed", "" }, { "stripe", "Colour stripe", "" } } },
        { "textv", "Text style", {
            { "plain", "Plain", "classic" }, { "caps", "Capitals", "jdm" }, { "rule", "Underlined", "cockpit" }, { "stack", "Stacked", "" }, { "pill", "Pill", "" }, { "bracket", "Brackets", "" }, { "box", "Box", "" }, { "tag", "Tag", "" }, { "stripe", "Colour stripe", "" } } },
        { "gdesign", "G-meter style", {
            { "rings", "Rings", "classic" }, { "radar", "Radar sweep", "future" }, { "hud", "HUD brackets", "race" }, { "heat", "Heat rings", "" }, { "bowl", "Ball in a bowl", "" }, { "bars", "Four bars", "" }, { "target", "Race target", "" } } },
        { "needle", "Needle", {
            { "line", "Thin line", "classic" }, { "blade", "Blade", "cockpit" }, { "arrow", "Arrow", "jdm" },
            { "bar", "Bold bar", "race" }, { "glow", "Neon glow", "future" },
            { "sword", "Sword", "" }, { "leaf", "Leaf", "" }, { "open", "Open sword", "" }, { "tail", "Tapered with a weight", "" } } },
        { "scale", "Scale style", {
            { "ticks", "Ticks", "classic" }, { "bars", "Bars", "retro80" }, { "dots", "Dots", "future" },
            { "numbers", "Ticks and numbers", "cockpit" }, { "wedge", "Big numbers, red wedge", "cockpit" }, { "fine", "Instrument marks", "" }, { "baton", "Raised batons", "" }, { "none", "None", "curved" } } },
        { "glow", "Glow", {
            { "off", "Off", "classic" }, { "soft", "Soft bloom", "curved" }, { "strong", "Strong bloom", "future" } } },
        { "startup", "Start-up sweep", {
            { "off", "Off", "classic" }, { "sweep", "Needle sweep", "cockpit" }, { "sweep_fast", "Fast sweep", "race" }, { "fade", "Fade in", "curved" } } },
        { "ease", "Movement", {
            { "none", "Instant", "retro80" }, { "smooth", "Smooth", "classic" }, { "snappy", "Snappy", "race" },
            { "floaty", "Floaty", "curved" }, { "bounce", "Bounce", "headunit" } } },
        { "bg", "Face pattern", {
            { "plain", "No pattern", "classic" }, { "grid", "Grid", "retro80" }, { "dots", "Dot matrix", "jdm" }, { "lines", "Horizontal lines", "cockpit" },
            { "diag", "Diagonal hatch", "race" }, { "cross", "Crosses", "future" }, { "checker", "Checker", "headunit" },
            { "carbon", "Carbon weave", "race" }, { "brushed", "Brushed metal", "classic" }, { "hex", "Hex mesh", "future" },
            { "persp", "Perspective grid", "retro80" }, { "sunset", "Sunset", "retro80" } } },          // S3g
        { "bglayer", "Pattern layer", {
            { "std", "Standard", "classic" }, { "top", "On top of everything", "cockpit" }, { "under", "Behind the dial", "future" } } },
        { "texture", "Screen effect", {
            { "none", "None", "classic" }, { "scan", "Scan lines", "retro80" } } },
        { "depth", "Surface finish", {
            { "flat", "Flat", "retro80" }, { "soft", "Soft lit", "headunit" }, { "rich", "Rich chrome and glass", "cockpit" } } },
        { "bezel", "Rim", {
            { "none", "None", "curved" }, { "ring", "Ring", "classic" }, { "double", "Double ring", "headunit" } } },
        { "glass", "Glass reflection", {
            { "off", "Off", "classic" }, { "soft", "Soft", "curved" }, { "strong", "Strong", "cockpit" } } },
        { "vignette", "Edge shading", {
            { "off", "Off", "classic" }, { "soft", "Soft vignette", "curved" }, { "strong", "Strong vignette", "future" },
            { "curved", "Curved screen edges", "cockpit" } } },
        { "shimmer", "Moving light sweep", {
            { "off", "Off", "classic" }, { "slow", "Slow", "curved" }, { "fast", "Fast", "future" } } },
        { "tilt", "3D tilt", {
            { "off", "Off", "classic" }, { "left", "Tilt left", "cockpit" }, { "right", "Tilt right", "cockpit" } } },
        { "trail", "Needle trail", {
            { "off", "Off", "classic" }, { "short", "Short trail", "future" }, { "long", "Long trail", "race" } } },
        { "peak", "Peak marker", {
            { "off", "Off", "classic" }, { "on", "On, held for 3 seconds", "race" } } },
        { "shift", "Shift lights", {
            { "off", "Off", "classic" }, { "leds", "Pearls", "race" }, { "bar", "Blocks", "jdm" }, { "ribbon", "Ribbon", "future" }, { "ticks", "Spikes", "race" }, { "hex", "Hexagons", "" }, { "chev", "Arrows", "" }, { "beacon", "Beacon, flashes at the limit", "cockpit" } } },
        { "shiftside", "Shift light edge", {
            { "outer", "Outer edge", "classic" }, { "inner", "Inner edge", "classic" } } },
        { "shiftqty", "Shift light amount", {
            { "many", "Full set", "classic" }, { "few", "Few, widely spaced", "race" }, { "travel", "One light that travels", "future" }, { "solo", "One light that changes colour", "cockpit" } } },
    };
    return c;
}
// 20 ready-made designs: colours (a colour preset) + every part. Each has its own gauge construction.
const std::vector<Design> &designs()
{
    static const std::vector<Design> d = {
        { "retro_teal",  "Retro Teal",      "retro80", "neon_pink",   "dialv=round;needle=bar;scale=bars;glow=off;startup=sweep_fast;ease=none;bg=grid;texture=scan;bezel=none;barv=ramp;digv=ghost;textv=caps;depth=soft;art=retro" },
        { "retro_amber", "Retro Amber",     "retro80", "copper",      "dialv=arc;needle=line;scale=bars;glow=soft;startup=sweep_fast;ease=none;bg=dots;texture=scan;bezel=none;barv=blocks;digv=boxed;textv=caps;depth=soft;art=arcbar_fire" },
        { "jdm_yellow",  "Touge Yellow",    "jdm",     "amber",  "dialv=twin;needle=arrow;scale=ticks;glow=soft;startup=sweep_fast;ease=snappy;bg=dots;texture=none;bezel=ring;barv=slant;digv=split;textv=caps;depth=soft;art=arcbar_fire" },
        { "jdm_red",     "Street Red",      "jdm",     "sport_red",          "dialv=step;needle=arrow;scale=ticks;glow=strong;startup=sweep_fast;ease=snappy;bg=plain;texture=none;bezel=ring;barv=blocks;digv=ghost;textv=plain;depth=soft" },
        { "cockpit_blue","Cockpit Blue",    "cockpit", "electric_blue",     "dialv=round;needle=blade;scale=wedge;glow=soft;startup=sweep;ease=smooth;bg=plain;texture=none;bezel=ring;barv=line;digv=plain;textv=rule;depth=rich;art=cockpit" },
        { "cockpit_day", "Cockpit Day",     "cockpit", "daylight","dialv=round;needle=line;scale=numbers;glow=off;startup=sweep;ease=smooth;bg=plain;texture=none;bezel=ring;barv=flat;digv=boxed;textv=rule;depth=rich;art=cockpit" },
        { "curved_red",  "Wing Red",        "curved",  "sport_red",     "dialv=wing;needle=blade;scale=none;glow=soft;startup=sweep;ease=floaty;bg=plain;texture=none;bezel=none;barv=slant;digv=split;textv=plain;depth=rich;art=wing_fire" },
        { "curved_ice",  "Wing Ice",        "curved",  "electric_blue",       "dialv=wing;needle=glow;scale=none;glow=strong;startup=sweep;ease=floaty;bg=plain;texture=none;bezel=none;barv=ramp;digv=plain;textv=rule;depth=rich;art=wing_ice" },
        { "curved_gold", "Arc Gold",        "curved",  "copper",  "dialv=arc;needle=blade;scale=none;glow=soft;startup=sweep;ease=floaty;bg=plain;texture=none;bezel=none;barv=line;digv=boxed;textv=plain;depth=rich;art=prog_fire" },
        { "future_neon", "Neon Grid",       "future",  "neon_pink",   "dialv=round;needle=glow;scale=dots;glow=strong;startup=sweep;ease=snappy;bg=grid;texture=scan;bezel=double;barv=slant;digv=ghost;textv=caps;depth=soft;art=future" },
        { "future_arc",  "Violet Arc",      "future",  "violet",     "dialv=arc;needle=glow;scale=dots;glow=strong;startup=sweep;ease=snappy;bg=grid;texture=none;bezel=none;barv=blocks;digv=split;textv=rule;depth=soft;art=dots_neon" },
        { "future_wing", "Sunset Wing",     "future",  "amber",   "dialv=wing;needle=glow;scale=none;glow=strong;startup=sweep_fast;ease=snappy;bg=plain;texture=scan;bezel=none;barv=ramp;digv=boxed;textv=caps;depth=soft;art=wing_neon" },
        { "race_green",  "Race Strip",      "race",    "lime_green",   "dialv=step;needle=bar;scale=ticks;glow=off;startup=sweep_fast;ease=snappy;bg=plain;texture=none;bezel=none;barv=blocks;digv=split;textv=caps;depth=soft" },
        { "race_red",    "Track Red",       "race",    "sport_red",     "dialv=round;needle=bar;scale=ticks;glow=off;startup=sweep_fast;ease=snappy;bg=plain;texture=none;bezel=none;barv=slant;digv=ghost;textv=plain;depth=soft;art=race" },
        { "race_stealth","Stealth Twin",    "race",    "graphite",        "dialv=twin;needle=bar;scale=none;glow=soft;startup=sweep_fast;ease=snappy;bg=plain;texture=none;bezel=none;barv=line;digv=split;textv=caps;depth=soft;art=hex_ice" },
        { "head_gold",   "Head Unit Gold",  "headunit","copper",  "dialv=round;needle=line;scale=dots;glow=soft;startup=sweep;ease=bounce;bg=plain;texture=none;bezel=double;barv=flat;digv=plain;textv=plain;depth=rich;art=headunit" },
        { "head_sunset", "Head Unit Sunset","headunit","amber",   "dialv=arc;needle=line;scale=dots;glow=soft;startup=sweep;ease=bounce;bg=plain;texture=none;bezel=double;barv=flat;digv=boxed;textv=rule;depth=rich;art=prog_bmw" },
        { "classic_mono","Classic Mono",    "classic", "daylight",     "dialv=round;needle=line;scale=ticks;glow=off;startup=off;ease=smooth;bg=plain;texture=none;bezel=ring;barv=flat;digv=plain;textv=plain;depth=rich;art=classic" },
        { "classic_cream","Classic Cream",  "classic", "copper", "dialv=round;needle=blade;scale=wedge;glow=off;startup=off;ease=smooth;bg=plain;texture=none;bezel=double;barv=line;digv=boxed;textv=rule;depth=rich;art=classic" },
        { "classic_sage","Classic Sage",    "classic", "lime_green",      "dialv=round;needle=blade;scale=dots;glow=off;startup=sweep;ease=smooth;bg=dots;texture=none;bezel=double;barv=ramp;digv=ghost;textv=rule;depth=rich;art=classic" },
    };
    return d;
}
}

QVariantList ThemeManager::clusterParts() const
{
    QVariantList out;
    for (const PartCat &c : partCats()) {
        QVariantList items;
        for (const PartItem &i : c.items)
            items << QVariantMap{ { "key", QString(i.key) }, { "label", QString(i.label) }, { "family", QString(i.family) } };
        out << QVariantMap{ { "key", QString(c.key) }, { "label", QString(c.label) }, { "items", items } };
    }
    return out;
}

QVariantList ThemeManager::clusterGroups() const
{
    QVariantList out;
    for (const Group &g : groups())
        out << QVariantMap{ { "key", QString(g.key) }, { "label", QString(g.label) } };
    return out;
}

QVariantList ThemeManager::clusterFamilies() const          // the 20 designs
{
    QVariantList out;
    for (const Design &d : designs())
        out << QVariantMap{ { "key", QString(d.key) }, { "label", QString(d.label) }, { "family", QString(d.family) } };
    return out;
}

QVariantMap ThemeManager::clusterDesign(const QString &design) const    // {colours: preset key, parts: {cat: key}}
{
    for (const Design &d : designs()) {
        if (design != d.key)
            continue;
        QVariantMap parts;
        const QStringList pairs = QString(d.parts).split(';', Qt::SkipEmptyParts);
        for (const QString &p : pairs) {
            const int eq = p.indexOf('=');
            if (eq > 0)
                parts.insert(p.left(eq), p.mid(eq + 1));
        }
        return QVariantMap{ { "colours", QString(d.colours) }, { "parts", parts } };
    }
    return QVariantMap();
}
