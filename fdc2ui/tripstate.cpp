// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "tripstate.h"

#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <cmath>

#include "screenprofiles.h"
#include "vehiclestate.h"

namespace {
const double kLo = std::log(12.0), kStep = 0.012;       // ln(rpm per km/h), in steps of 1.2 %
const int kBins = 230;                                  // up to about 190 rpm for each km/h
const double kMphToKmh = 1.609344;
// a usual six-speed (the Z4 2.5i's), and a seventh for boxes that have one
const QVector<double> kUsual{ 123, 72.7, 48.5, 36.2, 29.2, 24.2, 20.2 };

QJsonObject readJson(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object() : QJsonObject();
}
void writeJson(const QString &path, const QJsonObject &o)
{
    QSaveFile f(path);
    if (f.open(QIODevice::WriteOnly)) { f.write(QJsonDocument(o).toJson(QJsonDocument::Compact)); f.commit(); }
}
}

TripState::TripState(VehicleState *v, VehicleProfiles *cars, const QString &dataDir, QObject *parent)
    : QObject(parent), m_v(v), m_cars(cars), m_dir(dataDir)
{
    const QJsonObject o = readJson(m_dir + "/trip.json");
    // the same trip goes on after a stop for fuel; parked for two hours or more, a new one starts
    if (QDateTime::currentSecsSinceEpoch() - qint64(o["at"].toDouble()) < 2 * 3600) {
        m_km = o["km"].toDouble(); m_s = o["s"].toDouble(); m_top = o["top"].toDouble();
        m_l = o["l"].toDouble(); m_fuelKm = o["fkm"].toDouble();
    }
    useCar();
    connect(cars, &VehicleProfiles::changed, this, &TripState::useCar);
    m_clock.start(); m_saved.start();
    m_timer.setInterval(200);
    connect(&m_timer, &QTimer::timeout, this, &TripState::tick);
    m_timer.start();
}

TripState::~TripState() { save(true); }

QVector<double> TripState::fromGearing(const QString &ratios, double finalDrive, const QString &tyre)
{
    QVector<double> out;
    static const QRegularExpression num(QStringLiteral("\\d+(?:[.]\\d+)?")), ty(QStringLiteral("(\\d{3})\\s*/\\s*(\\d{2,3})\\s*[A-Za-z]*\\s*(\\d{2})"));
    const auto t = ty.match(tyre);
    if (!t.hasMatch() || finalDrive <= 0.5)
        return out;
    const double round = M_PI * (t.captured(3).toDouble() * 25.4 + 2 * t.captured(1).toDouble() * t.captured(2).toDouble() / 100.0) / 1000.0 * 0.97;    // metres a turn, squashed a little
    auto it = num.globalMatch(ratios);
    while (it.hasNext() && out.size() < 10) {
        const double r = it.next().captured().toDouble();
        if (r < 0.3 || r > 6) return {};
        out << r * finalDrive * 1000.0 / (60.0 * round);
    }
    std::sort(out.begin(), out.end(), std::greater<double>());
    return out;
}

void TripState::useCar()
{
    const QVariantMap c = m_cars->car();
    const QString id = c.value("id").toString();
    const QVector<double> typed = fromGearing(c.value("gear_ratios").toString(), c.value("final_drive").toDouble(), c.value("tyre").toString());
    const QVector<double> pattern = typed.size() >= 3 ? typed : kUsual;
    if (id == m_car && pattern == m_pattern && !m_hist.isEmpty())
        return;
    save(true);
    m_car = id; m_pattern = pattern;
    m_hist = QVector<double>(kBins, 0.0); m_histDirty = false;
    const QJsonArray h = readJson(m_dir + "/gears.json").value(id).toArray();
    for (int i = 0; i + 1 < h.size(); i += 2) { const int b = h[i].toInt(-1); if (b >= 0 && b < kBins) m_hist[b] = h[i + 1].toDouble(); }
    settle();
}

