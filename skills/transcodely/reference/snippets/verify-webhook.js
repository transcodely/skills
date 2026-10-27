// Verify a Transcodely webhook signature in Express.
//   npm install "@transcodely/sdk@>=0.3.14"
//
// The single thing that breaks this: the signature is computed over the RAW
// request body. express.json() has already parsed and discarded those bytes by
// the time your handler runs, so this route MUST use express.raw().
import express from "express";
import {
  constructEvent,
  isKnownEvent,
  WebhookPayloadError,
  WebhookSignatureError,
  WebhookTimestampError,
} from "@transcodely/sdk";

const app = express();

app.post(
  "/webhooks/transcodely",
  express.raw({ type: "application/json" }),
  (req, res) => {
    let event;
    try {
      // The secret is the WHOLE string including its whsec_ prefix.
      // Pass an array of secrets during a rotation: two v1= signatures are
      // sent for 24 hours and either may be the valid one.
      event = constructEvent(
        req.body,
        // A missing header must still be a 400: undefined would throw a
        // TypeError, answer 500, and a 5xx is retried forever.
        req.header("transcodely-signature") ?? "",
        process.env.TRANSCODELY_WEBHOOK_SECRET,
      );
    } catch (err) {
      if (err instanceof WebhookSignatureError || err instanceof WebhookTimestampError) {
        return res.status(400).send("invalid signature");
      }
      if (err instanceof WebhookPayloadError) {
        return res.status(400).send("unparseable payload");
      }
      throw err;
    }

    // Retries reuse the event id, so key your idempotency on it.
    console.log(event.id, event.type);

    // Funnel through isKnownEvent before switching. A bare switch on the open
    // union cannot narrow, and event.data collapses back to unknown.
    if (isKnownEvent(event)) {
      switch (event.type) {
        case "job.succeeded":
          console.log(event.data.id, event.data.outputs.length);
          break;
        case "job.failed":
          console.error(event.data.errorCode, event.data.errorMessage);
          break;
        default:
          break;
      }
    }

    // Answer fast. Do the work after responding; a slow 2xx is retried.
    res.status(204).end();
  },
);

app.listen(3000);
