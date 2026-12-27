// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
#include "drivesim.h"

#include <QDateTime>
#include <QSet>
#include <QtMath>

#include "projection.h"
#include "vehiclestate.h"

namespace {
// Values that ease between key frames; every other key is a switch that changes at its key frame.
const QSet<QString> kContinuous = { "speed", "rpm", "throttle", "coolant", "oil", "fuel", "volt", "ext", "steer", "boost",
                                    "dimmer", "pdc1", "pdc2", "pdc3", "pdc4",
                                    "iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp",
                                    "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt",
                                    "dpfp", "dpft", "rail", "egr", "boostcmd" };
// OBD-II only readings: sent straight to the car data (VehicleState::injectObd), worked out from the drive
const char *kObdKeys[] = { "iat", "maf", "baro", "load", "timing", "runtime", "stft", "ltft", "o2", "fuelp",
                           "fuelrate", "lambdacmd", "lambda", "pedal", "torque", "milkm", "cat", "egt",
                           "dpfp", "dpft", "rail", "egr", "boostcmd" };
// rpm per km/h in gears 1 to 6: the same table the gear indicator uses (GearIndicator.qml), so the gear it shows
// during a drive matches the gear the drive is in
const double kRatios[6] = { 123, 72.7, 48.5, 36.2, 29.2, 24.2 };
constexpr double kMphToKmh = 1.609344;
constexpr quint8 IKE = 0x80, GM5 = 0x00, LSZ = 0xD0, PDC = 0x60, MFL = 0x50;
constexpr quint8 GLO = 0xBF, RAD = 0x68, TEL = 0xC8;

int clampi(double v, int lo, int hi) { return int(qBound(double(lo), v, double(hi))); }
double ease(double a) { return a * a * (3 - 2 * a); }   // smooth start and stop between key frames

QVariantMap defaults()
{
    return QVariantMap{
        { "speed", 0.0 }, { "rpm", 800.0 }, { "throttle", 0.0 }, { "coolant", 88.0 }, { "oil", 95.0 }, { "fuel", 62.0 },
        { "volt", 14.1 }, { "ext", 14.0 }, { "steer", 0.0 }, { "dimmer", 0.0 }, { "boost", 0.0 },
        { "iat", 24.0 }, { "maf", 3.5 }, { "baro", 101.0 }, { "load", 18.0 }, { "timing", 12.0 }, { "runtime", 3.0 },
        { "stft", 0.0 }, { "ltft", -2.3 }, { "o2", 0.45 }, { "fuelp", 380.0 },
        { "fuelrate", 1.0 }, { "lambdacmd", 1.0 }, { "lambda", 1.0 }, { "pedal", 0.0 }, { "torque", 10.0 },
        { "milkm", 0.0 }, { "cat", 420.0 }, { "egt", 380.0 }, { "dpfp", 4.0 }, { "dpft", 260.0 }, { "rail", 350.0 },
        { "egr", 12.0 }, { "boostcmd", 0.2 },
        { "pdc1", 255.0 }, { "pdc2", 255.0 }, { "pdc3", 255.0 }, { "pdc4", 255.0 },
        { "ign", 2 }, { "gear", QStringLiteral("N") },
        { "sport", false }, { "reverse", false }, { "lowbeam", false }, { "high", false }, { "fog", false },
        { "left", false }, { "right", false }, { "hazard", false }, { "handbrake", false }, { "brake", false },
        { "mil", false }, { "cruise", false }, { "dscOff", false }, { "dscActive", false },
        { "doorD", false }, { "doorP", false }, { "locked", false }, { "top", 0 } };
}
} // namespace

DriveSim::DriveSim(VehicleState *vehicle, Projection *projection, QObject *parent)
    : QObject(parent), m_vehicle(vehicle), m_projection(projection), m_v(defaults())
{
    buildDrives();
    m_timer.setInterval(50);                           // PT-CAN every 50 ms, like the car's fast frames
    connect(&m_timer, &QTimer::timeout, this, &DriveSim::tick);
    m_clock.start();
}

