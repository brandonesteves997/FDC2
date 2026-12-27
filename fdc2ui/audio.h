// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QObject>
#include <QStringList>
#include <QTimer>

class Config;
class VehicleState;

// Sound state for the touch screen: volume, mute, tone, balance/fade and source.
// Volume and mute really drive the ALSA mixer (amixer, control name in config "audio_control", default
// "Master"). Bass / treble / balance / fade / source are stored and handed to an optional script
// /usr/bin/fdc2-audio-apply (args: volume mute bass treble balance fade source) so a real DSP / PipeWire
// chain can be added later without touching the app. On a PC without amixer nothing is applied.
class AudioState : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int volume READ volume NOTIFY changed)                 // 0..100
    Q_PROPERTY(int effectiveVolume READ effectiveVolume NOTIFY changed) // after mute
    Q_PROPERTY(bool muted READ muted NOTIFY changed)
    Q_PROPERTY(int bass READ bass NOTIFY changed)                     // -10..10
    Q_PROPERTY(int treble READ treble NOTIFY changed)
    Q_PROPERTY(int balance READ balance NOTIFY changed)               // -10 left .. +10 right
    Q_PROPERTY(int fade READ fade NOTIFY changed)                     // -10 rear .. +10 front
    Q_PROPERTY(QString source READ source NOTIFY changed)             // carplay | bluetooth | usb | aux
    Q_PROPERTY(QString sourceName READ sourceName NOTIFY changed)
    Q_PROPERTY(bool wheelButtons READ wheelButtons NOTIFY changed)    // steering-wheel volume keys on/off
    Q_PROPERTY(QString strip READ strip NOTIFY changed)               // edge strip: off | left | right | bottom
    Q_PROPERTY(bool mixerFound READ mixerFound CONSTANT)

public:
    AudioState(VehicleState *vehicle, class Config *config, QObject *parent = nullptr);

    int volume() const { return m_volume; }
    int effectiveVolume() const;
    bool muted() const { return m_muted; }
    int bass() const { return m_bass; }
    int treble() const { return m_treble; }
    int balance() const { return m_balance; }
    int fade() const { return m_fade; }
    QString source() const { return m_source; }
    QString sourceName() const;
    bool wheelButtons() const { return m_wheel; }
    QString strip() const { return m_strip; }
    bool mixerFound() const { return m_mixer; }

    Q_INVOKABLE void setVolume(int v);
    Q_INVOKABLE void nudgeVolume(int steps);        // +/- steps (a step is 3 %)
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void setMuted(bool on);
    Q_INVOKABLE void setBass(int v);
    Q_INVOKABLE void setTreble(int v);
    Q_INVOKABLE void setBalance(int v);
    Q_INVOKABLE void setFade(int v);
    Q_INVOKABLE void setSource(const QString &s);
    Q_INVOKABLE void nextSource();
    Q_INVOKABLE void setWheelButtons(bool on);
    Q_INVOKABLE void setStrip(const QString &s);
    Q_INVOKABLE void resetTone();
    Q_INVOKABLE void chime(const QString &mode);      // short tone: comfort | eco | sport

signals:
    void changed();
    void nudged();                                  // volume / mute changed: the edge strip shows itself briefly

private:
    void touch(bool announce);                      // apply + save soon
    void apply();
    void persist();

    VehicleState *m_vehicle;
    Config *m_cfg;
    int m_volume = 40, m_bass = 0, m_treble = 0, m_balance = 0, m_fade = 0;
    bool m_muted = false, m_wheel = true, m_mixer = false;
    QString m_source = "carplay", m_strip = "off", m_control = "Master";
    QTimer m_applyTimer, m_saveTimer;
    int m_lastApplied = -1;
};
