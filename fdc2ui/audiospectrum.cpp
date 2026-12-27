// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "audiospectrum.h"
#include "pauses.h"

#include <QtMath>
#include <QRandomGenerator>
#include <cmath>

#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
#include <QGuiApplication>
static const char *kTapClass = "com/fdc2/cluster/AudioTap";
#endif

namespace {
constexpr qreal kLowHz = 30, kHighHz = 16000;
qreal edgeHz(int i) { return kLowHz * std::pow(kHighHz / kLowHz, qreal(i) / AudioSpectrum::kBands); }   // band i starts here
}

AudioSpectrum::AudioSpectrum(QObject *parent) : QObject(parent)
{
#ifdef Q_OS_ANDROID
    m_demo = qEnvironmentVariableIsSet("FDC2_FAKE_ANDROID");
#endif
    if (qEnvironmentVariableIsSet("FDC2_DEMO_AUDIO"))
        m_demo = true;
    for (int i = 0; i < kBands; ++i)
        m_bandList << 0.0;
    m_timer.setInterval(33);                     // about 30 frames a second
    connect(&m_timer, &QTimer::timeout, this, &AudioSpectrum::tick);
    m_clock.start();
#ifdef Q_OS_ANDROID
    // the Microphone question is answered in Android's own window: when FDC2 is back in front, try again
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState st) {
        if (st == Qt::ApplicationActive && (m_status == "noaccess" || m_status == "failed"))
            retry();
    });
#endif
}

QString AudioSpectrum::statusText() const
{
    if (m_status == "demo") return QStringLiteral("Demo music (the car hears the real sound)");
    if (m_status == "visualiser") return QStringLiteral("Hearing the device audio");
    if (m_status == "capture") return QStringLiteral("Hearing the device audio (captured)");
    if (m_status == "asking") return QStringLiteral("Allow FDC2 to share the audio");
    if (m_status == "mic") return QStringLiteral("Hearing the microphone");
    if (m_status == "noaccess") return QStringLiteral("Allow the Microphone permission for FDC2");
    if (m_status == "nosound") return QStringLiteral("This head unit gives no device audio: try the microphone");
    if (m_status == "failed") return QStringLiteral("No sound could be opened");
    return QStringLiteral("Off");
}

void AudioSpectrum::setStatus(const QString &s)
{
    if (s == m_status)
        return;
    m_status = s;
    emit statusChanged();
}

void AudioSpectrum::attach(const QString &id, const QString &source)
{
    const QString src = source == "mic" ? QStringLiteral("mic") : QStringLiteral("device");
    if (m_users.value(id) == src)
        return;
    m_users.insert(id, src);
    update();
}

void AudioSpectrum::detach(const QString &id)
{
    if (m_users.remove(id))
        update();
}

// the newest visualiser's source wins when two want different ones (one source at a time)
void AudioSpectrum::update()
{
    if (m_users.isEmpty()) {
        m_timer.stop();
#ifdef Q_OS_ANDROID
        if (!m_demo)
            QJniObject::callStaticMethod<void>(kTapClass, "stop", "()V");
#endif
        setStatus("off");
        for (int i = 0; i < kBands; ++i) { m_raw[i] = m_smooth[i] = 0; m_bandList[i] = 0.0; }
        m_level = m_beat = 0;
        emit frame();
        return;
    }
    QString src = m_users.cbegin().value();
    for (auto it = m_users.cbegin(); it != m_users.cend(); ++it)
        if (it.value() == "mic") src = it.value();          // the microphone was asked for on purpose
    if (src != m_source) { m_source = src; emit statusChanged(); }
#ifdef Q_OS_ANDROID
    if (!m_demo) {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kTapClass, "start", "(Landroid/content/Context;Ljava/lang/String;)V",
                                           ctx.object(), QJniObject::fromString(m_source).object<jstring>());
    }
#endif
    if (m_demo)
        setStatus("demo");
    if (!m_timer.isActive())
        m_timer.start();
}

void AudioSpectrum::retry()
{
#ifdef Q_OS_ANDROID
    if (!m_demo && !m_users.isEmpty()) {
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>(kTapClass, "retry", "(Landroid/content/Context;)V", ctx.object());
    }
#endif
}