QVector<double> TripState::peaks(const QVector<double> &hist)
{
    const int n = hist.size();
    QVector<double> s(n, 0.0), out;
    double most = 0;
    for (int i = 0; i < n; ++i) {
        for (int d = -2; d <= 2; ++d) if (i + d >= 0 && i + d < n) s[i] += hist[i + d] * (3 - std::abs(d)) / 9.0;
        most = std::max(most, s[i]);
    }
    if (most <= 0) return out;
    // a gear: held for about four seconds or more in all, and standing clear of what lies within 5 % of it
    for (int i = n - 1; i >= 0; --i) {
        if (s[i] < 2.2 || s[i] < most * 0.02) continue;
        bool top = true;
        for (int d = -4; d <= 4 && top; ++d) if (d && i + d >= 0 && i + d < n && (s[i + d] > s[i] || (s[i + d] == s[i] && d > 0))) top = false;
        if (!top) continue;
        double w = 0, x = 0;
        for (int d = -2; d <= 2; ++d) if (i + d >= 0 && i + d < n) { w += hist[i + d]; x += hist[i + d] * (i + d); }
        out << std::exp(kLo + kStep * (x / w + 0.5));
    }
    return out;
}

QVector<int> TripState::number(const QVector<double> &found, const QVector<double> &pattern)
{
    const int m = found.size(), n = pattern.size();
    QVector<int> best;
    if (m == 0 || m > n) return best;
    double bestCost = 0.012 * m + 0.02;                   // worse than this is not a gearbox
    for (int mask = 1; mask < (1 << n); ++mask) {
        QVector<int> g;
        for (int i = 0; i < n; ++i) if (mask & (1 << i)) g << i;
        if (g.size() != m) continue;
        double shift = 0, cost = 0;                       // another car: the same steps, all a little higher or lower
        for (int i = 0; i < m; ++i) shift += std::log(found[i] / pattern[g[i]]);
        shift = m >= 3 ? qBound(-0.35, shift / m, 0.35) : qBound(-0.12, shift / m, 0.12);
        for (int i = 0; i < m; ++i) cost += std::pow(std::log(found[i] / pattern[g[i]]) - shift, 2);
        cost += 0.6 * shift * shift;
        for (int i = 1; i < m; ++i) if (g[i] - g[i - 1] > 1) cost += 0.004;     // rather no gear left out
        if (cost < bestCost) { bestCost = cost; best = g; }
    }
    for (int &g : best) ++g;
    return best;
}

void TripState::settle()
{
    const QVector<double> found = peaks(m_hist);
    const QVector<int> num = number(found, m_pattern);
    const bool typed = m_pattern != kUsual;
    double shift = 0;
    for (int i = 0; i < num.size(); ++i) shift += std::log(found[i] / m_pattern[num[i] - 1]);
    if (!num.isEmpty()) shift /= num.size();
    m_ratios.clear();
    for (double p : m_pattern) m_ratios << p * std::exp(shift);           // the gears not met yet: where they should be
    for (int i = 0; i < num.size(); ++i) m_ratios[num[i] - 1] = found[i];
    m_count = typed ? m_pattern.size() : (!num.isEmpty() && num.last() == 7 ? 7 : 6);
    m_ratios.resize(m_count);
    m_learned = num.size();
    emit gearChanged();
}

void TripState::learn(double rpm, double kmh)
{
    const double k = std::log(rpm / kmh);
    // steady for 0.6 s: in gear with the clutch up. Changing gear or coasting out of gear the ratio wanders.
    m_steady = std::abs(k - m_lastK) < 0.012 ? m_steady + 1 : 0;
    m_lastK = k;
    if (m_steady < 3) return;
    const int b = int((k - kLo) / kStep);
    if (b < 0 || b >= kBins) return;
    m_hist[b] += 0.2;
    m_histDirty = true;
    if (m_hist[b] > 600) for (double &h : m_hist) h *= 0.5;                // new tyres or a new gearbox: the old ones fade
}

