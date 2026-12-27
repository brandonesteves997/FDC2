// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#pragma once
// The phone's own motion sensors, for cars read over OBD-II (which has no steering angle and no g-force):
//   steering: how fast the car turns (the gyro, around the "up" direction gravity gives), with the road speed,
//             turned into a steering wheel angle (a 2.5 m wheelbase, 14:1 steering); zero at walking pace, and the
//             gyro's own drift is learned whenever the car stands still
//   g-force:  the phone's acceleration without gravity, split into sideways and forward
// The phone can sit in its holder at any angle: "forward" is the way the back of the phone faces (a phone in a
// holder faces the driver), levelled with gravity. Android only (android/.../CarSensors.java); does nothing elsewhere.

#include <QObject>
#include <QTimer>

class VehicleState;

class PhoneMotion : public QObject
{
    Q_OBJECT
public:
    explicit PhoneMotion(VehicleState *vehicle, QObject *parent = nullptr);
    void setOn(bool on);                // on while the car data comes from OBD

    // the maths, shared with the self test: sensor vectors in the phone's frame -> steering degrees, g sideways, g forward
    struct Out { double steer, gLat, gLong, yaw; };
    static Out solve(const double grav[3], const double gyro[3], const double lin[3], double speedMs, double yawBias);

private:
    void tick();
    VehicleState *m_vehicle;
    QTimer m_timer;
    bool m_on = false;
    double m_bias = 0, m_steer = 0, m_lat = 0, m_long = 0;
};
