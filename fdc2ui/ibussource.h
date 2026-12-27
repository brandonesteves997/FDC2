// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QByteArray>
#include <QObject>
#include <QSocketNotifier>
#include <QStringList>
#include <QTimer>

class VehicleState;

// Reads I-Bus telegrams (9600 8E1, XOR checksum) from a serial device or
// pty and feeds VehicleState. Tries each path in turn, retries every second.
// On open it asks the IKE for the time (spec: cluster clock is the source of truth).
class IbusSource : public QObject
{
    Q_OBJECT
public:
    IbusSource(VehicleState *state, const QStringList &paths, QObject *parent = nullptr);
    ~IbusSource() override;

    void send(quint8 src, quint8 dst, const QByteArray &data);

private:
    void tryOpen();
    void onReadable();
    void closePort();
    void parse();

    VehicleState *m_state;
    QStringList m_paths;
    int m_fd = -1;
    QSocketNotifier *m_notifier = nullptr;
    QTimer m_retry;
    QByteArray m_buf;
};
