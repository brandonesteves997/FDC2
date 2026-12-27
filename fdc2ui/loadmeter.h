// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <atomic>

class QQuickWindow;

// How hard this device is working to draw the theme, for the menu's limit bar (100 = it has no time left). It adds up,
// over a second, the time FDC2 is busy and the time each picture takes to draw, against the time there was.
class LoadMeter : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int screen READ screen NOTIFY changed)
    Q_PROPERTY(bool hold READ hold WRITE setHold NOTIFY changed)      // the menu is open: keep the theme's own figure
public:
    explicit LoadMeter(QObject *parent = nullptr);
    void watch(QQuickWindow *w);
    int screen() const { return qRound(m_screen); }
    bool hold() const { return m_hold; }
    void setHold(bool on) { if (on == m_hold) return; m_hold = on; m_skip = 2; emit changed(); }
signals:
    void changed();
private:
    void tick();
    QPointer<QQuickWindow> m_window;
    QTimer m_timer;
    QElapsedTimer m_clock, m_second;
    std::atomic<qint64> m_drawNs{ 0 }, m_waitNs{ 0 }, m_from{ 0 }, m_done{ 0 };
    qint64 m_awake = 0, m_busyNs = 0;
    bool m_hold = false, m_sameThread = false;
    int m_skip = 0;
    double m_screen = 0;
};