// ---------------------------------------------------------------- the built-in drives
void DriveSim::buildDrives()
{
    using KV = QVariantMap;
    auto add = [this](const QString &key, const QString &name, const QString &hint, QList<Frame> f) {
        Drive d;
        d.key = key; d.name = name; d.hint = hint; d.frames = f;
        d.length = f.isEmpty() ? 0 : f.last().t;
        m_drives << d;
    };
    add("startup", "Start-up", "Unlock, door, ignition, crank, engine running", {
        { 0, KV{ { "ign", 0 }, { "locked", true }, { "handbrake", true }, { "rpm", 0 }, { "coolant", 18 }, { "oil", 18 },
                 { "volt", 12.4 }, { "gear", "N" } }, "Parked and locked" },
        { 1, KV{ { "locked", false } }, "Unlocking" },
        { 2, KV{ { "doorD", true } }, "Driver door open" },
        { 4, KV{ { "doorD", false } }, "Door closed" },
        { 5, KV{ { "ign", 1 }, { "volt", 12.2 }, { "rpm", 0 } }, "Ignition on (accessory)" },
        { 6.5, KV{ { "ign", 3 }, { "rpm", 250 }, { "volt", 10.8 } }, "Cranking" },
        { 7.5, KV{ { "ign", 2 }, { "rpm", 1250 }, { "volt", 14.2 } }, "Engine running" },
        { 10, KV{ { "rpm", 950 } }, "Engine running" },
        { 12, KV{ { "rpm", 800 }, { "brake", true } }, "Foot on the brake" },
        { 13, KV{ { "handbrake", false } }, "Handbrake off" },
        { 14, KV{ { "brake", false } }, "Ready to drive" },
        { 16, KV{ { "rpm", 790 } }, "Ready to drive" } });

    add("idle", "Idle", "Warm engine idling, parked", {
        { 0, KV{ { "rpm", 780 }, { "coolant", 85 }, { "handbrake", true } }, "Engine idling" },
        { 4, KV{ { "rpm", 805 } }, "Engine idling" },
        { 8, KV{ { "rpm", 770 } }, "Engine idling" },
        { 12, KV{ { "rpm", 810 } }, "Engine idling" },
        { 16, KV{ { "rpm", 785 } }, "Engine idling" },
        { 20, KV{ { "rpm", 795 }, { "coolant", 88 } }, "Engine idling" } });

    add("town", "Town", "Pulling away, turns, traffic lights", {
        { 0, KV{ { "speed", 0 }, { "gear", "N" }, { "rpm", 800 } }, "Waiting at the kerb" },
        { 2, KV{ { "gear", "1" }, { "speed", 0 } }, "First gear" },
        { 5, KV{ { "speed", 14 } }, "Pulling away" },
        { 6, KV{ { "gear", "2" } }, "Second gear" },
        { 9, KV{ { "speed", 26 } }, "Pulling away" },
        { 10, KV{ { "gear", "3" } }, "Third gear" },
        { 14, KV{ { "speed", 30 } }, "Town road" },
        { 20, KV{ { "speed", 30 }, { "right", true } }, "Indicating right" },
        { 21.5, KV{ { "speed", 18 }, { "brake", true } }, "Braking for the turn" },
        { 22, KV{ { "speed", 12 }, { "gear", "2" }, { "steer", 200 }, { "brake", false } }, "Right turn" },
        { 25, KV{ { "speed", 20 }, { "steer", 0 }, { "right", false } }, "Right turn" },
        { 26, KV{ { "gear", "3" } }, "Town road" },
        { 30, KV{ { "speed", 30 } }, "Town road" },
        { 36, KV{ { "speed", 30 } }, "Town road" },
        { 38, KV{ { "speed", 12 }, { "gear", "2" }, { "brake", true } }, "Braking for the lights" },
        { 40, KV{ { "speed", 0 }, { "gear", "N" }, { "rpm", 800 } }, "Traffic lights" },
        { 46, KV{ { "speed", 0 }, { "rpm", 790 }, { "brake", false } }, "Waiting for green" },
        { 48, KV{ { "gear", "1" } }, "First gear" },
        { 51, KV{ { "speed", 15 } }, "Green, go" },
        { 52, KV{ { "gear", "2" } }, "Second gear" },
        { 55, KV{ { "speed", 28 }, { "gear", "3" } }, "Town road" },
        { 60, KV{ { "speed", 30 } }, "Town road" } });

    add("motorway", "Motorway", "Merging, cruise control, overtaking, exit", {
        { 0, KV{ { "speed", 45 }, { "gear", "4" } }, "Slip road" },
        { 3, KV{ { "right", true } }, "Merging" },
        { 6, KV{ { "speed", 62 }, { "gear", "5" }, { "right", false } }, "Merging" },
        { 10, KV{ { "speed", 70 }, { "gear", "6" } }, "Motorway, 70 mph" },
        { 18, KV{ { "speed", 70 }, { "cruise", true } }, "Cruise control on" },
        { 30, KV{ { "speed", 70 }, { "right", true }, { "cruise", false } }, "Overtaking" },
        { 32, KV{ { "speed", 76 }, { "right", false } }, "Overtaking" },
        { 40, KV{ { "speed", 80 } }, "Passing" },
        { 42, KV{ { "speed", 80 }, { "left", true } }, "Back in lane" },
        { 46, KV{ { "speed", 70 }, { "left", false }, { "cruise", true } }, "Cruising" },
        { 54, KV{ { "speed", 70 }, { "cruise", false }, { "left", true } }, "Exit" },
        { 58, KV{ { "speed", 50 }, { "gear", "5" }, { "left", false } }, "Slip road" },
        { 60, KV{ { "speed", 45 }, { "gear", "4" } }, "Slip road" } });

    // the S3 acceptance drive: every gauge swept to the top and back, no gear logic in the way
    add("sweep", "Redline sweep", "Rpm and speed swept to the top and back", {
        { 0, KV{ { "gear", "auto" }, { "rpm", 800 }, { "speed", 0 }, { "throttle", 0 } }, "Idle" },
        { 4, KV{ { "rpm", 7000 }, { "speed", 155 }, { "throttle", 100 } }, "Sweeping up to the redline" },
        { 6, KV{ { "rpm", 7000 }, { "speed", 155 }, { "throttle", 100 } }, "Holding at the top" },
        { 10, KV{ { "rpm", 800 }, { "speed", 0 }, { "throttle", 0 } }, "Back down" },
        { 12, KV{ { "rpm", 800 }, { "speed", 0 } }, "Idle" } });

    // the Test button next to Save: every part of the theme moved once in about 30 seconds
    add("test", "Test sweep", "Every gauge, lamp and look once, then a short drive with turns, braking and reverse (about a minute)", {
        { 0, KV{ { "gear", "auto" }, { "rpm", 800 }, { "speed", 0 }, { "throttle", 0 } }, "Rpm and speed to the top" },
        { 3, KV{ { "rpm", 7000 }, { "speed", 155 }, { "throttle", 100 } }, "Rpm and speed at the top" },
        { 4, KV{ { "rpm", 7000 }, { "speed", 155 }, { "throttle", 100 } }, "Rpm and speed back down" },
        { 7, KV{ { "rpm", 800 }, { "speed", 0 }, { "throttle", 0 }, { "coolant", 88 }, { "oil", 95 }, { "fuel", 62 }, { "volt", 14.1 }, { "boost", 0 } }, "Temperatures, fuel, battery and boost to the top" },
        { 10, KV{ { "coolant", 130 }, { "oil", 150 }, { "fuel", 100 }, { "volt", 15.5 }, { "boost", 1.8 } }, "Temperatures, fuel, battery and boost to the bottom" },
        { 13, KV{ { "coolant", 20 }, { "oil", 20 }, { "fuel", 5 }, { "volt", 11.0 }, { "boost", -0.9 } }, "Back to normal" },
        { 15, KV{ { "coolant", 88 }, { "oil", 95 }, { "fuel", 62 }, { "volt", 14.1 }, { "boost", 0 }, { "left", true } }, "Left indicator" },
        { 16, KV{ { "left", false }, { "right", true } }, "Right indicator" },
        { 17, KV{ { "right", false }, { "hazard", true } }, "Hazard lights" },
        { 18, KV{ { "hazard", false }, { "lowbeam", true }, { "high", true }, { "fog", true }, { "handbrake", true }, { "brake", true },
                  { "mil", true }, { "dscActive", true }, { "dscOff", true }, { "cruise", true }, { "doorD", true }, { "doorP", true } }, "Every lamp on" },
        { 21, KV{ { "lowbeam", false }, { "high", false }, { "fog", false }, { "handbrake", false }, { "brake", false }, { "mil", false },
                  { "dscActive", false }, { "dscOff", false }, { "cruise", false }, { "doorD", false }, { "doorP", false } }, "Lamps off" },
        { 22, KV{ { "sport", true } }, "Sport on" },
        { 24.5, KV{ { "sport", false } }, "Sport off" },
        { 25, KV{ { "dimmer", 0 } }, "Night colours" },
        { 25.1, KV{ { "dimmer", 160 }, { "lowbeam", true } }, "Night colours" },
        { 27.5, KV{ { "dimmer", 160 } }, "Day colours" },
        { 27.6, KV{ { "dimmer", 0 }, { "lowbeam", false } }, "Day colours" },
        // S3b: then a short drive: pull away, a left and a right turn with braking, a hard stop, reverse
        { 28, KV{ { "gear", "1" }, { "speed", 0 }, { "steer", 0 } }, "Pulling away" },
        { 31, KV{ { "speed", 25 }, { "gear", "2" } }, "Accelerating" },
        { 34, KV{ { "speed", 40 }, { "gear", "3" } }, "Accelerating" },
        { 36, KV{ { "speed", 40 }, { "left", true }, { "steer", 0 } }, "Indicating left" },
        { 37.5, KV{ { "speed", 22 }, { "gear", "2" }, { "brake", true }, { "steer", -150 } }, "Braking into a left turn" },
        { 39, KV{ { "speed", 20 }, { "brake", false }, { "steer", -330 } }, "Left turn" },
        { 41, KV{ { "speed", 30 }, { "steer", 0 }, { "left", false }, { "gear", "3" } }, "Out of the turn" },
        { 43, KV{ { "speed", 34 }, { "right", true } }, "Indicating right" },
        { 44.5, KV{ { "speed", 22 }, { "gear", "2" }, { "brake", true }, { "steer", 150 } }, "Braking into a right turn" },
        { 46, KV{ { "speed", 20 }, { "brake", false }, { "steer", 330 } }, "Right turn" },
        { 48, KV{ { "speed", 42 }, { "steer", 0 }, { "right", false }, { "gear", "3" } }, "Accelerating" },
        { 51, KV{ { "speed", 62 }, { "gear", "4" } }, "Accelerating" },
        { 52, KV{ { "speed", 62 }, { "brake", true } }, "Hard braking" },
        { 54.5, KV{ { "speed", 8 }, { "gear", "2" } }, "Hard braking" },
        { 55.5, KV{ { "speed", 0 }, { "gear", "N" }, { "rpm", 800 } }, "Stopped" },
        { 56.5, KV{ { "brake", false }, { "gear", "R" }, { "reverse", true }, { "pdc1", 120 }, { "pdc2", 100 }, { "pdc3", 105 }, { "pdc4", 130 } }, "Reverse with parking sensors" },
        { 60, KV{ { "speed", 2 }, { "steer", -220 }, { "pdc1", 45 }, { "pdc2", 30 }, { "pdc3", 32 }, { "pdc4", 55 } }, "Reversing" },
        { 62, KV{ { "speed", 0 }, { "steer", 0 }, { "pdc1", 28 }, { "pdc2", 22 }, { "pdc3", 23 }, { "pdc4", 35 } }, "Close to the wall" },
        { 63, KV{ { "gear", "N" }, { "reverse", false }, { "handbrake", true }, { "pdc1", 255 }, { "pdc2", 255 }, { "pdc3", 255 }, { "pdc4", 255 } }, "Done" } });

    add("pulls", "Redline pulls", "Full-throttle pulls through the gears", {
        { 0, KV{ { "speed", 0 }, { "gear", "1" } }, "Launch in first" },
        { 3.5, KV{ { "speed", 34 } }, "Pull to the redline" },
        { 3.6, KV{ { "gear", "2" }, { "speed", 34 } }, "Shift to second" },
        { 7.5, KV{ { "speed", 58 } }, "Pull to the redline" },
        { 7.6, KV{ { "gear", "3" }, { "speed", 58 } }, "Shift to third" },
        { 13, KV{ { "speed", 87 } }, "Pull to the redline" },
        { 13.1, KV{ { "gear", "4" }, { "speed", 87 } }, "Shift to fourth" },
        { 15, KV{ { "speed", 87 } }, "Lift off" },
        { 19, KV{ { "speed", 40 }, { "gear", "3" }, { "brake", true } }, "Braking" },
        { 22, KV{ { "speed", 20 }, { "gear", "2" }, { "brake", false } }, "Slowing" },
        { 24, KV{ { "speed", 0 }, { "gear", "N" }, { "rpm", 800 } }, "Stopped" } });

    add("sport", "Sport on and off", "Sport switched on mid-drive, then off", {
        { 0, KV{ { "speed", 40 }, { "gear", "4" }, { "sport", false } }, "Driving" },
        { 3, KV{ { "speed", 40 }, { "sport", true } }, "Sport on" },
        { 6, KV{ { "speed", 45 }, { "gear", "3" } }, "Sport, third gear" },
        { 9, KV{ { "speed", 60 } }, "Sport" },
        { 13, KV{ { "speed", 55 }, { "sport", false }, { "gear", "4" } }, "Sport off" },
        { 16, KV{ { "speed", 45 } }, "Driving" },
        { 20, KV{ { "speed", 40 } }, "Driving" } });

    add("reverse", "Reverse park", "Reverse with parking sensors closing in", {
        { 0, KV{ { "speed", 0 }, { "gear", "N" }, { "pdc1", 255 }, { "pdc2", 255 }, { "pdc3", 255 }, { "pdc4", 255 } }, "Car park" },
        { 2, KV{ { "gear", "R" }, { "reverse", true }, { "pdc1", 150 }, { "pdc2", 140 }, { "pdc3", 145 }, { "pdc4", 160 } }, "Reverse selected" },
        { 4, KV{ { "speed", 3 }, { "steer", -300 }, { "pdc1", 120 }, { "pdc2", 100 }, { "pdc3", 110 }, { "pdc4", 140 } }, "Reversing in" },
        { 10, KV{ { "speed", 2 }, { "steer", 0 }, { "pdc1", 60 }, { "pdc2", 45 }, { "pdc3", 48 }, { "pdc4", 70 } }, "Reversing in" },
        { 14, KV{ { "speed", 1 }, { "pdc1", 35 }, { "pdc2", 25 }, { "pdc3", 26 }, { "pdc4", 40 } }, "Close to the wall" },
        { 16, KV{ { "speed", 0 }, { "pdc1", 26 }, { "pdc2", 20 }, { "pdc3", 21 }, { "pdc4", 30 } }, "Stopped" },
        { 18, KV{ { "gear", "N" }, { "reverse", false }, { "handbrake", true }, { "pdc1", 255 }, { "pdc2", 255 }, { "pdc3", 255 }, { "pdc4", 255 } }, "Parked" },
        { 22, KV{ { "speed", 0 } }, "Parked" } });

    add("night", "Night drive", "Headlights on, screen dimmed, main beam", {
        { 0, KV{ { "speed", 50 }, { "gear", "5" }, { "lowbeam", true }, { "dimmer", 160 }, { "ext", 6 } }, "Night, dipped beam" },
        { 10, KV{ { "speed", 50 }, { "high", true } }, "Main beam on" },
        { 20, KV{ { "speed", 50 }, { "high", false } }, "Dipped for oncoming traffic" },
        { 25, KV{ { "speed", 50 }, { "left", true } }, "Indicating left" },
        { 28, KV{ { "speed", 30 }, { "gear", "3" }, { "left", false }, { "steer", 150 } }, "Left turn" },
        { 32, KV{ { "speed", 45 }, { "gear", "4" }, { "steer", 0 } }, "Night, dipped beam" },
        { 40, KV{ { "speed", 50 }, { "gear", "5" } }, "Night, dipped beam" } });

    // ---- the head unit's demo drive: a minute each of B road, motorway and a twisty road
    QList<Frame> demo;
    auto at = [&demo](double t, KV v, const QString &tag) { demo << Frame{ t, v, tag }; };
    at(0, KV{ { "speed", 0 }, { "gear", "1" }, { "lowbeam", true }, { "coolant", 88 }, { "oil", 96 }, { "steer", 0 } }, "B road: pulling away");
    at(4, KV{ { "speed", 24 }, { "gear", "2" } }, "B road: pulling away");
    at(8, KV{ { "speed", 42 }, { "gear", "3" } }, "B road");
    at(12, KV{ { "speed", 50 }, { "gear", "4" }, { "steer", 0 } }, "B road");
    at(15, KV{ { "speed", 52 }, { "steer", 70 } }, "B road: a long right bend");
    at(19, KV{ { "speed", 50 }, { "steer", 0 } }, "B road");
    at(22, KV{ { "speed", 55 }, { "steer", -90 } }, "B road: a left bend");
    at(25, KV{ { "speed", 54 }, { "steer", 0 } }, "B road");
    at(28, KV{ { "speed", 55 }, { "brake", true } }, "B road: braking for a junction");
    at(31, KV{ { "speed", 30 }, { "gear", "3" } }, "B road: braking for a junction");
    at(32, KV{ { "brake", false }, { "left", true }, { "steer", -40 } }, "B road: turning left");
    at(34, KV{ { "speed", 22 }, { "gear", "2" }, { "steer", -320 } }, "B road: turning left");
    at(36.5, KV{ { "speed", 28 }, { "steer", 0 }, { "left", false } }, "B road");
    at(40, KV{ { "speed", 45 }, { "gear", "3" } }, "B road: accelerating");
    at(44, KV{ { "speed", 58 }, { "gear", "4" }, { "steer", 50 } }, "B road");
    at(48, KV{ { "speed", 60 }, { "steer", -60 } }, "B road: an S bend");
    at(52, KV{ { "speed", 58 }, { "steer", 0 } }, "B road");
    at(56, KV{ { "speed", 50 }, { "right", true } }, "Indicating right for the motorway");
    // motorway
    at(60, KV{ { "speed", 48 }, { "right", false }, { "steer", 25 } }, "Motorway: slip road");
    at(64, KV{ { "speed", 62 }, { "gear", "5" }, { "steer", 0 } }, "Motorway: slip road");
    at(66, KV{ { "speed", 64 }, { "right", true }, { "steer", 15 } }, "Motorway: merging");
    at(69, KV{ { "speed", 70 }, { "gear", "6" }, { "right", false }, { "steer", 0 } }, "Motorway, 70 mph");
    at(78, KV{ { "speed", 70 }, { "cruise", true } }, "Motorway: cruise control");
    at(92, KV{ { "speed", 70 }, { "right", true }, { "cruise", false } }, "Motorway: overtaking");
    at(93.5, KV{ { "steer", 12 } }, "Motorway: overtaking");
    at(95, KV{ { "speed", 76 }, { "right", false }, { "steer", 0 } }, "Motorway: overtaking");
    at(102, KV{ { "speed", 78 } }, "Motorway: passing");
    at(104, KV{ { "left", true }, { "steer", -12 } }, "Motorway: back in lane");
    at(106, KV{ { "speed", 71 }, { "left", false }, { "steer", 0 } }, "Motorway");
    at(112, KV{ { "speed", 70 }, { "left", true } }, "Motorway: the exit");
    at(115, KV{ { "speed", 56 }, { "gear", "5" }, { "left", false }, { "steer", -20 }, { "brake", true } }, "Motorway: slip road");
    at(118, KV{ { "speed", 40 }, { "gear", "4" }, { "steer", 0 }, { "brake", false } }, "Slip road");
    // a twisty road: bend after bend, braking into each and back on the power out of it
    double t = 120;
    double dir = 1;
    int n = 0;
    while (t < 174) {
        const double sharp = (n % 3 == 2) ? 360 : (n % 2 ? 220 : 160);
        at(t, KV{ { "speed", 42 }, { "gear", "3" }, { "steer", 0 }, { "brake", false } }, "Twisty road");
        at(t + 1.4, KV{ { "speed", 30 }, { "brake", true } }, "Twisty road: braking into a bend");
        at(t + 2.3, KV{ { "speed", 26 }, { "gear", "2" }, { "brake", false }, { "steer", dir * sharp } },
           dir > 0 ? "Twisty road: right-hander" : "Twisty road: left-hander");
        at(t + 4.0, KV{ { "speed", 30 }, { "steer", dir * sharp * 0.6 } }, dir > 0 ? "Twisty road: right-hander" : "Twisty road: left-hander");
        at(t + 5.0, KV{ { "speed", 38 }, { "gear", "3" }, { "steer", 0 } }, "Twisty road: out of the bend");
        t += 6.0;
        dir = -dir;
        ++n;
    }
    at(174, KV{ { "speed", 30 }, { "gear", "3" }, { "brake", true }, { "steer", 0 } }, "Slowing down");
    at(177, KV{ { "speed", 6 }, { "gear", "1" } }, "Stopping");
    at(178.5, KV{ { "speed", 0 }, { "gear", "N" }, { "rpm", 800 } }, "Stopped");
    at(180, KV{ { "speed", 0 }, { "brake", false } }, "Demo over");
    add("demo", "Demo drive", "Three minutes: B road, motorway, twisty road", demo);
}

