// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "obdreader.h"

#include <QRegularExpression>
#include <QSet>
#include <QTcpSocket>
#include <QtMath>

#include "vehiclestate.h"

#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniEnvironment>
#include <QJniObject>
static const char *kObdClass = "com/fdc2/cluster/ObdLink";
#endif

namespace {
// the poll profile: every standard reading FDC2 shows, how many data bytes its answer has, and its tier
// (0 fast, 1 medium, 2 slow, 3 very slow)
const ObdReader::Pid kPids[] = {
    { 0x04, "load", 1, 1 },     { 0x05, "coolant", 1, 2 },  { 0x06, "stft", 1, 1 },     { 0x07, "ltft", 1, 2 },
    { 0x0A, "fuelp", 1, 2 },    { 0x0B, "boost", 1, 0 },    { 0x0C, "rpm", 2, 0 },      { 0x0D, "speed", 1, 0 },
    { 0x0E, "timing", 1, 1 },   { 0x0F, "iat", 1, 2 },      { 0x10, "maf", 2, 1 },      { 0x11, "throttle", 1, 0 },
    { 0x14, "o2", 2, 1 },       { 0x1F, "runtime", 2, 3 },  { 0x21, "milkm", 2, 3 },    { 0x23, "rail", 2, 1 },
    { 0x24, "lambda", 4, 1 },   { 0x2C, "egr", 1, 1 },      { 0x2F, "fuel", 1, 3 },     { 0x33, "baro", 1, 3 },
    { 0x34, "lambda", 4, 1 },   { 0x3C, "cat", 2, 2 },      { 0x44, "lambdacmd", 2, 1 },{ 0x46, "extTemp", 1, 3 },
    { 0x49, "pedal", 1, 0 },    { 0x5C, "oil", 1, 2 },      { 0x5E, "fuelrate", 2, 1 }, { 0x62, "torque", 1, 1 },
    { 0x63, "torqueref", 2, 3 },{ 0x70, "boostcmd", 10, 0 }, { 0x78, "egt", 9, 2 },      { 0x7A, "dpfp", 7, 2 },
    { 0x7C, "dpft", 9, 2 },
};
qint16 s16(const QString &hi, const QString &lo) { return qint16((hi.toUInt(nullptr, 16) << 8) | lo.toUInt(nullptr, 16)); }
} // namespace

const ObdReader::Pid *ObdReader::pidInfo(int pid)
{
    for (const Pid &p : kPids)
        if (p.pid == pid) return &p;
    return nullptr;
}

int ObdReader::tierMs(int tier)
{
    static const int ms[] = { 100, 333, 2000, 10000 };
    return ms[qBound(0, tier, 3)];
}

QList<int> ObdReader::pidsFor(const QString &key)
{
    // readings that come from more than one place, or need another one alongside
    if (key == QLatin1String("obc")) return { 0x5E, 0x10 };              // consumption: the fuel rate, or the airflow
    if (key == QLatin1String("boost")) return { 0x0B, 0x70, 0x33 };      // manifold pressure (or the diesel's), less outside
    if (key == QLatin1String("boostcmd")) return { 0x70, 0x33 };
    if (key == QLatin1String("lambda")) return { 0x24, 0x34 };
    if (key == QLatin1String("torque")) return { 0x62, 0x63 };
    if (key == QLatin1String("lamps") || key == QLatin1String("overheat")) return { 0x05 };   // the overheat lamp
    QList<int> out;
    for (const Pid &p : kPids)
        if (key == QLatin1String(p.key)) out << p.pid;
    return out;
}

int ObdReader::speedOf(const QString &key)
{
    if (key == QLatin1String("volt")) return 2;                          // the adapter's own reading
    const QList<int> pids = pidsFor(key);
    return pids.isEmpty() ? -1 : qMin(2, pidInfo(pids.first())->tier);
}

QString ObdReader::kindFor(double readings, double answers)
{
    if (readings >= 25 && answers >= 8) return QStringLiteral("fast");
    return readings >= 12 && answers >= 4 ? QStringLiteral("medium") : QStringLiteral("slow");
}

QString ObdReader::kind() const
{
    return m_state == Polling ? m_kind : QString();
}

// A dozen requests in a row, the first few not counted (the adapter is still settling). It asks for what the car has of
// these: every car has some, none is rpm or speed, and what comes back is used like any other reading.
bool ObdReader::timing()
{
    if (m_testLeft <= 0) return false;
    if (m_testPids.isEmpty()) {
        for (int pid : { 0x04, 0x05, 0x0F, 0x11, 0x0B, 0x10, 0x0E, 0x06, 0x07 })
            if (m_pids.contains(pid) && pidInfo(pid) && m_testPids.size() < 6) m_testPids << pid;
        if (m_testPids.isEmpty()) { m_testLeft = 0; return false; }
    }
    if (m_testBatch != m_batch) { m_testBatch = m_batch; m_testLeft = 12; m_testGot = m_testAnswers = 0; m_testMs = 0; }
    m_inFlight = m_batch ? m_testPids : QList<int>{ m_testPids.at(m_testLeft % m_testPids.size()) };
    QString cmd = QStringLiteral("01");
    for (int pid : std::as_const(m_inFlight)) cmd += QStringLiteral("%1").arg(pid, 2, 16, QChar('0')).toUpper();
    m_sent = m_clock.elapsed();
    send(cmd);
    return true;
}

