#pragma once
#include <QByteArray>
#include <QElapsedTimer>
#include <QHash>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>

// Holds the decoded car state and exposes it to QML as "Vehicle".
// PT-CAN IDs/scaling and I-Bus telegrams follow the spec and e85_sim.py.
// SIMULATOR CHOICES (not verified E85 data): sport bit in 0x545, I-Bus
// fuel (0xA0), voltage (0xA1), windows (0x7C) and soft-top (0x7D).
// Status flags read as false while their bus is stale (CAN >500 ms, I-Bus >3 s),
// so lamps never stay lit on old data.
class VehicleState : public QObject
{
    Q_OBJECT
    // --- PT-CAN ---
    Q_PROPERTY(double rpm READ rpm NOTIFY changed)
    Q_PROPERTY(double speedMph READ speedMph NOTIFY changed)
    Q_PROPERTY(double throttle READ throttle NOTIFY changed)
    Q_PROPERTY(double coolant READ coolant NOTIFY changed)
    Q_PROPERTY(double oil READ oil NOTIFY changed)
    // S3: boost from an add-on pressure sensor (the 2.5i has none). Relative to the air outside, in bar:
    // below 0 = vacuum, above 0 = boost. boostFitted turns true once the sensor's message has been seen.
    Q_PROPERTY(double boost READ boost NOTIFY changed)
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

public:
    explicit VehicleState(QObject *parent = nullptr);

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
    QString obcRange() const { return m_obcRange; }
    QString clockText() const { return m_clockText; }
    bool ibusStale() const { return m_ibusStale; }
    QString ibusInterface() const { return m_ibusName; }

    void handleFrame(quint32 id, const QByteArray &data);          // one PT-CAN frame from the bus (ignored while muted)
    void handleTelegram(const QByteArray &pkt);                    // one valid I-Bus telegram from the bus (ignored while muted)
    // S3 (Theme Studio Test Drive): the built-in simulator feeds frames and telegrams straight in, decoded by the
    // same code as the bus, while the real buses (vcan0 / e85_sim.py) are muted so the two never mix.
    void injectFrame(quint32 id, const QByteArray &data) { processFrame(id, data); }
    void injectTelegram(const QByteArray &pkt) { processTelegram(pkt); }
    void setExternalMuted(bool on) { m_muted = on; }
    bool externalMuted() const { return m_muted; }
    void setCanInterface(const QString &name) { m_ifName = name; }
    void setIbusInterface(const QString &name) { m_ibusName = name; }

signals:
    void changed();
    void volumeButton(int dir);           // steering-wheel volume key on the I-Bus: +1 up, -1 down

private:
    void tick();
    void processFrame(quint32 id, const QByteArray &data);
    void processTelegram(const QByteArray &pkt);
    bool m_muted = false;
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
