// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QByteArray>
#include <QElapsedTimer>
#include <QHash>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>

// Holds the decoded car state and exposes it to QML as "Vehicle".
// PT-CAN IDs/scaling and I-Bus telegrams follow the spec and fdc2_sim.py.
// SIMULATOR CHOICES (not verified FDC2 data): sport bit in 0x545, I-Bus
// fuel (0xA0), voltage (0xA1), windows (0x7C) and soft-top (0x7D).
// Status flags read as false while their bus is stale (CAN >500 ms, I-Bus >3 s),
// so lamps never stay lit on old data.
class VehicleState : public QObject
{
    Q_OBJECT
    // needles move 30 times a second, not 60 (a slower screen): the glide made here is all they get
    Q_PROPERTY(bool easy READ easy NOTIFY paceChanged)
    // --- PT-CAN ---
    // these four glide between two readings, so they have a signal of their own: nothing else is worked out again for each step
    Q_PROPERTY(double rpm READ rpm NOTIFY moved)
    Q_PROPERTY(double speedMph READ speedMph NOTIFY moved)
    Q_PROPERTY(double throttle READ throttle NOTIFY moved)
    Q_PROPERTY(double coolant READ coolant NOTIFY changed)
    Q_PROPERTY(double oil READ oil NOTIFY changed)
    // S3: boost from an add-on pressure sensor (the 2.5i has none). Relative to the air outside, in bar:
    // below 0 = vacuum, above 0 = boost. boostFitted turns true once the sensor's message has been seen.
    Q_PROPERTY(double boost READ boost NOTIFY moved)
    Q_PROPERTY(bool boostFitted READ boostFitted NOTIFY changed)
    Q_PROPERTY(double steer READ steer NOTIFY changed)
    Q_PROPERTY(bool sport READ sport NOTIFY changed)
    Q_PROPERTY(bool mil READ mil NOTIFY changed)
    Q_PROPERTY(bool cruise READ cruise NOTIFY changed)
    Q_PROPERTY(bool overheat READ overheat NOTIFY changed)
    Q_PROPERTY(bool brake READ brake NOTIFY changed)
    Q_PROPERTY(bool dscOff READ dscOff NOTIFY changed)
    Q_PROPERTY(bool dscActive READ dscActive NOTIFY changed)
    Q_PROPERTY(bool canStale READ canStale NOTIFY changed)
    Q_PROPERTY(QString canInterface READ canInterface NOTIFY changed)
    // --- I-Bus ---
    Q_PROPERTY(int ignition READ ignition NOTIFY changed)       // 0 off 1 acc 2 run 3 start
    Q_PROPERTY(bool handbrake READ handbrake NOTIFY changed)
    Q_PROPERTY(bool reverse READ reverse NOTIFY changed)
    Q_PROPERTY(int extTemp READ extTemp NOTIFY changed)
    Q_PROPERTY(double fuel READ fuel NOTIFY changed)
    Q_PROPERTY(double volt READ volt NOTIFY changed)
    Q_PROPERTY(bool lowBeam READ lowBeam NOTIFY changed)
    Q_PROPERTY(bool highBeam READ highBeam NOTIFY changed)
    Q_PROPERTY(bool fogLight READ fogLight NOTIFY changed)
    Q_PROPERTY(bool leftInd READ leftInd NOTIFY changed)
    Q_PROPERTY(bool rightInd READ rightInd NOTIFY changed)
    Q_PROPERTY(int dimmer READ dimmer NOTIFY changed)
    Q_PROPERTY(bool doorDriver READ doorDriver NOTIFY changed)
    Q_PROPERTY(bool doorPass READ doorPass NOTIFY changed)
    Q_PROPERTY(bool locked READ locked NOTIFY changed)
    Q_PROPERTY(int top READ top NOTIFY changed)                 // 0 closed 1 open 2 opening 3 closing
    Q_PROPERTY(int winDriver READ winDriver NOTIFY changed)     // 0 stop 1 up 2 down
    Q_PROPERTY(int winPass READ winPass NOTIFY changed)
    Q_PROPERTY(QVariantList pdc READ pdc NOTIFY changed)        // 4 distances, cm
    Q_PROPERTY(QString obcSpeed READ obcSpeed NOTIFY changed)
    Q_PROPERTY(QString obcCons READ obcCons NOTIFY changed)
    Q_PROPERTY(QString obcRange READ obcRange NOTIFY changed)
    Q_PROPERTY(QString clockText READ clockText NOTIFY changed)
    Q_PROPERTY(bool ibusStale READ ibusStale NOTIFY changed)
    Q_PROPERTY(QString ibusInterface READ ibusInterface NOTIFY changed)
    // --- where the car data comes from: "can" (PT-CAN + I-Bus), "obd" (an OBD-II adapter, plus the phone's own
    // motion sensors) or "all" (the Studio: everything can be shown). avail says, per reading, whether the chosen
    // source can give it (keys: see VehicleState::availKeys), so a widget with nothing to show greys out with dashes.
    Q_PROPERTY(QString source READ source NOTIFY availChanged)
    Q_PROPERTY(QVariantMap avail READ avail NOTIFY availChanged)
    // --- OBD-II only (standard readings) ---
    Q_PROPERTY(double iat READ iat NOTIFY changed)              // intake air, °C
    Q_PROPERTY(double maf READ maf NOTIFY changed)              // airflow, g/s
    Q_PROPERTY(double baro READ baro NOTIFY changed)            // outside air pressure, kPa
    Q_PROPERTY(double load READ load NOTIFY changed)            // engine load, %
    Q_PROPERTY(double timing READ timing NOTIFY changed)        // ignition timing, degrees before top dead centre
    Q_PROPERTY(double runtime READ runtime NOTIFY changed)      // engine running time this trip, minutes
    Q_PROPERTY(double stft READ stft NOTIFY changed)            // short-term fuel trim, bank 1, %
    Q_PROPERTY(double ltft READ ltft NOTIFY changed)            // long-term fuel trim, bank 1, %
    Q_PROPERTY(double o2 READ o2 NOTIFY changed)                // first O2 sensor, volts
    Q_PROPERTY(double fuelp READ fuelp NOTIFY changed)          // fuel pressure, kPa
    Q_PROPERTY(QVariantList dtcs READ dtcs NOTIFY changed)      // stored fault codes [{ code, text }]
    // every OBD-II only reading by name (the ones above, and the European-standard extras: fuelrate L/h, lambdacmd,
    // lambda, pedal %, torque %, milkm km, cat °C, egt °C, dpfp kPa, dpft °C, rail bar, egr %, boostcmd bar)
    Q_PROPERTY(QVariantMap obd READ obd NOTIFY changed)
    // the readings the items on screen need right now (the OBD reader asks the car only for these, plus rpm and speed)
    Q_PROPERTY(QStringList wanted READ wanted NOTIFY wantedChanged)
    Q_PROPERTY(QString obdStatus READ obdStatus NOTIFY changed)  // the adapter, in words ("Connected", "Searching" ...)
    // --- the phone's motion sensors (OBD) or the estimate from steering (CAN): sideways and forward g ---
    Q_PROPERTY(double gLat READ gLat NOTIFY changed)
    Q_PROPERTY(double gLong READ gLong NOTIFY changed)
    Q_PROPERTY(bool gMeasured READ gMeasured NOTIFY changed)    // gLat / gLong are measured (the phone), not estimated

public:
    explicit VehicleState(QObject *parent = nullptr);