QStringList ObdReader::polled() const
{
    QStringList out;
    for (int pid : m_plan)
        if (const Pid *p = pidInfo(pid)) out << QString::fromLatin1(p->key);
    out.removeDuplicates();
    return out;
}

ObdReader::ObdReader(VehicleState *vehicle, QObject *parent) : QObject(parent), m_vehicle(vehicle)
{
    m_clock.start();
    m_wait.setSingleShot(true);
    connect(&m_wait, &QTimer::timeout, this, &ObdReader::timeout);
    m_retry.setSingleShot(true);
    connect(&m_retry, &QTimer::timeout, this, &ObdReader::openLink);
    m_android.setInterval(20);
    connect(&m_android, &QTimer::timeout, this, &ObdReader::androidPoll);
    connect(m_vehicle, &VehicleState::wantedChanged, this, [this] { if (m_state == Polling) plan(); });
}

ObdReader::~ObdReader()
{
    closeLink();
}

void ObdReader::setStatus(const QString &s)
{
    if (s == m_status)
        return;
    m_status = s;
    m_vehicle->setObdStatus(s);
    qInfo("OBD: %s", qPrintable(s));
    emit statusChanged();
}

void ObdReader::start(const QString &link, const QString &target)
{
    if (m_state != Off && link == m_link && target == m_target)
        return;
    stop();
    m_link = link;
    m_target = target;
    if (m_link == QLatin1String("bt") && m_target.isEmpty()) {
        setStatus(QStringLiteral("No adapter chosen yet"));
        return;
    }
    if (m_link != QLatin1String("bt") && m_link != QLatin1String("wifi")) {
        setStatus(QStringLiteral("USB adapters are not supported yet: use a Bluetooth or Wi-Fi one"));
        return;
    }
    openLink();
}

void ObdReader::reconnect()
{
    if (m_state == Off || m_target.isEmpty())
        return;
    m_retry.stop();
    m_wait.stop();
    m_vehicle->setObdSupported({});
    openLink();
}

void ObdReader::stop()
{
    m_retry.stop();
    m_wait.stop();
    closeLink();
    m_state = Off;
    m_vehicle->setObdSupported({});
    setStatus(QStringLiteral("Off"));
}

// ---------------------------------------------------------------- the link
void ObdReader::openLink()
{
    closeLink();
    m_state = Opening;
    m_buf.clear();
    m_cmd.clear();
    if (m_link == QLatin1String("wifi")) {
        QString host = QStringLiteral("192.168.0.10");
        int port = 35000;
        if (!m_target.isEmpty()) {
            host = m_target.section(':', 0, 0);
            port = m_target.section(':', 1, 1).toInt();
            if (port <= 0) port = 35000;
        }
        setStatus(QStringLiteral("Connecting to %1:%2").arg(host).arg(port));
        m_tcp = new QTcpSocket(this);
        connect(m_tcp, &QTcpSocket::connected, this, [this] { setStatus(QStringLiteral("Adapter found, starting")); beginSetup(); });
        connect(m_tcp, &QTcpSocket::readyRead, this, [this] { received(m_tcp->readAll()); });
        connect(m_tcp, &QTcpSocket::errorOccurred, this, [this] {
            setStatus(QStringLiteral("No adapter at that address (%1): trying again").arg(m_tcp ? m_tcp->errorString() : QString()));
            m_state = Opening;
            m_retry.start(4000);
        });
        m_tcp->connectToHost(host, quint16(port));
        return;
    }
#ifdef Q_OS_ANDROID
    setStatus(QStringLiteral("Connecting to the Bluetooth adapter"));
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>(kObdClass, "open", "(Landroid/content/Context;Ljava/lang/String;)V",
                                       ctx.object(), QJniObject::fromString(m_target).object<jstring>());
    m_android.start();
#else
    setStatus(QStringLiteral("Bluetooth adapters work in the Android app"));
    m_state = Off;
#endif
}

void ObdReader::closeLink()
{
    m_android.stop();
    if (m_tcp) {
        m_tcp->disconnect(this);
        m_tcp->abort();
        m_tcp->deleteLater();
        m_tcp = nullptr;
    }
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(kObdClass, "close", "()V");
#endif
}

bool ObdReader::linkOpen() const
{
    if (m_tcp)
        return m_tcp->state() == QAbstractSocket::ConnectedState;
#ifdef Q_OS_ANDROID
    return QJniObject::callStaticMethod<jint>(kObdClass, "state", "()I") == 2;
#else
    return false;
#endif
}

void ObdReader::writeLink(const QByteArray &bytes)
{
    if (m_tcp) {
        m_tcp->write(bytes);
        return;
    }
#ifdef Q_OS_ANDROID
    QJniEnvironment env;
    jbyteArray a = env->NewByteArray(bytes.size());
    env->SetByteArrayRegion(a, 0, bytes.size(), reinterpret_cast<const jbyte *>(bytes.constData()));
    QJniObject::callStaticMethod<void>(kObdClass, "write", "([B)V", a);
    env->DeleteLocalRef(a);
#endif
}

