#!/usr/bin/env bash
# List the app's ingest rules: the standing instructions that turn an object
# landing in a storage origin into a transcoding job.
#
# Start here when an upload did not become a job — a disabled rule and a filter
# that did not match look identical from the outside. No secret material is
# returned: a rule's inbound secret is shown once, when it is created or
# rotated, and never on a read.
set -euo pipefail

curl -sS -X POST https://api.transcodely.com/transcodely.v1.IngestRuleService/List \
  -H "Authorization: Bearer ${TRANSCODELY_API_KEY:?set TRANSCODELY_API_KEY}" \
  -H "Content-Type: application/json" \
  -H "Transcodely-Version: 2026-05-03" \
  -d '{"pagination": {"limit": 50}}' \
| jq '.rules[] | {id, origin_id, enabled, filters}'
