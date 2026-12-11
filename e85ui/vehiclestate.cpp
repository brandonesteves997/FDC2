#include "vehiclestate.h"

namespace {
constexpr qint64 kWatchdogMs = 500;     // spec: >500 ms without CAN frames = stale
constexpr qint64 kIbusStaleMs = 3000;   // sim repeats full I-Bus state every 1 s
constexpr double kDecay = 0.12;         // needle smoothing per 16 ms tick
constexpr double kKmhToMph = 0.621371;

// I-Bus addresses
constexpr quint8 IKE = 0x80, GM5 = 0x00, LSZ = 0xD0, PDC = 0x60;

double approach(double cur, double target)
{
    cur += (target - cur) * kDecay;
    return (qAbs(cur - target) < 0.3) ? target : cur;
}
}

VehicleState::VehicleState(QObject *parent) : QObject(parent)
{
    m_clock.start();
    connect(&m_timer, &QTimer::timeout, this, &VehicleState::tick);
    m_timer.start(16);
}

void VehicleState::handleFrame(quint32 id, const QByteArray &d)
{
    if (d.size() < 8)
        return;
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
    default:
        known = false;
    }
    if (known)
        m_lastFrame = m_clock.elapsed();
}

// Telegram layout: [src][len][dst][data...][xor]  (checksum already verified)
void VehicleState::handleTelegram(const QByteArray &p)
{
    if (p.size() < 5)
        return;
    const quint8 src = quint8(p[0]);
    const QByteArray d = p.mid(3, p.size() - 4);     // data bytes only
    if (d.isEmpty())
        return;
    auto b = [&d](int i) { return i < d.size() ? quint8(d[i]) : quint8(0); };
    m_lastIbus = m_clock.elapsed();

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
        // steering wheel (MFL) -> radio, volume: 0x10 down, 0x11 up (E46/E39 telegram; NOT yet verified on an E85)
        if (b(1) == 0x11) emit volumeButton(1);
        else if (b(1) == 0x10) emit volumeButton(-1);
    } else if (src == PDC && b(0) == 0x07 && d.size() >= 5) {
        m_pdc = QVariantList{int(b(1)), int(b(2)), int(b(3)), int(b(4))};
    }
}

void VehicleState::tick()
{
    const qint64 now = m_clock.elapsed();
    m_stale = (now - m_lastFrame) > kWatchdogMs;
    m_ibusStale = (now - m_lastIbus) > kIbusStaleMs;
    // When CAN is stale, the needles smoothly decay to 0 (spec section 2A).
    m_rpm = approach(m_rpm, m_stale ? 0.0 : m_tRpm);
    m_speed = approach(m_speed, m_stale ? 0.0 : m_tSpeed);
    m_throttle = approach(m_throttle, m_stale ? 0.0 : m_tThrottle);
    emit changed();
}