    QString source() const { return m_source; }
    QVariantMap avail() const { return m_avail; }
    Q_INVOKABLE bool has(const QString &key) const { return m_avail.value(key).toBool(); }
    static QStringList availKeys();
    Q_INVOKABLE void setSource(const QString &source);           // can | obd | all (the Studio previews each)
    // OBD-II: the adapter reader sets readings by name (rpm, speed, throttle, coolant, oil, fuel, volt, ext, boost,
    // iat, maf, baro, load, timing, runtime, stft, ltft, o2, fuelp, mil) and says which ones this car supports
    void setObd(const QString &key, double value);
    void setObdSupported(const QStringList &keys);
    void setDtcs(const QVariantList &codes);
    void setObdStatus(const QString &text);
    void setObdTrip(const QString &avgSpeed, const QString &cons, const QString &range);   // the trip computer, worked out on OBD
    // the phone's motion sensors (OBD): steering wheel angle in degrees (right +), and g sideways / forward
    void setPhoneMotion(bool steerOk, double steerDeg, bool gOk, double gLat, double gLong);
    double iat() const { return m_iat; }
    double maf() const { return m_maf; }
    double baro() const { return m_baro; }
    double load() const { return m_load; }
    double timing() const { return m_timing; }
    double runtime() const { return m_runtime; }
    double stft() const { return m_stft; }
    double ltft() const { return m_ltft; }
    double o2() const { return m_o2; }
    double fuelp() const { return m_fuelp; }
    QVariantList dtcs() const { return m_dtcs; }
    QVariantMap obd() const { return m_obdMap; }
    QStringList wanted() const { return m_wanted; }
    // an item on screen says which readings it shows (owner: anything unique to it; empty keys = it went away)
    // speed: 0 fast, 1 medium, 2 slow, -1 each reading's own standard. The quickest anyone asks for wins.
    Q_INVOKABLE void want(const QString &owner, const QStringList &keys, int speed = -1);
    QHash<QString, int> wantedSpeeds() const { return m_wantedSpeed; }          // key -> 0 .. 2 (or -1)
    // how quickly a reading is meant to be read: 0 fast, 1 medium, 2 slow, -1 not a car reading
    Q_INVOKABLE int readSpeed(const QString &key) const;
    QString obdStatus() const { return m_obdStatus; }
    double gLat() const { return m_gLat; }
    double gLong() const { return m_gLong; }
    bool gMeasured() const { return m_gOk; }

