// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QObject>
#include <QTimer>

// One clock for everything that keeps moving by itself (a scene, a record turning, cogs, a model's road). Each used to have a clock
// of its own, or asked for every frame the screen can show, so the whole screen was drawn again up to 60 times a second for
// things that only change 30 times. Now they all move on the same 30 beats a second, and the screen is drawn once for all of them.
// It stops while nothing uses it and while another app is in front. In QML: OnBeat.qml.
class Beat : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool hold READ hold WRITE setHold NOTIFY holdChanged)       // a menu covers the theme: what moves by itself waits
public:
    bool hold() const { return m_hold; }
    void setHold(bool on) { if (on == m_hold) return; m_hold = on; sync(); emit holdChanged(); }
    explicit Beat(QObject *parent = nullptr) : QObject(parent)
    {
        m_timer.setTimerType(Qt::PreciseTimer);
        m_timer.setInterval(33);
        connect(&m_timer, &QTimer::timeout, this, [this] { go(); });
        if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance()))
            connect(app, &QGuiApplication::applicationStateChanged, this, [this] { sync(); });
    }
    // The needles have a clock too (VehicleState). Where that one is as slow as this one, this one goes along with it: two clocks side by
    // side had the screen drawn twice as often as needed, and never evenly.
    void setFollow(bool on) { if (on == m_follow) return; m_follow = on; sync(); }
    void step() { if (m_follow && m_on) go(); }
    Q_INVOKABLE void use(int n) { m_users = qMax(0, m_users + n); sync(); }

signals:
    void holdChanged();
    void tick(double dt);          // seconds since the last one

private:
    void go() { emit tick(qMin(0.25, m_clock.restart() / 1000.0)); }
    void sync()
    {
        const Qt::ApplicationState s = QGuiApplication::applicationState();
        const bool on = m_users > 0 && !m_hold && s != Qt::ApplicationSuspended && s != Qt::ApplicationHidden;
        if (on && !m_on) m_clock.start();
        m_on = on;
        const bool own = on && !m_follow;
        if (own == m_timer.isActive())
            return;
        if (own) m_timer.start(); else m_timer.stop();
    }
    QTimer m_timer;
    QElapsedTimer m_clock;
    int m_users = 0;
    bool m_hold = false, m_follow = false, m_on = false;
};