QVariantList DriveSim::scenarios() const
{
    QVariantList l;
    for (const Drive &d : m_drives)
        l << QVariantMap{ { "key", d.key }, { "name", d.name }, { "hint", d.hint }, { "length", d.length } };
    return l;
}

const DriveSim::Drive *DriveSim::drive(const QString &key) const
{
    for (const Drive &d : m_drives)
        if (d.key == key)
            return &d;
    return nullptr;
}

double DriveSim::rpmFor(double mph, int gear)
{
    if (gear < 1 || gear > 6)
        return 800;
    return qMax(800.0, mph * kMphToKmh * kRatios[gear - 1]);
}

// The values a drive gives at time t (seconds): key frames eased, switches stepped, rpm and throttle filled in.
QVariantMap DriveSim::sample(const QString &key, double t) const
{
    QVariantMap v = defaults();
    const Drive *d = drive(key);
    if (!d || d->frames.isEmpty())
        return v;
    QSet<QString> keys;
    for (const Frame &f : d->frames)
        for (auto it = f.v.cbegin(); it != f.v.cend(); ++it)
            keys.insert(it.key());

    auto valueAt = [d](const QString &k, double tt, bool *found) -> QVariant {
        const Frame *prev = nullptr, *next = nullptr;
        for (const Frame &f : d->frames) {
            if (!f.v.contains(k))
                continue;
            if (f.t <= tt) prev = &f;
            else if (!next) next = &f;
        }
        // before a value's first key frame: continuous values start at that first value, switches keep their default
        *found = prev || (next && kContinuous.contains(k));
        if (!prev && next) return next->v.value(k);
        if (!prev) return QVariant();
        if (!next || !kContinuous.contains(k)) return prev->v.value(k);
        const double a = ease((tt - prev->t) / qMax(1e-6, next->t - prev->t));
        return prev->v.value(k).toDouble() + (next->v.value(k).toDouble() - prev->v.value(k).toDouble()) * a;
    };
    for (const QString &k : std::as_const(keys)) {
        bool found = false;
        const QVariant x = valueAt(k, t, &found);
        if (found)
            v.insert(k, x);
    }
    // rpm: a numbered gear (or reverse) follows road speed; the engine is off below ignition "run"
    const QString g = v.value("gear").toString();
    const int ign = v.value("ign").toInt();
    if (ign < 2 && !keys.contains("rpm"))
        v.insert("rpm", ign == 3 ? 250.0 : 0.0);
    else if (g == QLatin1String("R"))
        v.insert("rpm", qMax(800.0, v.value("speed").toDouble() * kMphToKmh * kRatios[0] * 1.1));
    else if (g.size() == 1 && g[0].isDigit())
        v.insert("rpm", rpmFor(v.value("speed").toDouble(), g.toInt()));
    // throttle from how fast the speed rises, unless the drive gives it
    if (!keys.contains("throttle")) {
        bool f1 = false, f2 = false;
        const double s0 = valueAt("speed", qMax(0.0, t - 0.25), &f1).toDouble();
        const double s1 = valueAt("speed", t + 0.25, &f2).toDouble();
        const double dv = (s1 - s0) / 0.5;                          // mph per second
        const double spd = v.value("speed").toDouble();
        double thr = 0;
        if (dv > 0.3) thr = qMin(100.0, 15 + dv * 12);
        else if (dv > -0.3 && spd > 5) thr = 18;
        v.insert("throttle", ign == 2 ? thr : 0.0);
    }
    // OBD-II readings, made up from the drive where it gives none: load and airflow follow throttle and revs
    {
        const double rpm = v.value("rpm").toDouble(), thr = v.value("throttle").toDouble(), mph = v.value("speed").toDouble();
        const bool run = ign == 2;
        auto fill = [&v, &keys](const char *k, double x) { if (!keys.contains(QLatin1String(k))) v.insert(QLatin1String(k), x); };
        const double load = run ? qBound(0.0, 16 + thr * 0.72, 100.0) : 0;
        fill("load", load);
        fill("maf", run ? rpm / 1000.0 * (6 + load * 0.45) : 0);
        fill("iat", 22 + qMin(12.0, mph * 0.08) + 3 * qSin(t / 11));
        fill("timing", run ? qBound(-5.0, 8 + rpm / 400 - thr / 12, 45.0) : 0);
        fill("stft", run ? 2.5 * qSin(t * 1.7) + 1.2 * qSin(t * 4.3) : 0);
        fill("o2", run ? 0.45 + 0.38 * qSin(t * 6.1) : 0.1);
        fill("runtime", run ? 3 + t / 60.0 : 0);
        fill("fuelp", run ? 380 + thr * 0.4 : 0);
        // the European-standard extras: fuel rate from the airflow, lambda richer under full throttle, exhaust heat
        const double maf = v.value("maf").toDouble();
        fill("fuelrate", run ? maf / 14.7 / 745.0 * 3600.0 : 0);
        fill("lambdacmd", run ? (thr > 80 ? 0.86 : 1.0) : 1.0);
        fill("lambda", run ? (thr > 80 ? 0.87 : 1.0) + 0.02 * qSin(t * 5.3) : 1.0);
        fill("pedal", qBound(0.0, thr * 1.05, 100.0));
        fill("torque", run ? qBound(0.0, load * 0.9 + 4, 100.0) : 0);
        fill("milkm", 0);
        fill("cat", run ? 380 + rpm * 0.06 + thr * 1.5 : 60);
        fill("egt", run ? 320 + rpm * 0.07 + thr * 2.2 : 60);
        fill("dpfp", run ? 2 + rpm / 900.0 + thr * 0.05 : 0);
        fill("dpft", run ? 220 + thr * 2.5 + rpm * 0.02 : 40);
        fill("rail", run ? 300 + rpm * 0.18 + thr * 6 : 0);
        fill("egr", run ? qMax(0.0, 30 - thr * 0.5) : 0);
        fill("boostcmd", run ? qBound(-0.3, thr / 100.0 * 1.6 - 0.2, 1.8) : 0);
    }
    for (const Frame &f : d->frames)
        if (f.t <= t)
            v.insert("_tag", f.tag);
    return v;
}