double TripState::rangeKm() const
{
    const double tank = m_cars->car().value("tank_l").toDouble(), l = l100();
    const bool level = m_v->avail().value("fuel").toBool();
    return tank > 5 && l > 1 && level && m_v->fuel() > 0 ? tank * m_v->fuel() / 100.0 / l * 100.0 : -1;
}

void TripState::tick()
{
    const double dt = m_clock.restart() / 1000.0;
    if (dt <= 0 || dt > 3) return;                                          // the device slept
    const bool stale = m_v->canStale();
    const double kmh = stale ? 0 : m_v->speedMph() * kMphToKmh, rpm = stale ? 0 : m_v->rpm();
    if (kmh > 1.5) {
        const double d = kmh * dt / 3600.0;
        m_km += d; m_s += dt;
        if (kmh > m_top) m_top = kmh;
        const QVariantMap o = m_v->obd();
        double lh = -1;                                                     // litres an hour
        if (o.contains("fuelrate")) lh = o.value("fuelrate").toDouble();
        else if (o.contains("maf") && m_cars->car().value("fuel").toString() != QLatin1String("d")) lh = o.value("maf").toDouble() / 14.7 / 745.0 * 3600.0;   // petrol
        if (lh >= 0 && lh < 200) { m_l += lh * dt / 3600.0; m_fuelKm += d; }
    }
    // the gear
    QString g = QStringLiteral("-");
    if (!stale) {
        if (m_v->reverse()) g = QStringLiteral("R");
        else if (kmh < 3 || rpm < 500) g = QStringLiteral("N");
        else {
            if (!m_pretend && kmh > 8 && rpm > 900) learn(rpm, kmh);
            double best = 1e9; int at = 0;
            for (int i = 0; i < m_ratios.size(); ++i) { const double e = std::abs(std::log(rpm / kmh / m_ratios[i])); if (e < best) { best = e; at = i; } }
            g = QString::number(at + 1);
        }
    }
    // a new gear has to hold for 0.4 s, so passing through the clutch does not flash through the others
    if (g != m_gear) {
        m_hold = g == m_next ? m_hold + 1 : 0;
        m_next = g;
        if (m_hold >= 1 || g == QLatin1String("-") || m_gear == QLatin1String("-")) { m_gear = g; m_hold = 0; emit gearChanged(); }
    } else m_hold = 0;
    if (m_saved.elapsed() > 15000) { if (m_histDirty) settle(); save(); }
    emit changed();
}

void TripState::save(bool now)
{
    if (m_pretend || (!now && m_saved.elapsed() < 15000)) return;
    m_saved.restart();
    if (m_km > 0)
        writeJson(m_dir + "/trip.json", { { "km", m_km }, { "s", m_s }, { "top", m_top }, { "l", m_l }, { "fkm", m_fuelKm }, { "at", double(QDateTime::currentSecsSinceEpoch()) } });
    if (m_histDirty && !m_car.isEmpty()) {
        QJsonObject all = readJson(m_dir + "/gears.json");
        QJsonArray a;
        for (int i = 0; i < m_hist.size(); ++i) if (m_hist[i] >= 0.2) { a << i; a << qRound(m_hist[i] * 10) / 10.0; }
        all[m_car] = a;
        writeJson(m_dir + "/gears.json", all);
        m_histDirty = false;
    }
}

void TripState::reset() { m_km = m_s = m_top = m_l = m_fuelKm = 0; if (!m_pretend) QFile::remove(m_dir + "/trip.json"); emit changed(); }

void TripState::forgetGears()
{
    m_hist.fill(0.0); m_histDirty = false;
    QJsonObject all = readJson(m_dir + "/gears.json");
    all.remove(m_car);
    if (!m_pretend) writeJson(m_dir + "/gears.json", all);
    settle();
}
