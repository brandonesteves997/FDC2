#!/bin/bash
# Phase S2 tests (layout and items). Run in Ubuntu from the repo folder after ./build.sh:
#   ./tests/run_s2_tests.sh
# Old themes are only read from ~/FDC2-data/dev-data; everything written goes to a temp folder.
cd "$(dirname "$0")/.."
STUDIO=build/studio/fdc2-studio
HU_DATA="${1:-$HOME/FDC2-data/dev-data}"
T="$(mktemp -d)"
export QT_QPA_PLATFORM=offscreen QT_LOGGING_RULES="*.info=false"
pass=0; fail=0
ok()   { echo "PASS  $1"; pass=$((pass+1)); }
no()   { echo "FAIL  $1"; fail=$((fail+1)); }

[ -x "$STUDIO" ] || { echo "Build first: ./build.sh"; exit 1; }

echo "1. Convert the old themes (as in S1)"
if "$STUDIO" --data "$T/studio" --hu-data "$HU_DATA" --convert-to "$T/out" >"$T/convert.log" 2>&1; then
    ok "converter ran: $(tail -n 1 "$T/convert.log")"
else no "converter (see $T/convert.log)"; fi

echo "2. Every theme goes onto the canvas and reads back unchanged (day and night)"
n=0; bad=0
for f in "$T"/out/*.fdc2theme; do
    n=$((n+1))
    if ! "$STUDIO" --data "$T/canvas" --canvas-test "$f" >>"$T/canvas.log" 2>&1; then bad=$((bad+1)); fi
done
grep "^FAIL" "$T/canvas.log" | sed 's/^/   /'
[ "$n" -gt 0 ] && [ "$bad" -eq 0 ] && ok "$n themes read back with no drift" || no "canvas read-back ($bad of $n drifted, see $T/canvas.log)"

echo "3. A new theme starts empty, opens on the canvas, and the car refuses it until it has items"
if "$STUDIO" --data "$T/studio" --new-theme "$T/new.fdc2theme" >/dev/null 2>&1 \
   && "$STUDIO" --data "$T/canvas" --canvas-test "$T/new.fdc2theme" >/dev/null 2>&1 \
   && "$STUDIO" --check-theme "$T/new.fdc2theme" 2>&1 | grep -q "no items"; then ok "new empty theme"; else no "new empty theme"; fi

echo "4. The night palette is unpacked for the Head Unit"
first="$(ls "$T"/out/*.fdc2theme | head -n 1)"
if "$STUDIO" --install-theme "$first" --install-data "$T/hu" >/dev/null 2>&1 \
   && python3 tests/check_packages.py --installed "$(ls "$T"/hu/layouts/pkg_*.json | head -n 1)" "$first" >/dev/null; then
    ok "night_colours unpacked and matching"; else no "night palette unpack"; fi

echo "5. Cluster mode reports a missing fuel gauge"
python3 - "$first" "$T/cluster.fdc2theme" <<'PY'
import sys, zipfile, json
src, dst = sys.argv[1], sys.argv[2]
zi = zipfile.ZipFile(src); zo = zipfile.ZipFile(dst, "w", zipfile.ZIP_STORED)
lay = json.loads(zi.read("layout.json"))
gone = {i["id"] for i in lay["items"] if i["type"] == "fuel"}
lay["items"] = [i for i in lay["items"] if i["type"] != "fuel"]
for n in zi.namelist():
    b = zi.read(n)
    if n == "manifest.json":
        m = json.loads(b); m["theme_mode"] = "cluster"; b = json.dumps(m).encode()
    if n == "layout.json":
        b = json.dumps(lay).encode()
    if n.startswith("widgets/") and n[8:-5] in gone:
        continue
    zo.writestr(n, b)
zo.close()
PY
if "$STUDIO" --check-theme "$T/cluster.fdc2theme" 2>&1 | grep -q "CLUSTER MODE NEEDS: a fuel gauge"; then ok "cluster check"; else no "cluster check"; fi

echo "6. Warning-lamp drawings match the fdc2-telltales set"
cp fdc2ui/TelltaleArt.js "$T/art_before.js"
python3 tools/telltales/make_qml_art.py >/dev/null
if cmp -s fdc2ui/TelltaleArt.js "$T/art_before.js"; then ok "TelltaleArt.js is up to date"; else no "TelltaleArt.js was out of date (now regenerated, rebuild)"; fi

echo
echo "$pass passed, $fail failed.  (Files kept in $T)"
[ "$fail" -eq 0 ]
