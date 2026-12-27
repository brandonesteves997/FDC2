// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "projection.h"

Projection::Projection(QObject *parent) : QObject(parent)
{
    m_timer.setSingleShot(true);
    m_timer.setInterval(2000);
    connect(&m_timer, &QTimer::timeout, this, [this] {
        if (m_state == "connecting")
            setStatus("connected", m_kind, m_phone);
    });
}

void Projection::setStatus(const QString &state, const QString &kind, const QString &phone)
{
    const bool was = connected();
    m_state = state;
    m_kind = state == "idle" ? QString() : kind;
    m_phone = state == "idle" ? QString() : phone;
    emit changed();
    if (!was && connected())
        emit becameConnected();
}

void Projection::simulate(const QString &kind)
{
    m_sim = true;
    setStatus("connecting", kind, kind == "androidauto" ? "Pixel (test)" : "iPhone (test)");
    m_timer.start();
}

void Projection::disconnectNow()
{
    m_timer.stop();
    m_sim = false;
    setStatus("idle", QString(), QString());
}
