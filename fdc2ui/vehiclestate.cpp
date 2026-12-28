// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "vehiclestate.h"
#include "obdreader.h"

#include <QTime>
#include <cmath>

namespace {
constexpr qint64 kWatchdogMs = 500;     // spec: >500 ms without CAN frames = stale
constexpr qint64 kIbusStaleMs = 3000;   // sim repeats full I-Bus state every 1 s
constexpr double kDecay = 0.12;         // needle smoothing per 16 ms tick
constexpr double kKmhToMph = 0.621371;

// I-Bus addresses
constexpr quint8 IKE = 0x80, GM5 = 0x00, LSZ = 0xD0, PDC = 0x60;

double approach(double cur, double target, double k)
{
    cur += (target - cur) * k;
    return cur;
}
}

VehicleState::VehicleState(QObject *parent) : QObject(parent)
{
    m_clock.start();
    updateAvail();
    connect(&m_timer, &QTimer::timeout, this, &VehicleState::tick);
    m_timer.setTimerType(Qt::PreciseTimer);
    m_timer.start(16);
}

void VehicleState::handleFrame(quint32 id, const QByteArray &d)
{
    if (!m_muted)
        processFrame(id, d);
}

void VehicleState::handleTelegram(const QByteArray &p)
{
    if (!m_muted)
        processTelegram(p);
}

void VehicleState::processFrame(quint32 id, const QByteArray &d)
{
    if (d.size() < 8)
        return;
    // S3: only a frame that differs from the last one of its kind can change anything shown
    QByteArray &last = m_lastCan[id];
    if (last != d) { last = d; m_dirty = true; }
    auto b = [&d](int i) { return quint8(d[i]); };
    bool known = true;

    switch (id) {
    case 0x316:   // DME1: RPM = ((B3*256)+B2)/6.4, throttle in B1 (x2.55)
        m_tRpm = ((b(3) * 256) + b(2)) / 6.4;
        m_tThrottle = b(1) / 2.55;
        break;
    case 0x329:   // DME2: coolant = B1*0.75 - 48
        m_coolant = b(1) * 0.75 - 48.0;
        break;
    case 0x545:   // DME4: MIL, cruise, overheat, oil = B3-48, sport = B4 0x08 (SIM)
        m_mil = b(0) & 0x02;
        m_cruise = b(0) & 0x08;
        m_overheat = b(0) & 0x10;
        m_oil = b(3) - 48.0;
        m_sport = b(4) & 0x08;
        break;
    case 0x153: { // ASC1/DSC: speed = (((B2&0x0F)*256)+B1)*0.0625 km/h -> mph
        const double kmh = (((b(2) & 0x0F) * 256) + b(1)) * 0.0625;
        m_tSpeed = kmh * kKmhToMph;
        m_dscOff = b(0) & 0x10;
        m_dscActive = b(0) & 0x02;
        break;
    }
    case 0x1F5:   // steering angle, signed 16-bit, 0.1 deg
        m_steer = qint16(b(0) | (b(1) << 8)) / 10.0;
        break;
    case 0x1F8:   // brake switch
        m_brake = b(0) & 0x01;
        break;
    case 0x1F0:   // wheel speeds: accepted (keeps watchdog alive), not used yet
        break;
    case 0x6A0: { // S3: add-on boost sensor (project-defined message): B0-B1 signed, millibar above outside air
        const qint16 mbar = qint16(quint16(b(0)) | (quint16(b(1)) << 8));
        m_tBoost = qBound(-1.0, mbar / 1000.0, 3.0);
        m_boostSeen = true;
        break;
    }
    default:
        known = false;
    }
    if (known)
        m_lastFrame = m_clock.elapsed();
}

