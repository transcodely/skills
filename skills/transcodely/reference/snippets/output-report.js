// Read the measurement report for a job's outputs.
//   npm install "@transcodely/sdk@>=0.3.14"
//
// There is no GetOutputReport RPC: the report rides on each JobOutput, so read
// the job. A report is absent until the output has been measured.
import { Transcodely } from "@transcodely/sdk";

const apiKey = process.env.TRANSCODELY_API_KEY;
if (!apiKey) throw new Error("set TRANSCODELY_API_KEY");
const client = new Transcodely({ apiKey });

const jobId = process.argv[2];
if (!jobId) throw new Error("usage: node output-report.js job_...");

const job = await client.jobs.get(jobId);

for (const output of job.outputs) {
  const report = output.report;
  if (!report) {
    console.log(output.id, output.status, "no report yet");
    continue;
  }

  console.log(output.id, report.container, `${report.durationSeconds}s`);
  if (report.video) {
    const v = report.video;
    console.log(`  video ${v.codec} ${v.profile ?? "-"} ${v.width}x${v.height} ${v.pixFmt ?? "-"} ${v.bitrateKbps ?? "?"}kbps ${v.hdrFormat}`);
  }
  for (const a of report.audio) {
    console.log(`  audio ${a.codec} ${a.channels ?? "?"}ch ${a.sampleRateHz ?? "?"}Hz ${a.language ?? "und"}`);
  }

  // The verdict is the part worth branching on: it says whether the file we
  // produced is what the job asked for, and names every property that differs.
  if (report.verdict?.matchesRequest) {
    console.log("  matches the request");
  } else {
    for (const m of report.verdict?.mismatches ?? []) {
      console.log(`  MISMATCH ${m.field}: expected ${m.expected}, got ${m.actual}`);
    }
  }
}
