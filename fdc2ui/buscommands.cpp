// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "buscommands.h"
#include "ibussource.h"
#include <QtGlobal>

namespace { constexpr quint8 RAD = 0x68, GM5 = 0x00; }

BusCommands::BusCommands(IbusSource *ibus, QObject *parent) : QObject(parent), m_ibus(ibus) {}

void BusCommands::window(int side, int dir)
{
    QByteArray d;
    d.append(char(0x7C));
    d.append(char(side));
    d.append(char(dir));
    m_ibus->send(RAD, GM5, d);
}

void BusCommands::roof(bool open)
{
    QByteArray d;
    d.append(char(0x7D));
    d.append(char(open ? 1 : 0));
    m_ibus->send(RAD, GM5, d);
}

void BusCommands::climate(const QString &key, const QVariant &value)
{
    qInfo("Climate (simulated, no bus telegram yet): %s = %s", qPrintable(key), qPrintable(value.toString()));
}
