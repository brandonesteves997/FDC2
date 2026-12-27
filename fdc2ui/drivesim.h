// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// S3: the FDC2 Studio's built-in car simulator (spec "Test Drive tab" and "Simulation inside the Studio").
// Exposed to QML as "Drive".
//
// It drives the shared VehicleState with real PT-CAN frames and I-Bus telegrams, encoded exactly as
// sim/fdc2_sim.py sends them, through VehicleState::injectFrame / injectTelegram. So the canvas and the Test Drive
// view decode, smooth and show the values with the same code the car uses. While it is on, the real buses
// (vcan0 and the I-Bus pipe from fdc2_sim.py) are muted.
//
// Values: a flat map (keys below). Manual controls set them with set(key, value).
// Drives: built-in scenarios made of key frames (time in seconds, values). Continuous values (speed, rpm,
// temperatures ...) are eased between key frames, switches change at their key frame. Where a drive gives a gear
// and no rpm, rpm follows road speed in that gear (the same gear ratios the gear indicator uses). Play, pause,
// speed 0.5x to 4x and a scrub bar (seek). Touching a control while a drive plays pauses it, so you take over
// from that moment.

#include <QElapsedTimer>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class VehicleState;
class Projection;

class DriveSim : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)        // feeding the car data
    Q_PROPERTY(QVariantMap values READ values NOTIFY valuesChanged)
    Q_PROPERTY(QVariantList scenarios READ scenarios CONSTANT)                      // [{ key, name, length, hint }]
    Q_PROPERTY(QString scenario READ scenario NOTIFY driveChanged)                  // key of the loaded drive ("" = none)
    Q_PROPERTY(bool playing READ playing NOTIFY driveChanged)
    Q_PROPERTY(double position READ position NOTIFY positionChanged)                 // seconds into the drive
    Q_PROPERTY(double length READ length NOTIFY driveChanged)                        // seconds
    Q_PROPERTY(double rate READ rate WRITE setRate NOTIFY driveChanged)              // 0.5 .. 4
    Q_PROPERTY(QString step READ step NOTIFY positionChanged)                        // what the drive is doing now
    Q_PROPERTY(QString gear READ gear NOTIFY valuesChanged)                          // auto | N | 1..6 | R
    Q_PROPERTY(bool demo READ demo NOTIFY driveChanged)
    Q_PROPERTY(double hour READ hour WRITE setHour NOTIFY driveChanged)             // the Model widget's time of day (-1 = the clock)                              // the head unit's demo drive is on

public:
    DriveSim(VehicleState *vehicle, Projection *projection, QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool on);
    QVariantMap values() const { return m_v; }
    QVariantList scenarios() const;
    QString scenario() const { return m_scenario; }
    bool playing() const { return m_playing; }
    double position() const { return m_pos; }
    double length() const { return m_length; }
    double rate() const { return m_rate; }
    void setRate(double r);
    QString step() const { return m_step; }
    QString gear() const { return m_v.value("gear").toString(); }
    bool demo() const { return m_demo; }
    double hour() const { return m_hour; }
    void setHour(double h) { if (h == m_hour) return; m_hour = h; emit driveChanged(); }
    // the head unit's demo drive: 3 minutes (B road, motorway, twisty road) shown on the theme, then back to the car
    Q_INVOKABLE void startDemo();
    Q_INVOKABLE void stopDemo();

    Q_INVOKABLE void set(const QString &key, const QVariant &value);  // a manual control (pauses a playing drive)
    Q_INVOKABLE void setGear(const QString &g);                       // auto = rpm is set by hand; N, 1..6, R
    Q_INVOKABLE void reset();                                         // engine running, parked, all lamps off
    Q_INVOKABLE void load(const QString &key);                        // a drive, at its start, paused
    Q_INVOKABLE void play();
    Q_INVOKABLE void pause();
    Q_INVOKABLE void seek(double seconds);
    Q_INVOKABLE void wheelButton(const QString &name);                // Vol +, Vol -, Next, Prev, R/T, Voice, Phone
    Q_INVOKABLE QStringList wheelButtons() const;
    Q_INVOKABLE void mockCarPlay(bool on);                            // the CarPlay widget shows a connected phone
    Q_INVOKABLE bool carPlayOn() const;

    // shared with the command-line test: the values a drive gives at time t
    QVariantMap sample(const QString &key, double t) const;
    static double rpmFor(double mph, int gear);                      // rpm in a gear at a road speed

signals:
    void activeChanged();
    void valuesChanged();
    void driveChanged();
    void positionChanged();

private:
    struct Frame { double t; QVariantMap v; QString tag; };
    struct Drive { QString key, name, hint; double length = 0; QList<Frame> frames; };
    void buildDrives();
    const Drive *drive(const QString &key) const;
    void tick();
    void apply(const QVariantMap &v);
    void sendCan();
    void sendIbus();
    void sendTelegram(quint8 src, quint8 dst, const QByteArray &data);

    VehicleState *m_vehicle;
    Projection *m_projection;
    QList<Drive> m_drives;
    QVariantMap m_v;
    bool m_active = false, m_demo = false;
    double m_hour = -1;
    double m_gLat = 0, m_gLong = 0, m_lastMph = 0;
    QString m_scenario;
    bool m_playing = false;
    double m_pos = 0, m_length = 0, m_rate = 1;
    QString m_step;
    QTimer m_timer;
    QElapsedTimer m_clock;
    qint64 m_lastTick = 0, m_lastIbus = -100000;
    int m_ticks = 0;
};