void ObdReader::androidPoll()
{
#ifdef Q_OS_ANDROID
    const int st = QJniObject::callStaticMethod<jint>(kObdClass, "state", "()I");
    if (m_state == Opening) {
        if (st == 2) {
            setStatus(QStringLiteral("Adapter found, starting"));
            beginSetup();
        } else if (st == 3) {
            const QString why = QJniObject::callStaticObjectMethod(kObdClass, "error", "()Ljava/lang/String;").toString();
            setStatus(QStringLiteral("Bluetooth: %1. Trying again").arg(why));
            m_android.stop();
            m_retry.start(5000);
        }
        return;
    }
    if (st != 2) {
        setStatus(QStringLiteral("Bluetooth adapter lost: trying again"));
        m_state = Opening;
        m_android.stop();
        m_vehicle->setObdSupported({});
        m_retry.start(3000);
        emit statusChanged();
        return;
    }
    QJniObject r = QJniObject::callStaticObjectMethod(kObdClass, "read", "()[B");
    if (!r.isValid())
        return;
    QJniEnvironment env;
    jbyteArray a = r.object<jbyteArray>();
    const jsize n = env->GetArrayLength(a);
    if (n <= 0)
        return;
    QByteArray b(n, 0);
    env->GetByteArrayRegion(a, 0, n, reinterpret_cast<jbyte *>(b.data()));
    received(b);
#endif
}

// ---------------------------------------------------------------- commands and answers
// many adapters greet a new connection with their name and a ">" of their own: let that pass, then start
void ObdReader::beginSetup()
{
    m_state = Setup;
    emit statusChanged();       // S3v: the wizard follows the stage
    m_setup = { "ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATAT1", "ATSP0" };
    QTimer::singleShot(600, this, [this] {
        if (m_state != Setup) return;
        m_buf.clear();
        next();
    });
}


void ObdReader::send(const QString &cmd)
{
    m_cmd = cmd;
    m_buf.clear();
    writeLink(cmd.toLatin1() + "\r");
    // ATZ resets the chip; 0100 can take several seconds while it searches for the car's protocol
    m_wait.start(cmd == QLatin1String("ATZ") ? 4000 : (cmd.startsWith(QLatin1String("01")) && m_state != Polling ? 12000 : 2500));
}

void ObdReader::received(const QByteArray &bytes)
{
    m_buf += bytes;
    const int p = m_buf.indexOf('>');
    if (p < 0)
        return;
    const QString reply = QString::fromLatin1(m_buf.left(p));
    m_buf.remove(0, p + 1);
    if (m_cmd.isEmpty())
        return;              // the prompt after a reset or an answer we stopped waiting for
    m_wait.stop();
    answer(reply);
}

void ObdReader::timeout()
{
    if (m_cmd.isEmpty())
        return;
    m_cmd.clear();
    if (m_inFlight.size() > 1 && ++m_batchFails >= 3)
        m_batch = false;
    m_inFlight.clear();
    if (++m_timeouts >= 4) {        // the adapter stopped answering: start again
        m_timeouts = 0;
        setStatus(QStringLiteral("The adapter stopped answering: reconnecting"));
        m_vehicle->setObdSupported({});
        openLink();
        return;
    }
    next();
}