    double rpm() const { return m_rpm; }
    double boost() const { return m_boost; }
    bool boostFitted() const { return m_boostSeen; }
    double speedMph() const { return m_speed; }
    double throttle() const { return m_throttle; }
    double coolant() const { return m_coolant; }
    double oil() const { return m_oil; }
    double steer() const { return m_steer; }
    bool sport() const { return m_sport && !m_stale; }
    bool mil() const { return m_mil && !m_stale; }
    bool cruise() const { return m_cruise && !m_stale; }
    bool overheat() const { return m_overheat && !m_stale; }
    bool brake() const { return m_brake && !m_stale; }
    bool dscOff() const { return m_dscOff && !m_stale; }
    bool dscActive() const { return m_dscActive && !m_stale; }
    bool canStale() const { return m_stale; }
    QString canInterface() const { return m_ifName; }

    int ignition() const { return m_ign; }
    bool handbrake() const { return m_handbrake && !m_ibusStale; }
    bool reverse() const { return m_reverse && !m_ibusStale; }
    int extTemp() const { return m_ext; }
    double fuel() const { return m_fuel; }
    double volt() const { return m_volt; }
    bool lowBeam() const { return m_low && !m_ibusStale; }
    bool highBeam() const { return m_high && !m_ibusStale; }
    bool fogLight() const { return m_fog && !m_ibusStale; }
    bool leftInd() const { return m_left && !m_ibusStale; }
    bool rightInd() const { return m_right && !m_ibusStale; }
    int dimmer() const { return m_dimmer; }
    bool doorDriver() const { return m_doorD && !m_ibusStale; }
    bool doorPass() const { return m_doorP && !m_ibusStale; }
    bool locked() const { return m_locked && !m_ibusStale; }
    int top() const { return m_top; }
    int winDriver() const { return m_winD; }
    int winPass() const { return m_winP; }
    QVariantList pdc() const { return m_pdc; }
    QString obcSpeed() const { return m_obcSpeed; }
    QString obcCons() const { return m_obcCons; }
    QString obcRange() const { return m_source == QLatin1String("obd") ? QStringLiteral("--") : m_obcRange; }   // OBD-II has no range
    QString clockText() const;        // the car's clock (I-Bus); on OBD (or with no clock seen) the phone's own time
    bool ibusStale() const { return m_ibusStale; }
    QString ibusInterface() const { return m_ibusName; }

