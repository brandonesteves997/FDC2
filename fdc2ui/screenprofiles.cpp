// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "screenprofiles.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QtMath>

namespace {
QVariantMap readMap(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return QVariantMap();
    const QJsonDocument d = QJsonDocument::fromJson(f.readAll());
    return d.isObject() ? d.object().toVariantMap() : QVariantMap();
}

QString slug(const QString &s)
{
    QString out = s.toLower();
    out.replace(QRegularExpression(QStringLiteral("[^a-z0-9.]+")), QStringLiteral("-"));
    out.replace(QRegularExpression(QStringLiteral("^-+|-+$")), QString());
    return out.isEmpty() ? QStringLiteral("screen") : out;
}

double round1(double v) { return qRound(v * 10.0) / 10.0; }
} // namespace

// ---------------------------------------------------------------- screen profiles

ScreenProfiles::ScreenProfiles(const QString &dataDir, QObject *parent)
    : QObject(parent), m_dir(dataDir + QStringLiteral("/profiles"))
{
    reload();
}

void ScreenProfiles::computeMm(double diagonalIn, int widthPx, int heightPx, double *widthMm, double *heightMm)
{
    const double diag = diagonalIn * 25.4;
    const double px = qSqrt(double(widthPx) * widthPx + double(heightPx) * heightPx);
    const double k = px > 0 ? diag / px : 0.0;
    *widthMm = round1(widthPx * k);
    *heightMm = round1(heightPx * k);
}

QString ScreenProfiles::shapeClass(int widthPx, int heightPx)
{
    if (widthPx <= 0 || heightPx <= 0)
        return QStringLiteral("16:9");
    const double a = double(widthPx) / heightPx;
    if (a < 1.0)
        return QStringLiteral("portrait");
    if (a >= 3.0)
        return QStringLiteral("ultrawide");
    if (a >= 2.4)
        return QStringLiteral("8:3");
    return QStringLiteral("16:9");
}

QVariantMap ScreenProfiles::normalise(const QVariantMap &raw, bool custom) const
{
    QVariantMap m;
    const int w = raw.value("width_px").toInt();
    const int h = raw.value("height_px").toInt();
    const double diag = raw.value("diagonal_in").toDouble();
    double wmm = 0, hmm = 0;
    const QVariantList act = raw.value("active_mm").toList();
    if (act.size() == 2) {
        wmm = act.at(0).toDouble();
        hmm = act.at(1).toDouble();
    }
    if (wmm <= 0 || hmm <= 0)
        computeMm(diag, w, h, &wmm, &hmm);
    m["id"] = raw.value("id").toString();
    m["name"] = raw.value("name").toString().isEmpty() ? m.value("id").toString() : raw.value("name").toString();
    m["diagonal_in"] = diag;
    m["width_px"] = w;
    m["height_px"] = h;
    m["width_mm"] = wmm;
    m["height_mm"] = hmm;
    m["rotation"] = raw.value("rotation").toInt();
    QVariantMap ins = raw.value("safe_inset_mm").toMap();
    for (const char *k : { "top", "right", "bottom", "left" })
        if (!ins.contains(k))
            ins.insert(k, 0.0);
    m["inset_mm"] = ins;
    m["viewing_mm"] = raw.value("viewing_mm", 750).toDouble();
    m["touch"] = raw.value("touch", QStringLiteral("auto")).toString();
    m["shape"] = shapeClass(w, h);
    m["custom"] = custom;
    m["px_per_mm"] = wmm > 0 ? w / wmm : 0.0;
    return m;
}

void ScreenProfiles::reload()
{
    QMap<QString, QVariantMap> byId;
    QStringList order;
    auto load = [&](const QString &dir, bool custom) {
        const QStringList files = QDir(dir).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
        for (const QString &fn : files) {
            const QVariantMap raw = readMap(dir + "/" + fn);
            const QVariantMap m = normalise(raw, custom);
            const QString id = m.value("id").toString();
            if (id.isEmpty() || m.value("width_px").toInt() < 100 || m.value("height_px").toInt() < 100) {
                qWarning("Profiles: %s/%s is not a valid screen profile - skipped", qPrintable(dir), qPrintable(fn));
                continue;
            }
            if (!byId.contains(id))
                order << id;
            byId.insert(id, m);
        }
    };
    load(QStringLiteral(":/fdc2data/profiles"), false);
    load(m_dir, true);
    // the owner's 14in bar first, then the other shipped ones, then the user's own
    order.removeAll(defaultId());
    if (byId.contains(defaultId()))
        order.prepend(defaultId());
    m_list.clear();
    for (const QString &id : std::as_const(order))
        m_list << byId.value(id);
    emit changed();
}

