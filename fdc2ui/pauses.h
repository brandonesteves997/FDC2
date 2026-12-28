// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QDateTime>
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QObject>
#include <QQuickWindow>
#include <QStringList>
#include <QThread>
#include <QTimer>
#include <atomic>

// Every time FDC2 stands still for more than a third of a second, it notes how long and what it was doing (Menu > Settings >
// Pauses). A small thread of its own looks ten times a second whether the rest is still answering. Only the last few are kept, on
// this screen only.
class Pauses : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString text READ text NOTIFY changed)
public:
    // put at the top of anything that asks Android something and waits for the answer
    struct In {
        const char *was;
        explicit In(const char *what) : was(where().exchange(what)) {}
        ~In() { where() = was; }
    };
    explicit Pauses(QObject *parent = nullptr) : QObject(parent)
    {
        m_clock.start();
        m_ping.setInterval(100);
        connect(&m_ping, &QTimer::timeout, this, [this] { m_seen = m_clock.elapsed(); });
        m_ping.start();
        if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
            m_front = app->applicationState() >= Qt::ApplicationInactive;
            connect(app, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) { m_front = s >= Qt::ApplicationInactive; m_seen = m_stateAt = m_clock.elapsed(); });
        }
        m_thread = QThread::create([this] { look(); });
        m_thread->start(QThread::LowPriority);
    }
    ~Pauses() override { m_stop = true; m_thread->wait(); delete m_thread; }

    void watch(QQuickWindow *w)
    {
        auto at = [this, w](void (QQuickWindow::*sig)(), int stage) { connect(w, sig, this, [this, stage] { m_stage = stage; }, Qt::DirectConnection); };
        at(&QQuickWindow::beforeSynchronizing, 1);
        at(&QQuickWindow::beforeRendering, 2);
        at(&QQuickWindow::afterRendering, 3);
        connect(w, &QQuickWindow::frameSwapped, this, [this] { m_stage = 0; if (m_from < 0) m_from = m_clock.elapsed() + 4000; }, Qt::DirectConnection);      // starting up is not a pause
    }
    QString text() const { return m_list.join(QLatin1Char('\n')); }
    Q_INVOKABLE void at(const QString &what) { m_last = what; m_lastAt = m_clock.elapsed(); }        // what was just pressed

signals:
    void changed();

private:
    static std::atomic<const char *> &where() { static std::atomic<const char *> w{ nullptr }; return w; }
    void look()
    {
        qint64 from = -1;
        int seen[5] = {}, all = 0;
        const char *what = nullptr;
        while (!m_stop) {
            QThread::msleep(100);
            const qint64 now = m_clock.elapsed(), last = m_seen;
            if (!m_front || m_from < 0 || now < m_from) { from = -1; continue; }
            if (now - last > 350) {
                if (from < 0) { from = last; all = 0; what = nullptr; for (int &s : seen) s = 0; }
                if (const char *w = where()) { what = w; ++seen[4]; } else ++seen[m_stage];
                ++all;
            } else if (from >= 0) {
                const qint64 ms = last - from;
                int most = 0;
                for (int i = 1; i < 5; ++i) if (seen[i] > seen[most]) most = i;
                static const char *kinds[] = { "working it out", "handing it to the drawing", "drawing", "waiting for the screen", "" };
                const QString why = most == 4 ? QStringLiteral("asking Android: %1").arg(QLatin1String(what)) : QLatin1String(kinds[most]);
                from = -1;
                QMetaObject::invokeMethod(this, [this, ms, why] { note(ms, why); }, Qt::QueuedConnection);
            }
        }
    }
    void note(qint64 ms, const QString &why)
    {
        // Android stops FDC2 while another app fills the screen: coming back from that is not a pause
        if (m_stateAt > 0 && m_clock.elapsed() - m_stateAt < 1000) return;
        const bool near = !m_last.isEmpty() && m_clock.elapsed() - m_lastAt < ms + 1500;
        m_list.prepend(QStringLiteral("%1  %2 s  %3%4").arg(QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss"))).arg(ms / 1000.0, 0, 'f', 1)
                           .arg(why, near ? QStringLiteral(" (") + m_last + QLatin1Char(')') : QString()));
        while (m_list.size() > 6) m_list.removeLast();
        qWarning("Pause: %s", qPrintable(m_list.first()));
        emit changed();
    }
    QTimer m_ping;
    QElapsedTimer m_clock;
    QThread *m_thread = nullptr;
    std::atomic<bool> m_stop{ false }, m_front{ true };
    std::atomic<qint64> m_seen{ 0 }, m_from{ -1 };
    std::atomic<int> m_stage{ 0 };
    QString m_last;
    qint64 m_lastAt = 0, m_stateAt = 0;
    QStringList m_list;
};
