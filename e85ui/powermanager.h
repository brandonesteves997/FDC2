#pragma once
#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QTimer>

class VehicleState;

// Ignition-off handling (spec section 3): when the I-Bus reports ignition
// OFF, the screen dims, a grace timer runs, then a clean poweroff. If the
// ignition comes back during the countdown it is cancelled.
// On the PC the poweroff is only SIMULATED unless started with --real-poweroff.
class PowerManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY changed)       // running | countdown | shutdown
    Q_PROPERTY(int secondsLeft READ secondsLeft NOTIFY changed)
    Q_PROPERTY(int graceSeconds READ graceSeconds CONSTANT)
    Q_PROPERTY(bool realPoweroff READ realPoweroff CONSTANT)

public:
    PowerManager(VehicleState *vehicle, int graceSeconds, bool realPoweroff, QObject *parent = nullptr);

    QString state() const;
    int secondsLeft() const { return m_left; }
    int graceSeconds() const { return m_grace; }
    bool realPoweroff() const { return m_real; }

signals:
    void changed();

private:
    enum State { Running, Countdown, ShuttingDown };
    void poll();
    void doPoweroff();

    VehicleState *m_v;
    int m_grace;
    bool m_real;
    State m_state = Running;
    int m_left = 0;
    QElapsedTimer m_since;
    QTimer m_timer;
};
