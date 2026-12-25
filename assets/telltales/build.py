#!/usr/bin/env python3
"""Build the FDC2 tell-tale icon set: one SVG per symbol, a manifest, and a preview sheet.

Original artwork following the conventional ISO 2575 shapes. Every icon is drawn on a
48 x 48 grid in currentColor, so the Head Unit colours it at run time from the state
colours in manifest.json (theme palettes never recolour these).
"""
import json, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fdc2-telltales")
os.makedirs(os.path.join(OUT, "svg"), exist_ok=True)

S = 'fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"'
F = 'fill="currentColor"'
TXT = 'font-family="DejaVu Sans, Arial, sans-serif" font-weight="700" text-anchor="middle" fill="currentColor"'

# ISO 2575 colour meanings (5.1-5.4); fixed values used by the Head Unit, never theme colours.
COL = {"red": "#FF3B30", "amber": "#FFB000", "green": "#34C759", "blue": "#2F7BFF", "white": "#F2F2F2"}

# Headlamp body: flat lens side at x=26, rounded back to the right.
LAMP_R = f'<path {S} d="M26 11 C38 11 43 17 43 24 C43 31 38 37 26 37 Z"/>'
LAMP_L = f'<path {S} d="M22 11 C10 11 5 17 5 24 C5 31 10 37 22 37 Z"/>'
FOG_WAVE = f'<path {S} d="M14 9 q3 3.75 0 7.5 q-3 3.75 0 7.5 q3 3.75 0 7.5 q-3 3.75 0 7.5"/>'
# Car, side view, front at the left (ISO 2575 4.4: side views move right to left).
CAR_SIDE = (f'<path {S} d="M5 30 L7 23 L14 22 L19 15 L33 15 L38 22 L43 24 L43 30 Z"/>'
            f'<circle {S} cx="13" cy="31" r="4"/><circle {S} cx="35" cy="31" r="4"/>')
# Arcs either side of a circle: brake-family symbols.
BRAKE_ARCS = (f'<path {S} d="M9 12 A16 16 0 0 0 9 36"/><path {S} d="M39 12 A16 16 0 0 1 39 36"/>'
              f'<circle {S} cx="24" cy="24" r="11"/>')