bool ScreenProfiles::has(const QString &id) const
{
    return !get(id).isEmpty();
}

QVariantMap ScreenProfiles::get(const QString &id) const
{
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() == id)
            return v.toMap();
    return QVariantMap();
}

QVariantMap ScreenProfiles::preview(double diagonalIn, int widthPx, int heightPx, double widthMm, double heightMm) const
{
    QVariantMap raw;
    raw["id"] = QStringLiteral("preview");
    raw["diagonal_in"] = diagonalIn;
    raw["width_px"] = widthPx;
    raw["height_px"] = heightPx;
    if (widthMm > 0 && heightMm > 0)
        raw["active_mm"] = QVariantList{ widthMm, heightMm };
    return normalise(raw, true);
}

QString ScreenProfiles::addCustom(const QString &name, double diagonalIn, int widthPx, int heightPx,
                                  double widthMm, double heightMm, double insetMm)
{
    m_error.clear();
    if (diagonalIn < 3.0 || diagonalIn > 40.0)
        m_error = QStringLiteral("Diagonal must be between 3 and 40 inches");
    else if (widthPx < 320 || heightPx < 200 || widthPx > 8192 || heightPx > 8192)
        m_error = QStringLiteral("Resolution must be between 320 x 200 and 8192 x 8192");
    else if ((widthMm > 0) != (heightMm > 0))
        m_error = QStringLiteral("Give both width and height in mm, or neither");
    if (!m_error.isEmpty()) {
        emit changed();
        return QString();
    }
    const QString base = slug(QStringLiteral("custom-%1in-%2x%3").arg(diagonalIn).arg(widthPx).arg(heightPx));
    QString id = base;
    for (int n = 2; has(id); ++n)
        id = base + "-" + QString::number(n);

    double wmm = widthMm, hmm = heightMm;
    if (wmm <= 0 || hmm <= 0)
        computeMm(diagonalIn, widthPx, heightPx, &wmm, &hmm);
    const double ins = qBound(0.0, insetMm, 30.0);
    QJsonObject o;
    o["id"] = id;
    o["name"] = name.trimmed().isEmpty() ? QStringLiteral("%1in %2x%3").arg(diagonalIn).arg(widthPx).arg(heightPx) : name.trimmed();
    o["diagonal_in"] = diagonalIn;
    o["width_px"] = widthPx;
    o["height_px"] = heightPx;
    o["active_mm"] = QJsonArray{ round1(wmm), round1(hmm) };
    o["rotation"] = 0;
    o["safe_inset_mm"] = QJsonObject{ { "top", ins }, { "right", ins }, { "bottom", ins }, { "left", ins } };
    o["touch"] = QStringLiteral("auto");
    o["edid_match"] = QJsonObject();
    o["viewing_mm"] = 750;
    QDir().mkpath(m_dir);
    QSaveFile f(m_dir + "/" + id + ".json");
    if (!f.open(QIODevice::WriteOnly)) {
        m_error = QStringLiteral("Cannot write ") + m_dir;
        emit changed();
        return QString();
    }
    f.write(QJsonDocument(o).toJson());
    if (!f.commit()) {
        m_error = QStringLiteral("Cannot save the profile");
        emit changed();
        return QString();
    }
    qInfo("Profiles: added %s", qPrintable(id));
    reload();
    return id;
}

