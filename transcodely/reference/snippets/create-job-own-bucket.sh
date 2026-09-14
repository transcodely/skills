#!/usr/bin/env bash
# Transcode into a bucket you own: an adaptive (HLS + DASH from one CMAF
# package) output written to a storage origin you created beforehand.
#
# output_origin_id is required whenever `managed` is not true.
set -euo pipefail

curl -sS -X POST https://api.transcodely.com/transcodely.v1.JobService/Create \
  -H "Authorization: Bearer ${TRANSCODELY_API_KEY:?set TRANSCODELY_API_KEY}" \
  -H "Content-Type: application/json" \
  -H "Transcodely-Version: 2026-05-03" \
  -H "Idempotency-Key: $(uuidgen)" \
  -d '{
    "input_url": "https://example.com/source.mp4",
    "output_origin_id": "'"${TRANSCODELY_ORIGIN_ID:?set TRANSCODELY_ORIGIN_ID}"'",
    "output_path_template": "videos/{job_id}/",
    "outputs": [{
      "type": "adaptive",
      "video": [
        {"codec": "h264", "resolution": "1080p", "quality": "standard"},
        {"codec": "h264", "resolution": "720p",  "quality": "standard"},
        {"codec": "h264", "resolution": "480p",  "quality": "economy"}
      ],
      "audio": [{"language": "eng", "is_default": true}]
    }]
  }'
