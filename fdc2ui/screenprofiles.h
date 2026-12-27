// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// Screen profiles and car (vehicle) profiles (spec: "Screen profiles and canvas", "Car selection").
//
// Screen profiles: shipped ones are built in (repo folder profiles/, compiled in as :/fdc2data/profiles),
// user-added ones live in <dataDir>/profiles/*.json. A user file with the same id wins.
// Each profile is handed to QML as a map:
//   id, name, diagonal_in, width_px, height_px, width_mm, height_mm, rotation,
//   inset_mm {top,right,bottom,left}, viewing_mm, touch, shape ("ultrawide" | "8:3" | "16:9" | "portrait"),
//   custom (true for user-added), px_per_mm
//
// Car profiles: vehicles/*.json (built in) plus <dataDir>/vehicles/*.json. S3e: cars can be added, edited and
// deleted from the Studio (File > Car); those live in <dataDir>/vehicles and carry custom: true.
// `current` is the car the open theme is built for; `ranges` is its gauge ranges, which the gauges start from.

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class ScreenProfiles : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    Q_PROPERTY(QString lastError READ lastError NOTIFY changed)

public:
    explicit ScreenProfiles(const QString &dataDir, QObject *parent = nullptr);

    static QString defaultId() { return QStringLiteral("vsd-14-3840x1100"); }
    // physical active area from the diagonal and the resolution (square pixels)
    static void computeMm(double diagonalIn, int widthPx, int heightPx, double *widthMm, double *heightMm);
    static QString shapeClass(int widthPx, int heightPx);

    QVariantList list() const { return m_list; }
    QString lastError() const { return m_error; }

    Q_INVOKABLE bool has(const QString &id) const;
    Q_INVOKABLE QVariantMap get(const QString &id) const;           // empty map when unknown
    // What a new profile would look like (for the entry page, before it is saved).
    Q_INVOKABLE QVariantMap preview(double diagonalIn, int widthPx, int heightPx, double widthMm, double heightMm) const;
    // Saves a user profile to <dataDir>/profiles/<id>.json. widthMm / heightMm <= 0 = work out from the diagonal.
    // Returns the new id, or "" with lastError set.
    Q_INVOKABLE QString addCustom(const QString &name, double diagonalIn, int widthPx, int heightPx,
                                  double widthMm, double heightMm, double insetMm);
    Q_INVOKABLE void reload();
    // A theme made for a screen this device does not know: kept as one of its screens, so the theme opens at its own
    // size and shape. screen = the theme's own copy of it (manifest "screen"); older themes only have the id
    // (custom-9in-1280x720) and the canvas size in mm. True when it is known now.
    bool adopt(const QString &id, const QVariantMap &screen, double widthMm, double heightMm);

signals:
    void changed();

private:
    QVariantMap normalise(const QVariantMap &raw, bool custom) const;
    QString m_dir;
    QString m_error;
    QVariantList m_list;
};

class VehicleProfiles : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    Q_PROPERTY(QString lastError READ lastError NOTIFY changed)
    Q_PROPERTY(QString current READ current WRITE setCurrent NOTIFY changed)
    Q_PROPERTY(QVariantMap ranges READ ranges NOTIFY changed)

public:
    explicit VehicleProfiles(const QString &dataDir, QObject *parent = nullptr);
    static QString defaultId() { return QStringLiteral("e85-25i"); }
    QVariantList list() const { return m_list; }          // maps: id, name, plus the whole file
    QString lastError() const { return m_error; }
    QString current() const { return m_current; }
    void setCurrent(const QString &id);
    QVariantMap ranges() const;                           // the current car's "gauges" block
    QVariantMap car() const;                              // the whole of it
    Q_INVOKABLE QVariantMap get(const QString &id) const;
    Q_INVOKABLE bool has(const QString &id) const { return !get(id).isEmpty(); }
    // Saves a car the user made or changed: car = { id (empty for a new one), name, engine, redline_rpm, gauges {...} }.
    // A built-in car is never changed; saving one makes a new car. Returns the id, or "" with lastError set.
    Q_INVOKABLE QString saveCustom(const QVariantMap &car);
    Q_INVOKABLE bool removeCustom(const QString &id);
    Q_INVOKABLE void reload();
    // S3e: a theme carries its car (manifest "vehicle_profile"). The head unit follows the car of the theme on
    // screen (setThemeCar from the active layout); the Studio does not (it edits the car itself).
    void setThemeCar(const QVariantMap &car);
    void setFollowTheme(bool on) { m_followTheme = on; emit changed(); }
    // a car met inside a theme opened in the Studio that this PC does not have yet: kept as one of your cars
    bool adopt(const QVariantMap &car);

signals:
    void changed();

private:
    QString m_dir;
    QString m_error;
    QString m_current;
    QVariantList m_list;
    QVariantMap m_themeCar;
    bool m_followTheme = true;
};
