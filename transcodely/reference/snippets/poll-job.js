// Wait for a job. jobs.watch is a server-streamed async iterator — use it
// instead of polling. Reconnects are throttled (a bucket of 5, one token back
// every 2 seconds per caller and resource), and a stream that ends because the
// job is terminal has finished: do not reconnect through it.
import { Transcodely } from "@transcodely/sdk";

const client = new Transcodely({ apiKey: process.env.TRANSCODELY_API_KEY });

const jobId = process.argv[2];
if (!jobId) throw new Error("usage: node poll-job.js job_...");

// Numeric on purpose. The published SDK's JobStatus enum stops at CANCELED (6)
// and has no member for PARTIAL (7) or AWAITING_CONFIRMATION (8), so naming
// them through the enum would not compile. 7 is a real terminal state: some
// outputs succeeded and were delivered, and job.failed still fired.
const TERMINAL = new Set([4, 5, 6, 7]); // completed, failed, canceled, partial

for await (const event of client.jobs.watch(jobId)) {
  const job = event.job;
  if (!job) continue;
  console.log(job.status, job.progress);
  if (TERMINAL.has(job.status)) {
    if (job.errorCode) console.error(job.errorCode, job.errorMessage);
    break;
  }
}