bool ScreenProfiles::adopt(const QString &id, const QVariantMap &screen, double widthMm, double heightMm)
{
    if (id.isEmpty() || has(id))
        return !id.isEmpty();
    if (slug(id) != id)                                   // it becomes a file name
        return false;
    int w = screen.value("width_px").toInt(), h = screen.value("height_px").toInt();
    double diag = screen.value("diagonal_in").toDouble();
    if (w <= 0 || h <= 0) {
        static const QRegularExpression px(QStringLiteral("(\\d{3,4})x(\\d{3,4})"));
        const QRegularExpressionMatch m = px.match(id);
        w = m.captured(1).toInt();
        h = m.captured(2).toInt();
    }
    if (diag <= 0) {
        static const QRegularExpression in(QStringLiteral("([0-9.]+)in"));
        diag = in.match(id).captured(1).toDouble();
        if (diag <= 0 && widthMm > 0 && heightMm > 0)
            diag = qRound(qSqrt(widthMm * widthMm + heightMm * heightMm) / 2.54) / 10.0;
    }
    if (w < 100 || h < 100 || w > 8192 || h > 8192 || diag < 2 || diag > 60)
        return false;
    if (widthMm <= 0 || heightMm <= 0)
        computeMm(diag, w, h, &widthMm, &heightMm);
    QString name = screen.value("name").toString().trimmed();
    if (name.isEmpty())
        name = QStringLiteral("%1in %2 x %3").arg(diag).arg(w).arg(h);
    const QJsonObject o{ { "id", id }, { "name", name }, { "diagonal_in", diag }, { "width_px", w }, { "height_px", h },
                         { "active_mm", QJsonArray{ round1(widthMm), round1(heightMm) } }, { "rotation", 0 },
                         { "touch", QStringLiteral("auto") }, { "viewing_mm", 750 } };
    QDir().mkpath(m_dir);
    QSaveFile f(m_dir + "/" + id + ".json");
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.write(QJsonDocument(o).toJson());
    if (!f.commit())
        return false;
    qInfo("Screens: kept %s from a theme", qPrintable(id));
    reload();
    return has(id);
}

// ---------------------------------------------------------------- car profiles

VehicleProfiles::VehicleProfiles(const QString &dataDir, QObject *parent)
    : QObject(parent), m_dir(dataDir + QStringLiteral("/vehicles")), m_current(defaultId())
{
    reload();
}

void VehicleProfiles::reload()
{
    m_error.clear();
    QMap<QString, QVariantMap> byId;
    const QStringList dirs{ QStringLiteral(":/fdc2data/vehicles"), m_dir };
    for (int d = 0; d < dirs.size(); ++d) {
        const QStringList files = QDir(dirs[d]).entryList(QStringList() << "*.json", QDir::Files, QDir::Name);
        for (const QString &fn : files) {
            QVariantMap m = readMap(dirs[d] + "/" + fn);
            if (m.value("id").toString().isEmpty())
                continue;
            if (d == 1 && byId.contains(m.value("id").toString()) && !byId.value(m.value("id").toString()).value("custom").toBool())
                continue;                                  // a user file never replaces a built-in car
            m.insert("custom", d == 1);
            byId.insert(m.value("id").toString(), m);
        }
    }
    m_list.clear();
    if (byId.contains(defaultId()))
        m_list << byId.take(defaultId());
    for (const QVariantMap &m : std::as_const(byId))
        m_list << m;
    emit changed();
}

void VehicleProfiles::setCurrent(const QString &id)
{
    const QString n = id.isEmpty() ? defaultId() : id;
    if (n == m_current)
        return;
    m_current = n;
    emit changed();
}

void VehicleProfiles::setThemeCar(const QVariantMap &car)
{
    if (car == m_themeCar)
        return;
    m_themeCar = car;
    emit changed();
}

bool VehicleProfiles::adopt(const QVariantMap &car)
{
    const QString id = car.value("id").toString();
    if (id.isEmpty() || has(id) || car.value("gauges").toMap().isEmpty() || slug(id) != id)
        return false;
    QJsonObject o = QJsonObject::fromVariantMap(car);
    o.remove("custom");
    QDir().mkpath(m_dir);
    QSaveFile f(m_dir + "/" + id + ".json");
    bool ok = f.open(QIODevice::WriteOnly);
    if (ok) { f.write(QJsonDocument(o).toJson()); ok = f.commit(); }
    if (ok) {
        qInfo("Vehicles: kept %s from a theme", qPrintable(id));
        reload();
    }
    return ok;
}

QVariantMap VehicleProfiles::car() const
{
    if (m_followTheme && !m_themeCar.value("gauges").toMap().isEmpty())
        return m_themeCar;
    const QVariantMap v = get(m_current);
    return v.isEmpty() ? get(defaultId()) : v;
}