// ---------------------------------------------------------------- controls
void DriveSim::setActive(bool on)
{
    if (on == m_active)
        return;
    m_active = on;
    m_vehicle->setExternalMuted(on);
    if (on) {
        m_lastTick = m_clock.elapsed();
        m_lastIbus = -100000;
        m_timer.start();
        tick();
    } else {
        m_timer.stop();
        m_playing = false;
        emit driveChanged();
    }
    emit activeChanged();
}

void DriveSim::startDemo()
{
    load(QStringLiteral("demo"));
    m_rate = 1;
    m_demo = true;
    m_vehicle->setDemo(true);
    play();
    qInfo("Demo drive: on");
}

void DriveSim::stopDemo()
{
    if (!m_demo)
        return;
    m_demo = false;
    m_vehicle->setDemo(false);
    setActive(false);
    reset();
    qInfo("Demo drive: off");
    emit driveChanged();
}

void DriveSim::setRate(double r)
{
    r = qBound(0.5, r, 4.0);
    if (qFuzzyCompare(r, m_rate))
        return;
    m_rate = r;
    emit driveChanged();
}

void DriveSim::set(const QString &key, const QVariant &value)
{
    if (!m_v.contains(key))
        return;
    if (m_playing) {
        m_playing = false;
        emit driveChanged();
    }
    m_v.insert(key, value);
    const QString g = m_v.value("gear").toString();
    if (key == QLatin1String("rpm") && g != QLatin1String("N"))
        m_v.insert("gear", QStringLiteral("auto"));             // rpm set by hand: the gear no longer drives it
    else if (key == QLatin1String("speed") && g.size() == 1 && g[0].isDigit())
        m_v.insert("rpm", rpmFor(value.toDouble(), g.toInt()));
    if (key == QLatin1String("reverse"))
        m_v.insert("gear", value.toBool() ? QStringLiteral("R") : QStringLiteral("N"));
    emit valuesChanged();
    if (m_active)
        sendCan();
}

