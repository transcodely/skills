"""Verify a Transcodely webhook signature in Flask.

The single thing that breaks this: the signature is computed over the RAW
request body. Use request.get_data(), never request.get_json(), or the bytes
you hash will not be the bytes that were signed.

    pip install "transcodely>=0.3.14"
"""

import os

from flask import Flask, request
from transcodely import (
    WebhookPayloadError,
    WebhookSignatureError,
    WebhookTimestampError,
    construct_event,
)

app = Flask(__name__)


@app.post("/webhooks/transcodely")
def transcodely_webhook():
    try:
        # The secret is the WHOLE string including its whsec_ prefix.
        # Pass a list of secrets during a rotation: two v1= signatures are sent
        # for 24 hours and either may be the valid one.
        event = construct_event(
            request.get_data(),
            request.headers.get("Transcodely-Signature", ""),
            os.environ["TRANSCODELY_WEBHOOK_SECRET"],
        )
    except (WebhookSignatureError, WebhookTimestampError):
        return "invalid signature", 400
    except WebhookPayloadError:
        # A 5xx is retried; a delivery that can never parse must be a 4xx.
        return "unparseable payload", 400

    # Retries reuse the event id, so key your idempotency on it.
    print(event.id, event.type)

    # For a known event type, event.data is the decoded resource itself — a Job
    # for every job.* event — not a wrapper around one.
    if event.type == "job.succeeded":
        print(event.data.id, len(event.data.outputs))
    elif event.type == "job.failed":
        print(event.data.error_code, event.data.error_message)

    # Answer fast. Do the work after responding; a slow 2xx is retried.
    return "", 204
