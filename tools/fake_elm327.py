#!/usr/bin/env python3
"""A pretend car with an ELM327 Wi-Fi OBD adapter, for testing FDC2's OBD reader on a computer.

    python3 tools/fake_elm327.py [port]          (default port 35000)
    E85_OBD_TCP=127.0.0.1:35000 ./build/headunit/e85-headunit

It answers like a real ELM327 (echo off, no spaces, no headers once FDC2 has set it up) with a car driving
around: rpm, speed and throttle rise and fall, the engine warms up, and it has two stored fault codes.
Options: --slow (answers take 120 ms, like a K-line car), --no-oil (no oil temperature, like most older cars).
"""
import math, socket, sys, threading, time

PORT = int(next((a for a in sys.argv[1:] if a.isdigit()), 35000))
SLOW = "--slow" in sys.argv
NO_OIL = "--no-oil" in sys.argv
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
            return "AUTO, ISO 15765-4 (CAN 11/500)"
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
    pid = int(c[2:4], 16)
    pids = [0x01, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x14, 0x1F, 0x20,
            0x2F, 0x33, 0x40, 0x46] + ([] if NO_OIL else [0x5C])

    def mask(page):
        m = 0
        for p in pids:
            if page < p <= page + 32:
                m |= 1 << (32 - (p - page))
        return h(m >> 24, m >> 16, m >> 8, m)
    if pid in (0x00, 0x20, 0x40):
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
    }[pid]()
    return "41%02X" % pid + r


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