void ObdReader::answer(const QString &raw)
{
    const QString cmd = m_cmd;
    m_cmd.clear();
    m_timeouts = 0;
    QString reply = raw;
    reply.remove(QLatin1Char('\n'));
    const QString up = reply.toUpper();
    const bool noData = up.contains(QLatin1String("NO DATA")) || up.contains(QLatin1String("UNABLE TO CONNECT"))
                        || up.contains(QLatin1String("ERROR")) || up.contains(QLatin1String("STOPPED")) || up.trimmed() == QLatin1String("?");

    if (m_state == Setup) {
        if (cmd == QLatin1String("ATZ") && !up.contains(QLatin1String("ELM")))
            qInfo("OBD: the adapter answered the reset with '%s'", qPrintable(reply.simplified()));
        next();
        return;
    }
    if (m_state == Discover) {
        const int page = m_discover.isEmpty() ? 0 : m_discover.takeFirst();
        const QStringList b = hexBytes(reply, QStringLiteral("41%1").arg(page, 2, 16, QChar('0')).toUpper());
        if (b.size() >= 4) {
            const quint32 mask = (b[0].toUInt(nullptr, 16) << 24) | (b[1].toUInt(nullptr, 16) << 16)
                                 | (b[2].toUInt(nullptr, 16) << 8) | b[3].toUInt(nullptr, 16);
            for (int i = 0; i < 32; ++i)
                if (mask & (0x80000000u >> i))
                    m_pids.insert(page + i + 1);
            if ((mask & 1) && page < 0xA0)
                m_discover << page + 0x20;
        } else if (page == 0) {
            setStatus(noData ? QStringLiteral("Adapter found, but the car is not answering: is the ignition on?")
                             : QStringLiteral("The car's answer was not understood: trying again"));
            m_discover = { 0 };
            m_retry.stop();
            QTimer::singleShot(3000, this, [this] { if (m_state == Discover && m_cmd.isEmpty()) next(); });
            return;
        }
        if (m_discover.isEmpty()) {
            QStringList keys;
            for (const Pid &p : kPids)
                if (m_pids.contains(p.pid) && !keys.contains(QLatin1String(p.key))) keys << QString::fromLatin1(p.key);
            if (m_pids.contains(0x70)) keys << QStringLiteral("boost");          // a diesel's own boost reading
            m_vehicle->setObdSupported(keys);
            m_state = Polling;
            m_vehicle->setObd(QStringLiteral("ign"), 2);              // it answers, so it is on; rpm says more when it is read
            emit statusChanged();       // S3v: the wizard follows the stage
            m_lastTrip = m_clock.elapsed();
            m_tripKm = m_tripS = m_tripL = 0;
            m_rateFrom = m_clock.elapsed();
            m_answers = 0;
            m_load = 0;
            m_kind.clear();
            m_testPids.clear();
            m_testLeft = 12; m_testGot = m_testAnswers = 0; m_testMs = 0; m_testBatch = false;
            m_batch = false;
            m_batchFails = 0;
            plan();
            setStatus(QStringLiteral("Connected (%1 readings)").arg(m_pids.size()));
            send(QStringLiteral("ATDPN"));    // which protocol: CAN takes several readings in one request
            return;
        }
        next();
        return;
    }
    // ---- polling
    if (cmd == QLatin1String("ATDPN")) {
        // A6 .. A9 / 6 .. 9: ISO 15765-4 (CAN); A = chosen automatically
        QString n = reply.simplified().toUpper();
        if (n.startsWith('A')) n = n.mid(1);
        static const QStringList names = { "", "SAE J1850 PWM", "SAE J1850 VPW", "ISO 9141-2 (K-line)", "ISO 14230-4 KWP (K-line)",
                                           "ISO 14230-4 KWP fast (K-line)", "CAN 11 bit 500k", "CAN 29 bit 500k", "CAN 11 bit 250k",
                                           "CAN 29 bit 250k", "SAE J1939 CAN", "CAN", "CAN" };
        const int num = n.left(1).toInt(nullptr, 16);
        m_protocol = names.value(num);
        m_batch = num >= 6 && num <= 9;
        emit statusChanged();
    } else if (cmd == QLatin1String("ATRV")) {
        static const QRegularExpression rx(QStringLiteral("([0-9]+\\.[0-9]+)"));
        const QRegularExpressionMatch m = rx.match(reply);
        if (m.hasMatch()) m_vehicle->setObd(QStringLiteral("volt"), m.captured(1).toDouble());
    } else if (cmd == QLatin1String("03")) {
        m_vehicle->setDtcs(noData ? QVariantList() : decodeDtcs(reply));
    } else if (cmd == QLatin1String("04")) {
        if (up.contains(QLatin1String("44"))) {
            m_vehicle->setDtcs({});
            m_vehicle->setObd(QStringLiteral("mil"), 0);
            m_mil = false;
        }
        m_wantCodes = true;
    } else if (cmd.startsWith(QLatin1String("01"))) {
        const QList<int> asked = m_inFlight;
        m_inFlight.clear();
        // the poll profile's measure: how long the car takes, and how many readings a second it gives
        const double ms = m_clock.elapsed() - m_sent;
        m_answerMs += (ms - m_answerMs) * 0.1;
        int got = 0;
        if (!noData) {
            if (asked.size() > 1) {
                const QHash<int, QStringList> all = decodeMulti(reply);
                for (int pid : asked)
                    if (all.contains(pid)) { decode01(pid, all.value(pid)); ++got; }
            } else {
                const int pid = cmd.mid(2, 2).toInt(nullptr, 16);
                const QStringList b = hexBytes(reply, QStringLiteral("41") + cmd.mid(2, 2));
                if (!b.isEmpty()) { decode01(pid, b); got = 1; }
            }
        }
        if (asked.size() > 1 && got == 0 && ++m_batchFails >= 3) {
            m_batch = false;                  // this adapter or car does not take several at once: one at a time
            qInfo("OBD: several readings per request did not work: asking one at a time");
        } else if (got > 0)
            m_batchFails = 0;
        m_answers += got;
        if (m_testLeft > 0) {
            if (m_testLeft-- <= 9 && got > 0) { m_testGot += got; ++m_testAnswers; m_testMs += ms; }
            if (m_testLeft == 0) {
                const double t = qMax(1.0, m_testMs);
                m_kind = kindFor(m_testGot * 1000.0 / t, m_testAnswers * 1000.0 / t);
                qInfo("OBD: this car gives %.0f readings and %.1f answers a second: %s", m_testGot * 1000.0 / t, m_testAnswers * 1000.0 / t, qPrintable(m_kind));
                m_plan.clear();                 // ask for everything on screen straight away
                m_due.clear();
                plan();
                emit timed(m_kind);
                emit statusChanged();
            }
        }
        const qint64 now = m_clock.elapsed();
        if (now - m_rateFrom >= 2000) {
            m_rate = m_answers * 1000.0 / (now - m_rateFrom);
            // how full the car is: the readings the theme wants against what a car this quick copes with, the same sum as the
            // Studio's (Speeds.js: slow 1 fast, 2 medium, 2 slow; medium 1, 4, 2; fast 2, 4, 2)
            double need = 0;
            for (int pid : std::as_const(m_plan)) need += 1000.0 / tierMs(m_tier.value(pid, 1));
            m_load = m_kind.isEmpty() ? 0 : need * 100.0 / (m_kind == QLatin1String("fast") ? 33 : m_kind == QLatin1String("medium") ? 23 : 17);
            m_answers = 0;
            m_rateFrom = now;
            setStatus(QStringLiteral("Connected: %1 readings a second").arg(qRound(m_rate)));
            emit statusChanged();
        }
    }
    next();
}

