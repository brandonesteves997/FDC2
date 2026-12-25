FDC2 TELL-TALE SET (version 1)
=============================

What this is
------------
31 warning and indicator symbols for the FDC2 head unit, drawn as original artwork that
follows the conventional ISO 2575 shapes. They are the fixed warning-lamp set from the
spec: themes may change their size and position only, never their colour or shape.

Files
-----
svg/<id>.svg     One symbol per file, 48 x 48 grid, drawn in "currentColor".
manifest.json    Every symbol's id, title, group, default state and the colour for each
                 state. Colours follow ISO 2575: red = danger, amber = caution or fault,
                 green = normal / on, blue = high beam and cold, white = information.
preview.png      All symbols in their default colours.
build.py         The script that generates everything above (in the project's tools folder).

How the Head Unit uses them
---------------------------
1. Load the SVG for the symbol.
2. Look up the current state in manifest.json and set the colour from "colours".
3. Draw it at the size and position the theme gives, never smaller than the legibility
   minimum for the screen profile.

Notes
-----
- Car shapes follow ISO 2575 4.4: side views face right to left, top views point up.
- coolant_temp changes colour with state: blue (cold), white (normal), amber (hot),
  red (overheat).
- "sport" is a project symbol, not an ISO one; it is built from a standard gauge element.
- Check the full list against the Z4's real Check Control messages after car capture C0,
  and add any missing symbols in the same style (re-run build.py).
