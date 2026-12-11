#pragma once
// Theme package format version 2 (<name>.e85theme), the contract between the Theme Studio and the
// Head Unit (spec section "Theme package and USB transfer"; full description in themes/THEME_SPEC.txt).
//
// A package is a zip (stored, see e85zip.h) holding:
//   manifest.json        format_version 2, id, name, author, created, designed_for, checked_profiles,
//                        vehicle, theme_mode, min_headunit_version
//   layout.json          stage, wing_fraction, canvas_mm and the items: id, type, zone, region, weight,
//                        x/y/w/h as fractions of the stage, z, size_mm, min_mm, max_mm, priority
//   palettes.json        day, night (required) and optional sport colour blocks
//   widgets/<id>.json    per-item look: gauge style, shape, design parts, limits, label/text, own colours
//   art/dials, art/needles, art/info   pictures (SVG / PNG / JPG)
//   preview_<profile>.png  Library preview per checked profile
// Unknown files and fields are kept when a package is re-saved, and ignored by the Head Unit.

#include <QByteArray>
#include <QJsonObject>
#include <QMap>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <functional>

struct ThemeDoc
{
    QJsonObject manifest;
    QJsonObject layout;
    QJsonObject palettes;
    QMap<QString, QJsonObject> widgets;     // item id -> widgets/<id>.json
    QMap<QString, QByteArray> files;        // every other file, by its path in the package (art/..., preview_*.png ...)

    QString id() const { return manifest.value("id").toString(); }
    QString name() const { return manifest.value("name").toString(); }
    bool isEmpty() const { return manifest.isEmpty(); }
    bool operator==(const ThemeDoc &o) const
    {
        return manifest == o.manifest && layout == o.layout && palettes == o.palettes && widgets == o.widgets && files == o.files;
    }
    bool operator!=(const ThemeDoc &o) const { return !(*this == o); }
};

namespace ThemePackage {

constexpr int kFormatVersion = 2;
QString headUnitVersion();                  // this build, e.g. "0.2.0"
QString slug(const QString &name);          // file / key safe name: small letters, digits and _

bool readBytes(const QByteArray &zip, ThemeDoc *doc, QString *error);
bool read(const QString &path, ThemeDoc *doc, QString *error);
QByteArray toBytes(const ThemeDoc &doc);
bool write(const QString &path, const ThemeDoc &doc, QString *error);

// Problems that stop the Head Unit from using the package (empty = fine).
QStringList problems(const ThemeDoc &doc);

// --- converting the step 18/19 layout files (<data>/layouts/<key>.json) ---
struct LegacySources {
    QString themesDir;                                          // folder of the colour preset / graphics folders
    std::function<QJsonObject(const QString &)> presetBlock;    // colour preset key -> theme block (ThemeManager::presetTheme)
    std::function<QVariantList(const QJsonObject &)> shapes;    // layout file -> item rectangles (LayoutManager::shapesFromJson)
};
ThemeDoc fromLegacy(const QJsonObject &v1, const QString &key, const LegacySources &src,
                    const QVariantMap &profile, const QString &vehicleId, const QString &author);

// Rebuilds the layout file the current Head Unit code reads. graphicsKey = the themes-folder key that
// holds the package's art ("" = keep the theme's own graphics setting).
QJsonObject toLegacy(const ThemeDoc &doc, const QString &graphicsKey);

// Unpacks a package for the Head Unit: <layoutsDir>/<key>.json and, when it has art,
// <themesDir>/packages/<key>/ (dials, needles, info). Returns false with *error on failure.
bool install(const ThemeDoc &doc, const QString &key, const QString &layoutsDir, const QString &themesDir, QString *error);

// Recomputes the mm sizes and reflow defaults of every item for a screen profile (map from ScreenProfiles).
void updateSizes(ThemeDoc *doc, const QVariantMap &profile);

} // namespace ThemePackage
