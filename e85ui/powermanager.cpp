#include "powermanager.h"
#include "vehiclestate.h"

#include <QProcess>

PowerManager::PowerManager(VehicleState *vehicle, int graceSeconds, bool realPoweroff, QObject *parent)
    : QObject(parent), m_v(vehicle), m_grace(graceSeconds), m_real(realPoweroff), m_left(graceSeconds)
{
    qInfo("Power: grace timer %d s, %s poweroff", m_grace, m_real ? "REAL" : "simulated");
    connect(&m_timer, &QTimer::timeout, this, &PowerManager::poll);
    m_timer.start(100);
}

QString PowerManager::state() const
{
    switch (m_state) {
    case Countdown: return QStringLiteral("countdown");
    case ShuttingDown: return QStringLiteral("shutdown");
    default: return QStringLiteral("running");
    }
}

void PowerManager::poll()
{
    // Only trust the I-Bus ignition value while the bus is alive. A lost
    // I-Bus alone never starts a shutdown (and never cancels a running one).
    const bool fresh = !m_v->ibusStale();
    const bool ignOff = fresh && m_v->ignition() == 0;
    const bool ignOn = fresh && m_v->ignition() > 0;
    const State oldState = m_state;
    const int oldLeft = m_left;

    switch (m_state) {
    case Running:
        if (ignOff) {
            m_state = Countdown;
            m_since.start();
            m_left = m_grace;
            qInfo("Power: ignition OFF - shutting down in %d s", m_grace);
        }
        break;
    case Countdown:
        if (ignOn) {
            m_state = Running;
            m_left = m_grace;
            qInfo("Power: ignition back on - shutdown cancelled");
        } else {
            const qint64 ms = m_since.elapsed();
            m_left = int((m_grace * 1000 - ms + 999) / 1000);
            if (m_left < 0)
                m_left = 0;
            if (ms >= qint64(m_grace) * 1000)
                doPoweroff();
        }
        break;
    case ShuttingDown:
        if (!m_real && ignOn) {            // simulated mode only: let the test continue
            m_state = Running;
            m_left = m_grace;
        }
        break;
    }
    if (m_state != oldState || m_left != oldLeft)
        emit changed();
}

void PowerManager::doPoweroff()
{
    m_state = ShuttingDown;
    m_left = 0;
    if (m_real) {
        qInfo("Power: running poweroff");
        QProcess::startDetached(QStringLiteral("/sbin/poweroff"), QStringList());
    } else {
        qInfo("Power: would poweroff now (simulated)");
    }
}
