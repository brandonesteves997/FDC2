// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QObject>
#include <QSocketNotifier>
#include <QStringList>
#include <QTimer>

class VehicleState;

// Reads raw frames from a SocketCAN interface and feeds VehicleState.
// Tries each interface name in turn; retries every second if none exists
// (e.g. vcan0 not created yet), and reconnects if the interface vanishes.
class CanSource : public QObject
{
    Q_OBJECT
public:
    CanSource(VehicleState *state, const QStringList &ifaces, QObject *parent = nullptr);
    ~CanSource() override;

private:
    void tryOpen();
    void onReadable();
    void closeSocket();

    VehicleState *m_state;
    QStringList m_ifaces;
    int m_fd = -1;
    QSocketNotifier *m_notifier = nullptr;
    QTimer m_retry;
};
