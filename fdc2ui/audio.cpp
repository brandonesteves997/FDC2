// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "audio.h"
#include "config.h"
#include "vehiclestate.h"

#include <QDir>
#include <QFile>
#include <QJsonObject>
#include <cmath>
#include <QProcess>
#include <QStandardPaths>
#include <QFileInfo>
#include <QtGlobal>
#if defined(Q_OS_ANDROID)
#include <QJniEnvironment>
#include <QJniObject>
#elif defined(Q_OS_WIN)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <mmsystem.h>
#endif

namespace {
const QStringList kSources{"carplay", "bluetooth", "usb", "aux"};
#ifdef Q_OS_ANDROID
const QString kPhone = QStringLiteral("Apps");         // the phone or head unit's own apps
#else
const QString kPhone = QStringLiteral("CarPlay");
#endif
const QStringList kSourceNames{kPhone, "Bluetooth", "USB", "Aux"};
}

AudioState::AudioState(VehicleState *vehicle, Config *config, QObject *parent)
    : QObject(parent), m_vehicle(vehicle), m_cfg(config)
{
    m_volume = qBound(0, m_cfg->value("audio_volume", 40).toInt(), 100);
    m_muted = m_cfg->value("audio_muted", false).toBool();
    m_bass = qBound(-10, m_cfg->value("audio_bass", 0).toInt(), 10);
    m_treble = qBound(-10, m_cfg->value("audio_treble", 0).toInt(), 10);
    m_balance = qBound(-10, m_cfg->value("audio_balance", 0).toInt(), 10);
    m_fade = qBound(-10, m_cfg->value("audio_fade", 0).toInt(), 10);
    m_wheel = m_cfg->value("audio_wheel_buttons", true).toBool();
    m_source = m_cfg->value("audio_source", QString("carplay")).toString();
    if (!kSources.contains(m_source)) m_source = "carplay";
    m_strip = m_cfg->value("audio_strip", QString("off")).toString();
    if (m_strip != "left" && m_strip != "right" && m_strip != "bottom") m_strip = "off";
    m_control = m_cfg->value("audio_control", QString("Master")).toString();
    m_mixer = !QStandardPaths::findExecutable("amixer").isEmpty();

    m_applyTimer.setSingleShot(true);
    m_applyTimer.setInterval(60);
    connect(&m_applyTimer, &QTimer::timeout, this, &AudioState::apply);
    m_saveTimer.setSingleShot(true);
    m_saveTimer.setInterval(1000);
    connect(&m_saveTimer, &QTimer::timeout, this, &AudioState::persist);
    // steering-wheel keys (I-Bus)
    connect(m_vehicle, &VehicleState::volumeButton, this, [this](int dir) { if (m_wheel) nudgeVolume(dir); });
    apply();
}

int AudioState::effectiveVolume() const
{
    if (m_muted)
        return 0;
    return qBound(0, m_volume, 100);
}

QString AudioState::sourceName() const
{
    const int i = kSources.indexOf(m_source);
    return i >= 0 ? kSourceNames.at(i) : m_source;
}

void AudioState::touch(bool announce)
{
    emit changed();
    if (announce)
        emit nudged();
    m_applyTimer.start();
    m_saveTimer.start();
}

void AudioState::apply()
{
    const int v = effectiveVolume();
    if (m_mixer && v != m_lastApplied)
        QProcess::startDetached("amixer", { "-q", "sset", m_control, QString::number(v) + "%" });
    m_lastApplied = v;
    const QString hook = "/usr/bin/fdc2-audio-apply";
    if (QFileInfo::exists(hook))
        QProcess::startDetached(hook, { QString::number(v), m_muted ? "1" : "0", QString::number(m_bass),
                                         QString::number(m_treble), QString::number(m_balance),
                                         QString::number(m_fade), m_source });
}

void AudioState::persist()
{
    QJsonObject o;
    o["audio_volume"] = m_volume;
    o["audio_muted"] = m_muted;
    o["audio_bass"] = m_bass;
    o["audio_treble"] = m_treble;
    o["audio_balance"] = m_balance;
    o["audio_fade"] = m_fade;
    o["audio_source"] = m_source;
    o["audio_wheel_buttons"] = m_wheel;
    o["audio_strip"] = m_strip;
    m_cfg->putMany(o);
}

void AudioState::setVolume(int v)
{
    v = qBound(0, v, 100);
    if (v == m_volume && !m_muted)
        return;
    m_volume = v;
    if (v > 0)
        m_muted = false;
    touch(true);
}