ICONS = [
    # id, title, ISO annex group, default state, states (state -> colour), svg body
    ("turn_left", "Turn signal, left", "Lighting", "on", {"on": "green"},
     f'<path {F} d="M5 24 L20 10 L20 18 L41 18 L41 30 L20 30 L20 38 Z"/>'),
    ("turn_right", "Turn signal, right", "Lighting", "on", {"on": "green"},
     f'<path {F} d="M43 24 L28 10 L28 18 L7 18 L7 30 L28 30 L28 38 Z"/>'),
    ("high_beam", "High beam", "Lighting", "on", {"on": "blue"},
     LAMP_R + "".join(f'<line {S} x1="5" y1="{y}" x2="20" y2="{y}"/>' for y in (13, 18.5, 24, 29.5, 35))),
    ("low_beam", "Low beam", "Lighting", "on", {"on": "green"},
     LAMP_R + "".join(f'<line {S} x1="20" y1="{y}" x2="6" y2="{y + 6}"/>' for y in (11, 17, 23, 29))),
    ("front_fog", "Front fog light", "Lighting", "on", {"on": "green"},
     LAMP_R + "".join(f'<line {S} x1="5" y1="{y}" x2="20" y2="{y}"/>' for y in (16, 24, 32)) + FOG_WAVE),
    ("rear_fog", "Rear fog light", "Lighting", "on", {"on": "amber"},
     LAMP_L + "".join(f'<line {S} x1="28" y1="{y}" x2="43" y2="{y}"/>' for y in (16, 24, 32))
     + f'<path {S} d="M34 9 q3 3.75 0 7.5 q-3 3.75 0 7.5 q3 3.75 0 7.5 q-3 3.75 0 7.5"/>'),
    ("position_lights", "Position lights", "Lighting", "on", {"on": "green"},
     f'<path {S} d="M20 14 C13 14 10 18 10 24 C10 30 13 34 20 34 Z"/><path {S} d="M28 14 C35 14 38 18 38 24 C38 30 35 34 28 34 Z"/>'
     + "".join(f'<line {S} x1="3" y1="{y}" x2="7" y2="{y}"/><line {S} x1="41" y1="{y}" x2="45" y2="{y}"/>' for y in (17, 24, 31))),
    ("bulb_failure", "Exterior bulb failure", "Lighting", "fault", {"fault": "amber"},
     f'<path {S} d="M17 30 C11 26 11 14 18 10 C22 8 26 8 30 10 C37 14 37 26 31 30 L31 35 L17 35 Z"/><line {S} x1="19" y1="40" x2="29" y2="40"/>'
     f'<line {S} x1="24" y1="15" x2="24" y2="23"/><circle {F} cx="24" cy="28" r="1.8"/>'),
    ("brake_warning", "Brake system warning", "Braking", "fault", {"fault": "red"},
     BRAKE_ARCS + f'<line {S} x1="24" y1="18" x2="24" y2="25"/><circle {F} cx="24" cy="30" r="1.8"/>'),
    ("parking_brake", "Parking brake applied", "Braking", "on", {"on": "red"},
     BRAKE_ARCS + f'<text {TXT} x="24" y="29.5" font-size="15">P</text>'),
    ("abs", "Anti-lock brakes fault", "Braking", "fault", {"fault": "amber"},
     BRAKE_ARCS + f'<text {TXT} x="24" y="26.8" font-size="6.8">ABS</text>'),
    ("brake_pads", "Brake pad wear", "Braking", "fault", {"fault": "amber"},
     f'<circle {S} cx="24" cy="24" r="10"/><path {S} stroke-dasharray="3 3.5" d="M10 12 A16 16 0 0 0 10 36"/>'
     f'<path {S} stroke-dasharray="3 3.5" d="M38 12 A16 16 0 0 1 38 36"/>'),
    ("dsc", "Stability control active or fault", "Handling", "active", {"active": "amber", "fault": "amber"},
     f'<path {S} d="M6 24 L8 18 L14 17 L18 11 L30 11 L34 17 L41 19 L42 24 Z"/><circle {S} cx="13" cy="25" r="3.2"/><circle {S} cx="35" cy="25" r="3.2"/>'
     f'<path {S} d="M13 32 q-3 3 0 6 q3 3 0 6"/><path {S} d="M35 32 q-3 3 0 6 q3 3 0 6"/>'),
    ("dsc_off", "Stability control off", "Handling", "on", {"on": "amber"},
     f'<path {S} d="M6 18 L8 12 L14 11 L18 5 L30 5 L34 11 L41 13 L42 18 Z"/><circle {S} cx="13" cy="19" r="3.2"/><circle {S} cx="35" cy="19" r="3.2"/>'
     f'<path {S} d="M13 25 q-2 2.5 0 5"/><path {S} d="M35 25 q-2 2.5 0 5"/>'
     f'<text {TXT} x="24" y="44" font-size="11">OFF</text>'),
    ("airbag", "Airbag system fault", "Safety", "fault", {"fault": "red"},
     f'<circle {S} cx="18" cy="9" r="4"/><path {S} d="M17 15 L15 30 L28 30 L32 42"/><path {S} d="M15 22 L24 24"/>'
     f'<circle {S} cx="34" cy="20" r="8"/>'),
    ("seatbelt", "Seat belt not fastened", "Safety", "warning", {"warning": "red"},
     f'<circle {S} cx="22" cy="8" r="4"/><path {S} d="M20 14 L16 30 L29 30 L32 42"/><path {S} d="M27 14 L15 34"/>'
     f'<path {S} d="M10 30 L10 42"/>'),
    ("battery", "Charging fault", "Electric", "fault", {"fault": "red"},
     f'<rect {S} x="6" y="15" width="36" height="24" rx="2"/><path {S} d="M12 15 L12 10 L18 10 L18 15"/>'
     f'<path {S} d="M30 15 L30 10 L36 10 L36 15"/><line {S} x1="12" y1="27" x2="18" y2="27"/>'
     f'<line {S} x1="30" y1="27" x2="36" y2="27"/><line {S} x1="33" y1="24" x2="33" y2="30"/>'),
    ("oil_pressure", "Oil pressure low", "Engine", "warning", {"warning": "red"},
     f'<path {S} d="M8 20 L14 20 L16 17 L22 17 L24 20 L32 20 L41 15 L36 31 L10 31 L8 26 Z"/>'
     f'<path {S} d="M8 20 L3 17"/><path {F} d="M43 21 C43 21 40 25 40 27 A3 3 0 0 0 46 27 C46 25 43 21 43 21 Z"/>'
     f'<line {S} x1="19" y1="17" x2="19" y2="13"/><line {S} x1="15" y1="13" x2="23" y2="13"/>'),
    ("coolant_temp", "Coolant temperature", "Engine", "normal",
     {"cold": "blue", "normal": "white", "hot": "amber", "overheat": "red"},
     f'<line {S} x1="24" y1="5" x2="24" y2="26"/><circle {S} cx="24" cy="30" r="4"/>'
     f'<line {S} x1="24" y1="10" x2="30" y2="10"/><line {S} x1="24" y1="16" x2="30" y2="16"/><line {S} x1="24" y1="22" x2="30" y2="22"/>'
     f'<path {S} d="M6 38 q4.5 -3 9 0 t9 0 t9 0 t9 0"/><path {S} d="M6 44 q4.5 -3 9 0 t9 0 t9 0 t9 0"/>'),
    ("check_engine", "Engine fault", "Engine", "fault", {"fault": "amber"},
     f'<path {S} d="M9 18 L9 32 L13 32 L16 36 L33 36 L36 32 L40 32 L40 18 L33 18 L30 14 L20 14 L17 18 Z"/>'
     f'<path {S} d="M5 22 L5 29"/><path {S} d="M5 25.5 L9 25.5"/><path {S} d="M44 21 L44 30"/>'
     f'<path {S} d="M22 14 L22 10 M17 10 L27 10"/>'),
    ("fuel_low", "Fuel low", "Fuel", "warning", {"warning": "amber"},
     f'<rect {S} x="8" y="8" width="20" height="32" rx="2"/><line {S} x1="8" y1="20" x2="28" y2="20"/>'
     f'<line {S} x1="5" y1="40" x2="31" y2="40"/><path {S} d="M28 16 L34 16 L36 19 L36 33 A3 3 0 0 0 42 33 L42 14 L37 9"/>'),
    ("door_open", "Door open", "Body", "warning", {"warning": "red", "info": "white"},
     # Plan view, car pointing up (ISO 2575 4.4), driver's door open.
     f'<path {S} d="M17 6 L31 6 Q34 6 34 10 L34 40 Q34 43 31 43 L17 43 Q14 43 14 40 L14 10 Q14 6 17 6 Z"/>'
     f'<line {S} x1="14" y1="15" x2="34" y2="15"/><line {S} x1="14" y1="34" x2="34" y2="34"/>'
     f'<path {S} d="M14 17 L5 25"/>'),
    ("bonnet_open", "Bonnet open", "Body", "warning", {"warning": "red"},
     f'<path {S} d="M5 32 L7 26 L19 26 L22 19 L34 19 L38 26 L43 27 L43 32 Z"/><path {S} d="M7 26 L14 14"/>'
     f'<circle {S} cx="13" cy="33" r="4"/><circle {S} cx="35" cy="33" r="4"/>'),
    ("boot_open", "Boot open", "Body", "warning", {"warning": "red"},
     f'<path {S} d="M5 32 L7 25 L14 24 L19 18 L32 18 L38 25 L43 26 L43 32 Z"/><path {S} d="M43 26 L37 13"/>'
     f'<circle {S} cx="13" cy="33" r="4"/><circle {S} cx="35" cy="33" r="4"/>'),
    ("soft_top", "Soft top not locked", "Body", "warning", {"warning": "amber"},
     f'<path {S} d="M5 34 L7 28 L14 27 L18 25 L36 25 L43 29 L43 34 Z"/><path {S} d="M16 25 C18 15 30 13 36 25"/>'
     f'<circle {S} cx="13" cy="35" r="4"/><circle {S} cx="35" cy="35" r="4"/>'
     f'<path {S} d="M24 4 L24 12 M20.5 8.5 L24 12 L27.5 8.5"/>'),
    ("tyre_pressure", "Tyre pressure warning", "Wheels", "warning", {"warning": "amber"},
     f'<path {S} d="M12 10 C7 16 7 32 12 38 L36 38 C41 32 41 16 36 10"/>'
     f'<path {S} d="M10 34 l3 4 M16 38 l2 -4 M30 34 l2 4 M38 34 l-3 4"/>'
     f'<line {S} x1="24" y1="14" x2="24" y2="25"/><circle {F} cx="24" cy="31" r="1.8"/>'),
    ("washer_fluid", "Washer fluid low", "Visibility", "warning", {"warning": "amber"},
     f'<path {S} d="M5 34 C12 28 36 28 43 34 L40 41 C30 37 18 37 8 41 Z"/>'
     f'<path {S} d="M24 30 L24 24"/><path {S} d="M24 24 C22 17 17 13 11 12 M24 24 C24 17 24 13 24 9 M24 24 C26 17 31 13 37 12" stroke-dasharray="2.5 3"/>'),
    ("frost", "Ice warning", "Info", "warning", {"warning": "white"},
     "".join(f'<g transform="rotate({a} 24 24)"><line {S} x1="24" y1="5" x2="24" y2="43"/>'
             f'<path {S} d="M19 9 L24 13 L29 9"/><path {S} d="M19 39 L24 35 L29 39"/></g>' for a in (0, 60, 120))),
    ("service", "Service due", "Maintenance", "due", {"due": "amber", "info": "white"},
     f'<path {S} d="M30 6 A9 9 0 0 0 22 18 L7 33 A3.5 3.5 0 0 0 12 38 L27 23 A9 9 0 0 0 39 15 L33 19 L28 17 L27 12 Z"/>'),
    ("cruise", "Cruise control active", "Handling", "on", {"on": "green", "standby": "white"},
     f'<path {S} d="M8 34 A17 17 0 1 1 40 34"/><line {S} x1="24" y1="30" x2="32" y2="18"/>'
     f'<circle {F} cx="24" cy="30" r="2.5"/><line {S} x1="10" y1="40" x2="38" y2="40"/>'),
    ("sport", "Sport mode on", "Project (non-ISO)", "on", {"on": "white"},
     # New symbol (ISO 2575 4.13): built from a standard element (gauge arc) plus text.
     f'<path {S} d="M8 30 A17 17 0 1 1 40 30"/><line {S} x1="24" y1="26" x2="35" y2="15"/>'
     f'<circle {F} cx="24" cy="26" r="2.5"/><text {TXT} x="24" y="44" font-size="10">SPORT</text>'),
]