// Telegram layout: [src][len][dst][data...][xor]  (checksum already verified)
void VehicleState::processTelegram(const QByteArray &p)
{
    if (p.size() < 5)
        return;
    const quint8 src = quint8(p[0]);
    const QByteArray d = p.mid(3, p.size() - 4);     // data bytes only
    if (d.isEmpty())
        return;
    auto b = [&d](int i) { return i < d.size() ? quint8(d[i]) : quint8(0); };
    m_lastIbus = m_clock.elapsed();
    {   // S3: a telegram that repeats the last one of its kind changes nothing shown
        const quint32 key = (quint32(src) << 16) | (quint32(quint8(p[2])) << 8) | quint32(quint8(d[0]));
        QByteArray &last = m_lastIbusData[key];
        if (last != d) { last = d; m_dirty = true; }
    }

    auto text = [&d]() { return QString::fromLatin1(d.mid(3)).trimmed(); };

    if (src == IKE) {
        switch (b(0)) {
        case 0x11: {                                   // ignition: 0 off, 1 acc, 3 run, 7 start
            const quint8 k = b(1);
            m_ign = (k & 0x04) ? 3 : (k & 0x02) ? 2 : (k & 0x01) ? 1 : 0;
            break;
        }
        case 0x13: m_handbrake = b(1) & 1; m_reverse = b(2) & 1; break;
        case 0x19: m_ext = qint8(b(1)); break;        // [ext temp][coolant]; coolant taken from CAN
        case 0xA0: m_fuel = b(1); break;               // SIM: fuel %
        case 0xA1: m_volt = b(1) / 10.0; break;        // SIM: volts x10
        case 0x1F: m_clockText = QString("%1:%2").arg(int(b(2)), 2, 10, QChar(0x30)).arg(int(b(3)), 2, 10, QChar(0x30)); break;
        case 0x24:                                     // OBC text: field id in byte 1
            if (b(1) == 0x0A) m_obcSpeed = text();
            else if (b(1) == 0x06) m_obcCons = text();
            else if (b(1) == 0x08) m_obcRange = text();
            break;
        }
    } else if (src == LSZ) {
        if (b(0) == 0x5B) {
            const quint8 l = b(1);
            m_low = l & 0x02; m_high = l & 0x04; m_fog = l & 0x08;
            m_left = l & 0x20; m_right = l & 0x40;
        } else if (b(0) == 0x5C) {
            m_dimmer = b(1);
        }
    } else if (src == GM5) {
        switch (b(0)) {
        case 0x7A: m_doorD = b(1) & 0x01; m_doorP = b(1) & 0x02; m_locked = b(1) & 0x40; break;
        case 0x7D: m_top = b(1); break;                // SIM: 0 closed 1 open 2 opening 3 closing
        case 0x7C: m_winD = b(1); m_winP = b(2); break; // SIM: 0 stop 1 up 2 down
        }
    } else if (src == 0x50 && quint8(p[2]) == 0x68 && b(0) == 0x32) {
        // steering wheel (MFL) -> radio, volume: 0x10 down, 0x11 up (E46/E39 telegram; NOT yet verified on an FDC2)
        if (b(1) == 0x11) emit volumeButton(1);
        else if (b(1) == 0x10) emit volumeButton(-1);
    } else if (src == PDC && b(0) == 0x07 && d.size() >= 5) {
        m_pdc = QVariantList{int(b(1)), int(b(2)), int(b(3)), int(b(4))};
    }
}

// ---------------------------------------------------------------- where the data comes from
QStringList VehicleState::availKeys()
{
    return { "rpm", "speed", "throttle", "coolant", "oil", "fuel", "volt", "boost", "steer", "gforce", "gear",
             "sport", "mil", "cruise", "overheat", "brake", "dscOff", "dscActive", "ignition", "handbrake", "reverse",
             "extTemp", "lowBeam", "highBeam", "fogLight", "leftInd", "rightInd", "dimmer", "doors", "locked",
             "top", "windows", "pdc", "obc", "obcRange", "clock", "volumeKeys",
             "iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp", "dtc",
             "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd" };
}

void VehicleState::setSource(const QString &source)
{
    const QString v = (source == QLatin1String("obd") || source == QLatin1String("all")) ? source : QStringLiteral("can");
    if (v == m_source)
        return;
    m_source = v;
    m_dirty = true;
    updateAvail();
}

void VehicleState::updateAvail()
{
    QVariantMap a;
    const QStringList all = availKeys();
    // OBD-II readings that only some cars give: shown once the car says it has them
    static const QStringList kMaybe = { "oil", "fuel", "extTemp", "boost", "iat", "maf", "baro", "load", "timing",
                                        "runtime", "stft", "ltft", "o2", "fuelp", "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd" };
    static const QStringList kObdAlways = { "rpm", "speed", "throttle", "coolant", "volt", "mil", "overheat",
                                            "ignition", "clock", "gear", "dtc" };
    static const QStringList kObdOnly = { "iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp", "dtc",
                                          "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt", "dpfp", "dpft", "rail", "egr", "boostcmd" };
    for (const QString &k : all) {
        bool on = true;
        if (m_source == QLatin1String("can"))
            on = !kObdOnly.contains(k);
        else if (m_source == QLatin1String("obd")) {
            // the demo drive with no car connected: what a typical car gives (most have no oil temperature)
            static const QStringList kTypical = { "fuel", "extTemp", "iat", "maf", "baro", "load", "timing", "runtime",
                                                  "stft", "ltft", "o2", "fuelrate", "lambdacmd", "lambda", "pedal",
                                                  "torque", "milkm", "cat" };
            // (also the Studio's simulator, and the demo drive: a phone in the car gives steering and g-force)
            const bool sim = (m_demo || m_muted) && m_obdSupported.isEmpty();
            const QStringList &sup = sim ? kTypical : m_obdSupported;
            on = kObdAlways.contains(k) || (kMaybe.contains(k) && sup.contains(k));
            if (k == QLatin1String("obc"))        // average speed and consumption are worked out from speed and airflow
                on = sup.contains(QStringLiteral("maf"));
            if (k == QLatin1String("steer"))
                on = m_steerOk || sim;
            if (k == QLatin1String("gforce"))
                on = m_gOk || sim;
        }
        a.insert(k, on);
    }
    if (a == m_avail)
        return;
    m_avail = a;
    emit availChanged();
}

