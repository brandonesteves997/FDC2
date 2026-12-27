#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""Phase S1: checks .fdc2theme packages (theme package v2) with Python's own zip reader.

  check_packages.py OUT_DIR [HU_LAYOUTS_DIR]   every package in OUT_DIR; with HU_LAYOUTS_DIR also checks
                                               each package still holds every item of the old layout file
  check_packages.py --installed LAYOUT.json PACKAGE   the Head Unit's unpacked copy matches the package
"""
import json, sys, zipfile, pathlib

errors = []
def bad(msg):
    errors.append(msg)

def load(pkg):
    z = zipfile.ZipFile(pkg)
    if z.testzip() is not None:
        bad(f"{pkg.name}: checksum error")
    for i in z.infolist():
        if i.compress_type != zipfile.ZIP_STORED:
            bad(f"{pkg.name}: {i.filename} is compressed")
    names = set(z.namelist())
    j = lambda n: json.loads(z.read(n))
    return z, names, j

def check_package(pkg, hu_layouts=None):
    z, names, j = load(pkg)
    for need in ("manifest.json", "layout.json", "palettes.json"):
        if need not in names:
            bad(f"{pkg.name}: missing {need}")
            return
    m, L, P = j("manifest.json"), j("layout.json"), j("palettes.json")
    if m.get("format_version") != 2: bad(f"{pkg.name}: format_version {m.get('format_version')}")
    for k in ("id", "name", "designed_for", "vehicle", "min_headunit_version", "created"):
        if not m.get(k): bad(f"{pkg.name}: manifest has no {k}")
    if m.get("designed_for") != "vsd-14-3840x1100": bad(f"{pkg.name}: designed for {m.get('designed_for')}, expected the 14in profile")
    if m.get("vehicle") != "e85-25i": bad(f"{pkg.name}: car {m.get('vehicle')}")
    if "day" not in P or "night" not in P: bad(f"{pkg.name}: palettes need day and night")
    items = L.get("items", [])
    if not items: bad(f"{pkg.name}: no items")
    cw, ch = L.get("canvas_mm", [0, 0])
    if abs(cw - 344.2) > 0.05 or abs(ch - 98.6) > 0.05: bad(f"{pkg.name}: canvas_mm {L.get('canvas_mm')}")
    for it in items:
        iid = it.get("id")
        for k in ("type", "zone", "x", "y", "w", "h", "size_mm", "min_mm", "max_mm", "priority"):
            if k not in it: bad(f"{pkg.name}: item {iid} has no {k}")
        if f"widgets/{iid}.json" not in names: bad(f"{pkg.name}: no widgets/{iid}.json")
        if not (0 <= it.get("x", -1) <= 1 and 0 <= it.get("y", -1) <= 1): bad(f"{pkg.name}: item {iid} outside the canvas")
        sw, sh = it.get("size_mm", [0, 0])
        if abs(sw - it["w"] * cw) > 0.2 or abs(sh - it["h"] * ch) > 0.2: bad(f"{pkg.name}: item {iid} mm size does not match")
    if hu_layouts:
        src = pathlib.Path(hu_layouts) / (m.get("converted_from", "").replace("layouts/", ""))
        if src.is_file():
            old = json.loads(src.read_text())
            known = {"rpm","speed","coolant","oil","fuel","volt","throttle","clock","obc","lamps","roof","zcar","carplay","volume","gforce","controls","laptimer","gear"}
            n_old = sum(1 for w in old.get("widgets", []) if w.get("type") in known)
            if n_old != len(items): bad(f"{pkg.name}: {len(items)} items, old file has {n_old}")
            ids = {it["id"] for it in items}
            for w in old.get("widgets", []):
                if w.get("id") and w.get("type") in known and w["id"] not in ids:
                    bad(f"{pkg.name}: item {w['id']} lost")
                if w.get("id") in ids:
                    look = j(f"widgets/{w['id']}.json")
                    for k, v in w.items():
                        if k in ("id","type","region","weight","x","y","w","h","z"): continue
                        lv = look.get(k)
                        if k == "cluster" and w.get("type") == "zcar" and isinstance(lv, dict):
                            # S2: the car-wide Z4 road settings are written into the Z4 item (zc_* keys)
                            lv = {a: b for a, b in lv.items() if not a.startswith("zc_") or a in v}
                        if lv != v: bad(f"{pkg.name}: item {w['id']} setting {k} changed")
            if old.get("theme") and P.get("day") != old["theme"]: bad(f"{pkg.name}: day colours differ from the old theme")
    print(f"  {pkg.name}: {m.get('name')} - {len(items)} items, {len(names)} files")

def check_installed(layout_path, pkg):
    lay = json.loads(pathlib.Path(layout_path).read_text())
    z, names, j = load(pathlib.Path(pkg))
    L, P = j("layout.json"), j("palettes.json")
    items = L["items"]
    ws = lay.get("widgets", [])
    if len(ws) != len(items): bad(f"installed layout has {len(ws)} widgets, package {len(items)}")
    for it, w in zip(items, ws):
        if it["id"] != w.get("id") or it["type"] != w.get("type"): bad(f"order or type differs at {it['id']}")
        look = j(f"widgets/{it['id']}.json")
        for k, v in look.items():
            if w.get(k) != v: bad(f"item {it['id']} setting {k} not unpacked")
        if w.get("region") == "free":
            for k in ("x", "y", "w", "h"):
                if abs(w[k] - it[k]) > 1e-9: bad(f"item {it['id']} {k} moved")
    theme = dict(lay.get("theme", {}))
    day = dict(P["day"])
    theme.pop("graphics", None); day.pop("graphics", None)
    # S2: the package's night palette is unpacked as "night_colours"
    night = theme.pop("night_colours", None)
    if night != P["night"].get("colours"): bad("installed night colours differ from the package's night palette")
    if theme != day: bad("installed colours differ from the package's day colours")
    print(f"  installed copy matches the package ({len(ws)} items)")

if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "--installed":
        check_installed(a[1], a[2])
    else:
        pkgs = sorted(pathlib.Path(a[0]).glob("*.fdc2theme"))
        if not pkgs: bad("no packages found")
        for p in pkgs:
            try:
                check_package(p, a[1] if len(a) > 1 else None)
            except Exception as e:
                bad(f"{p.name}: cannot read ({e})")
    for e in errors:
        print("  PROBLEM:", e)
    sys.exit(1 if errors else 0)
