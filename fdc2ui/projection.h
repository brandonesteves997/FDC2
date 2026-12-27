// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QObject>
#include <QString>
#include <QTimer>

// Phone projection (CarPlay / Android Auto) status, shown by the CarPlay widget and the Phone menu page.
// Today it can only be driven by the TEST buttons (Phone page). When the Carlinkit dongle code exists, it calls
// setStatus() from its own thread-safe slot and the screen follows; the video itself will come through a separate
// video item, so none of the UI has to change.
class Projection : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY changed)           // idle | connecting | connected
    Q_PROPERTY(QString kind READ kind NOTIFY changed)             // carplay | androidauto | (empty)
    Q_PROPERTY(QString kindName READ kindName NOTIFY changed)
    Q_PROPERTY(QString phoneName READ phoneName NOTIFY changed)
    Q_PROPERTY(bool connected READ connected NOTIFY changed)
    Q_PROPERTY(bool simulated READ simulated NOTIFY changed)      // true while the status comes from the test buttons

public:
    explicit Projection(QObject *parent = nullptr);

    QString state() const { return m_state; }
    QString kind() const { return m_kind; }
    QString kindName() const { return m_kind == "carplay" ? "CarPlay" : (m_kind == "androidauto" ? "Android Auto" : QString()); }
    QString phoneName() const { return m_phone; }
    bool connected() const { return m_state == "connected"; }
    bool simulated() const { return m_sim; }

    Q_INVOKABLE void simulate(const QString &kind);   // test: connecting for 2 s, then connected
    Q_INVOKABLE void disconnectNow();
    void setStatus(const QString &state, const QString &kind, const QString &phone);

signals:
    void changed();
    void becameConnected();                           // audio switches to the CarPlay / phone source

private:
    QString m_state = "idle", m_kind, m_phone;
    bool m_sim = false;
    QTimer m_timer;
};
