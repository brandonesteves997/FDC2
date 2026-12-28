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
    // the screen can't keep up with the needles' pace, however little work it looks like from here: a weak graphics chip (fdc2core.cpp)
    bool behind() const { return m_behind >= 3; }
    void setPace(int ms) { if (ms != m_paceMs) { m_paceMs = ms; m_behind = 0; } }
    bool hold() const { return m_hold; }
    void setHold(bool on) { if (on == m_hold) return; m_hold = on; m_skip = 2; emit changed(); }
signals:
    void changed();
private:
    void tick();
    QPointer<QQuickWindow> m_window;
    QTimer m_timer;
    QElapsedTimer m_clock, m_second;
    std::atomic<int> m_frames{ 0 }, m_late{ 0 }, m_paceMs{ 33 };
    qint64 m_swapAt = 0;                 // drawing thread only
    int m_behind = 0;
    std::atomic<qint64> m_drawNs{ 0 }, m_waitNs{ 0 }, m_from{ 0 }, m_done{ 0 };
    qint64 m_awake = 0, m_busyNs = 0;
    bool m_hold = false, m_sameThread = false;
    int m_skip = 0;
    double m_screen = 0;
};
