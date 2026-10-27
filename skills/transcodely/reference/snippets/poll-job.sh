#!/usr/bin/env bash
# Poll a job to completion. Prefer a webhook or JobService/Watch; this is the
# last resort. Five seconds between polls is already generous — nothing about a
# transcode changes in under a second.
set -euo pipefail

JOB_ID="${1:?usage: poll-job.sh job_...}"

while :; do
  body=$(curl -sS -X POST https://api.transcodely.com/transcodely.v1.JobService/Get \
    -H "Authorization: Bearer ${TRANSCODELY_API_KEY:?set TRANSCODELY_API_KEY}" \
    -H "Content-Type: application/json" \
    -H "Transcodely-Version: 2026-05-03" \
    -d "{\"id\": \"${JOB_ID}\"}")

  status=$(printf '%s' "$body" | jq -r '.job.status')
  printf '%s %s%%\n' "$status" "$(printf '%s' "$body" | jq -r '.job.progress // 0')"

  case "$status" in
    completed|partial|failed|canceled)
      printf '%s' "$body" | jq '.job.error_code, .job.error_message'
      break
      ;;
    awaiting_confirmation)
      # Delayed start: the job waits for JobService/Confirm (or a cancel, which
      # still bills the processing fee). It will not move on its own.
      printf '%s' "$body" | jq '.job.total_estimated_cost'
      break
      ;;
  esac
  sleep 5
done
