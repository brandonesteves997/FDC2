#!/bin/bash
# Phase S1 tests (canvas, screens and files). Run in Ubuntu from the repo folder after ./build.sh:
#   ./tests/run_s1_tests.sh
# Uses a copy of nothing: old themes are only read from ~/FDC2-data/dev-data, everything written goes to a temp folder.
cd "$(dirname "$0")/.."
STUDIO=build/studio/fdc2-studio
HU_DATA="${1:-$HOME/FDC2-data/dev-data}"
T="$(mktemp -d)"
export QT_QPA_PLATFORM=offscreen QT_LOGGING_RULES="*.info=false"
pass=0; fail=0
ok()   { echo "PASS  $1"; pass=$((pass+1)); }
no()   { echo "FAIL  $1"; fail=$((fail+1)); }

[ -x "$STUDIO" ] || { echo "Build first: ./build.sh"; exit 1; }

echo "1. Convert every old theme"
if "$STUDIO" --data "$T/studio" --hu-data "$HU_DATA" --convert-to "$T/out" >"$T/convert.log" 2>&1; then
    ok "converter ran: $(tail -n 1 "$T/convert.log")"
else no "converter (see $T/convert.log)"; fi

echo "2. Packages are valid v2 files with every item and setting kept"
if python3 tests/check_packages.py "$T/out" "$HU_DATA/layouts"; then ok "package contents"; else no "package contents"; fi

echo "3. The Studio's own check accepts them"
n=0; bad=0
for f in "$T"/out/*.fdc2theme; do n=$((n+1)); "$STUDIO" --check-theme "$f" >/dev/null 2>&1 || { bad=$((bad+1)); echo "   rejected: $f"; }; done
[ "$n" -gt 0 ] && [ "$bad" -eq 0 ] && ok "$n packages pass --check-theme" || no "--check-theme ($bad of $n rejected)"

echo "4. Head Unit unpacking gives the same theme back"
first="$(ls "$T"/out/*.fdc2theme | head -n 1)"
if "$STUDIO" --install-theme "$first" --install-data "$T/hu" >"$T/install.log" 2>&1; then
    lay="$(ls "$T"/hu/layouts/pkg_*.json | head -n 1)"
    if python3 tests/check_packages.py --installed "$lay" "$first"; then ok "unpacked copy matches"; else no "unpacked copy"; fi
else no "install (see $T/install.log)"; fi

echo "5. A broken file is refused"
head -c 300 "$first" > "$T/broken.fdc2theme"
if "$STUDIO" --check-theme "$T/broken.fdc2theme" >/dev/null 2>&1; then no "broken file was accepted"; else ok "broken file refused"; fi

echo "6. A theme from a newer format says Needs update"
python3 - "$first" "$T/newer.fdc2theme" <<'PY'
import sys, zipfile, json
src, dst = sys.argv[1], sys.argv[2]
zi = zipfile.ZipFile(src); zo = zipfile.ZipFile(dst, "w", zipfile.ZIP_STORED)
for n in zi.namelist():
    b = zi.read(n)
    if n == "manifest.json":
        m = json.loads(b); m["format_version"] = 3; b = json.dumps(m).encode()
    zo.writestr(n, b)
zo.close()
PY
if "$STUDIO" --check-theme "$T/newer.fdc2theme" 2>&1 | grep -q "Needs update"; then ok "newer format shows Needs update"; else no "newer format"; fi

echo
echo "$pass passed, $fail failed.  (Files kept in $T)"
[ "$fail" -eq 0 ]
