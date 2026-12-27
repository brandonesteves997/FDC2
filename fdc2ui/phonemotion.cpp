// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "phonemotion.h"

#include <QtMath>

#include "vehiclestate.h"

#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniEnvironment>
#include <QJniObject>
static const char *kSensClass = "com/fdc2/cluster/CarSensors";
#endif

namespace {
double dot(const double a[3], const double b[3]) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
void norm(double a[3]) { const double l = qSqrt(dot(a, a)); if (l > 1e-9) for (int i = 0; i < 3; ++i) a[i] /= l; }
void cross(const double a[3], const double b[3], double o[3])
{
    o[0] = a[1] * b[2] - a[2] * b[1];
    o[1] = a[2] * b[0] - a[0] * b[2];
    o[2] = a[0] * b[1] - a[1] * b[0];
}
constexpr double kWheelbase = 2.5, kRatio = 14.0;
}

PhoneMotion::PhoneMotion(VehicleState *vehicle, QObject *parent) : QObject(parent), m_vehicle(vehicle)
{
    m_timer.setInterval(33);
    connect(&m_timer, &QTimer::timeout, this, &PhoneMotion::tick);
}

void PhoneMotion::setOn(bool on)
{
    if (on == m_on)
        return;
    m_on = on;
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (on)
        QJniObject::callStaticMethod<void>(kSensClass, "start", "(Landroid/content/Context;)V", ctx.object());
    else
        QJniObject::callStaticMethod<void>(kSensClass, "stop", "()V");
    if (on) m_timer.start(); else m_timer.stop();
#endif
    if (!on)
        m_vehicle->setPhoneMotion(false, 0, false, 0, 0);
}

PhoneMotion::Out PhoneMotion::solve(const double grav[3], const double gyro[3], const double lin[3], double v, double bias)
{
    double up[3] = { grav[0], grav[1], grav[2] };
    norm(up);
    // forward: out of the back of the phone (-z), levelled; a phone lying flat uses its top edge instead
    double f[3] = { 0, 0, -1 };
    double k = dot(f, up);
    for (int i = 0; i < 3; ++i) f[i] -= k * up[i];
    if (dot(f, f) < 0.05) {
        f[0] = 0; f[1] = 1; f[2] = 0;
        k = dot(f, up);
        for (int i = 0; i < 3; ++i) f[i] -= k * up[i];
    }
    norm(f);
    double right[3];
    cross(f, up, right);
    Out o;
    o.yaw = dot(gyro, up);                                   // rad/s, + = turning left (anticlockwise seen from above)
    const double r = -(o.yaw - bias);                        // + = turning right
    o.steer = v > 2.0 ? qBound(-540.0, qRadiansToDegrees(qAtan(kWheelbase * r / v)) * kRatio, 540.0) : 0;
    o.gLat = dot(lin, right) / 9.81;                         // + = pushed towards the right (a right turn)
    o.gLong = dot(lin, f) / 9.81;                            // + = speeding up
    return o;
}

void PhoneMotion::tick()
{
#ifdef Q_OS_ANDROID
    QJniObject r = QJniObject::callStaticObjectMethod(kSensClass, "values", "()[F");
    if (!r.isValid())
        return;
    QJniEnvironment env;
    jfloatArray a = r.object<jfloatArray>();
    if (env->GetArrayLength(a) < 11)
        return;
    float x[11];
    env->GetFloatArrayRegion(a, 0, 11, x);
    const bool gyroOk = x[0] > 0.5f, accOk = x[1] > 0.5f;
    const double grav[3] = { x[5], x[6], x[7] }, gyro[3] = { x[2], x[3], x[4] }, lin[3] = { x[8], x[9], x[10] };
    const double v = m_vehicle->speedMph() * 0.44704;
    const Out o = solve(grav, gyro, lin, v, m_bias);
    if (v < 0.5 && qAbs(o.yaw - m_bias) < 0.05)               // standing still: whatever the gyro reads is its drift
        m_bias += (o.yaw - m_bias) * 0.02;
    m_steer += (o.steer - m_steer) * 0.15;
    m_lat += (o.gLat - m_lat) * 0.2;
    m_long += (o.gLong - m_long) * 0.2;
    m_vehicle->setPhoneMotion(gyroOk && accOk, m_steer, accOk, m_lat, m_long);
#endif
}