def svg(body, colour="currentColor", size=48):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="{size}" height="{size}" '
            f'color="{colour}">{body}</svg>')


manifest = {"name": "FDC2 tell-tales", "version": 1, "grid": 48,
            "note": "Original artwork after ISO 2575 conventional shapes. Colours are fixed by state; "
                    "themes may change size and position only.",
            "colours": COL, "icons": []}
for iid, title, group, default, states, body in ICONS:
    with open(os.path.join(OUT, "svg", f"{iid}.svg"), "w") as f:
        f.write(svg(body) + "\n")
    manifest["icons"].append({"id": iid, "title": title, "group": group, "file": f"svg/{iid}.svg",
                              "default_state": default, "states": states})
with open(os.path.join(OUT, "manifest.json"), "w") as f:
    json.dump(manifest, f, indent=2)

# Preview sheet: each icon in its default colour on black, title underneath.
cols, cw, ch = 6, 200, 170
rows = -(-len(ICONS) // cols)
W, H = cols * cw + 40, rows * ch + 110
parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
         f'<rect width="{W}" height="{H}" fill="#0B0E13"/>',
         '<text x="20" y="44" font-family="DejaVu Sans, Arial" font-size="26" font-weight="700" fill="#E6EDF3">'
         'FDC2 tell-tale set: original artwork after ISO 2575 shapes</text>',
         '<text x="20" y="74" font-family="DejaVu Sans, Arial" font-size="16" fill="#8B98A8">'
         f'{len(ICONS)} symbols, 48 x 48 grid, fixed state colours (red, amber, green, blue, white)</text>']
for i, (iid, title, group, default, states, body) in enumerate(ICONS):
    x = 20 + (i % cols) * cw
    y = 100 + (i // cols) * ch
    colour = COL[states[default]]
    parts.append(f'<rect x="{x}" y="{y}" width="{cw - 16}" height="{ch - 16}" rx="12" fill="#121822" stroke="#222A34"/>')
    parts.append(f'<g transform="translate({x + (cw - 16) / 2 - 36} {y + 14}) scale(1.5)" color="{colour}">{body}</g>')
    label = title if len(title) <= 24 else title[:23] + "…"
    parts.append(f'<text x="{x + (cw - 16) / 2}" y="{y + 108}" text-anchor="middle" font-family="DejaVu Sans, Arial" '
                 f'font-size="14" fill="#E6EDF3">{label}</text>')
    parts.append(f'<text x="{x + (cw - 16) / 2}" y="{y + 128}" text-anchor="middle" font-family="DejaVu Sans, Arial" '
                 f'font-size="12" fill="#8B98A8">{iid}</text>')
parts.append("</svg>")
with open(os.path.join(OUT, "preview.svg"), "w") as f:
    f.write("\n".join(parts))
print(len(ICONS), "icons written to", OUT)