// the next command: set-up, then the car's readings, then the polling round
void ObdReader::next()
{
    if (!m_cmd.isEmpty())
        return;
    if (m_state == Setup) {
        if (!m_setup.isEmpty()) {
            send(m_setup.takeFirst());
            return;
        }
        m_state = Discover;
        emit statusChanged();       // S3v: the wizard follows the stage
        m_pids.clear();
        m_discover = { 0 };
        setStatus(QStringLiteral("Asking the car which readings it has"));
    }
    if (m_state == Discover) {
        if (!m_discover.isEmpty())
            send(QStringLiteral("01%1").arg(m_discover.first(), 2, 16, QChar('0')).toUpper());
        return;
    }
    if (m_state == Polling)
        poll();
}

// the readings to ask for: those the items on screen need that this car has, and nothing else
void ObdReader::plan()
{
    const QStringList keys = m_vehicle->wanted();
    const QHash<QString, int> speeds = m_vehicle->wantedSpeeds();
    QList<int> pids;
    QHash<int, int> tiers;
    for (const QString &k : keys) {
        const QList<int> want = pidsFor(k);
        bool first = true;           // where a reading comes from more than one place, the first the car has
        for (int pid : want) {
            if (!m_pids.contains(pid)) continue;
            const bool helper = pid == 0x33 || pid == 0x63;     // outside pressure, reference torque: alongside
            if (!first && !helper) continue;
            const int own = pidInfo(pid)->tier, ask = speeds.value(k, -1);
            // the item's speed, except: a helper keeps its own, and "slow" never makes a very slow reading quicker
            const int t = helper || ask < 0 || (ask == 2 && own == 3) ? own : ask;
            tiers.insert(pid, qMin(t, tiers.value(pid, 9)));
            if (pids.contains(pid)) { if (!helper) first = false; continue; }
            pids << pid;
            if (!helper) first = false;
        }
    }
    if (pids == m_plan && tiers == m_tier)
        return;
    m_tier = tiers;
    const qint64 now = m_clock.elapsed();
    for (int pid : pids)
        if (!m_due.contains(pid)) m_due.insert(pid, now);       // new on screen: ask straight away
    m_plan = pids;
    emit statusChanged();
}

void ObdReader::poll()
{
    if (timing()) return;
    const qint64 now = m_clock.elapsed();
    if (m_wantClear) { m_wantClear = false; send(QStringLiteral("04")); return; }
    if (m_wantCodes || now - m_lastCodes > 60000) { m_wantCodes = false; m_lastCodes = now; send(QStringLiteral("03")); return; }
    if (now - m_lastVolt > 5000) { m_lastVolt = now; send(QStringLiteral("ATRV")); return; }
    // the engine light's reading is also how FDC2 knows the car is still there, so a theme with only slow gauges (or
    // none) asks for it a little more often
    bool quick = false;
    for (int pid : std::as_const(m_plan)) quick = quick || m_tier.value(pid, 3) <= 1;
    if (now - m_lastMil > (quick ? 5000 : 1500)) { m_lastMil = now; send(QStringLiteral("0101")); return; }
    // the most overdue readings first: how late each is (ms), weighted by its tier. The slow readings cost little
    // (one every few seconds), so they keep close to their rate; the fast tier takes all the rest of what the car gives.
    struct Cand { int pid; double score; };
    QList<Cand> due;
    for (int pid : std::as_const(m_plan)) {
        const Pid *p = pidInfo(pid);
        if (!p) continue;
        const double late = double(now - m_due.value(pid, now));
        if (late < 0) continue;
        static const double weight[] = { 4, 2, 1, 1 };
        due << Cand{ pid, (late + 10) * weight[m_tier.value(pid, p->tier)] };
    }
    if (due.isEmpty()) {
        // nothing due yet: wait for the soonest (the car is quicker than the plan needs)
        qint64 soon = now + 100;
        for (int pid : std::as_const(m_plan)) soon = qMin(soon, m_due.value(pid, now));
        QTimer::singleShot(int(qMax<qint64>(5, soon - now)), this, [this] { if (m_state == Polling && m_cmd.isEmpty()) next(); });
        return;
    }
    std::sort(due.begin(), due.end(), [](const Cand &a, const Cand &b) { return a.score > b.score; });
    // CAN: up to six readings in one request (as long as the answer fits in the adapter's buffer)
    const int most = m_batch ? 6 : 1;
    QString cmd = QStringLiteral("01");
    m_inFlight.clear();
    int bytes = 0;
    for (const Cand &c : due) {
        if (m_inFlight.size() >= most) break;
        const int b = pidInfo(c.pid)->bytes + 1;
        if (m_inFlight.size() && bytes + b > 40) continue;
        m_inFlight << c.pid;
        bytes += b;
        cmd += QStringLiteral("%1").arg(c.pid, 2, 16, QChar('0')).toUpper();
    }
    for (int pid : std::as_const(m_inFlight))
        m_due.insert(pid, now + tierMs(m_tier.value(pid, pidInfo(pid)->tier)));
    m_sent = now;
    send(cmd);
}

