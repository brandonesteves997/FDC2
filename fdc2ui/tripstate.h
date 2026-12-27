// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantMap>
#include <QVector>

class VehicleState;
class VehicleProfiles;

// What FDC2 works out for itself from the car's readings ("Trip" in QML), on any car:
//  - the trip: distance, driving time, average and top speed, and fuel where the car gives its fuel rate or airflow
//  - the gear: neither the Z4 nor OBD reports one, so it comes from engine speed over road speed. Every gear is a steady
//    ratio of the two: FDC2 finds each car's own while it is driven and keeps them (gears.json, one entry for each car).
//    Until then it goes by the car's gearing typed in the Studio (Car details), else by a usual six-speed's.
// It counts from what the theme on screen reads: nothing is read from the car for this alone.
class TripState;

// The stopwatch behind the Lap timer part ("Laps" in QML): one for all of them, so a timer split into separate items still
// shows the same laps.
class LapState : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(QVariantList laps READ laps NOTIFY changed)         // finished laps in ms, the last one first (up to 50)
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(double best READ best NOTIFY changed)               // -1 = none yet
    Q_PROPERTY(bool untouched READ untouched NOTIFY changed)       // never started: the Studio shows made-up laps
public:
    explicit LapState(QObject *parent = nullptr) : QObject(parent) {}
    bool running() const { return m_running; }
    QVariantList laps() const { return m_laps; }
    int count() const { return m_count; }
    double best() const { return m_best; }
    bool untouched() const { return !m_running && m_kept <= 0 && m_laps.isEmpty(); }
    Q_INVOKABLE double elapsed() const { return m_kept + (m_running ? double(m_clock.elapsed()) : 0); }
    Q_INVOKABLE void toggle() { if (m_running) { m_kept = elapsed(); m_running = false; } else { m_clock.start(); m_running = true; } emit changed(); }
    Q_INVOKABLE void lap()
    {
        if (!m_running) return;
        const double t = elapsed();
        if (t < 500) return;                                       // a finger that bounced
        m_laps.prepend(t); while (m_laps.size() > 50) m_laps.removeLast();
        ++m_count; m_best = m_best < 0 ? t : qMin(m_best, t); m_kept = 0; m_clock.start();
        emit changed();
    }
    Q_INVOKABLE void reset() { m_running = false; m_kept = 0; m_laps.clear(); m_count = 0; m_best = -1; emit changed(); }
signals:
    void changed();
private:
    QElapsedTimer m_clock;
    bool m_running = false;
    double m_kept = 0, m_best = -1;
    int m_count = 0;
    QVariantList m_laps;
};

class TripState : public QObject
{
    Q_OBJECT
    Q_PROPERTY(double km READ km NOTIFY changed)
    Q_PROPERTY(double seconds READ seconds NOTIFY changed)         // time on the move
    Q_PROPERTY(double avgKmh READ avgKmh NOTIFY changed)           // -1 = not yet
    Q_PROPERTY(double topKmh READ topKmh NOTIFY changed)
    Q_PROPERTY(double l100 READ l100 NOTIFY changed)               // litres for 100 km, -1 = not known
    Q_PROPERTY(double rangeKm READ rangeKm NOTIFY changed)         // -1 = not known
    Q_PROPERTY(QString gear READ gear NOTIFY gearChanged)          // "N" "R" "1" .. "7", "-" = no data
    Q_PROPERTY(int gearCount READ gearCount NOTIFY gearChanged)
    Q_PROPERTY(bool showEmpty READ showEmpty WRITE setShowEmpty NOTIFY changed)   // the Studio: show parts with nothing to show (no fault codes, no laps)
    Q_PROPERTY(int learned READ learned NOTIFY gearChanged)        // how many of this car's gears have been found
public:
    TripState(VehicleState *v, VehicleProfiles *cars, const QString &dataDir, QObject *parent = nullptr);
    ~TripState() override;
    double km() const { return m_km; }
    double seconds() const { return m_s; }
    double avgKmh() const { return m_s > 20 && m_km > 0.05 ? m_km / m_s * 3600.0 : -1; }
    double topKmh() const { return m_top; }
    double l100() const { return m_l > 0.02 && m_fuelKm > 0.5 ? m_l / m_fuelKm * 100.0 : -1; }
    double rangeKm() const;
    QString gear() const { return m_gear; }
    int gearCount() const { return m_count; }
    int learned() const { return m_learned; }
    bool showEmpty() const { return m_empty; }
    void setShowEmpty(bool on) { if (on != m_empty) { m_empty = on; emit changed(); } }
    Q_INVOKABLE void reset();
    Q_INVOKABLE void forgetGears();                                // this car's: found again while driving
    void setPretend(bool on) { m_pretend = on; }                   // the Studio: nothing is kept

    // the gears' ratios (rpm for each km/h) typed for a car: gearbox ratios, final drive and tyre, e.g. "225/45 R17"
    static QVector<double> fromGearing(const QString &ratios, double finalDrive, const QString &tyre);
    static QVector<double> peaks(const QVector<double> &hist);     // the steady ratios found, first gear first
    // each ratio's gear number (from 1), by the best fit to a pattern; empty = no sensible fit
    static QVector<int> number(const QVector<double> &found, const QVector<double> &pattern);

signals:
    void changed();
    void gearChanged();

private:
    void tick();
    void useCar();
    void learn(double rpm, double kmh);
    void settle();
    void save(bool now = false);
    VehicleState *m_v;
    VehicleProfiles *m_cars;
    QString m_dir, m_car, m_gear = QStringLiteral("-");
    QTimer m_timer;
    QElapsedTimer m_clock, m_saved;
    bool m_pretend = false, m_empty = false;
    double m_km = 0, m_s = 0, m_top = 0, m_l = 0, m_fuelKm = 0;
    double m_lastK = 0;                                            // the last sample's ln(rpm / km/h)
    int m_steady = 0, m_count = 6, m_learned = 0, m_hold = 0;
    QString m_next;
    QVector<double> m_hist, m_pattern, m_ratios;
    bool m_histDirty = false;
};
