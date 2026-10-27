// Wait for a job. jobs.watch is a server-streamed async iterator — use it
//   npm install "@transcodely/sdk@>=0.3.14"
// instead of polling. Reconnects are throttled (a bucket of 5, one token back
// every 2 seconds per caller and resource), and a stream that ends because the
// job is terminal has finished: do not reconnect through it.
import { JobStatus, Transcodely } from "@transcodely/sdk";

const apiKey = process.env.TRANSCODELY_API_KEY;
if (!apiKey) throw new Error("set TRANSCODELY_API_KEY");
const client = new Transcodely({ apiKey });

const jobId = process.argv[2];
if (!jobId) throw new Error("usage: node poll-job.js job_...");

// PARTIAL is terminal too: some outputs succeeded and were delivered, and
// job.failed still fired for the ones that did not.
const TERMINAL = new Set([
  JobStatus.COMPLETED,
  JobStatus.FAILED,
  JobStatus.CANCELED,
  JobStatus.PARTIAL,
]);

for await (const event of client.jobs.watch(jobId)) {
  const job = event.job;
  if (!job) continue;
  console.log(JobStatus[job.status], job.progress);
  // A delayed-start job parks here until somebody calls jobs.confirm (or
  // cancels, which still bills the processing fee). It will not move on its own.
  if (job.status === JobStatus.AWAITING_CONFIRMATION) {
    console.log("awaiting confirmation; estimated cost", job.totalEstimatedCost);
    break;
  }
  if (TERMINAL.has(job.status)) {
    if (job.errorCode) console.error(job.errorCode, job.errorMessage);
    break;
  }
}
