#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""BMW E85 Z4 PT-CAN + I/K-Bus simulator (Phase 2, now with AUTO DRIVE).

Sends PT-CAN frames to a SocketCAN interface (default vcan0) and I-Bus
telegrams (9600 8E1, XOR checksum) to a PTY (default /tmp/ibus_sim).
Also reads telegrams coming back from the head unit and shows them in the log.

Run:   python3 ~/FDC2-data/fdc2_sim.py
Test:  python3 ~/FDC2-data/fdc2_sim.py --selftest      (no GUI, no hardware needed)

AUTO DRIVE: flip the switch in the top-right corner (or press F2) and the
simulator drives itself - cold start, gears, indicators, turns, motorway
cruise, sport mode, reversing with PDC, parking, shut-down - using the same
CAN / I-Bus messages you would otherwise make by hand. Pick a scenario from
the drop-down. While it runs, the sliders it controls (speed, RPM, throttle,
temperatures, fuel, volts, steering) are greyed out; everything else (lights,
doors, sport, DSC, ...) stays yours - tick one and it just stays ticked until
the drive script changes it. Switch AUTO DRIVE off to take over by hand again.

NOTE: CAN IDs and the scaling formulas for 0x316/0x329/0x153 follow the project
spec. Bit positions inside 0x545 and the extra telegrams marked "SIM" below are
simulator-defined; the Phase 3 head-unit decoder will use the same constants.
"""
import os, sys, time, struct, socket, queue, threading, select, argparse, math, random

try:                                   # GUI libraries are optional (--selftest runs without them)
    import tkinter as tk
    from tkinter import ttk
    import tkinter.font as tkfont
except ImportError:
    tk = ttk = tkfont = None

# ---------------------------------------------------------------- CAN encoders
SPORT_BYTE, SPORT_BIT = 4, 0x08          # 0x545 sport-mode flag (simulator-defined)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def can_316(s):      # DME1: RPM = ((B3*256)+B2)/6.4
    raw = clamp(int(s["rpm"] * 6.4), 0, 0xFFFF)
    thr = clamp(int(s["throttle"] * 2.55), 0, 255)
    run = 0x01 if s["ign"] >= 2 else 0x00
    return 0x316, bytes([run, thr, raw & 0xFF, raw >> 8, thr, 0, 0, 0])


def can_329(s):      # DME2: coolant = B1*0.75 - 48
    cool = clamp(int((s["coolant"] + 48) / 0.75), 0, 255)
    cruise = 0x08 if s["cruise"] else 0x00
    return 0x329, bytes([0x00, cool, 0xB0, cruise, 0, clamp(int(s["throttle"] * 2.55), 0, 255), 0, 0])


def can_545(s):      # DME4: MIL, cruise, overheat, consumption, oil temp, sport
    b = bytearray(8)
    b[0] = (0x02 if s["mil"] else 0) | (0x08 if s["cruise"] else 0) | (0x10 if s["coolant"] > 115 else 0)
    cons = clamp(int(s["throttle"] * 8), 0, 0xFFFF)
    b[1], b[2] = cons & 0xFF, cons >> 8
    b[3] = clamp(int(s["oil"] + 48), 0, 255)
    if s["sport"]:
        b[SPORT_BYTE] |= SPORT_BIT
    return 0x545, bytes(b)


def kmh(s):
    return s["speed_mph"] * 1.609344


def can_153(s):      # ASC1/DSC: speed = (((B2&0x0F)*256)+B1)*0.0625
    raw = clamp(int(kmh(s) / 0.0625), 0, 0xFFF)
    b0 = (0x10 if s["dsc_off"] else 0) | (0x02 if s["dsc_active"] else 0)
    return 0x153, bytes([b0, raw & 0xFF, (raw >> 8) & 0x0F, 0, 0, 0, 0, 0])


def can_1f0(s):      # four wheel speeds, 12-bit little-endian, 0.0625 km/h
    raw = clamp(int(kmh(s) / 0.0625), 0, 0xFFF)
    return 0x1F0, struct.pack("<4H", raw, raw, raw, raw)


def can_1f5(s):      # steering angle, 0.1 deg, signed 16-bit
    return 0x1F5, struct.pack("<hxxxxxx", int(s["steer"] * 10))


def can_1f8(s):      # brake pedal switch
    return 0x1F8, bytes([0x01 if s["brake"] else 0, 0, 0, 0, 0, 0, 0, 0])


CAN_FAST = (can_316, can_153, can_1f0, can_1f5, can_1f8)   # every 50 ms
CAN_SLOW = (can_329, can_545)                               # every 100 ms

# ---------------------------------------------------------------- I-Bus encoders
IKE, GM5, LSZ, PDC, MFL = 0x80, 0x00, 0xD0, 0x60, 0x50
GLO, RAD, TEL, BRD = 0xBF, 0x68, 0xC8, 0xFF


def tele(src, dst, data):
    body = bytes([src, len(data) + 2, dst]) + bytes(data)
    x = 0
    for b in body:
        x ^= b
    return body + bytes([x])


def parse_stream(buf):
    """Yield valid telegrams from a bytearray, consuming it."""
    out = []
    while len(buf) >= 4:
        total = buf[1] + 2
        if buf[1] < 2 or total > 64:
            del buf[0]
            continue
        if len(buf) < total:
            break
        pkt = bytes(buf[:total])
        x = 0
        for b in pkt[:-1]:
            x ^= b
        if x == pkt[-1]:
            out.append(pkt)
            del buf[:total]
        else:
            del buf[0]
    return out


def ibus_state(s):
    t = []
    ign = {0: 0x00, 1: 0x01, 2: 0x03, 3: 0x07}[s["ign"]]
    t.append(tele(IKE, GLO, [0x11, ign]))
    t.append(tele(IKE, GLO, [0x13, 0x01 if s["handbrake"] else 0x00, 0x01 if s["reverse"] else 0x00]))
    t.append(tele(IKE, GLO, [0x19, clamp(int(s["ext"]), -127, 127) & 0xFF, clamp(int(s["coolant"]), 0, 255)]))
    t.append(tele(IKE, GLO, [0xA0, clamp(int(s["fuel"]), 0, 100)]))                       # SIM fuel %
    t.append(tele(IKE, GLO, [0xA1, clamp(int(s["volt"] * 10), 0, 255)]))                  # SIM volts x10
    lamps = ((0x02 if s["lowbeam"] else 0) | (0x04 if s["high"] else 0) | (0x08 if s["fog"] else 0)
             | (0x20 if (s["left"] or s["hazard"]) else 0) | (0x40 if (s["right"] or s["hazard"]) else 0))
    t.append(tele(LSZ, GLO, [0x5B, lamps, 0x00, 0x00]))
    t.append(tele(LSZ, GLO, [0x5C, clamp(int(s["dimmer"]), 0, 255), 0x00]))
    doors = (0x01 if s["door_d"] else 0) | (0x02 if s["door_p"] else 0) | (0x40 if s["locked"] else 0)
    t.append(tele(GM5, GLO, [0x7A, doors, 0x00]))
    t.append(tele(GM5, GLO, [0x7D, s["top"]]))                                             # SIM 0 closed 1 open 2 opening 3 closing
    t.append(tele(GM5, GLO, [0x7C, s["win_d"], s["win_p"]]))                               # SIM 0 stop 1 up 2 down
    d = [clamp(int(s["pdc%d" % i]), 0, 255) for i in range(1, 5)]
    if s["reverse"]:
        t.append(tele(PDC, IKE, [0x07] + d))
    t.append(tele(IKE, GLO, [0x24, 0x0A, 0x00] + list(("%5.1f" % (kmh(s) * 0.62)).encode())))  # OBC avg speed text
    t.append(tele(IKE, GLO, [0x24, 0x06, 0x00] + list(("%4.1f" % clamp(s["throttle"] / 3 + 4, 0, 99)).encode())))  # OBC consumption
    t.append(tele(IKE, GLO, [0x24, 0x08, 0x00] + list(("%4d" % int(s["fuel"] * 4.5)).encode())))  # OBC range (miles)
    return t


def ibus_time(hh, mm):
    return tele(IKE, GLO, [0x1F, 0x00, hh, mm])


MFL_BUTTONS = {   # name: (dst, press, release)
    "Vol +": (RAD, [0x32, 0x11], None),
    "Vol -": (RAD, [0x32, 0x10], None),
    "Next": (RAD, [0x3B, 0x01], [0x3B, 0x21]),
    "Prev": (RAD, [0x3B, 0x08], [0x3B, 0x28]),
    "R/T": (RAD, [0x3A, 0x01], None),
    "Voice": (TEL, [0x3B, 0x80], [0x3B, 0xA0]),
    "Phone": (TEL, [0x3B, 0x40], [0x3B, 0x60]),
}

DEFAULTS = dict(speed_mph=0, rpm=0, coolant=20, oil=20, fuel=60, volt=12.4, ext=15, dimmer=0,
                pdc1=255, pdc2=255, pdc3=255, pdc4=255, steer=0, throttle=0,
                ign=0, left=0, right=0, hazard=0, high=0, fog=0, lowbeam=0, sport=0, dsc_off=0,
                dsc_active=0, handbrake=0, reverse=0, brake=0, mil=0, cruise=0, door_d=0, door_p=0,
                locked=0, win_d=0, win_p=0, top=0)



# ---------------------------------------------------------------- auto-drive engine
# A small pretend car: 6-speed manual, M54B25-ish power, warm-up curve, fuel use.
# It only works on a plain dict of simulator values, so it can be tested without
# any GUI:  AutoDrive().start(state, scenario) then .step(dt, state) -> changes.
MPH = 0.44704                                        # metres per second in 1 mph
GEAR_RATIOS = (4.35, 2.50, 1.67, 1.23, 1.00, 0.82)   # approximate Getrag 6-speed
GEAR_REV, FINAL_DRIVE, TYRE_RADIUS = 3.75, 3.46, 0.316
IDLE_RPM, REV_LIMIT = 750, 6500

# values the engine rewrites every tick (their sliders are greyed out while it runs)
AUTO_CONTINUOUS = ("speed_mph", "rpm", "throttle", "coolant", "oil", "fuel", "volt", "steer")
# switches / flags it only touches when its script says so (you can still override them)
FLAG_KEYS = ("left", "right", "hazard", "brake", "reverse", "handbrake", "cruise", "sport",
             "dsc_active", "ign", "door_d", "locked", "pdc1", "pdc2", "pdc3", "pdc4")


def rpm_in_gear(v, gear):
    ratio = GEAR_REV if gear == "R" else GEAR_RATIOS[gear - 1]
    return v / (2 * math.pi * TYRE_RADIUS) * 60 * ratio * FINAL_DRIVE


def est_gear(rpm, mph, reverse=False):
    """Best-guess gear label from RPM and speed (used for the display in manual mode)."""
    if reverse:
        return "R"
    if mph < 1.0:
        return "N"
    v = mph * MPH
    return str(min(range(1, 7), key=lambda g: abs(rpm_in_gear(v, g) - rpm)))


def S(to, hold=0.0, **kw):
    """One step of a drive script: reach `to` mph, then hold that for `hold` seconds.
    Optional: ind='L'/'R'/'H', turn=deg (one smooth turn during the hold),
    weave=(deg, seconds) (S-bends), cruise=0/1, sport=0/1, reverse=True, pdc=[4 cm],
    dsc=True, acc=m/s2, dec=m/s2, kp=eagerness, act=[('top',1)...], cmd={...}, tag='name'."""
    return dict(to=to, hold=hold, **kw)


CITY = [
    S(0, 2.0, tag="Idle at the kerb", cmd=dict(handbrake=0)),
    S(28, 3.0, tag="Pulling away", act=[("win_d", 2)]),
    S(12, 3.5, ind="R", turn=-300, tag="Right turn"),
    S(30, 5.0, tag="Town road"),
    S(0, 4.0, tag="Traffic lights"),
    S(30, 4.0, tag="Green - go", acc=2.4),
    S(14, 4.5, ind="L", turn=300, tag="Left turn"),
    S(32, 5.0, tag="Main road"),
    S(18, 5.0, turn=-200, tag="Roundabout"),
    S(26, 2.0, ind="L", turn=60, tag="Roundabout exit"),
    S(30, 4.0, tag="Town road"),
    S(0, 2.5, tag="Stopping"),
]
MOTORWAY = [
    S(45, 1.0, tag="Slip road", cmd=dict(handbrake=0), acc=2.8),
    S(70, 2.5, ind="R", weave=(18, 5), acc=2.8, tag="Merging"),
    S(70, 14.0, cruise=1, act=[("top", 1)], tag="Cruise control on, roof down"),
    S(80, 3.0, ind="R", weave=(22, 6), cruise=0, tag="Overtaking"),
    S(80, 7.0, tag="Passing"),
    S(70, 3.5, ind="L", weave=(22, 6), cruise=1, tag="Back in lane"),
    S(70, 10.0, tag="Cruising"),
    S(50, 3.0, ind="L", cruise=0, act=[("top", 0)], tag="Exit, roof up"),
    S(28, 4.0, ind="L", turn=90, tag="Slip road bend"),
    S(0, 2.5, tag="Stopping"),
]
SPIRITED = [
    S(0, 1.0, sport=1, cmd=dict(handbrake=0), tag="Sport mode on"),
    S(55, 0.5, acc=4.2, kp=1.6, tag="Launch"),
    S(70, 5.0, weave=(140, 7), dsc=True, acc=4.0, dec=5.0, tag="Sweeping bends"),
    S(25, 4.0, turn=420, dec=5.5, tag="Hairpin"),
    S(60, 3.5, weave=(120, 5), acc=4.2, kp=1.6, tag="Climb out"),
    S(85, 4.0, weave=(90, 8), dsc=True, acc=4.0, tag="Fast bend"),
    S(30, 2.0, dec=6.0, tag="Brake zone"),
    S(0, 2.0, sport=0, tag="Cool down"),
]
PARKING = [
    S(0, 2.0, cmd=dict(handbrake=0), tag="Car park"),
    S(8, 3.0, ind="L", turn=240, tag="Looking for a space"),
    S(0, 2.0, tag="Found one"),
    S(2, 5.5, reverse=True, pdc=[35, 25, 26, 40], turn=-300, acc=0.8, tag="Reversing in (PDC)"),
    S(0, 2.5, reverse=True, pdc=[26, 20, 21, 30], tag="Close to the wall"),
    S(0, 2.5, cmd=dict(handbrake=1), tag="Parked"),
]
SCENARIOS = {
    "Full journey: start, drive, park, off": dict(route=CITY + MOTORWAY + PARKING, shutdown=True),
    "City driving": dict(route=CITY),
    "Motorway": dict(route=MOTORWAY),
    "Spirited B-road (Sport)": dict(route=SPIRITED),
    "Parking + PDC": dict(route=PARKING),
}
DEFAULT_SCENARIO = next(iter(SCENARIOS))

# (seconds, changes, message) - the key-in / key-out choreography
STARTUP = [
    (0.0, dict(ign=0, locked=1, handbrake=1, door_d=0, brake=0), "Parked and locked"),
    (0.8, dict(locked=0), "Unlocking"),
    (1.6, dict(door_d=1), "Driver door open"),
    (3.2, dict(door_d=0), "Door closed"),
    (4.0, dict(ign=1), "Ignition ACC (KL_R)"),
    (5.2, dict(ign=3), "Cranking (KL_50)"),
    (6.6, dict(ign=2), "Engine running (KL_15)"),
    (8.2, dict(brake=1), "Foot on the brake"),
    (9.2, dict(handbrake=0), "Handbrake off"),
    (10.2, dict(brake=0), "Ready to drive"),
]
SHUTDOWN = [
    (0.0, dict(handbrake=1, brake=1), "Stopped, handbrake on"),
    (1.0, dict(brake=0), None),
    (1.5, dict(ign=1), "Engine off (ACC)"),
    (2.8, dict(ign=0), "Ignition off"),
    (3.6, dict(door_d=1), "Driver door open"),
    (5.0, dict(door_d=0), "Door closed"),
    (5.6, dict(locked=1), "Car locked"),
    (7.0, dict(), "Parked up"),
]


class AutoDrive:
    def __init__(self, seed=7):
        self.rng = random.Random(seed)
        self.active = False
        self.name, self.phase, self.msg = "", "route", ""
        self.st, self.route, self.scen = None, [], {}
        self.si, self.pt, self.t = 0, 0.0, 0.0
        self.events, self.ei = [], 0
        self.v = self.rpm = self.thr = self.steer = 0.0
        self.coolant, self.oil, self.fuel, self.volt = 20.0, 20.0, 60.0, 12.4
        self.pdc = [255.0] * 4
        self.gear, self.shift_t, self.since_shift = 1, 0.0, 9.0
        self.run_t, self.was_fire = 99.0, False
        self.last, self.cmd, self.mode = {}, {}, {}
        self.reached, self.step_t, self.hold_t = False, 0.0, 0.0
        self.notes, self.actions = [], []

    # ---- control
    def start(self, s, name):
        self.name, self.scen = name, SCENARIOS[name]
        self.route = self.scen["route"]
        self.active = True
        self.v = s["speed_mph"] * MPH
        self.rpm, self.thr, self.steer = float(s["rpm"]), float(s["throttle"]), float(s["steer"])
        self.coolant, self.oil, self.fuel, self.volt = (float(s[k]) for k in ("coolant", "oil", "fuel", "volt"))
        self.pdc = [float(s["pdc%d" % i]) for i in range(1, 5)]
        self.last = {k: s[k] for k in FLAG_KEYS}
        self.cmd, self.mode = {}, {}
        g0 = est_gear(s["rpm"], s["speed_mph"])
        self.gear = int(g0) if g0.isdigit() else 1
        self.shift_t, self.since_shift = 0.0, 9.0
        self.was_fire = s["ign"] == 2
        self.run_t = 99.0
        self.notes, self.actions = [], []
        self._begin("route" if s["ign"] >= 2 else "startup")

    def stop(self):
        self.active = False

    # ---- phases and steps
    def _begin(self, phase):
        self.phase, self.pt, self.ei = phase, 0.0, 0
        self.cmd.pop("ign", None)
        if phase == "startup":
            self.events = STARTUP
            if self.fuel < 15:
                self.fuel = 85.0
                self.notes.append("Filled up the tank")
        elif phase == "shutdown":
            self.events = SHUTDOWN
        else:
            self.events, self.si = [], 0
            self._enter_step()

    def _enter_step(self):
        st = self.st = self.route[self.si]
        self.reached, self.step_t, self.hold_t = False, 0.0, 0.0
        for k in ("cruise", "sport"):
            if k in st:
                self.mode[k] = int(st[k])
        self.cmd.update(st.get("cmd", {}))
        self.actions.extend(st.get("act", ()))
        self.msg = st.get("tag", "")
        self.notes.append("%s -> %d mph" % (self.msg or "Driving", st["to"]))

    def _next_step(self):
        self.si += 1
        if self.si >= len(self.route):
            if self.scen.get("shutdown"):
                self._begin("shutdown")
                return
            self.si = 0
        self._enter_step()

    # ---- read-outs for the GUI
    @property
    def gear_label(self):
        if self.st is not None and self.phase == "route" and self.st.get("reverse"):
            return "R"
        if self.v < 0.3 and self.thr < 5:
            return "N"
        return str(self.gear)

    @property
    def status(self):
        if self.phase == "route" and self.st:
            return "%s  -  target %d mph" % (self.st.get("tag", "Driving"), self.st["to"])
        return "%s  -  %s" % ("Start-up" if self.phase == "startup" else "Shut-down", self.msg or "...")

    @property
    def detail(self):
        if self.phase == "route":
            return "%s   |   step %d of %d" % (self.name, self.si + 1, len(self.route))
        return self.name

    @property
    def progress(self):
        if self.phase == "route":
            return 100.0 * (self.si + (1 if self.reached else 0)) / max(1, len(self.route))
        last = self.events[-1][0] if self.events else 1.0
        return 100.0 * min(1.0, self.pt / (last + 0.3))

    # ---- one tick
    def step(self, dt, s):
        dt = max(0.0, min(dt, 0.5))
        self.notes, self.actions = [], []
        self.t += dt
        self.pt += dt

        # scripted events (key in / key out)
        while self.ei < len(self.events) and self.events[self.ei][0] <= self.pt:
            _, upd, msg = self.events[self.ei]
            self.ei += 1
            self.cmd.update(upd)
            if msg:
                self.msg = msg
                self.notes.append(msg)
        if self.events and self.ei >= len(self.events) and self.pt >= self.events[-1][0] + 0.3:
            self._begin("route" if self.phase == "startup" else "startup")

        st = self.st if self.phase == "route" else None
        ign = self.cmd.get("ign", s["ign"])
        firing = ign == 2
        rev = bool(st and st.get("reverse"))
        sport = bool(self.mode.get("sport") or s["sport"])

        # ---- longitudinal
        v = self.v
        coast = 0.2 + 0.0006 * v * v
        amax = 1.0 if rev else max(0.6, 4.4 * (1 - v / 62.0) + 0.4)
        thr_cmd, brake_dec = 0.0, 0.0
        if st and firing:
            tgt = st["to"] * MPH
            kp = st.get("kp", 1.2 if sport else 0.8)
            a_des = max(-st.get("dec", 2.5), min(st.get("acc", 2.0), kp * (tgt - v)))
            if tgt == 0 and v < 0.5:
                a_des = -coast
            if a_des > -coast:
                thr_cmd = max(0.0, min(100.0, 100.0 * (a_des + coast) / (amax + coast)))
            else:
                brake_dec = -a_des - coast
            tol = max(0.5, min(1.5, 0.08 * st["to"])) * MPH
            if not self.reached and (abs(v - tgt) < tol or self.step_t > st.get("max", 40.0)):
                self.reached = True
            self.step_t += dt
            if self.reached:
                self.hold_t += dt
        elif not firing:
            brake_dec = 0.8 if v > 0 else 0.0          # nobody pushing: it just rolls to a stop

        rate = 320.0 if thr_cmd > self.thr else 450.0   # %/s throttle slew
        self.thr += max(-rate * dt, min(rate * dt, thr_cmd - self.thr))
        if not firing:
            self.thr = 0.0

        self._shift(dt, firing, rev, sport)
        clutch = self.shift_t > 0
        if firing and not clutch:
            a = self.thr / 100.0 * (amax + coast) - coast - brake_dec
        else:
            a = -coast - brake_dec
        self.v = max(0.0, v + a * dt)
        if st and st["to"] == 0 and self.v < 0.2:
            self.v = 0.0

        # ---- steering, indicators, DSC, PDC
        steer_t, amp = 0.0, 0.0
        if st and firing and self.reached and st["hold"] > 0:
            if "turn" in st:
                p = max(0.0, min(1.0, self.hold_t / st["hold"]))
                steer_t = st["turn"] * math.sin(math.pi * p)
            elif "weave" in st:
                amp, per = st["weave"]
                steer_t = amp * math.sin(2 * math.pi * self.hold_t / per)
        self.steer += max(-450 * dt, min(450 * dt, steer_t - self.steer))
        ind = st.get("ind") if st else None
        dsc = int(bool(st and st.get("dsc") and self.v > 8 and amp and abs(self.steer) > 0.8 * amp))

        if rev and st.get("pdc"):
            for i in range(4):
                self.pdc[i] += max(-40 * dt, min(40 * dt, st["pdc"][i] - self.pdc[i]))
        elif not rev:
            self.pdc = [255.0] * 4

        stopped_at_lights = bool(st and firing and st["to"] == 0 and self.v < 0.5 and not s["handbrake"]
                                 and not self.cmd.get("handbrake"))
        brake_on = brake_dec > 0.3 or stopped_at_lights or bool(self.cmd.get("brake"))

        # ---- engine speed
        self._rpm(dt, ign)
        rpm_out = self.rpm + (self.rng.uniform(-9, 9) if firing else 0.0)

        # ---- temperatures, fuel, battery
        ext = float(s["ext"])
        if ign >= 2:
            c_t = 89.0 + self.thr * 0.05 + (2.0 if self.v < 2 and self.coolant > 88 else 0.0)
            self.coolant += (c_t - self.coolant) * (1 - math.exp(-dt / 50.0))
            o_t = 96.0 + self.thr * 0.25 + self.rpm / 400.0
            self.oil += (o_t - self.oil) * (1 - math.exp(-dt / 80.0))
        else:
            self.coolant += (ext - self.coolant) * (1 - math.exp(-dt / 900.0))
            self.oil += (ext - self.oil) * (1 - math.exp(-dt / 900.0))
        if firing:
            self.fuel = max(3.0, self.fuel - dt * (0.006 + 0.0002 * self.thr + (0.003 if self.rpm > 3000 else 0.0)))
        if ign == 3:
            v_t = 10.5 + 0.2 * math.sin(self.t * 31)
        elif firing:
            v_t = 14.2 - (0.5 if self.rpm < 1000 else 0.0) + 0.06 * math.sin(self.t * 1.3)
        else:
            v_t = 12.2 if ign == 1 else 12.4
        self.volt += (v_t - self.volt) * (1 - math.exp(-dt / 0.3))

        # ---- build the answer: continuous values always, flags only when they change
        out = dict(speed_mph=round(self.v / MPH, 1), rpm=int(max(0.0, rpm_out)),
                   throttle=round(0.0 if clutch else self.thr, 1),
                   coolant=round(self.coolant, 1), oil=round(self.oil, 1), fuel=round(self.fuel, 1),
                   volt=round(self.volt, 2), steer=round(self.steer, 1))
        want = dict(left=int(ind == "L"), right=int(ind == "R"), hazard=int(ind == "H"),
                    brake=int(brake_on), reverse=int(rev), dsc_active=dsc)
        want.update((k, val) for k, val in self.cmd.items() if k != "brake")   # brake pedal is worked out above
        want.update(self.mode)
        for i in range(4):
            want["pdc%d" % (i + 1)] = int(self.pdc[i])
        for k, val in want.items():
            if self.last.get(k) != val:
                out[k] = val
                self.last[k] = val

        if st is not None and self.reached and self.hold_t >= st["hold"]:
            self._next_step()
        return out, list(self.actions), list(self.notes)

    # ---- gearbox and engine speed
    def _shift(self, dt, firing, rev, sport):
        self.shift_t = max(0.0, self.shift_t - dt)
        self.since_shift += dt
        if rev:
            self.gear = "R"
            return
        if self.gear == "R":
            self.gear = 1
        if not firing:
            return
        if self.v < 1.5:
            self.gear = 1
            return
        if self.shift_t > 0 or self.since_shift < 0.9:
            return
        g, r = self.gear, rpm_in_gear(self.v, self.gear)
        up = min(6200.0, 2300 + self.thr * 34 + (700 if sport else 0))
        down = 1500 + self.thr * 6 + (600 if sport else 0)
        new = g
        if r > up and g < 6 and rpm_in_gear(self.v, g + 1) > down + 250:
            new = g + 1
        elif r < down and g > 1 and rpm_in_gear(self.v, g - 1) < min(5600.0, up - 300):
            new = g - 1
        if new != g:
            self.gear, self.shift_t, self.since_shift = new, 0.4, 0.0

    def _rpm(self, dt, ign):
        if ign == 3:
            tgt, tau = 230 + 25 * math.sin(self.t * 38), 0.18
        elif ign == 2:
            if not self.was_fire:
                self.was_fire, self.run_t = True, 0.0
            self.run_t += dt
            base = IDLE_RPM + max(0.0, 60 - self.coolant) * 8 + 650 * math.exp(-self.run_t / 1.4)
            if self.v > 0.3:
                tgt = max(base, rpm_in_gear(self.v, self.gear))
                if (self.gear in (1, "R")) and self.v < 4:          # clutch slipping on take-off
                    tgt = max(tgt, base + self.thr * 35)
            else:
                tgt = base + self.thr * 40
            tgt, tau = min(tgt, REV_LIMIT + 100), 0.09
        else:
            self.was_fire = False
            tgt, tau = 0.0, 0.35
        self.rpm = max(0.0, self.rpm + (tgt - self.rpm) * (1 - math.exp(-dt / tau)))


# ---------------------------------------------------------------- self test
def selftest():
    assert tele(0x50, 0x68, [0x3B, 0x01]) == bytes([0x50, 0x04, 0x68, 0x3B, 0x01, 0x06])
    s = dict(DEFAULTS, rpm=3000, speed_mph=60, coolant=90, throttle=40, sport=1)
    _, d = can_316(s); assert abs(((d[3] * 256 + d[2]) / 6.4) - 3000) < 0.2
    _, d = can_329(s); assert abs(d[1] * 0.75 - 48 - 90) < 0.8
    _, d = can_153(s); assert abs((((d[2] & 0x0F) * 256 + d[1]) * 0.0625) - 96.56) < 0.1
    _, d = can_545(s); assert d[SPORT_BYTE] & SPORT_BIT
    buf = bytearray(b"\xff" + b"".join(ibus_state(dict(s, reverse=1))))
    pk = parse_stream(buf)
    assert len(pk) == len(ibus_state(dict(s, reverse=1))) and not buf, (len(pk), buf)
    print("selftest OK:", len(pk), "telegrams, checksums valid; CAN scaling round-trips")
    selftest_auto()


def selftest_auto():
    """Run every auto-drive scenario with no GUI and check the numbers make sense."""
    for name, scen in SCENARIOS.items():
        auto, s = AutoDrive(seed=1), dict(DEFAULTS)
        auto.start(s, name)
        limit = 420.0 if scen.get("shutdown") else 200.0
        t, dt = 0.0, 0.05
        phases, gears, shifts, prev_gear, top, rpm_top = set(), set(), 0, None, 0.0, 0.0
        ign_seen, restarts, prev_phase = set(), 0, None
        while t < limit:
            ups, acts, notes = auto.step(dt, s)
            s.update(ups)
            t += dt
            phases.add(auto.phase)
            if prev_phase == "shutdown" and auto.phase == "startup":
                restarts += 1
            prev_phase = auto.phase
            ign_seen.add(s["ign"])
            g = auto.gear_label
            if prev_gear is not None and g != prev_gear and g.isdigit() and prev_gear.isdigit():
                shifts += 1
            prev_gear = g
            gears.add(g)
            top, rpm_top = max(top, s["speed_mph"]), max(rpm_top, s["rpm"])
            assert 0 <= s["speed_mph"] <= 155, (name, t, s["speed_mph"])
            assert 0 <= s["rpm"] <= 7000, (name, t, s["rpm"])
            assert 0 <= s["throttle"] <= 100 and 0 <= s["fuel"] <= 100, (name, t)
            assert 9 <= s["volt"] <= 15 and 20 <= s["coolant"] <= 115 and 20 <= s["oil"] <= 150, (name, t, s)
            assert abs(s["steer"]) <= 540, (name, t, s["steer"])
            for f in CAN_FAST + CAN_SLOW:          # every encoder must accept the values
                f(s)
            buf = bytearray(b"".join(ibus_state(s)))
            assert len(parse_stream(buf)) >= 12 and not buf, (name, t)
        assert "route" in phases, name
        if scen.get("shutdown"):
            assert phases == {"startup", "route", "shutdown"} and restarts >= 1, (name, phases, restarts)
            assert ign_seen == {0, 1, 2, 3}, ign_seen
        assert shifts >= 3 or name == "Parking + PDC", (name, shifts)
        print("  auto %-40s top %5.1f mph  peak %4d rpm  gear changes %3d  sim %3ds" %
              (name, top, rpm_top, shifts, t))
    print("auto-drive selftest OK")


# ---------------------------------------------------------------- I/O
class Bus:
    def __init__(self, can_if, port):
        self.can = None
        self.fd = None
        self.rx = queue.Queue()
        self.errors = []
        try:
            self.can = socket.socket(socket.AF_CAN, socket.SOCK_RAW, socket.CAN_RAW)
            self.can.bind((can_if,))
        except Exception as e:
            self.errors.append("CAN %s: %s (run ~/FDC2-data/scripts/sim-up.sh first)" % (can_if, e))
        try:
            self.fd = os.open(port, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
            try:
                import termios
                a = termios.tcgetattr(self.fd)
                a[2] = (a[2] & ~(termios.CSIZE | termios.CSTOPB | termios.PARODD)) | termios.CS8 | termios.PARENB | termios.CREAD | termios.CLOCAL
                a[4] = a[5] = termios.B9600
                termios.tcsetattr(self.fd, termios.TCSANOW, a)
            except Exception:
                pass
            threading.Thread(target=self._reader, daemon=True).start()
        except Exception as e:
            self.errors.append("Serial %s: %s (run ~/FDC2-data/scripts/sim-up.sh first)" % (port, e))

    def send_can(self, cid, data):
        if self.can:
            try:
                self.can.send(struct.pack("=IB3x8s", cid, len(data), data.ljust(8, b"\0")))
            except OSError:
                pass

    def send_ibus(self, pkt):
        if self.fd is not None:
            try:
                os.write(self.fd, pkt)
            except (BlockingIOError, OSError):
                pass

    def _reader(self):
        buf = bytearray()
        while True:
            r, _, _ = select.select([self.fd], [], [], 0.5)
            if r:
                try:
                    buf += os.read(self.fd, 256)
                except OSError:
                    time.sleep(0.2)
                    continue
                for p in parse_stream(buf):
                    self.rx.put(p)



# ---------------------------------------------------------------- GUI
BG, PANEL, PANEL2, EDGE = "#0b0e13", "#131822", "#1c2331", "#2a3347"
TXT, DIM = "#e8ebf2", "#8791a5"
AMBER, BLUE, GREEN, RED, CYAN = "#ff6b00", "#38a0ff", "#34d399", "#ff453a", "#22d3ee"

_Canvas = tk.Canvas if tk else object


def pick_font(root, names, fallback):
    try:
        have = set(tkfont.families(root))
    except Exception:
        have = set()
    return next((n for n in names if n in have), fallback)


class Switch(_Canvas):
    """A big sliding on/off switch (used for AUTO DRIVE)."""
    W, H = 74, 38

    def __init__(self, master, command=None, bg=PANEL, on_color=GREEN, **kw):
        super().__init__(master, width=self.W, height=self.H, bg=bg, highlightthickness=0, cursor="hand2", **kw)
        self.command, self.on, self.pos, self.on_color = command, False, 0.0, on_color
        self.l = self.create_oval(2, 2, 36, 36, width=0, outline="")
        self.r = self.create_oval(38, 2, 72, 36, width=0, outline="")
        self.m = self.create_rectangle(19, 2, 55, 37, width=0, outline="")
        self.k = self.create_oval(6, 6, 32, 32, fill="#f4f6fa", outline="")
        self._paint()
        self.bind("<Button-1>", lambda e: self.toggle())

    def _paint(self):
        col = self.on_color if self.pos > 0.5 else EDGE
        for item in (self.l, self.r, self.m):
            self.itemconfig(item, fill=col)
        x = 6 + 36 * self.pos
        self.coords(self.k, x, 6, x + 26, 32)

    def _anim(self):
        tgt = 1.0 if self.on else 0.0
        self.pos += (tgt - self.pos) * 0.5
        if abs(tgt - self.pos) < 0.03:
            self.pos = tgt
        self._paint()
        if self.pos != tgt:
            self.after(16, self._anim)

    def set(self, on, notify=False):
        self.on = bool(on)
        self._anim()
        if notify and self.command:
            self.command(self.on)

    def toggle(self):
        self.set(not self.on, notify=True)


def run_gui(args):
    if tk is None:
        raise SystemExit("Tkinter is missing. In the Ubuntu window run:  sudo apt install python3-tk")

    bus = Bus(args.can, args.port)
    root = tk.Tk()
    root.title("BMW E85 PT-CAN + I/K-Bus Simulator")
    root.configure(bg=BG)
    F = pick_font(root, ("Segoe UI", "Ubuntu", "DejaVu Sans", "Helvetica"), "TkDefaultFont")
    M = pick_font(root, ("DejaVu Sans Mono", "Consolas", "Ubuntu Mono", "Courier New"), "TkFixedFont")

    # ---- look and feel
    st = ttk.Style(root)
    st.theme_use("clam")
    st.configure(".", background=BG, foreground=TXT, fieldbackground=PANEL2, bordercolor=EDGE,
                 lightcolor=PANEL2, darkcolor=PANEL2, troughcolor=PANEL2, font=(F, 10))
    st.configure("TFrame", background=BG)
    st.configure("Card.TFrame", background=PANEL)
    st.configure("TLabel", background=PANEL, foreground=TXT)
    st.configure("Dim.TLabel", background=PANEL, foreground=DIM, font=(F, 9))
    st.configure("TLabelframe", background=PANEL, bordercolor=EDGE, relief="solid", borderwidth=1)
    st.configure("TLabelframe.Label", background=PANEL, foreground=AMBER, font=(F, 9, "bold"))
    st.configure("TButton", background=PANEL2, foreground=TXT, borderwidth=0, padding=(10, 6), focuscolor=PANEL2)
    st.map("TButton", background=[("pressed", AMBER), ("active", EDGE)], foreground=[("pressed", "#000000")])
    st.configure("TNotebook", background=BG, borderwidth=0, tabmargins=(0, 0, 0, 0))
    st.configure("TNotebook.Tab", background=PANEL2, foreground=DIM, padding=(16, 7), borderwidth=0, font=(F, 10, "bold"))
    st.map("TNotebook.Tab", background=[("selected", PANEL)], foreground=[("selected", AMBER)])
    st.configure("TCombobox", fieldbackground=PANEL2, background=PANEL2, foreground=TXT, arrowcolor=TXT,
                 selectbackground=PANEL2, selectforeground=TXT, borderwidth=0, padding=4)
    st.map("TCombobox", fieldbackground=[("readonly", PANEL2)], foreground=[("readonly", TXT)])
    st.configure("TSpinbox", fieldbackground=PANEL2, background=PANEL2, foreground=TXT, arrowcolor=TXT, borderwidth=0)
    st.configure("Horizontal.TProgressbar", troughcolor=PANEL2, background=AMBER, bordercolor=PANEL,
                 lightcolor=AMBER, darkcolor=AMBER, thickness=8)
    root.option_add("*TCombobox*Listbox.background", PANEL2)
    root.option_add("*TCombobox*Listbox.foreground", TXT)
    root.option_add("*TCombobox*Listbox.selectBackground", AMBER)
    root.option_add("*TCombobox*Listbox.selectForeground", "#000000")

    def toolstyle(name, sel, sel_fg="#0b0e13"):
        st.configure(name, background=PANEL2, foreground=TXT, padding=(10, 6), relief="flat", borderwidth=0,
                     anchor="center", font=(F, 9))
        st.map(name, background=[("disabled", PANEL), ("selected", sel), ("active", EDGE)],
               foreground=[("disabled", DIM), ("selected", sel_fg)])

    toolstyle("Seg.Toolbutton", AMBER)
    toolstyle("Chip.Toolbutton", BLUE, "#ffffff")
    toolstyle("Fault.Toolbutton", RED, "#ffffff")

    # ---- variables
    v = {}
    for k, d in DEFAULTS.items():
        v[k] = tk.DoubleVar(value=d) if isinstance(d, float) or k in SLIDER_KEYS else tk.IntVar(value=d)
    pause_can, pause_ibus = tk.IntVar(), tk.IntVar()
    auto_on = tk.IntVar(value=0)
    auto = AutoDrive()
    scen_var = tk.StringVar(value=DEFAULT_SCENARIO)
    mult_var = tk.StringVar(value="1x")
    status_var, detail_var, prog_var = tk.StringVar(), tk.StringVar(), tk.DoubleVar(value=0.0)
    log = None

    def say(msg):
        tag = ("tx" if msg.startswith("TX") else "rx" if msg.startswith("RX") else
               "warn" if msg.startswith("WARNING") else "auto" if msg.startswith("AUTO") else "info")
        log.insert("end", time.strftime("%H:%M:%S ") + "", "dim", msg + "\n", tag)
        if int(log.index("end-1c").split(".")[0]) > 500:
            log.delete("1.0", "101.0")
        log.see("end")

    # ---- header bar
    hdr = ttk.Frame(root, style="Card.TFrame", padding=(16, 10))
    hdr.grid(row=0, column=0, columnspan=2, sticky="ew")
    tk.Label(hdr, text="FDC2", fg=AMBER, bg=PANEL, font=(F, 22, "bold")).grid(row=0, column=0, rowspan=2, padx=(0, 10))
    tk.Label(hdr, text="PT-CAN + I/K-BUS SIMULATOR", fg=TXT, bg=PANEL, font=(F, 11, "bold")).grid(row=0, column=1, sticky="w")
    tk.Label(hdr, text="BMW Z4 2.5i  ·  M54B25", fg=DIM, bg=PANEL, font=(F, 8)).grid(row=1, column=1, sticky="w")

    ig = ttk.Frame(hdr, style="Card.TFrame")
    ig.grid(row=0, column=2, rowspan=2, padx=30)
    tk.Label(ig, text="IGNITION", fg=DIM, bg=PANEL, font=(F, 8, "bold")).grid(row=0, column=0, columnspan=4, sticky="w")
    ign_buttons = []
    for i, n in enumerate(("OFF", "ACC", "RUN", "START")):
        b = ttk.Radiobutton(ig, text=n, value=i, variable=v["ign"], style="Seg.Toolbutton", width=7)
        b.grid(row=1, column=i, padx=1)
        ign_buttons.append(b)

    hdr.columnconfigure(3, weight=1)
    leds = ttk.Frame(hdr, style="Card.TFrame")
    leds.grid(row=0, column=3, rowspan=2, sticky="e", padx=20)
    led_can = tk.Label(leds, text="● CAN " + args.can, fg=DIM, bg=PANEL, font=(F, 9, "bold"))
    led_can.grid(row=0, column=0, sticky="w")
    led_ibus = tk.Label(leds, text="● I-BUS", fg=DIM, bg=PANEL, font=(F, 9, "bold"))
    led_ibus.grid(row=1, column=0, sticky="w")
    fps_lbl = tk.Label(leds, text="", fg=DIM, bg=PANEL, font=(M, 8))
    fps_lbl.grid(row=0, column=1, rowspan=2, padx=(12, 0))

    auto_box = ttk.Frame(hdr, style="Card.TFrame")
    auto_box.grid(row=0, column=4, rowspan=2)
    tk.Label(auto_box, text="AUTO DRIVE", fg=TXT, bg=PANEL, font=(F, 12, "bold")).grid(row=0, column=0, padx=(0, 10), sticky="e")
    tk.Label(auto_box, text="press F2", fg=DIM, bg=PANEL, font=(F, 8)).grid(row=1, column=0, padx=(0, 10), sticky="e")
    sw = Switch(auto_box, bg=PANEL)
    sw.grid(row=0, column=1, rowspan=2)

    # ---- left column: cluster, auto-drive card, log
    left = ttk.Frame(root, style="TFrame")
    left.grid(row=1, column=0, sticky="n", padx=(12, 6), pady=10)
    right = ttk.Frame(root, style="TFrame")
    right.grid(row=1, column=1, sticky="n", padx=(6, 12), pady=10)

    ac = ttk.LabelFrame(left, text="AUTO-DRIVE", padding=(10, 6))
    ac.pack(fill="x")
    ttk.Label(ac, text="Scenario").grid(row=0, column=0, sticky="w")
    scen_cb = ttk.Combobox(ac, textvariable=scen_var, values=list(SCENARIOS), state="readonly", width=38)
    scen_cb.grid(row=0, column=1, padx=8, sticky="w")
    ttk.Label(ac, text="Sim speed").grid(row=0, column=2, padx=(16, 0))
    mult_cb = ttk.Combobox(ac, textvariable=mult_var, values=("1x", "2x", "4x"), state="readonly", width=4)
    mult_cb.grid(row=0, column=3, padx=8)
    tk.Label(ac, textvariable=status_var, fg=TXT, bg=PANEL, font=(F, 12, "bold"), anchor="w").grid(
        row=1, column=0, columnspan=4, sticky="ew", pady=(8, 0))
    tk.Label(ac, textvariable=detail_var, fg=DIM, bg=PANEL, font=(F, 9), anchor="w").grid(
        row=2, column=0, columnspan=4, sticky="ew")
    ttk.Progressbar(ac, variable=prog_var, maximum=100, style="Horizontal.TProgressbar").grid(
        row=3, column=0, columnspan=4, sticky="ew", pady=(6, 0))
    ac.columnconfigure(1, weight=1)

    sending_var = tk.StringVar()
    tk.Label(left, textvariable=sending_var, fg=CYAN, bg=PANEL, font=(M, 10, "bold"), anchor="w", padx=10, pady=6).pack(
        fill="x", pady=(8, 0))

    log = tk.Text(left, height=16, width=78, bg="#080b10", fg=TXT, bd=0, highlightthickness=1,
                  highlightbackground=EDGE, font=(M, 9), wrap="none", insertbackground=TXT)
    log.pack(fill="x", pady=(8, 0))
    for tag, col in (("dim", DIM), ("tx", CYAN), ("rx", GREEN), ("warn", AMBER), ("auto", "#c4a0ff"), ("info", TXT)):
        log.tag_configure(tag, foreground=col)

    # ---- right column: tabs
    nb = ttk.Notebook(right)
    nb.pack()
    tab_sl = ttk.Frame(nb, style="Card.TFrame", padding=8)
    tab_sw = ttk.Frame(nb, style="Card.TFrame", padding=8)
    tab_bd = ttk.Frame(nb, style="Card.TFrame", padding=8)
    nb.add(tab_sl, text="Sliders")
    nb.add(tab_sw, text="Switches")
    nb.add(tab_bd, text="Body & bus")

    scales = {}
    for i, (key, label, lo, hi, res) in enumerate(SLIDERS):
        sc = tk.Scale(tab_sl, variable=v[key], from_=lo, to=hi, resolution=res, orient="horizontal", length=225,
                      label=label, showvalue=True, bg=PANEL, fg=TXT, troughcolor=EDGE, highlightthickness=0, bd=0,
                      sliderrelief="flat", activebackground=AMBER, font=(F, 9))
        sc.grid(row=i // 2, column=i % 2, padx=6, pady=2)
        scales[key] = sc

    toggle_widgets = []
    for i, (key, label) in enumerate(TOGGLES):
        w = ttk.Checkbutton(tab_sw, text=label, variable=v[key], style="Chip.Toolbutton")
        w.grid(row=i // 3, column=i % 3, sticky="ew", padx=3, pady=3)
        toggle_widgets.append(w)
    for c in range(3):
        tab_sw.columnconfigure(c, weight=1, uniform="chips")

    wf = ttk.LabelFrame(tab_bd, text="WINDOWS / SOFT-TOP", padding=6)
    wf.pack(fill="x", pady=(0, 6))

    def win(key, val):
        v[key].set(val)
        root.after(1500, lambda: v[key].set(0))

    def top(target):
        v["top"].set(2 if target else 3)
        root.after(3000, lambda: v["top"].set(1 if target else 0))

    for i, (key, nm) in enumerate((("win_d", "Driver"), ("win_p", "Passenger"))):
        ttk.Label(wf, text=nm, width=10).grid(row=i, column=0, sticky="w")
        ttk.Button(wf, text="▲ Up", command=lambda k=key: win(k, 1)).grid(row=i, column=1, padx=3, pady=2)
        ttk.Button(wf, text="▼ Down", command=lambda k=key: win(k, 2)).grid(row=i, column=2, padx=3, pady=2)
    ttk.Label(wf, text="Soft-top", width=10).grid(row=2, column=0, sticky="w")
    ttk.Button(wf, text="Open", command=lambda: top(1)).grid(row=2, column=1, padx=3, pady=2)
    ttk.Button(wf, text="Close", command=lambda: top(0)).grid(row=2, column=2, padx=3, pady=2)

    mf = ttk.LabelFrame(tab_bd, text="MFL STEERING WHEEL", padding=6)
    mf.pack(fill="x", pady=6)

    def mfl(name):
        dst, press, rel = MFL_BUTTONS[name]
        bus.send_ibus(tele(MFL, dst, press))
        say("TX MFL " + name)
        if rel:
            root.after(150, lambda: bus.send_ibus(tele(MFL, dst, rel)))

    for i, n in enumerate(MFL_BUTTONS):
        ttk.Button(mf, text=n, width=6, command=lambda n=n: mfl(n)).grid(row=i // 4, column=i % 4, padx=2, pady=2)

    tf = ttk.LabelFrame(tab_bd, text="IKE CLOCK SYNC", padding=6)
    tf.pack(fill="x", pady=6)
    hh, mm = tk.IntVar(value=time.localtime().tm_hour), tk.IntVar(value=time.localtime().tm_min)
    ttk.Spinbox(tf, from_=0, to=23, width=3, textvariable=hh, format="%02.0f").grid(row=0, column=0)
    ttk.Label(tf, text=":").grid(row=0, column=1)
    ttk.Spinbox(tf, from_=0, to=59, width=3, textvariable=mm, format="%02.0f").grid(row=0, column=2)

    def send_time():
        bus.send_ibus(ibus_time(hh.get(), mm.get()))
        say("TX IKE time %02d:%02d" % (hh.get(), mm.get()))

    ttk.Button(tf, text="Send time", command=send_time).grid(row=0, column=3, padx=8)

    cf = ttk.LabelFrame(tab_bd, text="FAULT INJECTION", padding=6)
    cf.pack(fill="x", pady=6)
    ttk.Checkbutton(cf, text="Pause CAN (test 500 ms timeout)", variable=pause_can, style="Fault.Toolbutton").pack(fill="x", pady=2)
    ttk.Checkbutton(cf, text="Pause I-Bus", variable=pause_ibus, style="Fault.Toolbutton").pack(fill="x", pady=2)

    for e in bus.errors:
        say("WARNING " + e)
    say("CAN=%s  I-Bus=%s  (head unit should read /tmp/ibus_head)" % (args.can, args.port))
    say("Tip: flip AUTO DRIVE (top right, or F2) and the car drives itself.")

    # ---- auto-drive control
    def mult():
        try:
            return float(mult_var.get().rstrip("x"))
        except ValueError:
            return 1.0

    def lock(on):
        for k in AUTO_CONTINUOUS:
            scales[k].configure(state="disabled" if on else "normal", troughcolor="#161c28" if on else EDGE)

    def snap():
        return {k: x.get() for k, x in v.items()}

    def on_auto(on):
        auto_on.set(1 if on else 0)
        if on:
            auto.start(snap(), scen_var.get())
            lock(True)
            say("AUTO drive ON - " + scen_var.get())
        else:
            auto.stop()
            lock(False)
            status_var.set("Manual control - flip AUTO DRIVE to let the car drive itself")
            detail_var.set("")
            prog_var.set(0.0)
            say("AUTO drive OFF - the sliders are yours again")

    def on_scenario(_=None):
        if auto_on.get():
            auto.start(snap(), scen_var.get())
            say("AUTO scenario -> " + scen_var.get())

    sw.command = on_auto
    scen_cb.bind("<<ComboboxSelected>>", on_scenario)
    root.bind("<F2>", lambda e: sw.toggle())
    status_var.set("Manual control - flip AUTO DRIVE to let the car drive itself")

    def do_action(a):
        key, val = a
        if key == "top":
            top(val)
        else:
            win(key, val)
        say("AUTO %s %s" % (key, val))

    # ---- bus traffic
    state = {"n": 0, "last": None, "lt": 0.0, "t": time.monotonic(), "frames": 0, "rate_t": time.monotonic()}

    def on_rx(p):
        say("RX " + p.hex(" "))
        if p[2] == IKE and p[3] == 0x1D:          # head unit asks for the time
            send_time()
        elif p[2] == GM5 and p[3] == 0x7D and len(p) > 5:   # SIM: top command 1 open / 0 close
            top(1 if p[4] else 0)
        elif p[2] == GM5 and p[3] == 0x7C and len(p) > 6:   # SIM: window cmd [side,dir]
            win("win_d" if p[4] == 1 else "win_p", p[5])

    SKIP = {"rpm", "speed_mph", "throttle", "steer", "brake", "dsc_off", "dsc_active", "sport", "mil", "cruise", "oil"}

    def tick():
        now = time.monotonic()
        dt = max(0.0, min(0.25, now - state["t"]))
        state["t"] = now
        state["n"] += 1
        s = snap()

        if auto_on.get():
            ups, acts, notes = auto.step(dt * mult(), s)
            for k, val in ups.items():
                v[k].set(val)
                s[k] = val
            for a in acts:
                do_action(a)
            for n in notes:
                say("AUTO " + n)
            status_var.set(auto.status)
            detail_var.set(auto.detail)
            prog_var.set(auto.progress)

        if not pause_can.get():
            for f in CAN_FAST:
                bus.send_can(*f(s))
                state["frames"] += 1
            if state["n"] % 2 == 0:
                for f in CAN_SLOW:
                    bus.send_can(*f(s))
                    state["frames"] += 1
        if not pause_ibus.get():
            # only the values that actually appear in the telegrams, rounded the way they are sent,
            # so slowly drifting numbers (coolant, battery) don't make us resend everything every tick
            key = tuple((k, int(s[k] * 10) if k == "volt" else int(s[k])) for k in sorted(s) if k not in SKIP)
            if key != state["last"] or now - state["lt"] > 1.0:
                for p in ibus_state(s):
                    bus.send_ibus(p)
                    state["frames"] += 1
                state["last"], state["lt"] = key, now
        try:
            while True:
                on_rx(bus.rx.get_nowait())
        except queue.Empty:
            pass

        # ---- dashboard + status lights
        gear = auto.gear_label if auto_on.get() else est_gear(s["rpm"], s["speed_mph"], s["reverse"])
        sending_var.set("SENDING  %3d mph   %4d rpm   gear %s   thr %3d%%   cool %d\u00b0C   fuel %d%%   %.1f V" % (
            round(s["speed_mph"]), round(s["rpm"]), gear, round(s["throttle"]), round(s["coolant"]),
            round(s["fuel"]), s["volt"]))
        led_can.configure(fg=DIM if not bus.can else (AMBER if pause_can.get() else GREEN))
        led_ibus.configure(fg=DIM if bus.fd is None else (AMBER if pause_ibus.get() else GREEN))
        if now - state["rate_t"] >= 1.0:
            fps_lbl.configure(text="TX %d/s" % round(state["frames"] / (now - state["rate_t"])))
            state["frames"], state["rate_t"] = 0, now
        root.after(50, tick)

    tick()
    root.mainloop()


SLIDERS = [  # key, label, min, max, step
    ("speed_mph", "Speed (mph)", 0, 155, 1), ("rpm", "RPM", 0, 7200, 50), ("throttle", "Throttle %", 0, 100, 1),
    ("coolant", "Coolant °C", 20, 130, 1), ("oil", "Oil °C", 20, 150, 1), ("fuel", "Fuel %", 0, 100, 1),
    ("volt", "Voltage V", 9, 15, 0.1), ("ext", "Exterior °C", -20, 45, 1), ("dimmer", "Dimmer (0-255)", 0, 255, 1),
    ("steer", "Steering angle °", -540, 540, 5),
    ("pdc1", "PDC rear-left cm", 0, 255, 1), ("pdc2", "PDC rear-mid-L cm", 0, 255, 1),
    ("pdc3", "PDC rear-mid-R cm", 0, 255, 1), ("pdc4", "PDC rear-right cm", 0, 255, 1),
]
SLIDER_KEYS = {s[0] for s in SLIDERS}
TOGGLES = [("left", "Left indicator"), ("right", "Right indicator"), ("hazard", "Hazards"),
           ("high", "High beam"), ("fog", "Fog lights"), ("lowbeam", "Low beam"),
           ("sport", "Sport mode (0x545)"), ("dsc_off", "DSC off"), ("dsc_active", "DSC intervening"),
           ("handbrake", "Handbrake"), ("reverse", "Reverse gear"), ("brake", "Brake pedal"),
           ("mil", "Check engine (MIL)"), ("cruise", "Cruise"), ("door_d", "Driver door open"),
           ("door_p", "Passenger door open"), ("locked", "Central lock locked")]


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--can", default="vcan0")
    ap.add_argument("--port", default="/tmp/ibus_sim")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    selftest() if a.selftest else run_gui(a)