void DriveSim::setGear(const QString &g)
{
    if (m_playing) {
        m_playing = false;
        emit driveChanged();
    }
    m_v.insert("gear", g);
    m_v.insert("reverse", g == QLatin1String("R"));
    if (g.size() == 1 && g[0].isDigit())
        m_v.insert("rpm", rpmFor(m_v.value("speed").toDouble(), g.toInt()));
    else if (g == QLatin1String("N") || g == QLatin1String("R"))
        m_v.insert("rpm", m_v.value("ign").toInt() == 2 ? 800.0 : 0.0);
    emit valuesChanged();
}

void DriveSim::reset()
{
    m_playing = false;
    m_scenario.clear();
    m_pos = m_length = 0;
    m_step.clear();
    m_v = defaults();
    emit driveChanged();
    emit positionChanged();
    emit valuesChanged();
}

void DriveSim::load(const QString &key)
{
    const Drive *d = drive(key);
    if (!d)
        return;
    m_scenario = key;
    m_length = d->length;
    m_playing = false;
    seek(0);
    emit driveChanged();
}

void DriveSim::play()
{
    if (m_scenario.isEmpty())
        return;
    if (m_pos >= m_length - 1e-3)
        seek(0);
    setActive(true);
    m_playing = true;
    m_lastTick = m_clock.elapsed();
    emit driveChanged();
}

