"""Wait for a job.

jobs.watch is a streaming generator — use it instead of polling. Reconnects are
throttled (a bucket of 5, one token back every 2 seconds per caller and
resource), and a stream that ends because the job is terminal has finished: do
not reconnect through it.

    pip install "transcodely>=0.3.14"
"""

import os
import sys

from transcodely import JobStatus, Transcodely

# PARTIAL is terminal too: some outputs succeeded and were delivered, and
# job.failed still fired for the ones that did not.
TERMINAL = {
    JobStatus.JOB_STATUS_COMPLETED,
    JobStatus.JOB_STATUS_FAILED,
    JobStatus.JOB_STATUS_CANCELED,
    JobStatus.JOB_STATUS_PARTIAL,
}

job_id = sys.argv[1] if len(sys.argv) > 1 else None
if not job_id:
    raise SystemExit("usage: python poll-job.py job_...")

with Transcodely(api_key=os.environ["TRANSCODELY_API_KEY"]) as client:
    for event in client.jobs.watch(job_id):
        job = event.job
        print(JobStatus.Name(job.status), job.progress)
        # A delayed-start job parks here until somebody calls jobs.confirm (or
        # cancels, which still bills the processing fee). It will not move on
        # its own.
        if job.status == JobStatus.JOB_STATUS_AWAITING_CONFIRMATION:
            print("awaiting confirmation; estimated cost", job.total_estimated_cost)
            break
        if job.status in TERMINAL:
            if job.error_code:
                print(job.error_code, job.error_message, file=sys.stderr)
            break
