#!/usr/bin/env bash
# Ingest a remote URL and host it. Returns a video (vid_...) in "processing".
#
# app_id is REQUIRED on this RPC even with an ak_ key: the field is validated as
# required, so an empty one is refused before the key's own app is resolved.
set -euo pipefail

curl -sS -X POST https://api.transcodely.com/transcodely.v1.VideoService/CreateFromUrl \
  -H "Authorization: Bearer ${TRANSCODELY_API_KEY:?set TRANSCODELY_API_KEY}" \
  -H "Content-Type: application/json" \
  -H "Transcodely-Version: 2026-05-03" \
  -d '{
    "app_id": "'"${TRANSCODELY_APP_ID:?set TRANSCODELY_APP_ID}"'",
    "url": "https://example.com/source.mp4",
    "title": "Launch demo",
    "visibility": "public"
  }'
