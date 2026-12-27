// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "ibussource.h"
#include "vehiclestate.h"

#include <QtGlobal>

#ifdef Q_OS_WIN
// Windows has no I-Bus serial port to open here (that is the car's job): this source never opens one.
IbusSource::IbusSource(VehicleState *state, const QStringList &paths, QObject *parent)
    : QObject(parent), m_state(state), m_paths(paths)
{
}
IbusSource::~IbusSource() {}
void IbusSource::closePort() {}
void IbusSource::tryOpen() {}
void IbusSource::send(quint8, quint8, const QByteArray &) {}
void IbusSource::onReadable() {}
void IbusSource::parse() {}
#else

#include <cerrno>
#include <fcntl.h>
#include <termios.h>
#include <unistd.h>

namespace { constexpr quint8 RAD = 0x68, IKE = 0x80; }

IbusSource::IbusSource(VehicleState *state, const QStringList &paths, QObject *parent)
    : QObject(parent), m_state(state), m_paths(paths)
{
    connect(&m_retry, &QTimer::timeout, this, &IbusSource::tryOpen);
    m_retry.start(1000);
    tryOpen();
}

IbusSource::~IbusSource() { closePort(); }

void IbusSource::closePort()
{
    delete m_notifier;
    m_notifier = nullptr;
    if (m_fd >= 0)
        ::close(m_fd);
    m_fd = -1;
    m_buf.clear();
    m_state->setIbusInterface(QString());
}

void IbusSource::tryOpen()
{
    if (m_fd >= 0)
        return;
    for (const QString &path : std::as_const(m_paths)) {
        const int fd = ::open(path.toLocal8Bit().constData(), O_RDWR | O_NOCTTY | O_NONBLOCK);
        if (fd < 0)
            continue;
        termios t;
        if (tcgetattr(fd, &t) == 0) {
            cfmakeraw(&t);                          // no echo, no CR/LF mangling
            t.c_cflag |= (CLOCAL | CREAD | PARENB); // 8 data bits, EVEN parity
            t.c_cflag &= ~(PARODD | CSTOPB);        // 1 stop bit
            cfsetispeed(&t, B9600);
            cfsetospeed(&t, B9600);
            tcsetattr(fd, TCSANOW, &t);
        }
        m_fd = fd;
        m_notifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
        connect(m_notifier, &QSocketNotifier::activated, this, &IbusSource::onReadable);
        m_state->setIbusInterface(path);
        qInfo("I-Bus: listening on %s", qPrintable(path));
        send(RAD, IKE, QByteArray::fromHex("1D00"));   // ask the cluster for the time
        return;
    }
}

void IbusSource::send(quint8 src, quint8 dst, const QByteArray &data)
{
    if (m_fd < 0)
        return;
    QByteArray pkt;
    pkt.append(char(src));
    pkt.append(char(data.size() + 2));
    pkt.append(char(dst));
    pkt.append(data);
    quint8 x = 0;
    for (char c : std::as_const(pkt))
        x ^= quint8(c);
    pkt.append(char(x));
    const ssize_t n = ::write(m_fd, pkt.constData(), size_t(pkt.size()));
    Q_UNUSED(n)
}

void IbusSource::onReadable()
{
    char tmp[256];
    for (;;) {
        const ssize_t n = ::read(m_fd, tmp, sizeof(tmp));
        if (n > 0) {
            m_buf.append(tmp, int(n));
            parse();
            continue;
        }
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK))
            break;
        if (n == 0 || errno == EIO) {
            qWarning("I-Bus: port closed, will retry");
            closePort();
        }
        break;
    }
}

// Find valid telegrams in the byte stream; resync by dropping one byte on error.
void IbusSource::parse()
{
    while (m_buf.size() >= 4) {
        const int len = quint8(m_buf[1]);
        const int total = len + 2;
        if (len < 2 || total > 64) {
            m_buf.remove(0, 1);
            continue;
        }
        if (m_buf.size() < total)
            break;
        quint8 x = 0;
        for (int i = 0; i < total - 1; ++i)
            x ^= quint8(m_buf[i]);
        if (x == quint8(m_buf[total - 1])) {
            m_state->handleTelegram(m_buf.left(total));
            m_buf.remove(0, total);
        } else {
            m_buf.remove(0, 1);
        }
    }
}

#endif // Q_OS_WIN
