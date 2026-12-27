// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Theme package format version 2 (<name>.fdc2theme), the contract between the FDC2 Studio and the
// Head Unit (spec section "Theme package and USB transfer"; full description in themes/THEME_SPEC.txt).
//
// A package is a zip (stored, see fdc2zip.h) holding:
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
// allowEmpty: a theme with no items yet is fine (the FDC2 Studio while a new theme is being built).
QStringList problems(const ThemeDoc &doc, bool allowEmpty = false);

// Theme modes (manifest "theme_mode"): head_unit (centre screen, factory cluster kept) or cluster
// (replaces the instrument cluster: speed, fuel and warning lamps are required to save).
QString themeMode(const ThemeDoc &doc);
// Cluster mode: what is missing before the theme may be saved (empty = fine). Items count only when they show
// the value: speed and fuel gauges, and a lamps item that includes the warning lamps.
QStringList clusterMissing(const ThemeDoc &doc);

// S3: the standards checks that only need the theme file (spec "Standards checks"): required items, warning lamps
// and speed never covered by another item. Each entry: { level: block | warn | pass, check: group name,
// text: one line for the owner, item: item id or "" }. "block" stops Save and Export.
// The checks that need the rendered screen (text size, contrast, night glare, touch size) are in the FDC2 Studio.
QVariantList standardsIssues(const ThemeDoc &doc);

// --- converting the step 18/19 layout files (<data>/layouts/<key>.json) ---
struct LegacySources {
    QString themesDir;                                          // folder of the colour preset / graphics folders
    QString packagesRoot;                                       // S3g: where packages/<key> pictures live (else themesDir)
    std::function<QJsonObject(const QString &)> presetBlock;    // colour preset key -> theme block (ThemeManager::presetTheme)
    std::function<QVariantList(const QJsonObject &)> shapes;    // layout file -> item rectangles (LayoutManager::shapesFromJson)
};
ThemeDoc fromLegacy(const QJsonObject &v1, const QString &key, const LegacySources &src,
                    const QVariantMap &profile, const QString &vehicleId, const QString &author);

// S2 (FDC2 Studio): a new, empty theme for a screen profile and car. dayBlock = the starting colour set
// (a theme block); the night palette starts as the Head Unit's amber-backlight night look of it.
ThemeDoc newBlank(const QString &name, const QVariantMap &profile, const QString &vehicleId, const QJsonObject &dayBlock);

// S2 (FDC2 Studio): folds what the shared library's editor did on the canvas back into the package.
// v1 = the canvas theme as the Head Unit holds it (LayoutManager::liveJson), base = the package it was made from.
// Layout, items and their looks come from v1; the manifest, the other files and unknown fields come from base.
// nightView false: v1's colours are the day palette (a derived night look follows it).
// nightView true: v1's colours are the night palette (the canvas was showing night); the day palette is kept.
ThemeDoc mergeLegacy(const ThemeDoc &base, const QJsonObject &v1, const LegacySources &src, const QVariantMap &profile,
                     bool nightView);

// The package as the canvas shows it: nightView true puts the night colours in the day place, so the shared
// library (which draws "day") shows night and its colour editor edits night.
ThemeDoc viewFor(const ThemeDoc &doc, bool nightView);

// Rebuilds the layout file the current Head Unit code reads. graphicsKey = the themes-folder key that
// holds the package's art ("" = keep the theme's own graphics setting).
QJsonObject toLegacy(const ThemeDoc &doc, const QString &graphicsKey);

// Unpacks a package for the Head Unit: <layoutsDir>/<key>.json and, when it has art,
// <themesDir>/packages/<key>/ (dials, needles, info). Returns false with *error on failure.
// The 3D scene items a theme's Model widgets use (models/<kind>/<id> of the library): addModels copies their
// files into the package (models/<kind>/<id>/<file>), installModels puts them into a models folder where they are
// missing (returns how many it added). So a theme shows its car on a device that never had that model.
// theme files are called .fdc2theme; ones made before 24 December 2026 are .e85theme (the same file) and still open
QStringList fileFilters();

void addModels(ThemeDoc *doc, const QString &modelsDir);
int installModels(const ThemeDoc &doc, const QString &modelsDir);
// The same for the code widgets a theme uses (code/<name>/<file>; codewidget.h). overwrite: a changed one replaces the
// device's copy (it then has to be allowed again); off, yours is kept.
void addCode(ThemeDoc *doc, const QString &codeDir);
int installCode(const ThemeDoc &doc, const QString &codeDir, bool overwrite, bool mark = false);   // mark: note them as brought by a theme (CodeWidgets::brought)
bool install(const ThemeDoc &doc, const QString &key, const QString &layoutsDir, const QString &themesDir, QString *error,
             bool allowEmpty = false);

// Recomputes the mm sizes and reflow defaults of every item for a screen profile (map from ScreenProfiles).
void updateSizes(ThemeDoc *doc, const QVariantMap &profile);

} // namespace ThemePackage