void ObdReader::decode01(int pid, const QStringList &b)
{
    auto A = [&b]() { return double(b.value(0).toUInt(nullptr, 16)); };
    auto B = [&b]() { return double(b.value(1).toUInt(nullptr, 16)); };
    auto set = [this](const char *k, double v) { m_vehicle->setObd(QLatin1String(k), v); };
    switch (pid) {
    case 0x01: {
        const bool mil = int(A()) & 0x80;
        set("mil", mil ? 1 : 0);
        if (mil && !m_mil) m_wantCodes = true;            // the engine light just came on: read why
        m_mil = mil;
        if (!m_plan.contains(0x0C)) set("ign", 2);         // no rpm on this theme: the car answering is what says it is on
        break;
    }
    case 0x04: set("load", A() * 100 / 255); break;
    case 0x05: set("coolant", A() - 40); break;
    case 0x06: set("stft", (A() - 128) * 100 / 128); break;
    case 0x07: set("ltft", (A() - 128) * 100 / 128); break;
    case 0x0A: set("fuelp", A() * 3); break;
    case 0x0B: m_map = A(); set("boost", (m_map - m_baro) / 100.0); break;
    case 0x0C: {
        const double rpm = (A() * 256 + B()) / 4;
        set("rpm", rpm);
        set("ign", rpm > 300 ? 2 : 1);
        break;
    }
    case 0x0D: {
        m_kmh = A();
        set("speed", m_kmh);
        const qint64 now = m_clock.elapsed();
        if (m_lastTrip >= 0) trip((now - m_lastTrip) / 1000.0);
        m_lastTrip = now;
        break;
    }
    case 0x0E: set("timing", A() / 2 - 64); break;
    case 0x0F: set("iat", A() - 40); break;
    case 0x10: m_maf = (A() * 256 + B()) / 100; set("maf", m_maf); break;
    case 0x11: set("throttle", A() * 100 / 255); break;
    case 0x14: set("o2", A() / 200); break;
    case 0x1F: set("runtime", (A() * 256 + B()) / 60); break;
    case 0x23: set("rail", (A() * 256 + B()) / 10.0); break;             // 10 kPa steps: bar
    case 0x21: set("milkm", A() * 256 + B()); break;
    case 0x24: case 0x34: set("lambda", (A() * 256 + B()) * 2.0 / 65536.0); break;
    case 0x2C: set("egr", A() * 100 / 255); break;
    case 0x3C: set("cat", (A() * 256 + B()) / 10 - 40); break;
    case 0x44: set("lambdacmd", (A() * 256 + B()) * 2.0 / 65536.0); break;
    case 0x49: set("pedal", A() * 100 / 255); break;
    case 0x5E: m_fuelRate = (A() * 256 + B()) / 20.0; set("fuelrate", m_fuelRate); break;
    case 0x62: set("torque", A() - 125); break;
    case 0x63: m_torqueRef = A() * 256 + B(); break;
    case 0x70: {        // boost control: [which are there] [wanted A] [actual A] ... in 1/32 kPa
        const int have = b.value(0).toInt(nullptr, 16);
        if ((have & 1) && b.size() >= 3)
            set("boostcmd", (s16(b[1], b[2]) & 0xFFFF) / 32.0 / 100.0 - m_baro / 100.0);
        if ((have & 2) && b.size() >= 5 && !m_pids.contains(0x0B))
            set("boost", (s16(b[3], b[4]) & 0xFFFF) / 32.0 / 100.0 - m_baro / 100.0);
        break;
    }
    case 0x78: {        // exhaust temperatures, bank 1: [which are there] then two bytes each, the first one shown
        const int have = b.value(0).toInt(nullptr, 16);
        for (int i = 0; i < 4; ++i)
            if ((have & (1 << i)) && b.size() >= 3 + i * 2) {
                set("egt", ((b[1 + i * 2].toUInt(nullptr, 16) << 8 | b[2 + i * 2].toUInt(nullptr, 16))) / 10.0 - 40);
                break;
            }
        break;
    }
    case 0x7A:          // DPF bank 1: [which are there] [pressure difference across it, signed, 0.01 kPa] ...
        if ((b.value(0).toInt(nullptr, 16) & 1) && b.size() >= 3)
            set("dpfp", s16(b[1], b[2]) / 100.0);
        break;
    case 0x7C:          // DPF temperature bank 1: [which are there] [inlet] [outlet]
        if ((b.value(0).toInt(nullptr, 16) & 1) && b.size() >= 3)
            set("dpft", ((b[1].toUInt(nullptr, 16) << 8) | b[2].toUInt(nullptr, 16)) / 10.0 - 40);
        break;
    case 0x2F: m_fuelPct = A() * 100 / 255; set("fuel", m_fuelPct); break;
    case 0x33: m_baro = A(); set("baro", m_baro); break;
    case 0x46: set("ext", A() - 40); break;
    case 0x5C: set("oil", A() - 40); break;
    }
}

