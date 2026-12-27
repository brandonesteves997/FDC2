// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// S3v: the music visualiser's sound, published to QML as "Spectrum".
//   bands    64 values 0 .. 1, from 30 Hz (left) to 16 kHz (right), spaced like hearing (log), smoothed
//   level    how loud overall, 0 .. 1          beat   jumps to 1 on a bass hit and falls back
//   energy(fromHz, toHz)  how loud that range is, 0 .. 1 (the custom Hz bands)
// Sound comes only while a visualiser on screen asks for it: attach(id, source) when it shows, detach(id) when it goes.
// On Android: AudioTap.java (device audio or the microphone). Elsewhere, and in the Studio: a made-up song (bass drum,
// bass line, chords, hi-hats) so the widget can be styled.
#include <QObject>
#include <QHash>
#include <QTimer>
#include <QVariantList>
#include <QVector>
#include <QElapsedTimer>

class AudioSpectrum : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList bands READ bands NOTIFY frame)
    Q_PROPERTY(qreal level READ level NOTIFY frame)
    Q_PROPERTY(qreal beat READ beat NOTIFY frame)
    Q_PROPERTY(int frameNo READ frameNo NOTIFY frame)
    Q_PROPERTY(QString source READ source NOTIFY statusChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)      // off demo visualiser capture asking mic noaccess nosound failed
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusChanged)
    Q_PROPERTY(bool demo READ demo CONSTANT)
public:
    static constexpr int kBands = 64;
    explicit AudioSpectrum(QObject *parent = nullptr);
    QVariantList bands() const { return m_bandList; }
    qreal level() const { return m_level; }
    qreal beat() const { return m_beat; }
    int frameNo() const { return m_frameNo; }
    QString source() const { return m_source; }
    QString status() const { return m_status; }
    QString statusText() const;
    bool demo() const { return m_demo; }

    Q_INVOKABLE void attach(const QString &id, const QString &source);   // "device" or "mic"
    Q_INVOKABLE void detach(const QString &id);
    Q_INVOKABLE qreal energy(qreal fromHz, qreal toHz) const;
    Q_INVOKABLE qreal bandHz(int band) const;                       // the middle of a band, in Hz
    Q_INVOKABLE void retry();                                       // after the Microphone permission was answered

signals:
    void frame();
    void statusChanged();

private:
    void tick();
    void update();
    void readDemo(qreal t);
    void fromLinear(const QVector<float> &mags, int rate);
    void setStatus(const QString &s);
    QHash<QString, QString> m_users;            // visualiser id -> source it wants
    QTimer m_timer;
    QElapsedTimer m_clock;
    QVector<float> m_lin;                       // linear spectrum (bin i = i * rate / (2 * size))
    int m_rate = 44100;
    float m_raw[kBands] {};
    float m_smooth[kBands] {};
    QVariantList m_bandList;
    qreal m_level = 0, m_beat = 0, m_bassAvg = 0;
    int m_frameNo = 0;
    QString m_source = "device", m_status = "off";
    bool m_demo = true;
};
