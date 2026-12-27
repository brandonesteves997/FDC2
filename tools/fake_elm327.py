#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""A pretend car with an ELM327 Wi-Fi OBD adapter, for testing FDC2's OBD reader on a computer.

    python3 tools/fake_elm327.py [port]          (default port 35000)
    FDC2_OBD_TCP=127.0.0.1:35000 ./build/headunit/fdc2-headunit

It answers like a real ELM327 (echo off, no spaces, no headers once FDC2 has set it up) with a car driving
around: rpm, speed and throttle rise and fall, the engine warms up, and it has two stored fault codes.
Options: --slow (answers take 120 ms, like a K-line car), --kline (a K-line car: slow, one reading per request),
--lag=200 (a CAN car that takes this many ms for each answer),
--no-oil (no oil temperature, like most older cars), --diesel (diesel readings: DPF, rail, EGR, boost target),
--stats (prints which readings FDC2 asks for, every 5 seconds).
"""
from collections import Counter
import math, socket, sys, threading, time

PORT = int(next((a for a in sys.argv[1:] if a.isdigit()), 35000))
SLOW = "--slow" in sys.argv
LAG = next((int(a[6:]) for a in sys.argv if a.startswith("--lag=")), 0)
NO_OIL = "--no-oil" in sys.argv
KLINE = "--kline" in sys.argv
DIESEL = "--diesel" in sys.argv
STATS = "--stats" in sys.argv
asked = Counter()
if KLINE:
    SLOW = True
START = time.time()
CODES = ["0301", "0420"]          # P0301 misfire cylinder 1, P0420 catalyst
state = {"mil": True}


def car():
    t = time.time() - START
    speed = max(0.0, 60 + 50 * math.sin(t / 9))                    # km/h
    rpm = 800 + speed * 32 + 400 * math.sin(t / 2)
    return {
        "t": t, "speed": speed, "rpm": rpm, "thr": 15 + 40 * max(0, math.sin(t / 3)),
        "cool": min(90, 20 + t * 2), "oil": min(100, 18 + t * 1.6), "iat": 24 + 6 * math.sin(t / 20),
        "maf": rpm / 160.0, "load": 20 + 30 * max(0, math.sin(t / 3)), "timing": 12 + 8 * math.sin(t / 4),
        "stft": 2 * math.sin(t), "ltft": -3.1, "o2": 0.45 + 0.4 * math.sin(t * 3), "fuel": 62, "baro": 101,
        "map": 35 + 50 * max(0, math.sin(t / 3)), "amb": 14,
    }


def h(*b):
    return "".join("%02X" % (int(round(x)) & 0xFF) for x in b)


def answer(cmd):
    c = cmd.upper().replace(" ", "")
    if c == "ATZ":
        return "\r\rELM327 v1.5"
    if c.startswith("AT"):
        if c == "ATRV":
            return "14.%dV" % (int(time.time()) % 3)
        if c == "ATDP":
            return "AUTO, ISO 9141-2" if KLINE else "AUTO, ISO 15765-4 (CAN 11/500)"
        if c == "ATDPN":
            return "A3" if KLINE else "A6"
        return "OK"
    v = car()
    if c == "03":
        codes = CODES if state["mil"] else []
        return "43" + h(len(codes)) + "".join(codes) if codes else "NO DATA"
    if c == "04":
        state["mil"] = False
        return "44"
    if not c.startswith("01") or len(c) < 4:
        return "?"
    want = [int(c[i:i + 2], 16) for i in range(2, len(c) - 1, 2)]
    if len(want) > 1:                      # several readings in one request: CAN cars only
        if KLINE:
            return "NO DATA"
        parts = []
        for p in want:
            r = one(p, v)
            if not r.startswith("NO"):
                parts.append(r[2:])
        if not parts:
            return "NO DATA"
        data = "41" + "".join(parts)
        if len(data) <= 14:
            return data
        # a long answer: numbered lines after its length
        n = len(data) // 2
        lines = ["%03X" % n, "0:" + data[:12]]
        rest, k = data[12:], 1
        while rest:
            lines.append("%X:" % (k % 16) + rest[:14].ljust(14, "0"))
            rest, k = rest[14:], k + 1
        return "\r".join(lines)
    return one(want[0], v)


PIDS = [0x01, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x14, 0x1F, 0x20,
        0x21, 0x24, 0x2F, 0x33, 0x3C, 0x40, 0x44, 0x46, 0x49, 0x5E, 0x60, 0x62, 0x63]
if not NO_OIL:
    PIDS.append(0x5C)
if DIESEL:
    PIDS += [0x23, 0x2C, 0x70, 0x78, 0x7A, 0x7C]


def one(pid, v):
    pids = PIDS
    asked[pid] += 1

    def mask(page):
        m = 0
        for p in pids:
            if page < p <= page + 32:
                m |= 1 << (32 - (p - page))
        return h(m >> 24, m >> 16, m >> 8, m)
    if pid in (0x00, 0x20, 0x40, 0x60):
        return "41%02X" % pid + mask(pid)
    if pid not in pids:
        return "NO DATA"
    r = {
        0x01: lambda: h((0x80 | len(CODES)) if state["mil"] else 0, 0x07, 0x65, 0x00),
        0x04: lambda: h(v["load"] * 2.55),
        0x05: lambda: h(v["cool"] + 40),
        0x06: lambda: h(v["stft"] * 1.28 + 128),
        0x07: lambda: h(v["ltft"] * 1.28 + 128),
        0x0B: lambda: h(v["map"]),
        0x0C: lambda: h(int(v["rpm"] * 4) >> 8, int(v["rpm"] * 4) & 0xFF),
        0x0D: lambda: h(v["speed"]),
        0x0E: lambda: h((v["timing"] + 64) * 2),
        0x0F: lambda: h(v["iat"] + 40),
        0x10: lambda: h(int(v["maf"] * 100) >> 8, int(v["maf"] * 100) & 0xFF),
        0x11: lambda: h(v["thr"] * 2.55),
        0x14: lambda: h(v["o2"] * 200, 0x80),
        0x1F: lambda: h(int(v["t"]) >> 8, int(v["t"]) & 0xFF),
        0x2F: lambda: h(v["fuel"] * 2.55),
        0x33: lambda: h(v["baro"]),
        0x46: lambda: h(v["amb"] + 40),
        0x5C: lambda: h(v["oil"] + 40),
        0x21: lambda: h(0, 37),
        0x23: lambda: h(int(v["rpm"] * 0.18 + 300) * 10 // 10 >> 8, int(v["rpm"] * 0.18 + 300) & 0xFF),
        0x24: lambda: h(int(32768 * 1.0) >> 8, 0, 0x80, 0),
        0x2C: lambda: h(20 * 2.55),
        0x3C: lambda: h(int((450 + 40) * 10) >> 8, int((450 + 40) * 10) & 0xFF),
        0x44: lambda: h(0x80, 0),
        0x49: lambda: h(v["thr"] * 2.55),
        0x5E: lambda: h(int(v["maf"] / 14.7 / 745 * 3600 * 20) >> 8, int(v["maf"] / 14.7 / 745 * 3600 * 20) & 0xFF),
        0x62: lambda: h(125 + v["load"]),
        0x63: lambda: h(250 >> 8, 250 & 0xFF),
        0x70: lambda: h(0x03, int(150 * 32) >> 8, int(150 * 32) & 0xFF, int(140 * 32) >> 8, int(140 * 32) & 0xFF, 0, 0, 0, 0, 0),
        0x78: lambda: h(0x01, int((500 + 40) * 10) >> 8, int((500 + 40) * 10) & 0xFF, 0, 0, 0, 0, 0, 0),
        0x7A: lambda: h(0x01, 0, 0x80 + 0x40, 0, 0, 0, 0),
        0x7C: lambda: h(0x01, int((300 + 40) * 10) >> 8, int((300 + 40) * 10) & 0xFF, 0, 0, 0, 0, 0, 0),
    }[pid]()
    return "41%02X" % pid + r


def stats():
    while STATS:
        time.sleep(5)
        names = {0x0C: "rpm", 0x0D: "speed", 0x11: "throttle", 0x05: "coolant", 0x0F: "iat", 0x10: "maf", 0x04: "load",
                 0x0E: "timing", 0x06: "stft", 0x07: "ltft", 0x14: "o2", 0x0B: "map", 0x33: "baro", 0x2F: "fuel",
                 0x46: "ext", 0x5C: "oil", 0x1F: "runtime", 0x5E: "fuelrate", 0x24: "lambda", 0x49: "pedal",
                 0x62: "torque", 0x3C: "cat", 0x01: "status"}
        tot = sum(asked.values())
        print("last 5 s: %d readings (%.1f a second): " % (tot, tot / 5.0) +
              ", ".join("%s %d" % (names.get(p, "%02X" % p), n) for p, n in asked.most_common()), flush=True)
        asked.clear()


threading.Thread(target=stats, daemon=True).start()


def serve(conn):
    buf = b""
    conn.sendall(b"ELM327 v1.5\r\r>")
    while True:
        d = conn.recv(256)
        if not d:
            return
        buf += d
        while b"\r" in buf:
            line, buf = buf.split(b"\r", 1)
            cmd = line.decode(errors="ignore").strip()
            if not cmd:
                continue
            if LAG and not cmd.upper().startswith("AT"):
                time.sleep(LAG / 1000)
            if SLOW:
                time.sleep(0.12)
            if cmd.upper().startswith("0100") and time.time() - START < 3:
                time.sleep(1.0)            # "SEARCHING..." for the protocol
            conn.sendall((answer(cmd) + "\r\r>").encode())


s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", PORT))
s.listen(1)
print("pretend car with an ELM327 on port %d" % PORT, flush=True)
while True:
    c, _ = s.accept()
    threading.Thread(target=serve, args=(c,), daemon=True).start()
