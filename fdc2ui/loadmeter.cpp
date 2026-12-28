// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "loadmeter.h"

#include <QAbstractEventDispatcher>
#include <QCoreApplication>
#include <QQuickWindow>
#include <QThread>

LoadMeter::LoadMeter(QObject *parent) : QObject(parent)
{
    m_clock.start();
    m_second.start();
    m_timer.setInterval(1000);
    connect(&m_timer, &QTimer::timeout, this, &LoadMeter::tick);
}

void LoadMeter::watch(QQuickWindow *w)
{
    if (!w || m_window)
        return;
    m_window = w;
    if (QAbstractEventDispatcher *d = QCoreApplication::eventDispatcher()) {        // busy = between waking up and waiting again
        connect(d, &QAbstractEventDispatcher::awake, this, [this] { m_awake = m_clock.nsecsElapsed(); });
        connect(d, &QAbstractEventDispatcher::aboutToBlock, this, [this] {
            if (m_awake > 0) m_busyNs += m_clock.nsecsElapsed() - m_awake;
            m_awake = 0;
        });
    }
    // these come on the drawing thread
    connect(w, &QQuickWindow::beforeRendering, this, [this] { m_from = m_clock.nsecsElapsed(); }, Qt::DirectConnection);
    connect(w, &QQuickWindow::afterRendering, this, [this] {
        m_done = m_clock.nsecsElapsed();
        m_drawNs += m_done - m_from;
    }, Qt::DirectConnection);
    connect(w, &QQuickWindow::frameSwapped, this, [this] {        // waiting for the screen is not work
        const qint64 at = m_clock.nsecsElapsed();
        m_waitNs += at - m_done;
        const double gap = double(at - m_swapAt) / 1e6;
        m_swapAt = at;
        ++m_frames;
        if (gap > m_paceMs * 1.7 && gap < 400) ++m_late;
        m_sameThread = QThread::currentThread() == thread();
    }, Qt::DirectConnection);
    m_timer.start();
}

void LoadMeter::tick()
{
    const double span = double(m_second.nsecsElapsed());
    // frames that came too late, while something kept moving: three seconds in a row with one in four, and the pace is too fast here
    const int frames = m_frames.exchange(0), late = m_late.exchange(0);
    m_behind = !m_hold && m_skip <= 0 && frames >= 9 && late * 4 > frames ? m_behind + 1 : 0;
    m_second.restart();
    const double draw = m_drawNs.exchange(0), wait = m_waitNs.exchange(0), busy = qMax(0.0, double(m_busyNs) - (m_sameThread ? wait : 0.0));
    m_busyNs = 0;
    if (m_hold || span <= 0)
        return;
    if (m_skip > 0) { --m_skip; return; }                                         // the menu sliding away is not the theme
    const double now = qMin(400.0, qMax(draw, busy) * 100.0 / span);
    m_screen += (now - m_screen) * (m_screen <= 0 ? 1.0 : 0.25);
    emit changed();
}