QVariantMap VehicleProfiles::ranges() const
{
    if (m_followTheme && !m_themeCar.value("gauges").toMap().isEmpty())
        return m_themeCar.value("gauges").toMap();          // the car the theme on screen was made for
    QVariantMap v = get(m_current);
    if (v.isEmpty())
        v = get(defaultId());
    return v.value("gauges").toMap();
}

QString VehicleProfiles::saveCustom(const QVariantMap &car)
{
    m_error.clear();
    const QString name = car.value("name").toString().trimmed();
    const int redline = car.value("redline_rpm").toInt();
    if (name.isEmpty())
        m_error = QStringLiteral("Give the car a name");
    else if (redline < 1000 || redline > 20000)
        m_error = QStringLiteral("Redline must be between 1000 and 20000 rpm");
    const QVariantMap gauges = car.value("gauges").toMap();
    for (auto it = gauges.constBegin(); m_error.isEmpty() && it != gauges.constEnd(); ++it) {
        const QVariantMap g = it.value().toMap();
        if (g.value("max").toDouble() <= g.value("min").toDouble())
            m_error = QStringLiteral("Each scale must end above where it starts (") + it.key() + QStringLiteral(")");
    }
    if (!m_error.isEmpty()) {
        emit changed();
        return QString();
    }
    QString id = car.value("id").toString();
    const QVariantMap old = get(id);
    if (id.isEmpty() || old.isEmpty() || !old.value("custom").toBool()) {     // new car (or a copy of a built-in one)
        const QString s = slug(name);
        const QString base = (s.isEmpty() || s == QLatin1String("screen")) ? QStringLiteral("car") : s;   // slug() says "screen" for a name with no letters
        id = base;
        for (int n = 2; has(id); ++n)
            id = base + "-" + QString::number(n);
    }
    QVariantMap from = old.isEmpty() ? get(car.value("base").toString()) : old;     // a copy keeps its car's signal map
    if (from.isEmpty())
        from = get(defaultId());
    QJsonObject o = QJsonObject::fromVariantMap(from);
    o.remove("custom");
    o["id"] = id;
    o["name"] = name;
    o["engine"] = car.value("engine").toString().trimmed();
    o["redline_rpm"] = redline;
    for (const char *k : { "brand", "model", "obd", "fuel" }) {  // which car of the Studio's list, its OBD speed when chosen by hand, petrol or diesel
        const QString v = car.value(QLatin1String(k)).toString();
        if (v.isEmpty()) o.remove(QLatin1String(k)); else o[QLatin1String(k)] = v;
    }
    for (const char *k : { "gear_ratios", "tyre" }) {            // its gearing, for the Gear part (TripState), and its tank, for the range
        const QString v = car.value(QLatin1String(k)).toString().trimmed();
        if (v.isEmpty()) o.remove(QLatin1String(k)); else o[QLatin1String(k)] = v;
    }
    for (const char *k : { "final_drive", "tank_l" }) {
        const double v = car.value(QLatin1String(k)).toDouble();
        if (v > 0) o[QLatin1String(k)] = v; else o.remove(QLatin1String(k));
    }
    if (car.value("year").toInt() > 0) o["year"] = car.value("year").toInt(); else o.remove("year");
    o["note"] = QStringLiteral("Made in the FDC2 Studio");
    o["gauges"] = QJsonObject::fromVariantMap(gauges);
    QDir().mkpath(m_dir);
    QSaveFile f(m_dir + "/" + id + ".json");
    bool ok = f.open(QIODevice::WriteOnly);
    if (ok) { f.write(QJsonDocument(o).toJson()); ok = f.commit(); }
    if (!ok) {
        m_error = QStringLiteral("Cannot save the car in ") + m_dir;
        emit changed();
        return QString();
    }
    qInfo("Vehicles: saved %s", qPrintable(id));
    reload();
    return id;
}

bool VehicleProfiles::removeCustom(const QString &id)
{
    const QVariantMap v = get(id);
    if (v.isEmpty() || !v.value("custom").toBool())
        return false;
    if (!QFile::remove(m_dir + "/" + id + ".json"))
        return false;
    if (m_current == id)
        m_current = defaultId();
    reload();
    return true;
}

QVariantMap VehicleProfiles::get(const QString &id) const
{
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() == id)
            return v.toMap();
    return QVariantMap();
}