void AudioSpectrum::tick()
{
    Pauses::In in("the sound");
    if (m_demo) {
        readDemo(m_clock.elapsed() / 1000.0);
    } else {
#ifdef Q_OS_ANDROID
        QJniObject arr = QJniObject::callStaticObjectMethod(kTapClass, "spectrum", "()[F");
        const int rate = QJniObject::callStaticMethod<jint>(kTapClass, "rate", "()I");
        setStatus(QJniObject::callStaticObjectMethod(kTapClass, "status", "()Ljava/lang/String;").toString());
        if (arr.isValid()) {
            QJniEnvironment env;
            jfloatArray ja = arr.object<jfloatArray>();
            const jsize n = env->GetArrayLength(ja);
            QVector<float> mags(n);
            env->GetFloatArrayRegion(ja, 0, n, mags.data());
            fromLinear(mags, rate > 0 ? rate : 44100);
        }
#endif
    }

    // smoothing: up fast, down slower, so peaks are seen but nothing flickers
    qreal sum = 0, bass = 0;
    for (int i = 0; i < kBands; ++i) {
        const float r = m_raw[i];
        m_smooth[i] += (r - m_smooth[i]) * (r > m_smooth[i] ? 0.65f : 0.18f);
        m_bandList[i] = qreal(m_smooth[i]);
        sum += m_smooth[i];
        if (i < 10)
            bass += m_raw[i];
    }
    m_level = sum / kBands;
    bass /= 10;
    // a beat: the bass well above its recent average
    if (bass > m_bassAvg * 1.35 + 0.06 && bass > 0.25)
        m_beat = 1;
    else
        m_beat *= 0.86;
    m_bassAvg += (bass - m_bassAvg) * 0.06;
    ++m_frameNo;
    emit frame();
}

// a linear spectrum (from Android) into the 64 hearing-spaced bands, in decibels mapped to 0 .. 1
void AudioSpectrum::fromLinear(const QVector<float> &mags, int rate)
{
    const int n = mags.size();
    if (n < 2)
        return;
    m_lin = mags;
    m_rate = rate;
    const qreal binHz = qreal(rate) / 2 / n;
    for (int b = 0; b < kBands; ++b) {
        int lo = qBound(1, int(edgeHz(b) / binHz), n - 1);
        int hi = qBound(lo, int(edgeHz(b + 1) / binHz), n - 1);
        float m = 0;
        for (int k = lo; k <= hi; ++k)
            m = std::max(m, mags[k]);
        // a gentle lift for the highs, which carry less energy than the bass
        m *= float(1.0 + 0.9 * b / kBands);
        const float db = 20.0f * std::log10(m + 1e-6f);
        m_raw[b] = qBound(0.0f, (db + 60.0f) / 54.0f, 1.0f);
    }
}

qreal AudioSpectrum::bandHz(int band) const
{
    return std::sqrt(edgeHz(band) * edgeHz(band + 1));
}

qreal AudioSpectrum::energy(qreal fromHz, qreal toHz) const
{
    if (toHz < fromHz)
        std::swap(fromHz, toHz);
    qreal sum = 0;
    int count = 0;
    for (int b = 0; b < kBands; ++b) {
        const qreal hz = bandHz(b);
        if (hz >= fromHz && hz <= toHz) { sum += m_smooth[b]; ++count; }
    }
    if (count == 0) {                                     // a range narrower than a band: the nearest band
        const qreal mid = std::sqrt(std::max(1.0, fromHz) * std::max(1.0, toHz));
        int best = 0;
        for (int b = 1; b < kBands; ++b)
            if (std::abs(std::log(bandHz(b) / mid)) < std::abs(std::log(bandHz(best) / mid)))
                best = b;
        return m_smooth[best];
    }
    return sum / count;
}

// a made-up song at 120 beats a minute: bass drum on every beat, a bass line, chords that swell, hi-hats between
void AudioSpectrum::readDemo(qreal t)
{
    const qreal beatLen = 0.5;
    const qreal inBeat = std::fmod(t, beatLen) / beatLen;
    const qreal inHalf = std::fmod(t + beatLen / 2, beatLen) / beatLen;
    const int bar = int(t / (beatLen * 4));
    const qreal kick = std::exp(-inBeat * 9);
    const qreal hat = std::exp(-inHalf * 14) * 0.8;
    static const qreal roots[4] = { 55, 49, 65.4, 41.2 };          // A, G, C, E (Hz)
    const qreal root = roots[bar % 4];
    const qreal swell = 0.55 + 0.35 * std::sin(t * 0.7);
    auto *rng = QRandomGenerator::global();
    for (int b = 0; b < kBands; ++b) {
        const qreal hz = bandHz(b);
        const qreal oct = std::log2(hz);
        qreal v = 0;
        v += kick * std::exp(-std::pow((oct - std::log2(60)) / 0.6, 2));                       // bass drum
        for (int h = 1; h <= 4; ++h)                                                          // bass line
            v += (0.75 / h) * std::exp(-std::pow((oct - std::log2(root * h)) / 0.12, 2)) * (0.6 + 0.4 * (1 - inBeat));
        for (qreal f : { root * 4, root * 5, root * 6, root * 8 })                            // chords
            v += 0.5 * swell * std::exp(-std::pow((oct - std::log2(f)) / 0.18, 2));
        v += 0.45 * std::exp(-std::pow((oct - std::log2(900 + 500 * std::sin(t * 1.3))) / 0.7, 2)) * swell;   // a voice
        v += hat * std::exp(-std::pow((oct - std::log2(9000)) / 0.9, 2));                     // hi-hats
        v += 0.06 + 0.05 * rng->generateDouble();                                             // a little noise
        m_raw[b] = float(qBound(0.0, v * (0.9 - 0.25 * b / kBands), 1.0));
    }
}
