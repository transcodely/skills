// List the app's ingest rules. Start here when an upload did not become a job.
//
// list() returns a Page; autoPage() walks every page for you.
import { Transcodely } from "@transcodely/sdk";

const client = new Transcodely({ apiKey: process.env.TRANSCODELY_API_KEY });

for await (const rule of client.ingestRules.list({}).autoPage()) {
  console.log(rule.id, rule.originId, rule.enabled ? "enabled" : "DISABLED");
}

// Then read what actually arrived. Each event carries the outcome (received,
// matched, created, skipped, failed) and, for a skip or a failure, the reason.
for await (const event of client.ingestRules.listEvents({}).autoPage()) {
  console.log(event.id, event.objectKey, event.status, event.reason ?? "", event.jobId ?? "");
}