// the trip computer: average speed, and the average fuel used, worked out from the airflow
// (petrol burns at 14.7 parts air to 1 of fuel, and a litre of petrol weighs about 745 g)
void ObdReader::trip(double dt)
{
    if (dt <= 0 || dt > 10)
        return;
    m_tripS += dt;
    m_tripKm += m_kmh * dt / 3600.0;
    if (m_fuelRate >= 0)
        m_tripL += m_fuelRate / 3600.0 * dt;          // the engine's own fuel rate (litres an hour), when it gives one
    else if (m_maf >= 0)
        m_tripL += m_maf / 14.7 / 745.0 * dt;
    const double hours = m_tripS / 3600.0;
    QString spd = QStringLiteral("--"), cons = QStringLiteral("--");
    if (hours > 0.001) {
        const double avgKmh = m_tripKm / hours;
        spd = m_metric ? QString::asprintf("%.0f km/h", avgKmh) : QString::asprintf("%.0f mph", avgKmh * 0.621371);
    }
    if ((m_maf >= 0 || m_fuelRate >= 0) && m_tripKm > 0.2 && m_tripL > 0) {
        const double l100 = m_tripL / m_tripKm * 100.0;
        cons = m_metric ? QString::asprintf("%.1f l/100km", l100) : QString::asprintf("%.1f mpg", 282.481 / l100);
    }
    m_vehicle->setObdTrip(spd, cons, QStringLiteral("--"));
}

void ObdReader::readCodes()
{
    m_wantCodes = true;
    if (m_state == Polling && m_cmd.isEmpty()) next();
}

void ObdReader::clearCodes()
{
    m_wantClear = true;
    if (m_state == Polling && m_cmd.isEmpty()) next();
}

// ---------------------------------------------------------------- decoding
// "410C1AF8" or "41 0C 1A F8", several lines when more than one control unit answers: the data bytes after the
// first line that starts with the header
QStringList ObdReader::hexBytes(const QString &reply, const QString &header)
{
    const QStringList lines = reply.split(QRegularExpression(QStringLiteral("[\\r\\n]+")), Qt::SkipEmptyParts);
    for (const QString &line : lines) {
        QString h = line.toUpper();
        h.remove(QRegularExpression(QStringLiteral("[^0-9A-F]")));
        const int at = h.indexOf(header);
        if (at < 0)
            continue;
        h = h.mid(at + header.size());
        QStringList out;
        for (int i = 0; i + 1 < h.size(); i += 2)
            out << h.mid(i, 2);
        return out;
    }
    return {};
}

// the answer to "01 0C 0D 11 ..." on CAN: "41" then each reading's number and its bytes, one after another.
// A long answer comes in numbered lines ("0:41 0C ...", "1:...") after a line with its length; more than one
// control unit can answer, each on its own line(s).
QHash<int, QStringList> ObdReader::decodeMulti(const QString &reply)
{
    QHash<int, QStringList> out;
    const QStringList lines = reply.split(QRegularExpression(QStringLiteral("[\\r\\n]+")), Qt::SkipEmptyParts);
    QStringList groups;
    QString joined;
    for (QString line : lines) {
        line = line.trimmed().toUpper();
        static const QRegularExpression lead(QStringLiteral("^[0-9A-F]:"));
        if (lead.match(line).hasMatch()) {
            if (line.startsWith(QLatin1String("0:")) && !joined.isEmpty()) { groups << joined; joined.clear(); }
            joined += line.mid(2);
            continue;
        }
        const QString bare = QString(line).remove(' ');
        if (bare.size() == 3) continue;            // the length line
        if (!joined.isEmpty()) { groups << joined; joined.clear(); }
        groups << line;
    }
    if (!joined.isEmpty()) groups << joined;
    for (QString g : groups) {
        g.remove(QRegularExpression(QStringLiteral("[^0-9A-F]")));
        const int at = g.indexOf(QLatin1String("41"));
        if (at < 0) continue;
        int i = at + 2;
        while (i + 2 <= g.size()) {
            const int pid = g.mid(i, 2).toInt(nullptr, 16);
            const Pid *p = pidInfo(pid);
            const int n = p ? p->bytes : (pid == 0x01 ? 4 : -1);
            if (n < 0 || i + 2 + n * 2 > g.size()) break;
            QStringList b;
            for (int k = 0; k < n; ++k) b << g.mid(i + 2 + k * 2, 2);
            if (!out.contains(pid)) out.insert(pid, b);
            i += 2 + n * 2;
        }
    }
    return out;
}

QVariantList ObdReader::decodeDtcs(const QString &reply)
{
    // the reply to 03: "43" then two bytes per code. CAN cars put the number of codes first, and a long answer
    // comes in numbered lines ("0:43020133", "1:...") after a line with its length.
    const QStringList lines = reply.split(QRegularExpression(QStringLiteral("[\\r\\n]+")), Qt::SkipEmptyParts);
    QString all;
    bool numbered = false;
    for (QString line : lines) {
        line = line.trimmed().toUpper();
        static const QRegularExpression lead(QStringLiteral("^[0-9A-F]:"));
        if (lead.match(line).hasMatch()) { numbered = true; line = line.mid(2); }
        else if (line.remove(' ').size() == 3) continue;                 // the length line of a numbered answer
        line.remove(QRegularExpression(QStringLiteral("[^0-9A-F]")));
        all += numbered ? line : (line.startsWith(QLatin1String("43")) ? line.mid(2) : line);
    }
    if (numbered && all.startsWith(QLatin1String("43")))
        all = all.mid(2);
    QStringList bytes;
    for (int i = 0; i + 1 < all.size(); i += 2)
        bytes << all.mid(i, 2);
    if (bytes.size() % 2 == 1)          // CAN: the first byte is how many codes
        bytes.removeFirst();
    QVariantList out;
    QSet<QString> seen;
    static const char kind[] = { 'P', 'C', 'B', 'U' };
    for (int i = 0; i + 1 < bytes.size(); i += 2) {
        const int a = bytes[i].toInt(nullptr, 16), b = bytes[i + 1].toInt(nullptr, 16);
        if (a == 0 && b == 0)
            continue;
        const QString code = QStringLiteral("%1%2%3%4").arg(QChar(kind[a >> 6])).arg((a >> 4) & 3)
                                 .arg(a & 0xF, 1, 16).arg(b, 2, 16, QChar('0')).toUpper();
        if (seen.contains(code))
            continue;
        seen.insert(code);
        out << QVariantMap{ { "code", code }, { "text", dtcText(code) } };
    }
    return out;
}

