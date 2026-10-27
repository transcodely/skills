// List the app's ingest rules. Start here when an upload did not become a job.
//   npm install "@transcodely/sdk@>=0.3.14"
//
// list() returns a Page; autoPage() walks every page for you.
import { StorageEventStatus, Transcodely } from "@transcodely/sdk";

const apiKey = process.env.TRANSCODELY_API_KEY;
if (!apiKey) throw new Error("set TRANSCODELY_API_KEY");
const client = new Transcodely({ apiKey });

for await (const rule of client.ingestRules.list({}).autoPage()) {
  console.log(rule.id, rule.originId, rule.enabled ? "enabled" : "DISABLED");
}

// Then read what actually arrived. Each event carries the outcome (received,
// matched, created, skipped, failed) and, for a skip or a failure, the reason.
for await (const event of client.ingestRules.listEvents({}).autoPage()) {
  console.log(event.id, event.objectKey, StorageEventStatus[event.status], event.reason ?? "", event.jobId ?? "");
}
