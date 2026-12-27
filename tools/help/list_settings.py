#!/usr/bin/env python3
# Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
"""Lists every setting of the Studio under the Help entry it belongs to -> studio/HelpSettings.js

Reads the Studio's own pages: each control has a label and a tip (H.tip("id")); one without a tip belongs to the entry of the
section it sits in. So the Help page can name, and find, every setting by itself.
    python3 tools/help/list_settings.py          write the list
    python3 tools/help/list_settings.py --check  only say whether it is up to date, and what has no Help entry
"""
import json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parents[2] / "studio"
CONTROLS = {"UiSlider", "UiSwitch", "UiChoice", "UiDropdown", "UiButton", "UiField", "UiSegment", "UiTiles", "UiTick", "MenuRow", "FadeTone",
            "ColorRow", "GradientEditor", "PicturePicker", "VisSlider", "PicButton", "Act", "MeSlider", "UiFold", "UiSection"}
BORING = {"cancel", "yes", "no", "reset", "remove", "close", "back", "done", "‹  back", "on", "off", "add", "ok"}

# a control with no tip of its own and no section with one: the entry its page belongs to
PAGE = {"TestDrive.qml": "td_controls", "PartsPanel.qml": "categories", "MadeFor.qml": "obdspeed", "ModelEditor.qml": "me_test", "ModelPanel.qml": "me_pick"}
ONE = {"Line and head": "pathline", "Thickness": "pathline", "Number size": "pathscale", "Scale": "pathscale", "Flip across": "flip", "Flip over": "flip", "Shape the box to fit this style": "music_style", "Standard shading": "design",
       "Clear": "me_pick", "Drag a box": "me_pick", "Fit": "me_modes", "Save": "me_save", "Don't save": "me_back", "OBD speed": "obdspeed", "Show": "zceffects", "Bring forward": "partlayer", "Send back": "partlayer"}

def tokens(t):
    """(kind, text, position): '{' '}' and strings, with comments left out"""
    i, n = 0, len(t)
    while i < n:
        c = t[i]
        if t.startswith("//", i): i = t.find("\n", i); i = n if i < 0 else i; continue
        if t.startswith("/*", i): i = t.find("*/", i) + 2; continue
        if c in "\"'`":
            j = i + 1
            while j < n and t[j] != c: j += 2 if t[j] == "\\" else 1
            i = j + 1; continue
        if c == "/" and re.search(r"[(,=:&|?]\s*$", t[max(0, i - 6):i]):         # a regular expression
            j = i + 1; inset = False
            while j < n and t[j] != "\n" and (t[j] != "/" or inset):
                inset = True if t[j] == "[" else False if t[j] == "]" else inset
                j += 2 if t[j] == "\\" else 1
            i = j + 1; continue
        if c in "{}": yield c, i
        i += 1

def own(t, a, b, inner):
    """the text of one object without its children"""
    out, p = [], a
    for x, y in inner: out.append(t[p:x]); p = y
    out.append(t[p:b]); return "".join(out)

def collect():
    found, noentry = {}, []
    for f in sorted(ROOT.glob("*.qml")):
        t = f.read_text(encoding="utf-8"); stack, nodes = [], []
        for c, i in tokens(t):
            if c == "{":
                m = re.search(r"([A-Z]\w*)\s*$", t[max(0, i - 40):i])
                stack.append({"type": m.group(1) if m else "", "a": i + 1, "kids": [], "up": stack[-1] if stack else None})
            elif stack:
                k = stack.pop(); k["b"] = i; nodes.append(k)
                if stack: stack[-1]["kids"].append((k["a"] - 1, i + 1))
        for k in nodes: k["own"] = own(t, k["a"], k["b"], k["kids"])
        def tip(k):
            while k:
                m = re.search(r'\btip:\s*[^;\n]*?H\.tip\("([\w-]+)"\)', k["own"])
                if m: return m.group(1)
                k = k["up"]
            return ""
        for k in sorted(nodes, key=lambda k: k["a"]):
            if k["type"] not in CONTROLS and not re.search(r"Slider$|^Num$|Switch$|^Kit|^Val$|^Flag$", k["type"]): continue
            m = re.search(r'\b(?:label|title):\s*((?:[^;\n"]*"[^"\n]*")+)', k["own"])
            if not m: continue
            if k["own"][m.end():m.end() + 3].strip()[:1] == "+": continue          # a name put together from pieces
            line = re.split(r"\b(?:hint|tip|value|visible|options|onClicked)\s*:", m.group(1))[0]
            names = [w.strip() for w in re.findall(r'"([^"]{2,48})"', line)]
            if re.search(r'["\w)]\s*\+|\+\s*["\w(]', line): names = [w for w in names if len(w) > 6 and " " in w][:0]     # made up of pieces
            names = [w.rstrip("…").strip() for w in names if re.search(r"[A-Za-z]{3}", w) and w[0].isupper() or w[:1] in "+‹"]
            names = [w.lstrip("+ ").strip() for w in names if w.lower().rstrip("…") not in BORING]
            for w in names:
                where = tip(k) or ONE.get(w) or PAGE.get(f.name, "")
                if where:
                    l = found.setdefault(where, [])
                    if w not in l: l.append(w)
                else: noentry.append(f"{f.name}: {w}")
    return found, sorted(set(noentry))

def main():
    found, noentry = collect()
    text = ("// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only\n.pragma library\n// Made by tools/help/list_settings.py from the Studio's own pages: the settings each Help entry covers. Don't edit by hand.\n"
            "var settings = {\n" + ",\n".join(f"    {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in sorted(found.items())) + "\n}\n"
            "function of(id) { return settings[id] || [] }\n")
    out = ROOT / "HelpSettings.js"
    ids = set(re.findall(r'\{ id: "([\w-]+)"', (ROOT / "HelpText.js").read_text(encoding="utf-8")))
    missing = sorted(k for k in found if k not in ids)
    print(f"{sum(map(len, found.values()))} settings under {len(found)} entries")
    if missing: print("no such Help entry:", ", ".join(missing))
    if noentry: print("belong to no entry:", *noentry, sep="\n  ")
    if "--check" in sys.argv:
        same = out.exists() and out.read_text(encoding="utf-8") == text
        print("up to date" if same else "HelpSettings.js is out of date: run tools/help/list_settings.py"); sys.exit(0 if same and not missing else 1)
    out.write_text(text, encoding="utf-8")
if __name__ == "__main__": main()