void DriveSim::pause()
{
    if (!m_playing)
        return;
    m_playing = false;
    emit driveChanged();
}

void DriveSim::seek(double seconds)
{
    if (m_scenario.isEmpty())
        return;
    m_pos = qBound(0.0, seconds, m_length);
    apply(sample(m_scenario, m_pos));
    emit positionChanged();
}

void DriveSim::apply(const QVariantMap &v)
{
    m_step = v.value("_tag").toString();
    QVariantMap c = v;
    c.remove("_tag");
    m_v = c;
    emit valuesChanged();
}

QStringList DriveSim::wheelButtons() const
{
    return { "Vol +", "Vol -", "Next", "Prev", "R/T", "Voice", "Phone" };
}

void DriveSim::wheelButton(const QString &name)
{
    if (!m_active)
        setActive(true);
    // the same telegrams sim/fdc2_sim.py sends (press, then release 150 ms later where the key has one)
    struct B { const char *n; quint8 dst; QByteArray press, release; };
    const B list[] = {
        { "Vol +", RAD, QByteArray("\x32\x11", 2), QByteArray() },
        { "Vol -", RAD, QByteArray("\x32\x10", 2), QByteArray() },
        { "Next", RAD, QByteArray("\x3B\x01", 2), QByteArray("\x3B\x21", 2) },
        { "Prev", RAD, QByteArray("\x3B\x08", 2), QByteArray("\x3B\x28", 2) },
        { "R/T", RAD, QByteArray("\x3A\x01", 2), QByteArray() },
        { "Voice", TEL, QByteArray("\x3B\x80", 2), QByteArray("\x3B\xA0", 2) },
        { "Phone", TEL, QByteArray("\x3B\x40", 2), QByteArray("\x3B\x60", 2) },
    };
    for (const B &b : list) {
        if (name != QLatin1String(b.n))
            continue;
        sendTelegram(MFL, b.dst, b.press);
        if (!b.release.isEmpty()) {
            const quint8 dst = b.dst;
            const QByteArray rel = b.release;
            QTimer::singleShot(150, this, [this, dst, rel] { sendTelegram(MFL, dst, rel); });
        }
    }
}

