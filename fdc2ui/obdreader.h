// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// OBD-II through an ELM327 adapter (the common cheap Bluetooth / Wi-Fi dongles, and ELM327 clones).
// Standard readings only (mode 01), so it works in any car built since about 2001 (2004 for diesels in Europe).
//
// The standard readings (SAE J1979 / the European EOBD, the same list: petrol cars from 2001, diesels from 2004).
// It talks to the adapter one command at a time: the ELM327 answers each one and ends with its ">" prompt.
//   1. reset and set up: ATZ, ATE0 (no echo), ATL0, ATS0 (no spaces), ATH0 (no headers), ATAT1, ATSP0 (find the car's protocol)
//   2. ask the car which readings it has (0100, 0120 ... 01A0)
//   3. poll, by the poll profile: it asks only for the readings the items on screen need (VehicleState::wanted).
//      Nothing is asked for that no item shows: not even rpm and speed. Each reading has a tier, which an item can
//      change (Studio: Data tab > Read speed):
//        fast (10 a second) rpm, speed, throttle, pedal, boost
//        medium (3 a second) load, airflow, timing, fuel trim, O2, lambda, torque, fuel rate, EGR, rail pressure
//        slow (every 2 s) temperatures, long-term trim, fuel pressure, DPF
//        very slow (every 10 s) fuel level, outside pressure and temperature, run time, distance with the light on
//      The most overdue reading (weighted by tier) goes next. When the car can't keep up (a K-line car manages
//      5 to 10 answers a second, CAN 20 to 30) the slow readings still come at about their rate, as they cost little,
//      and the fast tier gets everything else. On CAN cars up to six readings go in one request. The battery (ATRV) and the engine light (0101) every 5 s; fault codes
//      (03) every minute, at once when the engine light comes on, and when asked.
// When a car connects it is timed first (about a second, with readings like the coolant, never rpm or speed): slow, medium
// or fast. Two CAN cars can be very different, so its kind of connection is not enough.
// It writes what it reads into VehicleState (setObd ...), which every gauge already shows.
//
// Links: "bt" (Bluetooth: an Android helper class keeps the socket, see android/.../ObdLink.java),
// "wifi" (TCP, the Wi-Fi dongles' usual 192.168.0.10:35000). For testing on a computer:
// FDC2_OBD_TCP=host:port starts it against that address (tools/fake_elm327.py is a pretend car).

#include <QElapsedTimer>
#include <QHash>
#include <QSet>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class QTcpSocket;
class VehicleState;

class ObdReader : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)          // in words, for the menu
    Q_PROPERTY(bool connected READ connected NOTIFY statusChanged)       // the car is answering
    Q_PROPERTY(QString protocol READ protocol NOTIFY statusChanged)      // the car's OBD protocol, in words
    // S3v: how far it got, for the OBD setup wizard: 0 off, 1 reaching the adapter, 2 setting it up, 3 asking the car,
    // 4 reading
    Q_PROPERTY(int stage READ stage NOTIFY statusChanged)
    Q_PROPERTY(double rate READ rate NOTIFY statusChanged)               // readings a second the car is giving
    // how close the car is to not keeping up, in % (100 = it answers all the time; over = it falls behind); 0 = no car
    Q_PROPERTY(int load READ load NOTIFY statusChanged)
    // slow | medium | fast: how quickly this car answers, timed when it connects ("" = not known yet)
    Q_PROPERTY(QString kind READ kind NOTIFY statusChanged)
    Q_PROPERTY(QStringList polled READ polled NOTIFY statusChanged)      // the readings being asked for now

