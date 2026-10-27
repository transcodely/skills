#!/usr/bin/env bash
# Verify a Transcodely webhook signature with nothing but openssl.
#
# Use an SDK verifier in real code — this exists to show exactly what is hashed,
# because that is where hand-rolled verifiers go wrong. Two shortcuts here are
# NOT acceptable in production: the secret is passed on the openssl command
# line, where other local users can read it with ps, and the final comparison
# is grep, which is not constant-time.
#
#   Header: Transcodely-Signature: t=<unix_seconds>,v1=<hex_hmac>
#   Signed: HMAC-SHA-256(secret, "<t>.<raw body bytes>")
#   Key:    the WHOLE secret string, whsec_ prefix included
#
#   verify-webhook.sh '<signature header>' body.json
set -euo pipefail

SIG_HEADER="${1:?usage: verify-webhook.sh '<Transcodely-Signature header>' <raw-body-file>}"
BODY_FILE="${2:?usage: verify-webhook.sh '<Transcodely-Signature header>' <raw-body-file>}"
SECRET="${TRANSCODELY_WEBHOOK_SECRET:?set TRANSCODELY_WEBHOOK_SECRET (whsec_...)}"
TOLERANCE=300

timestamp=$(printf '%s' "$SIG_HEADER" | tr ',' '\n' | sed -n 's/^t=//p')
[ -n "$timestamp" ] || { echo "no t= in signature header" >&2; exit 1; }

now=$(date +%s)
age=$(( now - timestamp ))
[ "$age" -lt 0 ] && age=$(( -age ))
if [ "$age" -gt "$TOLERANCE" ]; then
  echo "timestamp outside the ${TOLERANCE}s tolerance" >&2
  exit 1
fi

# The signed payload is the timestamp, a literal dot, then the body bytes
# exactly as received. Re-serializing the JSON changes the bytes and the hash.
expected=$(
  { printf '%s.' "$timestamp"; cat "$BODY_FILE"; } \
  | openssl dgst -sha256 -mac HMAC -macopt "key:${SECRET}" -hex \
  | sed 's/^.*= //'
)

# A rotation sends two v1= values for 24 hours; a match against either is valid.
if printf '%s' "$SIG_HEADER" | tr ',' '\n' | sed -n 's/^v1=//p' | grep -qxF "$expected"; then
  echo "signature ok"
else
  echo "signature mismatch" >&2
  exit 1
fi