    void handleFrame(quint32 id, const QByteArray &data);          // one PT-CAN frame from the bus (ignored while muted)
    void handleTelegram(const QByteArray &pkt);                    // one valid I-Bus telegram from the bus (ignored while muted)
    // S3 (FDC2 Studio Test Drive): the built-in simulator feeds frames and telegrams straight in, decoded by the
    // same code as the bus, while the real buses (vcan0 / fdc2_sim.py) are muted so the two never mix.
    void injectFrame(quint32 id, const QByteArray &data) { processFrame(id, data); }
    void injectTelegram(const QByteArray &pkt) { processTelegram(pkt); }
    void injectObd(const QString &key, double value) { applyObd(key, value); }     // the demo / Test Drive's OBD-only readings
    void injectMotion(double steerDeg, double gLat, double gLong);                  // and the phone's steering and g-force
    bool easy() const { return m_timer.interval() > 20; }
    void setPace(int ms) { if (ms != m_timer.interval()) { m_timer.setInterval(ms); emit paceChanged(); } }       // how often needles move (fdc2core.cpp)
    void setDemo(bool on);            // the demo drive: on OBD with no car connected, it shows what a typical car gives
    void setExternalMuted(bool on) { m_muted = on; updateAvail(); }
    bool externalMuted() const { return m_muted; }
    void setCanInterface(const QString &name) { m_ifName = name; }
    void setIbusInterface(const QString &name) { m_ibusName = name; }

signals:
    void paceChanged();
    void changed();
    void moved();                         // rpm, speed, throttle or boost took a step
    void ticked();                        // the needles' clock: what moves by itself takes its step now too (beat.h), one drawing for both
    void availChanged();
    void wantedChanged();
    void volumeButton(int dir);           // steering-wheel volume key on the I-Bus: +1 up, -1 down

private:
    void tick();
    // One reading on its way from the car's last answer to the newest. An OBD adapter answers a few times a second, unevenly: a needle that
    // hurries to each answer and waits for the next one stutters. So it is given about as long as the answers are apart, and it
    // keeps its speed from one answer into the next.
    struct Glide { double v = 0, gap = 0; qint64 at = 0; };
    Glide m_gRpm, m_gSpeed, m_gThrottle, m_gBoost;
    void heard(Glide &g);
    void glide(double &cur, double to, Glide &g, double dt, double part, double close);
    void processFrame(quint32 id, const QByteArray &data);
    void processTelegram(const QByteArray &pkt);
    void applyObd(const QString &key, double value);
    void updateAvail();
    QElapsedTimer m_step;
    bool m_muted = false, m_demo = false;
    QString m_source = QStringLiteral("can");
    QVariantMap m_avail;
    QStringList m_obdSupported;
    qint64 m_lastObd = -1000000;
    double m_iat = 0, m_maf = 0, m_baro = 0, m_load = 0, m_timing = 0, m_runtime = 0, m_stft = 0, m_ltft = 0, m_o2 = 0, m_fuelp = 0;
    QVariantList m_dtcs;
    QVariantMap m_obdMap;
    QHash<QString, QStringList> m_wants;
    QStringList m_wanted;
    QHash<QString, int> m_wantSpeed, m_wantedSpeed;      // by owner; by reading
    QString m_obdStatus;
    int m_lastMinute = -1;
    bool m_steerOk = false, m_gOk = false;
    double m_gLat = 0, m_gLong = 0;
    bool m_dirty = true;
    QHash<quint32, QByteArray> m_lastCan, m_lastIbusData;

    QElapsedTimer m_clock;
    QTimer m_timer;
    qint64 m_lastFrame = -1000000;
    qint64 m_lastIbus = -1000000;

    double m_tRpm = 0, m_tSpeed = 0, m_tThrottle = 0;
    double m_tBoost = 0, m_boost = 0;
    bool m_boostSeen = false;
    double m_rpm = 0, m_speed = 0, m_throttle = 0;
    double m_coolant = 0, m_oil = 0, m_steer = 0;
    bool m_sport = false, m_mil = false, m_cruise = false, m_overheat = false;
    bool m_brake = false, m_dscOff = false, m_dscActive = false;
    bool m_stale = true;
    QString m_ifName;

    int m_ign = 0, m_ext = 0, m_dimmer = 0, m_top = 0, m_winD = 0, m_winP = 0;
    double m_fuel = 0, m_volt = 0;
    bool m_handbrake = false, m_reverse = false;
    bool m_low = false, m_high = false, m_fog = false, m_left = false, m_right = false;
    bool m_doorD = false, m_doorP = false, m_locked = false;
    QVariantList m_pdc{255, 255, 255, 255};
    QString m_obcSpeed, m_obcCons, m_obcRange, m_clockText;
    bool m_ibusStale = true;
    QString m_ibusName;
};