public:
    explicit ObdReader(VehicleState *vehicle, QObject *parent = nullptr);
    ~ObdReader() override;

    QString status() const { return m_status; }
    bool connected() const { return m_state == Polling; }
    QString protocol() const { return m_protocol; }
    int stage() const { return int(m_state); }
    double rate() const { return m_rate; }
    int load() const { return m_state == Polling ? qRound(m_load) : 0; }
    QString kind() const;
    QStringList polled() const;

    // the poll profile: tier 0 fast ... 3 very slow, and how often each tier is asked (ms)
    struct Pid { int pid; const char *key; int bytes; int tier; };
    static const Pid *pidInfo(int pid);
    static QList<int> pidsFor(const QString &key);       // the readings an item's key needs (in preference order)
    static int tierMs(int tier);
    // what a car's answers make it: readings a second, and answers a second (one answer can hold six readings, but a
    // needle only moves once an answer: a CAN car that takes its time is medium)
    static QString kindFor(double readings, double answers);
    static int speedOf(const QString &key);      // 0 fast, 1 medium, 2 slow, -1 unknown: what the Studio and the menus call it
    // a CAN reply to a request for several readings: { pid: data bytes }
    static QHash<int, QStringList> decodeMulti(const QString &reply);

    // link: "bt" (target = the adapter's Bluetooth address), "wifi" (target = host:port, "" = 192.168.0.10:35000)
    void start(const QString &link, const QString &target);
    void stop();
    void setMetric(bool kmh) { m_metric = kmh; }

    Q_INVOKABLE void readCodes();       // fault codes, now
    Q_INVOKABLE void clearCodes();      // clears the codes and turns the engine light off (the car's own reset)
    Q_INVOKABLE void reconnect();       // S3v: the OBD setup wizard's Try again: the same adapter, from the start

    // decoding, shared with the self test
    static QStringList hexBytes(const QString &reply, const QString &header);   // the data bytes after a reply's header ("410C" ...)
    static QVariantList decodeDtcs(const QString &reply);
    static QString dtcText(const QString &code);

signals:
    void statusChanged();
    void timed(const QString &kind);      // the car has been timed: slow | medium | fast

private:
    enum State { Off, Opening, Setup, Discover, Polling };
    void setStatus(const QString &s);
    void openLink();
    void beginSetup();
    void closeLink();
    void send(const QString &cmd);
    void received(const QByteArray &bytes);
    void answer(const QString &reply);
    void next();
    void poll();
    void plan();                      // the readings to ask for: what is on screen, what this car has
    void timeout();
    bool timing();                    // the timing test when a car connects: true = it asked for something
    void decode01(int pid, const QStringList &b);
    void trip(double dt);
    bool linkOpen() const;
    void writeLink(const QByteArray &bytes);
    void androidPoll();

    VehicleState *m_vehicle;
    State m_state = Off;
    QString m_link, m_target, m_status = QStringLiteral("Off"), m_protocol;
    QTcpSocket *m_tcp = nullptr;
    QTimer m_android;                 // Bluetooth on Android: the bytes the helper class has read, picked up every 20 ms
    QTimer m_wait;                    // a command with no answer
    QTimer m_retry;                   // the link dropped: try again
    QByteArray m_buf;
    QString m_cmd;                    // the command waiting for its answer
    QStringList m_setup;              // set-up commands still to send
    QList<int> m_discover;            // "which readings" pages still to ask (0x00, 0x20, 0x40)
    QSet<int> m_pids;                 // mode 01 readings this car gives
    QList<int> m_plan;                // the readings being asked for
    QHash<int, int> m_tier;           // how quickly each is asked for (what the theme wants)
    QHash<int, qint64> m_due;         // when each is next due (ms)
    QList<int> m_inFlight;            // the readings in the request waiting for its answer
    int m_timeouts = 0, m_batchFails = 0;
    bool m_batch = false;             // CAN: several readings in one request
    qint64 m_sent = 0;
    double m_rate = 0, m_answerMs = 150;
    int m_answers = 0;
    double m_load = 0;
    QString m_kind;                   // this car, timed
    QList<int> m_testPids;            // the timing test: what it asks for, how many requests are left, and what came of it
    int m_testLeft = 0, m_testGot = 0, m_testAnswers = 0;
    double m_testMs = 0;
    bool m_testBatch = false;
    qint64 m_rateFrom = 0;
    double m_torqueRef = -1, m_fuelRate = -1;
    qint64 m_lastVolt = -100000, m_lastMil = -100000, m_lastCodes = -100000, m_lastTrip = -1;
    bool m_wantCodes = false, m_wantClear = false, m_mil = false, m_metric = false;
    double m_map = -1, m_baro = 101.3, m_maf = -1, m_kmh = 0;
    double m_tripKm = 0, m_tripS = 0, m_tripL = 0, m_fuelPct = -1;
    QElapsedTimer m_clock;
};
