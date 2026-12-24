#!/bin/bash
# Makes the FDC2 Android app's signing key, once, and gives it to GitHub so every build is signed with it.
# Run it in Ubuntu from the project folder:   ./scripts/make-signing-key.sh
# Needs: openssl (part of Ubuntu) and gh, logged in to GitHub.
set -e
cd "$(dirname "$0")/.."

fail() { echo; echo "STOPPED: $1"; exit 1; }
command -v gh >/dev/null || fail "gh (GitHub's tool) is not installed."
gh auth status >/dev/null 2>&1 || fail "gh is not logged in. Run: gh auth login"

# the backup goes beside the project's other files on the Windows side, else in the home folder; never in this folder
KEEP="$HOME/FDC2 signing key"
for d in /mnt/c/Users/*/Downloads/"FDC2 project"; do [ -d "$d" ] && KEEP="$d/signing key" && break; done
P12="$KEEP/fdc2-signing-key.p12"
PASSFILE="$KEEP/password.txt"

if [ -f "$P12" ] && [ -f "$PASSFILE" ]; then
    echo "The key already exists, using it: $KEEP"
elif [ -e "$P12" ] || [ -e "$PASSFILE" ]; then
    fail "only half of the key is in $KEEP. Nothing was changed."
else
    if gh secret list | grep -q '^FDC2_KEYSTORE_B64'; then
        fail "GitHub already has a signing key but its backup is not in $KEEP. Nothing was changed."
    fi
    mkdir -p "$KEEP"
    T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
    umask 077
    openssl rand -hex 24 > "$T/pass"
    openssl req -x509 -newkey rsa:4096 -sha256 -days 10950 -nodes -subj "/CN=FDC2" \
        -keyout "$T/key.pem" -out "$T/cert.pem" 2>/dev/null
    openssl pkcs12 -export -name fdc2 -inkey "$T/key.pem" -in "$T/cert.pem" -passout "file:$T/pass" -out "$T/fdc2.p12"
    openssl pkcs12 -in "$T/fdc2.p12" -passin "file:$T/pass" -noout 2>/dev/null || fail "the new key could not be read back."
    cp "$T/fdc2.p12" "$P12"
    cp "$T/pass" "$PASSFILE"
    echo "New key made, backup in: $KEEP"
fi

base64 -w0 "$P12" | gh secret set FDC2_KEYSTORE_B64
tr -d '\r\n' < "$PASSFILE" | gh secret set FDC2_KEYSTORE_PASS
echo "--- signing key OK: GitHub will use it from the next build on ---"
echo "Keep the 'signing key' folder private and don't delete it."