void DriveSim::mockCarPlay(bool on)
{
    if (on) m_projection->simulate(QStringLiteral("carplay"));
    else m_projection->disconnectNow();
}

bool DriveSim::carPlayOn() const { return m_projection->state() != QLatin1String("idle"); }

// ---------------------------------------------------------------- feeding the car data
void DriveSim::tick()
{
    const qint64 now = m_clock.elapsed();
    const double dt = qBound(0.0, (now - m_lastTick) / 1000.0, 0.5);
    m_lastTick = now;
    if (m_playing) {
        m_pos += dt * m_rate;
        if (m_pos >= m_length) {
            m_pos = m_length;
            m_playing = false;
            emit driveChanged();
        }
        apply(sample(m_scenario, m_pos));
        emit positionChanged();
        if (!m_playing && m_demo) {       // the demo drive is over: back to the car's own data
            stopDemo();
            return;
        }
    }
    // g-force, as a phone in the car would feel it: sideways from speed and steering, forward from the change in speed
    if (dt > 0) {
        const double mph = m_v.value("speed").toDouble(), ms = mph * 0.44704;
        const double delta = qDegreesToRadians(m_v.value("steer").toDouble() / 14.0);
        const double lat = qBound(-1.2, ms * ms * qTan(delta) / 2.5 / 9.81, 1.2);
        const double lon = qBound(-1.2, (mph - m_lastMph) * 0.44704 / dt / 9.81, 1.2);
        m_lastMph = mph;
        m_gLat += (lat - m_gLat) * 0.2;
        m_gLong += (lon - m_gLong) * 0.2;
    }
    sendCan();
    if (now - m_lastIbus >= 250) {                    // the I-Bus repeats its state; 250 ms keeps lamps responsive
        m_lastIbus = now;
        sendIbus();
    }
}

