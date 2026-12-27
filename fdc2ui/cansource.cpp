// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "cansource.h"
#include "vehiclestate.h"

#include <QtGlobal>

#ifdef Q_OS_WIN
// Windows has no SocketCAN: the Studio there has no car to listen to (Test Drive supplies the data), so this source
// never opens an interface. The car itself (FDC2 OS) and the Android app read a real CAN bus.
CanSource::CanSource(VehicleState *state, const QStringList &ifaces, QObject *parent)
    : QObject(parent), m_state(state), m_ifaces(ifaces)
{
}
CanSource::~CanSource() {}
void CanSource::closeSocket() {}
void CanSource::tryOpen() {}
void CanSource::onReadable() {}
#else

#include <cerrno>
#include <cstring>
#include <linux/can.h>
#include <linux/can/raw.h>
#include <net/if.h>
#include <sys/socket.h>
#include <unistd.h>

CanSource::CanSource(VehicleState *state, const QStringList &ifaces, QObject *parent)
    : QObject(parent), m_state(state), m_ifaces(ifaces)
{
    connect(&m_retry, &QTimer::timeout, this, &CanSource::tryOpen);
    m_retry.start(1000);
    tryOpen();
}

CanSource::~CanSource() { closeSocket(); }

void CanSource::closeSocket()
{
    delete m_notifier;
    m_notifier = nullptr;
    if (m_fd >= 0)
        ::close(m_fd);
    m_fd = -1;
    m_state->setCanInterface(QString());
}

void CanSource::tryOpen()
{
    if (m_fd >= 0)
        return;
    for (const QString &name : std::as_const(m_ifaces)) {
        const unsigned idx = if_nametoindex(name.toLocal8Bit().constData());
        if (idx == 0)
            continue;
        int fd = ::socket(PF_CAN, SOCK_RAW | SOCK_NONBLOCK, CAN_RAW);
        if (fd < 0)
            continue;
        sockaddr_can addr;
        std::memset(&addr, 0, sizeof(addr));
        addr.can_family = AF_CAN;
        addr.can_ifindex = int(idx);
        if (::bind(fd, reinterpret_cast<sockaddr *>(&addr), sizeof(addr)) < 0) {
            ::close(fd);
            continue;
        }
        m_fd = fd;
        m_notifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
        connect(m_notifier, &QSocketNotifier::activated, this, &CanSource::onReadable);
        m_state->setCanInterface(name);
        qInfo("CAN: listening on %s", qPrintable(name));
        return;
    }
}

void CanSource::onReadable()
{
    for (;;) {
        can_frame fr;
        const ssize_t n = ::read(m_fd, &fr, sizeof(fr));
        if (n == ssize_t(sizeof(fr))) {
            m_state->handleFrame(fr.can_id & CAN_SFF_MASK,
                                 QByteArray(reinterpret_cast<const char *>(fr.data), fr.can_dlc));
            continue;
        }
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK))
            break;
        qWarning("CAN: read error, will retry");
        closeSocket();
        break;
    }
}

#endif // Q_OS_WIN
