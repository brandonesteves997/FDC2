#!/bin/bash
# Phase S3 tests (Test Drive tab and standards checks). Run in Ubuntu from the repo folder after ./build.sh:
#   ./tests/run_s3_tests.sh
# Old themes are only read from ~/FDC2-data/dev-data; everything written goes to a temp folder.
# The checks that measure the rendered screen (text size, contrast, night glare, touch size) need the Studio window:
# they are in the S3 checklist, not here.
cd "$(dirname "$0")/.."
STUDIO=build/studio/fdc2-studio
HU_DATA="${1:-$HOME/FDC2-data/dev-data}"
T="$(mktemp -d)"
export QT_QPA_PLATFORM=offscreen QT_LOGGING_RULES="*.info=false"
pass=0; fail=0
ok()   { echo "PASS  $1"; pass=$((pass+1)); }
no()   { echo "FAIL  $1"; fail=$((fail+1)); }

[ -x "$STUDIO" ] || { echo "Build first: ./build.sh"; exit 1; }

echo "1. The built-in simulator's Redline sweep reaches the car-data decoder (7000 rpm, 155 mph)"
out="$("$STUDIO" --data "$T/drive" --drive-test 2>&1)"
echo "$out" | grep "^Decoded" | sed 's/^/   /'
echo "$out" | grep -q "^OK" && ok "simulator feeds the real decoder" || no "simulator ($out)"

echo "2. Convert the old themes to have something to check"
if "$STUDIO" --data "$T/studio" --hu-data "$HU_DATA" --convert-to "$T/out" >"$T/convert.log" 2>&1; then
    ok "converter ran: $(tail -n 1 "$T/convert.log")"
else no "converter (see $T/convert.log)"; fi
first="$(ls "$T"/out/*.fdc2theme 2>/dev/null | head -n 1)"
[ -n "$first" ] || { echo "No themes to test with"; exit 1; }

# make a test copy of a theme: $1 source, $2 destination, $3 python code run on (manifest m, layout lay)
variant() {
python3 - "$1" "$2" "$3" <<'PY'
import sys, zipfile, json
src, dst, code = sys.argv[1], sys.argv[2], sys.argv[3]
zi = zipfile.ZipFile(src); zo = zipfile.ZipFile(dst, "w", zipfile.ZIP_STORED)
m = json.loads(zi.read("manifest.json")); lay = json.loads(zi.read("layout.json"))
before = {i["id"] for i in lay["items"]}
exec(code)
after = {i["id"] for i in lay["items"]}
for n in zi.namelist():
    b = zi.read(n)
    if n == "manifest.json": b = json.dumps(m).encode()
    if n == "layout.json": b = json.dumps(lay).encode()
    if n.startswith("widgets/") and n[8:-5] in (before - after): continue
    zo.writestr(n, b)
zo.close()
PY
}

echo "3. Cluster mode without a speed gauge or fuel gauge is refused (Save and Export use this check)"
variant "$first" "$T/nofuel.fdc2theme" 'm["theme_mode"]="cluster"; lay["items"]=[i for i in lay["items"] if i["type"] not in ("fuel","speed")]'
res="$("$STUDIO" --check-standards "$T/nofuel.fdc2theme" 2>&1)"; code=$?
if [ $code -ne 0 ] && echo "$res" | grep -q "needs a fuel gauge" && echo "$res" | grep -q "needs a speed"; then ok "refused: $(echo "$res" | grep -m1 'needs')"
else no "cluster refusal: $res"; fi

echo "4. Warning lamps covered by another item are refused (any mode)"
variant "$first" "$T/covered.fdc2theme" '
lamps=[i for i in lay["items"] if i["type"]=="lamps"]
if not lamps:
    lay["items"].append({"id":"lamps_t","type":"lamps","x":0.4,"y":0.4,"w":0.2,"h":0.1,"z":1}); lamps=lay["items"][-1:]
L=lamps[0]
top=max([i.get("z",0) for i in lay["items"]]+[0])+1
lay["items"].append({"id":"cover_t","type":"clock","x":L["x"],"y":L["y"],"w":L["w"],"h":L["h"],"z":top})'
res="$("$STUDIO" --check-standards "$T/covered.fdc2theme" 2>&1)"; code=$?
if [ $code -ne 0 ] && echo "$res" | grep -q "Warning lamps are covered"; then ok "refused: $(echo "$res" | grep -m1 'covered')"
else no "covered lamps: $res"; fi

echo "5. The same theme in Head unit mode with nothing covered passes the file checks"
variant "$first" "$T/hu.fdc2theme" '
m["theme_mode"]="head_unit"
lay["items"]=[i for i in lay["items"] if i["type"]!="lamps"]
lay["items"].append({"id":"lamps_t","type":"lamps","x":0.0,"y":0.0,"w":0.2,"h":0.08,"z":999})'
res="$("$STUDIO" --check-standards "$T/hu.fdc2theme" 2>&1)"; code=$?
if [ $code -eq 0 ]; then ok "head unit mode: $(echo "$res" | tail -n 1)"; else no "head unit mode: $res"; fi

echo "6. Every converted theme, for information (BLOCKED here means Save and Export will say why)"
for f in "$T"/out/*.fdc2theme; do
    r="$("$STUDIO" --check-standards "$f" 2>&1 | tail -n 1)"
    echo "   $(basename "$f"): $r"
done

echo
echo "$pass passed, $fail failed.  (Files kept in $T)"
[ "$fail" -eq 0 ]
