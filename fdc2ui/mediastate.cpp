// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "mediastate.h"
#include "pauses.h"
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPainterPath>
#include <QSaveFile>
#include <cmath>
#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniEnvironment>
#include <QJniObject>
namespace { const char *kTap = "com/fdc2/cluster/MediaTap"; }
#endif

namespace {
struct Song { const char *title, *artist, *album; int secs; };
const Song kSongs[] = { { "Night Drive", "The Low Beams", "Motorway Sessions", 214 },
                        { "Coastline", "Juniper and the Tide", "Salt Road", 187 },
                        { "The Long Way Home Through the Hills in the Rain", "Marlow Street Orchestra", "Postcards", 263 } };

// made-up covers for the made-up songs
QImage demoCover(int n)
{
    QImage im(480, 480, QImage::Format_RGB32);
    QPainter p(&im);
    p.setRenderHint(QPainter::Antialiasing);
    if (n == 0) {
        QLinearGradient g(0, 0, 0, 480); g.setColorAt(0, "#1B1035"); g.setColorAt(0.62, "#C2316B"); g.setColorAt(0.63, "#120A22"); g.setColorAt(1, "#2A1550");
        p.fillRect(im.rect(), g);
        QLinearGradient s(0, 110, 0, 300); s.setColorAt(0, "#FFD166"); s.setColorAt(1, "#FF5D73");
        p.setPen(Qt::NoPen); p.setBrush(s); p.setClipRect(0, 0, 480, 300); p.drawEllipse(QPointF(240, 230), 105, 105); p.setClipping(false);
        p.setPen(QPen(QColor("#FF9F6B"), 3)); for (int i = -6; i <= 6; ++i) p.drawLine(QPointF(240 + i * 14, 300), QPointF(240 + i * 90, 480));
        for (int y : { 306, 322, 348, 386, 438 }) p.drawLine(0, y, 480, y);
    } else if (n == 1) {
        p.fillRect(im.rect(), QColor("#F1E3C6"));
        p.setPen(Qt::NoPen); p.setBrush(QColor("#F28C38")); p.drawEllipse(QPointF(340, 130), 62, 62);
        const char *c[] = { "#8FC7BE", "#4C9F9A", "#1F7A7A", "#0F4C5C" };
        for (int i = 0; i < 4; ++i) { QPainterPath w; w.moveTo(0, 480); for (int x = 0; x <= 480; x += 8) w.lineTo(x, 230 + i * 58 + 20 * std::sin(x / 58.0 + i * 1.3)); w.lineTo(480, 480); w.closeSubpath(); p.setBrush(QColor(c[i])); p.drawPath(w); }
    } else {
        p.fillRect(im.rect(), QColor("#20313B"));
        p.setPen(Qt::NoPen); const char *c[] = { "#3E6B5C", "#5B8F6F", "#87B37A" };
        for (int i = 0; i < 3; ++i) { QPainterPath h; h.moveTo(0, 480); for (int x = 0; x <= 480; x += 8) h.lineTo(x, 210 + i * 80 - 60 * std::sin(x / 110.0 + i * 2.1)); h.lineTo(480, 480); h.closeSubpath(); p.setBrush(QColor(c[2 - i])); p.drawPath(h); }
        p.setPen(QPen(QColor(220, 235, 240, 120), 3)); for (int i = 0; i < 70; ++i) { const int x = (i * 73) % 480, y = (i * 131) % 480; p.drawLine(x, y, x - 8, y + 26); }
    }
    return im;
}

QImage blurOf(const QImage &c)
{
    if (c.isNull()) return c;
    // down to a few pixels and up again in steps: soft and cheap
    QImage s = c.scaled(12, 12, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    for (int n : { 24, 48, 96, 192 }) s = s.scaled(n, n, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).scaled(n * 3 / 4, n * 3 / 4, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    s = s.convertToFormat(QImage::Format_RGB32);
    // words lie on it: a pale cover is brought down to a middle brightness, keeping its colour
    for (int y = 0; y < s.height(); ++y) {
        QRgb *l = reinterpret_cast<QRgb *>(s.scanLine(y));
        for (int x = 0; x < s.width(); ++x) {
            const double v = 0.299 * qRed(l[x]) + 0.587 * qGreen(l[x]) + 0.114 * qBlue(l[x]), k = v > 90 ? (90 + (v - 90) * 0.2) / v : 1;
            l[x] = qRgb(int(qRed(l[x]) * k), int(qGreen(l[x]) * k), int(qBlue(l[x]) * k));
        }
    }
    return s;
}
}

MediaState::MediaState(const QString &dataDir, QObject *parent) : QObject(parent), m_dir(dataDir)
{
    m_pretend = qEnvironmentVariableIsSet("FDC2_FAKE_ANDROID");
    if (m_pretend) m_none = qEnvironmentVariable("FDC2_FAKE_MUSIC") == QLatin1String("none");        // tests: nothing playing
    m_timer.setInterval(250);
    connect(&m_timer, &QTimer::timeout, this, &MediaState::tick);
}

// The strongest hue of the cover, a little lifted so it shows on a dark screen; invalid when there is hardly any colour
QColor MediaState::mainColour(const QImage &cover)
{
    if (cover.isNull()) return {};
    const QImage s = cover.scaled(40, 40, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB32);
    double w[24] = {}, r[24] = {}, g[24] = {}, b[24] = {}, all = 0;
    for (int y = 0; y < s.height(); ++y)
        for (int x = 0; x < s.width(); ++x) {
            const QColor c = s.pixelColor(x, y);
            const double k = c.hsvSaturationF() * c.hsvSaturationF() * c.valueF();
            if (c.hsvHue() < 0) continue;
            const int i = (c.hsvHue() / 15) % 24;
            w[i] += k; r[i] += k * c.redF(); g[i] += k * c.greenF(); b[i] += k * c.blueF(); all += k;
        }
    if (all < 40) return {};                      // of 1600 pixels
    int best = 0;
    for (int i = 1; i < 24; ++i) if (w[i] > w[best]) best = i;
    QColor c = QColor::fromRgbF(float(qBound(0.0, r[best] / w[best], 1.0)), float(qBound(0.0, g[best] / w[best], 1.0)), float(qBound(0.0, b[best] / w[best], 1.0)));
    return QColor::fromHslF(qMax(0.0f, float(c.hslHueF())), float(qBound(0.45, double(c.hslSaturationF()), 0.95)), float(qBound(0.55, double(c.lightnessF()), 0.72)));
}

void MediaState::setCover(const QImage &img)
{
    m_cover = img.isNull() ? img : img.convertToFormat(QImage::Format_RGB32);
    m_blur = blurOf(m_cover);
    m_colour = mainColour(m_cover);
    ++m_stamp;
    emit coverChanged();
}

void MediaState::attach(const QString &id, bool pretend)
{
    if (pretend) m_pretend = true;
    const bool first = m_users.isEmpty();
    m_users.insert(id);
    if (!first) return;
    m_clock.start();
    if (m_pretend) { if (m_title.isEmpty()) { song(0); m_pos = m_len * 0.38; emit moved(); } }
    else if (m_title.isEmpty()) recall();
    m_timer.start();
    tick();
}

void MediaState::detach(const QString &id)
{
    m_users.remove(id);
    if (!m_users.isEmpty()) return;
    m_timer.stop();
#ifdef Q_OS_ANDROID
    if (!m_pretend) QJniObject::callStaticMethod<void>(kTap, "stop", "()V");
#endif
    m_seen = -1;
}

void MediaState::song(int n)
{
    m_song = (n + 3) % 3;
    const Song &s = kSongs[m_song];
    m_title = QString::fromLatin1(s.title); m_artist = QString::fromLatin1(s.artist); m_album = QString::fromLatin1(s.album);
    m_app = QStringLiteral("Music"); m_pkg = QStringLiteral("demo.music"); m_len = s.secs * 1000.0; m_pos = 0; m_seek = true; m_status = QStringLiteral("on");
    setCover(demoCover(m_song));
    emit changed();
    emit moved();
}

void MediaState::tick()
{
    Pauses::In in("what is playing");
    if (m_pretend) {
        const double ms = m_clock.restart();
        if (!m_playing) return;
        m_pos += ms;
        if (m_pos >= m_len) song(m_song + 1);
        emit moved();
        return;
    }
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    QString st = QJniObject::callStaticObjectMethod(kTap, "status", "()Ljava/lang/String;").toString();
    if (st == QLatin1String("off") || st == QLatin1String("noaccess") || st == QLatin1String("failed")) {      // allowed since: it starts by itself
        QJniObject::callStaticMethod<void>(kTap, "start", "(Landroid/content/Context;)V", ctx.object());
        st = QJniObject::callStaticObjectMethod(kTap, "status", "()Ljava/lang/String;").toString();
    }
    if (st != QLatin1String("on")) {
        const QString now = st == QLatin1String("noaccess") ? st : m_title.isEmpty() ? QStringLiteral("none") : QStringLiteral("last");
        if (now != m_status || m_playing) { m_status = now; m_playing = false; m_seek = false; m_pos = 0; emit changed(); emit moved(); }
        return;
    }
    const QJsonObject o = QJsonDocument::fromJson(QJniObject::callStaticObjectMethod(kTap, "info", "()Ljava/lang/String;").toString().toUtf8()).object();
    const QString t = o["title"].toString(), a = o["artist"].toString(), al = o["album"].toString(), pk = o["pkg"].toString();
    const bool pl = o["playing"].toBool(), sk = o["seek"].toBool();
    const double ln = o["len"].toDouble(), ps = o["pos"].toDouble();
    const bool other = t != m_title || a != m_artist || pk != m_pkg;
    if (other || al != m_album || pl != m_playing || sk != m_seek || ln != m_len || m_status != QLatin1String("on")) {
        m_title = t; m_artist = a; m_album = al; m_pkg = pk; m_app = o["app"].toString(); m_playing = pl; m_seek = sk; m_len = ln; m_status = QStringLiteral("on");
        emit changed();
    }
    if (ps != m_pos) { m_pos = ps; emit moved(); }
    const int stamp = QJniObject::callStaticMethod<jint>(kTap, "stamp", "()I");
    if (stamp != m_seen) {
        m_seen = stamp;
        QJniObject arr = QJniObject::callStaticObjectMethod(kTap, "cover", "()[B");
        QByteArray jpg;
        if (arr.isValid()) {
            QJniEnvironment env;
            jbyteArray ja = arr.object<jbyteArray>();
            jpg.resize(env->GetArrayLength(ja));
            env->GetByteArrayRegion(ja, 0, jsize(jpg.size()), reinterpret_cast<jbyte *>(jpg.data()));
        }
        setCover(QImage::fromData(jpg));
        keep();
    } else if (other) keep();
#else
    if (m_status != QLatin1String("none")) { m_status = QStringLiteral("none"); emit changed(); }
#endif
}

void MediaState::control(const char *what, double ms)
{
#ifdef Q_OS_ANDROID
    if (!m_pretend) {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kTap, "control", "(Landroid/content/Context;Ljava/lang/String;J)V", ctx.object(),
                                           QJniObject::fromString(QString::fromLatin1(what)).object<jstring>(), jlong(ms));
    }
#else
    Q_UNUSED(what) Q_UNUSED(ms)
#endif
}

void MediaState::toggle()
{
    if (m_pretend) { m_playing = !m_playing; m_clock.restart(); emit changed(); return; }
    control("toggle");
}
QString MediaState::seen() const
{
#ifdef Q_OS_ANDROID
    return QJniObject::callStaticObjectMethod(kTap, "seen", "()Ljava/lang/String;").toString();
#else
    return qEnvironmentVariable("FDC2_FAKE_SEEN");
#endif
}
QString MediaState::like()
{
#ifdef Q_OS_ANDROID
    if (!m_pretend) {
        Pauses::In in("liking the song");
        return QJniObject::callStaticObjectMethod(kTap, "like", "()Ljava/lang/String;").toString();
    }
#endif
    return qEnvironmentVariable("FDC2_FAKE_LIKE", "liked");
}
void MediaState::next() { if (m_pretend) song(m_song + 1); else control("next"); }
void MediaState::previous()
{
    if (!m_pretend) { control("prev"); return; }
    if (m_pos > 3000) { m_pos = 0; emit moved(); } else song(m_song + 2);          // as music apps do: first back to the start
}
void MediaState::seek(double ms)
{
    if (!m_seek) return;
    m_pos = qBound(0.0, ms, m_len);
    emit moved();
    control("seek", m_pos);
}

QString MediaState::appToOpen() const
{
    if (!m_pkg.isEmpty()) return m_pkg;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    return QJniObject::callStaticObjectMethod(kTap, "musicApp", "(Landroid/content/Context;)Ljava/lang/String;", ctx.object()).toString();
#else
    return {};
#endif
}

void MediaState::keep()
{
    if (m_dir.isEmpty() || m_title.isEmpty()) return;
    QSaveFile f(m_dir + "/last_song.json");
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(QJsonObject{ { "title", m_title }, { "artist", m_artist }, { "album", m_album }, { "app", m_app }, { "pkg", m_pkg }, { "len", m_len } }).toJson());
        f.commit();
    }
    if (m_cover.isNull()) QFile::remove(m_dir + "/last_song.jpg");
    else m_cover.save(m_dir + "/last_song.jpg", "JPG", 88);
}

void MediaState::recall()
{
    QFile f(m_dir + "/last_song.json");
    if (m_dir.isEmpty() || !f.open(QIODevice::ReadOnly)) return;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    m_title = o["title"].toString(); m_artist = o["artist"].toString(); m_album = o["album"].toString(); m_app = o["app"].toString(); m_pkg = o["pkg"].toString(); m_len = o["len"].toDouble();
    setCover(QImage(m_dir + "/last_song.jpg"));
    emit changed();
}
