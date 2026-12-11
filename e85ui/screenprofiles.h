#pragma once
// Screen profiles and car (vehicle) profiles (spec: "Screen profiles and canvas", "Car selection").
//
// Screen profiles: shipped ones are built in (repo folder profiles/, compiled in as :/e85data/profiles),
// user-added ones live in <dataDir>/profiles/*.json. A user file with the same id wins.
// Each profile is handed to QML as a map:
//   id, name, diagonal_in, width_px, height_px, width_mm, height_mm, rotation,
//   inset_mm {top,right,bottom,left}, viewing_mm, touch, shape ("ultrawide" | "8:3" | "16:9" | "portrait"),
//   custom (true for user-added), px_per_mm
//
// Car profiles: vehicles/*.json (built in) plus <dataDir>/vehicles/*.json. Only the Z4 E85 2.5i for now.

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
    Q_PROPERTY(QVariantList list READ list CONSTANT)

public:
    explicit VehicleProfiles(const QString &dataDir, QObject *parent = nullptr);
    static QString defaultId() { return QStringLiteral("e85-25i"); }
    QVariantList list() const { return m_list; }          // maps: id, name, plus the whole file
    Q_INVOKABLE QVariantMap get(const QString &id) const;
    Q_INVOKABLE bool has(const QString &id) const { return !get(id).isEmpty(); }

private:
    QVariantList m_list;
};
