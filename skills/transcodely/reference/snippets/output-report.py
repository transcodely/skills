"""Read the measurement report for a job's outputs.

There is no GetOutputReport RPC: the report rides on each JobOutput, so read the
job. A report is absent until the output has been measured.

    pip install "transcodely>=0.3.14"
"""

import os
import sys

from transcodely import Transcodely

job_id = sys.argv[1] if len(sys.argv) > 1 else None
if not job_id:
    raise SystemExit("usage: python output-report.py job_...")

with Transcodely(api_key=os.environ["TRANSCODELY_API_KEY"]) as client:
    job = client.jobs.get(job_id)

    for output in job.outputs:
        if not output.HasField("report"):
            print(output.id, output.status, "no report yet")
            continue

        report = output.report
        print(output.id, report.container, f"{report.duration_seconds}s")

        if report.HasField("video"):
            v = report.video
            print(
                f"  video {v.codec} {v.profile or '-'} {v.width}x{v.height} "
                f"{v.pix_fmt or '-'} {v.bitrate_kbps or '?'}kbps {v.hdr_format}"
            )
        for a in report.audio:
            print(
                f"  audio {a.codec} {a.channels or '?'}ch "
                f"{a.sample_rate_hz or '?'}Hz {a.language or 'und'}"
            )

        # The verdict is the part worth branching on: it says whether the file
        # we produced is what the job asked for, and names every difference.
        if report.verdict.matches_request:
            print("  matches the request")
        else:
            for m in report.verdict.mismatches:
                print(f"  MISMATCH {m.field}: expected {m.expected}, got {m.actual}")