QString ObdReader::dtcText(const QString &code)
{
    // the standard meanings of the codes seen most often (any car); the rest are named by the car's maker
    static const QHash<QString, QString> t = {
        { "P0100", "Airflow sensor circuit" }, { "P0101", "Airflow sensor reading out of range" },
        { "P0102", "Airflow sensor reading low" }, { "P0103", "Airflow sensor reading high" },
        { "P0106", "Manifold pressure sensor out of range" }, { "P0110", "Intake air temperature sensor circuit" },
        { "P0113", "Intake air temperature sensor reading high" }, { "P0115", "Coolant temperature sensor circuit" },
        { "P0117", "Coolant temperature sensor reading low" }, { "P0118", "Coolant temperature sensor reading high" },
        { "P0120", "Throttle position sensor circuit" }, { "P0121", "Throttle position sensor out of range" },
        { "P0125", "Engine slow to warm up for fuel control" }, { "P0128", "Thermostat: coolant below normal temperature" },
        { "P0130", "O2 sensor circuit (bank 1, sensor 1)" }, { "P0131", "O2 sensor reading low (bank 1, sensor 1)" },
        { "P0133", "O2 sensor slow to respond (bank 1, sensor 1)" }, { "P0135", "O2 sensor heater (bank 1, sensor 1)" },
        { "P0136", "O2 sensor circuit (bank 1, sensor 2)" }, { "P0141", "O2 sensor heater (bank 1, sensor 2)" },
        { "P0155", "O2 sensor heater (bank 2, sensor 1)" }, { "P0161", "O2 sensor heater (bank 2, sensor 2)" },
        { "P0170", "Fuel trim (bank 1)" }, { "P0171", "Running lean (bank 1)" }, { "P0172", "Running rich (bank 1)" },
        { "P0174", "Running lean (bank 2)" }, { "P0175", "Running rich (bank 2)" },
        { "P0200", "Injector circuit" }, { "P0201", "Injector circuit, cylinder 1" }, { "P0202", "Injector circuit, cylinder 2" },
        { "P0203", "Injector circuit, cylinder 3" }, { "P0204", "Injector circuit, cylinder 4" },
        { "P0205", "Injector circuit, cylinder 5" }, { "P0206", "Injector circuit, cylinder 6" },
        { "P0300", "Random misfire" }, { "P0301", "Misfire, cylinder 1" }, { "P0302", "Misfire, cylinder 2" },
        { "P0303", "Misfire, cylinder 3" }, { "P0304", "Misfire, cylinder 4" }, { "P0305", "Misfire, cylinder 5" },
        { "P0306", "Misfire, cylinder 6" }, { "P0325", "Knock sensor circuit" }, { "P0335", "Crankshaft position sensor" },
        { "P0340", "Camshaft position sensor" }, { "P0341", "Camshaft position sensor out of range" },
        { "P0400", "Exhaust gas recirculation flow" }, { "P0401", "Exhaust gas recirculation flow too low" },
        { "P0410", "Secondary air injection system" }, { "P0411", "Secondary air injection flow" },
        { "P0420", "Catalytic converter below efficiency (bank 1)" }, { "P0430", "Catalytic converter below efficiency (bank 2)" },
        { "P0440", "Evaporative emission system" }, { "P0441", "Evaporative emission purge flow" },
        { "P0442", "Evaporative emission small leak" }, { "P0455", "Evaporative emission large leak" },
        { "P0456", "Evaporative emission very small leak" }, { "P0480", "Cooling fan relay circuit" },
        { "P0500", "Vehicle speed sensor" }, { "P0505", "Idle control system" }, { "P0506", "Idle speed lower than expected" },
        { "P0507", "Idle speed higher than expected" }, { "P0562", "System voltage low" }, { "P0563", "System voltage high" },
        { "P0600", "Engine computer communication" }, { "P0700", "Gearbox control system (ask the gearbox for its code)" },
        { "P0715", "Gearbox input speed sensor" }, { "P1000", "Readiness tests not finished yet" },
        { "P2096", "Post-catalyst fuel trim too lean (bank 1)" }, { "P2097", "Post-catalyst fuel trim too rich (bank 1)" },
        { "U0100", "Lost communication with the engine computer" }, { "U0101", "Lost communication with the gearbox computer" },
        { "U0121", "Lost communication with the ABS unit" }, { "U0155", "Lost communication with the instrument cluster" } };
    const QString s = t.value(code);
    if (!s.isEmpty())
        return s;
    if (code.size() == 5 && code[1] == QLatin1Char('1'))
        return QStringLiteral("Maker's own code (look it up for your car)");
    return QStringLiteral("Standard code (look it up)");
}