void VehicleState::setObd(const QString &key, double value)
{
    if (!m_muted)
        applyObd(key, value);
}

void VehicleState::heard(Glide &g)
{
    const double ms = double(m_clock.elapsed() - g.at);
    g.at = m_clock.elapsed();
    if (ms < 1500)                                       // longer than that: it was away
        g.gap = g.gap <= 0 ? ms : g.gap + (ms - g.gap) * 0.25;
}

void VehicleState::glide(double &cur, double to, Glide &g, double dt, double part, double close)
{
    if (m_source != QLatin1String("obd") || g.gap < 60) {
        cur = approach(cur, to, part);                   // CAN bus: a new value every few hundredths of a second
        g.v = 0;
    } else {                                             // a spring that never swings past, for this gap between two answers
        const double w = 2.0 / (qBound(0.07, g.gap * 0.00055, 0.45)), x = w * dt, e = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x);
        const double off = cur - to, t = (g.v + w * off) * dt;
        g.v = (g.v - w * t) * e;
        cur = to + (off + t) * e;
        if ((off > 0) != (cur > to)) { cur = to; g.v = 0; }
    }
    if (qAbs(cur - to) < close && qAbs(g.v) < close * 20) { cur = to; g.v = 0; }
}

void VehicleState::applyObd(const QString &k, double v)
{
    m_lastObd = m_clock.elapsed();
    m_dirty = true;
    if (k == QLatin1String("rpm")) { m_tRpm = v; heard(m_gRpm); }
    else if (k == QLatin1String("speed")) { m_tSpeed = v * kKmhToMph; heard(m_gSpeed); }          // OBD gives km/h
    else if (k == QLatin1String("throttle")) { m_tThrottle = v; heard(m_gThrottle); }
    else if (k == QLatin1String("coolant")) { m_coolant = v; m_overheat = v >= 118; }
    else if (k == QLatin1String("oil")) m_oil = v;
    else if (k == QLatin1String("fuel")) m_fuel = v;
    else if (k == QLatin1String("volt")) m_volt = v;
    else if (k == QLatin1String("ext")) m_ext = int(qRound(v));
    else if (k == QLatin1String("boost")) { m_tBoost = qBound(-1.0, v, 3.0); m_boostSeen = true; heard(m_gBoost); }   // bar above outside air
    else if (k == QLatin1String("mil")) m_mil = v > 0.5;
    else if (k == QLatin1String("ign")) m_ign = int(v);
    else if (k == QLatin1String("iat")) m_iat = v;
    else if (k == QLatin1String("maf")) m_maf = v;
    else if (k == QLatin1String("baro")) m_baro = v;
    else if (k == QLatin1String("load")) m_load = v;
    else if (k == QLatin1String("timing")) m_timing = v;
    else if (k == QLatin1String("runtime")) m_runtime = v;
    else if (k == QLatin1String("stft")) m_stft = v;
    else if (k == QLatin1String("ltft")) m_ltft = v;
    else if (k == QLatin1String("o2")) m_o2 = v;
    else if (k == QLatin1String("fuelp")) m_fuelp = v;
    if (!QStringList{ "rpm", "speed", "throttle", "coolant", "oil", "fuel", "volt", "ext", "boost", "mil", "ign" }.contains(k))
        m_obdMap.insert(k, v);       // the OBD-only readings, by name, for every gauge
}

void VehicleState::injectMotion(double steerDeg, double gLat, double gLong)
{
    if (m_source == QLatin1String("obd"))
        m_steer = steerDeg;
    m_gLat = gLat;
    m_gLong = gLong;
    m_dirty = true;
}

void VehicleState::want(const QString &owner, const QStringList &keys, int speed)
{
    if (keys.isEmpty()) { m_wants.remove(owner); m_wantSpeed.remove(owner); }
    else { m_wants.insert(owner, keys); m_wantSpeed.insert(owner, speed); }
    QStringList all;
    QHash<QString, int> sp;
    for (auto it = m_wants.constBegin(); it != m_wants.constEnd(); ++it) {
        const int own = m_wantSpeed.value(it.key(), -1);
        for (const QString &k : it.value()) {
            const int t = own >= 0 ? own : readSpeed(k);
            if (!all.contains(k)) { all << k; sp.insert(k, t); }
            else if (t >= 0 && (sp.value(k) < 0 || t < sp.value(k))) sp.insert(k, t);
        }
    }
    all.sort();
    if (all == m_wanted && sp == m_wantedSpeed)
        return;
    m_wanted = all;
    m_wantedSpeed = sp;
    emit wantedChanged();
}

