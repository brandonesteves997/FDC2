#pragma once
// OBD-II through an ELM327 adapter (the common cheap Bluetooth / Wi-Fi dongles, and ELM327 clones).
// Standard readings only (mode 01), so it works in any car built since about 2001 (2004 for diesels in Europe).
//
// It talks to the adapter one command at a time: the ELM327 answers each one and ends with its ">" prompt.
//   1. reset and set up: ATZ, ATE0 (no echo), ATL0, ATS0 (no spaces), ATH0 (no headers), ATAT1, ATSP0 (find the car's protocol)
//   2. ask the car which readings it has (0100, 0120, 0140)
//   3. poll: rpm, speed and throttle every round, then one of the slower readings (temperatures, airflow, trims ...)
//      in turn; the battery (ATRV) and the engine light (0101) every few seconds; fault codes (03) every minute,
//      at once when the engine light comes on, and when asked
// It writes what it reads into VehicleState (setObd ...), which every gauge already shows.
//
// Links: "bt" (Bluetooth: an Android helper class keeps the socket, see android/.../ObdLink.java),
// "wifi" (TCP, the Wi-Fi dongles' usual 192.168.0.10:35000). For testing on a computer:
// E85_OBD_TCP=host:port starts it against that address (tools/fake_elm327.py is a pretend car).

#include <QElapsedTimer>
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

public:
    explicit ObdReader(VehicleState *vehicle, QObject *parent = nullptr);
    ~ObdReader() override;

    QString status() const { return m_status; }
    bool connected() const { return m_state == Polling; }
    QString protocol() const { return m_protocol; }

    // link: "bt" (target = the adapter's Bluetooth address), "wifi" (target = host:port, "" = 192.168.0.10:35000)
    void start(const QString &link, const QString &target);
    void stop();
    void setMetric(bool kmh) { m_metric = kmh; }

    Q_INVOKABLE void readCodes();       // fault codes, now
    Q_INVOKABLE void clearCodes();      // clears the codes and turns the engine light off (the car's own reset)

    // decoding, shared with the self test
    static QStringList hexBytes(const QString &reply, const QString &header);   // the data bytes after a reply's header ("410C" ...)
    static QVariantList decodeDtcs(const QString &reply);
    static QString dtcText(const QString &code);

signals:
    void statusChanged();

private:
    enum State { Off, Opening, Setup, Discover, Polling };
    void setStatus(const QString &s);
    void openLink();
    void closeLink();
    void send(const QString &cmd);
    void received(const QByteArray &bytes);
    void answer(const QString &reply);
    void next();
    void poll();
    void timeout();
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
    QList<int> m_slow;                // the slower readings, asked in turn
    int m_slowAt = 0, m_round = 0, m_timeouts = 0;
    qint64 m_lastVolt = -100000, m_lastMil = -100000, m_lastCodes = -100000, m_lastTrip = -1;
    bool m_wantCodes = false, m_wantClear = false, m_mil = false, m_metric = false;
    double m_map = -1, m_baro = 101.3, m_maf = -1, m_kmh = 0;
    double m_tripKm = 0, m_tripS = 0, m_tripL = 0, m_fuelPct = -1;
    QElapsedTimer m_clock;
};
