#!/bin/bash
# Checks the APPLE_ secrets and writes the upload key to $1, mending what
# copy and paste does to it. Says what is wrong, never what a secret contains.
set -euo pipefail
bad=0
say() { echo "::error::$1"; bad=1; }
trim() { printf '%s' "$1" | tr -d '[:space:]"'; }
TEAM=$(trim "$TEAM"); KEY_ID=$(trim "$KEY_ID"); ISSUER=$(trim "$ISSUER")
[[ $TEAM =~ ^[A-Z0-9]{10}$ ]] || say "APPLE_TEAM_ID should be 10 capital letters and digits; it has ${#TEAM} characters"
[[ $KEY_ID =~ ^[A-Z0-9]{10}$ ]] || say "APPLE_KEY_ID should be 10 capital letters and digits; it has ${#KEY_ID} characters"
[[ $ISSUER =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || say "APPLE_ISSUER_ID should be 36 characters with four dashes; it has ${#ISSUER}"
# Only the text between the BEGIN and END lines matters; any dashes, spaces or lost line breaks do not
body=$(printf '%s' "$KEY" | tr -d '\r' | sed 's/\\n/ /g' | tr '\n' ' ' | sed -E 's/[-–—]+ *BEGIN[A-Z ]*[-–—]+//; s/[-–—]+ *END[A-Z ]*[-–—]+//' | tr -d '[:space:]"')
umask 077; mkdir -p "$(dirname "$1")"
{ echo "-----BEGIN PRIVATE KEY-----"; printf '%s\n' "$body" | fold -w 64; echo "-----END PRIVATE KEY-----"; } > "$1"
if ! openssl pkey -in "$1" -noout 2>/dev/null; then
  rm -f "$1"; odd=$(printf '%s' "$body" | tr -d 'A-Za-z0-9+/=' | wc -c | tr -d ' ')
  say "APPLE_KEY_P8 is not a readable key: ${#body} characters between BEGIN and END (Apple's have about 200), $odd of them not allowed in a key"
fi
[ $bad = 0 ] || exit 1
for v in "$TEAM" "$KEY_ID" "$ISSUER" "$body"; do echo "::add-mask::$v"; done      # build logs are public
printf 'TEAM=%s\nKEY_ID=%s\nISSUER=%s\n' "$TEAM" "$KEY_ID" "$ISSUER" > "$1.ids"      # a file, so that xcodebuild never sees them as settings
echo "All four secrets look right"