int VehicleState::readSpeed(const QString &key) const { return ObdReader::speedOf(key); }

void VehicleState::setDemo(bool on)
{
    if (on == m_demo)
        return;
    m_demo = on;
    if (!on && (m_obcSpeed + m_obcCons + m_obcRange) != QString()) {        // the demo's averages go with it; the car sends its own again
        m_obcSpeed.clear(); m_obcCons.clear(); m_obcRange.clear();
        emit changed();
    }
    updateAvail();
}

void VehicleState::setObdSupported(const QStringList &keys)
{
    if (keys == m_obdSupported)
        return;
    m_obdSupported = keys;
    updateAvail();
}

void VehicleState::setDtcs(const QVariantList &codes)
{
    if (codes == m_dtcs)
        return;
    m_dtcs = codes;
    m_dirty = true;
}

void VehicleState::setObdStatus(const QString &text)
{
    if (text == m_obdStatus)
        return;
    m_obdStatus = text;
    m_dirty = true;
}

void VehicleState::setObdTrip(const QString &avgSpeed, const QString &cons, const QString &range)
{
    if (m_muted)
        return;
    if (avgSpeed == m_obcSpeed && cons == m_obcCons && range == m_obcRange)
        return;
    m_obcSpeed = avgSpeed; m_obcCons = cons; m_obcRange = range;
    m_dirty = true;
}

QString VehicleState::clockText() const
{
    if (m_source != QLatin1String("can") || m_clockText.isEmpty())
        return QTime::currentTime().toString(QStringLiteral("HH:mm"));
    return m_clockText;
}

void VehicleState::setPhoneMotion(bool steerOk, double steerDeg, bool gOk, double gLat, double gLong)
{
    const bool was1 = m_steerOk, was2 = m_gOk;
    m_steerOk = steerOk;
    m_gOk = gOk;
    if (!m_muted) {           // the demo drive feeds the steering itself
        if (steerOk && m_source == QLatin1String("obd"))
            m_steer = steerDeg;
        m_gLat = gOk ? gLat : 0;
        m_gLong = gOk ? gLong : 0;
    }
    m_dirty = true;
    if (was1 != steerOk || was2 != gOk)
        updateAvail();
}

void VehicleState::tick()
{
    const qint64 now = m_clock.elapsed();
    bool stale = (now - m_lastFrame) > kWatchdogMs, ibusStale = (now - m_lastIbus) > kIbusStaleMs;
    if (m_source == QLatin1String("obd")) {
        // an OBD adapter answers a few times a second: the data is old after 3 s without an answer
        const qint64 last = qMax(m_lastObd, qMax(m_lastFrame, m_lastIbus));
        stale = ibusStale = (now - last) > 3000;
    }
    const int minute = QTime::currentTime().minute();       // the phone's clock moves on
    if (minute != m_lastMinute) { m_lastMinute = minute; m_dirty = true; }
    if (stale != m_stale || ibusStale != m_ibusStale)
        m_dirty = true;
    m_stale = stale;
    m_ibusStale = ibusStale;
    // When CAN is stale, the needles smoothly decay to 0 (spec section 2A).
    const double r0 = m_rpm, s0 = m_speed, t0 = m_throttle, b0 = m_boost;
    const double ms = qBound(4.0, m_step.isValid() ? double(m_step.restart()) : 16.0, 100.0);
    const double part = 1 - std::pow(1 - kDecay, ms / 16.0);     // the same glide at any pace
    if (!m_step.isValid()) m_step.start();
    glide(m_rpm, m_stale ? 0.0 : m_tRpm, m_gRpm, ms / 1000, part, 0.3);
    glide(m_speed, m_stale ? 0.0 : m_tSpeed, m_gSpeed, ms / 1000, part, 0.02);
    glide(m_throttle, m_stale ? 0.0 : m_tThrottle, m_gThrottle, ms / 1000, part, 0.05);
    glide(m_boost, m_stale ? 0.0 : m_tBoost, m_gBoost, ms / 1000, part, 0.002);
    emit ticked();
    if (r0 != m_rpm || s0 != m_speed || t0 != m_throttle || b0 != m_boost)
        emit moved();
    // S3: tell the screen only when something it shows has changed (it used to be 60 times a second regardless)
    if (m_dirty) {
        m_dirty = false;
        emit changed();
    }
}