void AudioState::nudgeVolume(int steps)
{
    if (m_muted && steps > 0)
        m_muted = false;
    m_volume = qBound(0, m_volume + steps * 3, 100);
    touch(true);
}

void AudioState::toggleMute() { setMuted(!m_muted); }

void AudioState::setMuted(bool on)
{
    if (m_muted == on)
        return;
    m_muted = on;
    touch(true);
}

void AudioState::setBass(int v)   { v = qBound(-10, v, 10); if (v != m_bass) { m_bass = v; touch(false); } }
void AudioState::setTreble(int v) { v = qBound(-10, v, 10); if (v != m_treble) { m_treble = v; touch(false); } }
void AudioState::setBalance(int v){ v = qBound(-10, v, 10); if (v != m_balance) { m_balance = v; touch(false); } }
void AudioState::setFade(int v)   { v = qBound(-10, v, 10); if (v != m_fade) { m_fade = v; touch(false); } }

void AudioState::setSource(const QString &s)
{
    if (!kSources.contains(s) || s == m_source)
        return;
    m_source = s;
    touch(false);
}

void AudioState::nextSource()
{
    setSource(kSources.at((kSources.indexOf(m_source) + 1) % kSources.size()));
}

void AudioState::setWheelButtons(bool on) { if (on != m_wheel) { m_wheel = on; touch(false); } }
void AudioState::setStrip(const QString &s)
{
    const QString v = (s == "left" || s == "right" || s == "bottom") ? s : QString("off");
    if (v != m_strip) { m_strip = v; touch(false); }
}
void AudioState::resetTone()
{
    m_bass = m_treble = m_balance = m_fade = 0;
    touch(false);
}

// A short synthesised tone written once to /tmp and played with aplay (ignored quietly if aplay is missing).
void AudioState::chime(const QString &mode)
{
    const bool limit = mode.startsWith(QLatin1String("limit"));          // near the red line: one beep, two, or a low one
    const int hz = limit ? (mode == "limitlow" ? 520 : 1250) : mode == "sport" ? 880 : (mode == "eco" ? 440 : 660);
    const bool twice = mode == "limit2";
    const QString path = QDir::tempPath() + QStringLiteral("/fdc2_chime_%1.wav").arg(hz + (twice ? 1 : 0));
    if (!QFileInfo::exists(path)) {
        const int rate = 22050, n = rate * (twice ? 24 : 18) / 100, half = n / 2;
        QByteArray pcm;
        pcm.resize(n * 2);
        for (int i = 0; i < n; ++i) {
            const int k = twice ? i % half : i, len = twice ? half : n;
            const double env = qMin(1.0, k / 400.0) * qMin(1.0, (len - k) / (twice ? 900.0 : 2000.0));
            const qint16 v = qint16(9000.0 * env * std::sin(2.0 * M_PI * hz * i / rate));
            pcm[2 * i] = char(v & 0xff);
            pcm[2 * i + 1] = char((v >> 8) & 0xff);
        }
        auto le32 = [](quint32 x) { QByteArray b; for (int i = 0; i < 4; ++i) b.append(char((x >> (8 * i)) & 0xff)); return b; };
        auto le16 = [](quint16 x) { QByteArray b; b.append(char(x & 0xff)); b.append(char(x >> 8)); return b; };
        QByteArray w("RIFF");
        w += le32(36 + pcm.size()) + "WAVEfmt " + le32(16) + le16(1) + le16(1) + le32(rate) + le32(rate * 2) + le16(2) + le16(16) + "data" + le32(pcm.size()) + pcm;
        QFile f(path);
        if (f.open(QIODevice::WriteOnly)) { f.write(w); f.close(); }
    }
#if defined(Q_OS_ANDROID)
    static QJniObject player;                      // kept while it plays; the next chime replaces it
    if (player.isValid()) player.callMethod<void>("release");
    player = QJniObject("android/media/MediaPlayer");
    player.callMethod<void>("setDataSource", "(Ljava/lang/String;)V", QJniObject::fromString(path).object<jstring>());
    player.callMethod<void>("prepare");
    player.callMethod<void>("start");
    QJniEnvironment().checkAndClearExceptions();
#elif defined(Q_OS_WIN)
    PlaySoundW(reinterpret_cast<LPCWSTR>(QDir::toNativeSeparators(path).utf16()), nullptr, SND_FILENAME | SND_ASYNC | SND_NODEFAULT);
#else
    QProcess::startDetached("aplay", { "-q", path });
#endif
}
