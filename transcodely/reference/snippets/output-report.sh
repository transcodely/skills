#!/usr/bin/env bash
# Read the measurement report for a job's outputs.
#
# There is no GetOutputReport RPC: the report rides on each JobOutput, so read
# the job. It is what the produced file turned out to BE, measured from the
# written file, plus the verdict of comparing that against what was asked for.
set -euo pipefail

JOB_ID="${1:?usage: output-report.sh job_...}"

curl -sS -X POST https://api.transcodely.com/transcodely.v1.JobService/Get \
  -H "Authorization: Bearer ${TRANSCODELY_API_KEY:?set TRANSCODELY_API_KEY}" \
  -H "Content-Type: application/json" \
  -H "Transcodely-Version: 2026-05-03" \
  -d "{\"id\": \"${JOB_ID}\"}" \
| jq '.job.outputs[] | {
    id,
    status,
    container: .report.container,
    duration_seconds: .report.duration_seconds,
    video: .report.video,
    audio: .report.audio,
    matches_request: .report.verdict.matches_request,
    mismatches: .report.verdict.mismatches
  }'