void DriveSim::sendCan()
{
    if (!m_active)
        return;
    const QVariantMap &s = m_v;
    auto num = [&s](const char *k) { return s.value(QLatin1String(k)).toDouble(); };
    auto flag = [&s](const char *k) { return s.value(QLatin1String(k)).toBool(); };
    const double kmh = num("speed") * kMphToKmh;
    const int thr = clampi(num("throttle") * 2.55, 0, 255);
    QByteArray f(8, 0);

    // 0x316 DME1: rpm = ((B3*256)+B2)/6.4, throttle in B1
    const int raw = clampi(num("rpm") * 6.4, 0, 0xFFFF);
    f.fill(0);
    f[0] = char(s.value("ign").toInt() >= 2 ? 0x01 : 0x00); f[1] = char(thr); f[2] = char(raw & 0xFF); f[3] = char(raw >> 8); f[4] = char(thr);
    m_vehicle->injectFrame(0x316, f);
    // 0x329 DME2: coolant = B1*0.75 - 48
    f.fill(0);
    f[1] = char(clampi((num("coolant") + 48) / 0.75, 0, 255)); f[2] = char(0xB0); f[3] = char(flag("cruise") ? 0x08 : 0); f[5] = char(thr);
    m_vehicle->injectFrame(0x329, f);
    // 0x545 DME4: MIL, cruise, overheat, consumption, oil = B3-48, sport (B4 0x08, simulator-defined)
    f.fill(0);
    f[0] = char((flag("mil") ? 0x02 : 0) | (flag("cruise") ? 0x08 : 0) | (num("coolant") > 115 ? 0x10 : 0));
    const int cons = clampi(num("throttle") * 8, 0, 0xFFFF);
    f[1] = char(cons & 0xFF); f[2] = char(cons >> 8);
    f[3] = char(clampi(num("oil") + 48, 0, 255));
    if (flag("sport")) f[4] = char(0x08);
    m_vehicle->injectFrame(0x545, f);
    // 0x153 ASC1/DSC: speed = (((B2&0x0F)*256)+B1)*0.0625 km/h
    f.fill(0);
    const int sp = clampi(kmh / 0.0625, 0, 0xFFF);
    f[0] = char((flag("dscOff") ? 0x10 : 0) | (flag("dscActive") ? 0x02 : 0)); f[1] = char(sp & 0xFF); f[2] = char((sp >> 8) & 0x0F);
    m_vehicle->injectFrame(0x153, f);
    // 0x1F0 wheel speeds (keeps the watchdog happy), 0x1F5 steering angle, 0x1F8 brake switch
    f.fill(0);
    for (int i = 0; i < 4; ++i) { f[i * 2] = char(sp & 0xFF); f[i * 2 + 1] = char(sp >> 8); }
    m_vehicle->injectFrame(0x1F0, f);
    f.fill(0);
    const qint16 st = qint16(qBound(-32768.0, num("steer") * 10, 32767.0));
    f[0] = char(st & 0xFF); f[1] = char((st >> 8) & 0xFF);
    m_vehicle->injectFrame(0x1F5, f);
    f.fill(0);
    f[0] = char(flag("brake") ? 0x01 : 0);
    m_vehicle->injectFrame(0x1F8, f);
    // the OBD-II only readings, and the g-force a phone would feel
    for (const char *k : kObdKeys)
        m_vehicle->injectObd(QLatin1String(k), num(k));
    m_vehicle->injectMotion(num("steer"), m_gLat, m_gLong);
    // 0x6A0 add-on boost sensor (project-defined): signed millibar above outside air
    f.fill(0);
    const qint16 mb = qint16(qBound(-1000.0, num("boost") * 1000, 3000.0));
    f[0] = char(mb & 0xFF); f[1] = char((mb >> 8) & 0xFF);
    m_vehicle->injectFrame(0x6A0, f);
}

void DriveSim::sendTelegram(quint8 src, quint8 dst, const QByteArray &data)
{
    QByteArray t;
    t.append(char(src));
    t.append(char(data.size() + 2));
    t.append(char(dst));
    t.append(data);
    quint8 x = 0;
    for (char c : std::as_const(t))
        x ^= quint8(c);
    t.append(char(x));
    m_vehicle->injectTelegram(t);
}

void DriveSim::sendIbus()
{
    const QVariantMap &s = m_v;
    auto num = [&s](const char *k) { return s.value(QLatin1String(k)).toDouble(); };
    auto flag = [&s](const char *k) { return s.value(QLatin1String(k)).toBool(); };
    auto bytes = [](std::initializer_list<int> l) { QByteArray b; for (int x : l) b.append(char(x & 0xFF)); return b; };
    const int ignCode[4] = { 0x00, 0x01, 0x03, 0x07 };
    const bool rev = flag("reverse");
    sendTelegram(IKE, GLO, bytes({ 0x11, ignCode[qBound(0, s.value("ign").toInt(), 3)] }));
    sendTelegram(IKE, GLO, bytes({ 0x13, flag("handbrake") ? 1 : 0, rev ? 1 : 0 }));
    sendTelegram(IKE, GLO, bytes({ 0x19, clampi(num("ext"), -127, 127), clampi(num("coolant"), 0, 255) }));
    sendTelegram(IKE, GLO, bytes({ 0xA0, clampi(num("fuel"), 0, 100) }));                 // SIM fuel %
    sendTelegram(IKE, GLO, bytes({ 0xA1, clampi(num("volt") * 10, 0, 255) }));            // SIM volts x10
    const bool hz = flag("hazard");
    const int lamps = (flag("lowbeam") ? 0x02 : 0) | (flag("high") ? 0x04 : 0) | (flag("fog") ? 0x08 : 0)
                      | ((flag("left") || hz) ? 0x20 : 0) | ((flag("right") || hz) ? 0x40 : 0);
    sendTelegram(LSZ, GLO, bytes({ 0x5B, lamps, 0, 0 }));
    sendTelegram(LSZ, GLO, bytes({ 0x5C, clampi(num("dimmer"), 0, 255), 0 }));
    const int doors = (flag("doorD") ? 0x01 : 0) | (flag("doorP") ? 0x02 : 0) | (flag("locked") ? 0x40 : 0);
    sendTelegram(GM5, GLO, bytes({ 0x7A, doors, 0 }));
    sendTelegram(GM5, GLO, bytes({ 0x7D, qBound(0, s.value("top").toInt(), 3) }));        // SIM soft top
    sendTelegram(GM5, GLO, bytes({ 0x7C, 0, 0 }));                                       // SIM windows (still)
    if (rev)
        sendTelegram(PDC, IKE, bytes({ 0x07, clampi(num("pdc1"), 0, 255), clampi(num("pdc2"), 0, 255),
                                       clampi(num("pdc3"), 0, 255), clampi(num("pdc4"), 0, 255) }));
    const QTime now = QTime::currentTime();
    sendTelegram(IKE, GLO, bytes({ 0x1F, 0x00, now.hour(), now.minute() }));
    // trip computer texts, as the simulator makes them
    const double kmh = num("speed") * kMphToKmh;
    sendTelegram(IKE, GLO, bytes({ 0x24, 0x0A, 0x00 }) + QString::asprintf("%5.1f", kmh * 0.62).toLatin1());
    sendTelegram(IKE, GLO, bytes({ 0x24, 0x06, 0x00 }) + QString::asprintf("%4.1f", qBound(0.0, num("throttle") / 3 + 4, 99.0)).toLatin1());
    sendTelegram(IKE, GLO, bytes({ 0x24, 0x08, 0x00 }) + QString::asprintf("%4d", int(num("fuel") * 4.5)).toLatin1());
}
