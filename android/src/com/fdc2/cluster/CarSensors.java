// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
package com.fdc2.cluster;

import android.content.Context;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;

// The phone's motion sensors for cars read over OBD-II: the gyro (how fast the car turns), gravity (which way is
// up) and the acceleration without gravity. FDC2's C++ side (fdc2ui/phonemotion.cpp) works out the steering and the
// g-force; values() gives the latest readings:
//   [gyro there, acceleration there, gyro x y z (rad/s), gravity x y z, acceleration x y z (m/s²)]
public class CarSensors implements SensorEventListener {
    private static CarSensors me;
    private SensorManager sm;
    private final float[] v = new float[11];
    private boolean rawGravity;          // no gravity sensor: gravity is the accelerometer, smoothed

    public static synchronized void start(Context ctx) {
        if (me != null) return;
        me = new CarSensors();
        me.sm = (SensorManager) ctx.getSystemService(Context.SENSOR_SERVICE);
        if (me.sm == null) return;
        Sensor gyro = me.sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE);
        Sensor grav = me.sm.getDefaultSensor(Sensor.TYPE_GRAVITY);
        Sensor lin = me.sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION);
        Sensor acc = me.sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
        if (gyro != null) { me.sm.registerListener(me, gyro, SensorManager.SENSOR_DELAY_GAME); me.v[0] = 1; }
        if (grav != null && lin != null) {
            me.sm.registerListener(me, grav, SensorManager.SENSOR_DELAY_GAME);
            me.sm.registerListener(me, lin, SensorManager.SENSOR_DELAY_GAME);
            me.v[1] = 1;
        } else if (acc != null) {
            me.rawGravity = true;
            me.sm.registerListener(me, acc, SensorManager.SENSOR_DELAY_GAME);
            me.v[1] = 1;
        }
    }

    public static synchronized void stop() {
        if (me != null && me.sm != null) me.sm.unregisterListener(me);
        me = null;
    }

    public static synchronized float[] values() {
        return me == null ? new float[11] : me.v.clone();
    }

    @Override
    public void onSensorChanged(SensorEvent e) {
        synchronized (CarSensors.class) {
            switch (e.sensor.getType()) {
            case Sensor.TYPE_GYROSCOPE:
                v[2] = e.values[0]; v[3] = e.values[1]; v[4] = e.values[2];
                break;
            case Sensor.TYPE_GRAVITY:
                v[5] = e.values[0]; v[6] = e.values[1]; v[7] = e.values[2];
                break;
            case Sensor.TYPE_LINEAR_ACCELERATION:
                v[8] = e.values[0]; v[9] = e.values[1]; v[10] = e.values[2];
                break;
            case Sensor.TYPE_ACCELEROMETER:
                if (rawGravity) {
                    for (int i = 0; i < 3; ++i) {
                        v[5 + i] += (e.values[i] - v[5 + i]) * 0.05f;      // gravity: the slow part
                        v[8 + i] = e.values[i] - v[5 + i];                  // the rest: the car's own movement
                    }
                }
                break;
            }
        }
    }

    @Override
    public void onAccuracyChanged(Sensor s, int a) { }
}
