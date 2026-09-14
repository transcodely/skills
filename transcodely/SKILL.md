---
name: transcodely
description: Transcode, package and host video through the Transcodely API. Use when a task involves converting video, producing HLS or DASH, generating captions or thumbnails, applying DRM or HDR, writing renditions into the user's own S3/GCS/R2 bucket, or serving video from a CDN.
---

# Transcodely

An API that turns a source video into renditions you can stream, written either
into Transcodely-managed storage or into the customer's own bucket.

Every claim below carries a `[^n]` pointer to the page or file that proves it.
If something here disagrees with the live docs, the docs win — say so rather
than working around it.

## The one thing to get right

Prefer `managed: true` unless the user has said where outputs must go. It needs
no bucket, no credentials and no prior configuration, and it turns managed
hosting on for the app by itself on first use.[^1] Reach for `output_origin_id`
only when the user names their own storage.

## Transport

- Base URL `https://api.transcodely.com`.[^2]
- Connect-RPC over HTTP POST. The path is the full method name,
  `/transcodely.v1.JobService/Create`. There are no REST paths, no GETs and no
  path parameters — every argument goes in the JSON body.[^2]
- `Authorization: Bearer ak_...`[^2]
- `Content-Type: application/json`
- `Transcodely-Version: 2026-05-03` pins the calendar API version. **That is the
  only version the API accepts today**; omit the header to get the current one.
  Sending anything else answers `invalid_argument` with `error-code:
  invalid_api_version` and a message listing what is supported.[^3]

An `ak_` key authenticates exactly one app, so every read and write is scoped to
that app implicitly. A request carrying an `app_id` for a different app is
reported as not-found, never as a distinct permission error.[^4]

## Wire format — the two rules that break generated code

1. **All JSON field names are snake_case**: `input_url`, `output_origin_id`,
   `total_actual_cost`.[^5]
2. **All enum values are simple lowercase strings**: `pending`, `h264`, `1080p`,
   `hls`. Never `JOB_STATUS_PENDING` or `VIDEO_CODEC_H264`.[^5]

## Enum values, exactly

| Enum | Values |
|---|---|
| video codec | `h264`, `h265`, `vp9`, `av1` — note **`h265`**, not `hevc` |
| audio codec | `aac`, `opus`, `mp3` |
| resolution | `480p`, `720p`, `1080p`, `1440p`, `2160p`, `4320p` |
| output type | `mp4`, `webm`, `mkv`, `mov`, `hls`, `dash`, `adaptive` |
| quality tier | `economy`, `standard`, `premium` |
| job status | `pending`, `probing`, `awaiting_confirmation`, `processing`, `completed`, `partial`, `failed`, `canceled` |

All six lists are complete.[^6] `adaptive` produces HLS and DASH from one shared
CMAF package.[^6]

## Create a job

One output, two variants, into managed storage. Working snippets for curl,
JavaScript and Python: [`reference/snippets/`](reference/snippets/).

```bash
curl -X POST https://api.transcodely.com/transcodely.v1.JobService/Create \
  -H "Authorization: Bearer $TRANSCODELY_API_KEY" \
  -H "Content-Type: application/json" \
  -H "Idempotency-Key: $(uuidgen)" \
  -d '{
    "input_url": "https://example.com/source.mp4",
    "managed": true,
    "outputs": [{
      "type": "hls",
      "video": [
        {"codec": "h264", "resolution": "1080p", "quality": "standard"},
        {"codec": "h264", "resolution": "720p",  "quality": "standard"}
      ]
    }]
  }'
```

Exactly one input source: `input_url`, or `input_origin_id` (+ optional
`input_path`), or `input_video_id`. `output_origin_id` is required unless
`managed` is true or the input is an existing video.[^7] At most 10 outputs per
job, at most 20 video variants per output.[^7]

With `managed: true` the response also carries a `video_id`: the job writes into
managed storage and a hosted video record is created beside it.[^8]

## Hosting a video in one call

`VideoService/CreateFromUrl` ingests a remote `https://` URL and hosts it.
**It requires an explicit `app_id` even when you authenticate with an `ak_`
key** — the field is `required` in validation, so an empty one is refused before
the handler ever resolves the key's own app.[^9] `JobService/Create` has no such
requirement; its `app_id` is optional.[^7]

Poll `VideoService/Get` until `status` is `ready` (`uploading` → `processing` →
`ready`, or `error`). The link to hand a person is **`embed_url`**
(`https://play.transcodely.com/v/vid_...`), populated only for a ready video
that is not private. `playback_url` is the HLS manifest for your own player; on
apps with CDN token auth it is signed and expiring and is re-issued on every
read, so use the value from the latest response rather than caching it. There is
no field called `player_url` on the API — that name exists only on the hosted MCP
server.[^10]

## Waiting for a job

Do not poll in a tight loop. In order of preference:

1. **A webhook endpoint** subscribed to `job.succeeded` and `job.failed`.
   Deliveries are signed; verify against the **raw request body** (in Express
   that means `express.raw()`, not `express.json()`).
2. **`JobService/Watch`** — a server-streamed async iterator, exposed by all
   three SDKs. Reconnects are throttled per caller and per resource: a bucket of
   5 with one token back every 2 seconds, so a reconnect loop earns
   `watch_rate_limited`. A stream that ends because the job is terminal has
   finished; do not reconnect through it.[^11]
3. **`JobService/Get` on a backoff**, if neither is available. No per-request
   rate limit is published for reads, but nothing about a transcode changes in
   under a second — 5 seconds between polls is already generous.

Webhook event types, all 18:[^12]

`job.created`, `job.progress`, `job.succeeded`, `job.failed`, `job.canceled`,
`output.created`, `output.progress`, `output.ready`, `output.failed`,
`video.uploaded`, `video.ready`, `video.failed`, `video.deleted`,
`video.source_scheduled_for_deletion`, `app.created`, `app.updated`,
`app.spend_limit_warning`, `app.spend_limit_exceeded`.

`*` is a subscription value only and is never the `type` of a delivered event.
There is no `job.updated`; the legacy names `job.completed` and
`output.completed` are now `job.succeeded` and `output.ready`.[^12]

Signature: header `Transcodely-Signature`, format
`t=<unix_seconds>,v1=<hex_hmac>`. Compute
`HMAC-SHA-256(secret, t + "." + raw_body_bytes)`, hex-encoded, and compare in
constant time. **The HMAC key is the whole secret string including the `whsec_`
prefix.** Default timestamp tolerance is 300 seconds. During a rotation two `v1=`
values are sent for 24 hours, so accept a match against any of them.[^13] All
three SDKs ship a verifier — use it instead of hand-rolling one.

## Idempotency

Two mechanisms, and they behave **differently on a replay**:[^14]

- **`Idempotency-Key` HTTP header** (what the SDKs send): a replay answers
  `409 already_exists`. It does **not** hand back the original response — fetch
  the original with `JobService/Get`. Records are kept 24 hours.
- **`idempotency_key` request-body field**: a replay with the same body returns
  the original job directly. The key is reserved as long as that job exists.

With either mechanism, the same key with a **different body** is a `409`: the
body is compared by hash, so it must match byte for byte. Keys are app-scoped and
at most 128 characters.[^14]

## Errors

Every error carries a Connect code (the broad class), an `error-code` **response
metadata header** (the stable slug to branch on), and a human message (do not
branch on it).[^15] Validation failures come back **all at once**, never
first-error-and-stop, with field paths carrying array indices such as
`outputs[0].video[0].h264.crf`.[^15]

Two codes share one Connect code and mean opposite things: `limit_exceeded` (the
app's monthly spend cap — stop, surface it) and `queue_limit_exceeded` (the
plan's queue ceiling — back off and retry) are both `resource_exhausted`.[^16]

The full catalog, with the Connect code, HTTP status, retry answer and remedy for
every code, is generated from the API itself:
[`reference/errors.md`](reference/errors.md).

## Ids

Stripe-style prefixed NanoIDs: `job_`, `out_`, `vid_`, `app_`, `ori_`, `pst_`,
`ing_`, `whe_`, `evt_`, `ak_`.[^17] Never parse meaning out of the suffix, and
never key on the prefix alone — job outputs and outbox events both use
`out_`.[^17]

## Pricing, so you can tell the user what something costs

```
variant_cost = (duration_seconds / 60)
             × base_price × codec_mult × resolution_mult
             × framerate_mult × quality_mult × feature_mults…

billed_total = processing fee + Σ output costs + Σ confirmed fees
```

Multipliers are cumulative.[^18] A failed job bills nothing, and a failed output
inside a partly-successful job bills nothing.[^19] Thumbnails, subtitle
passthrough/convert/extract and HDR passthrough are free; DRM is 1.25×, HDR tone
mapping 1.5×, Dolby Vision 2.0×, and any pixel-burning overlay 1.1× applied once
per output.[^18] Full rate card: <https://www.transcodely.com/pricing>.

## The hosted MCP server

`https://mcp.transcodely.com/mcp`, over streamable HTTP. Two ways in: an `ak_`
key, or browser OAuth. It exposes **14 tools, 9 of which only read**.[^20]

| Tool | Reads only | Notes |
|---|---|---|
| `get_ingest_rule`, `get_job_status`, `get_output_report`, `get_usage`, `get_video`, `list_ingest_events`, `list_ingest_rules`, `list_jobs`, `list_presets` | yes | |
| `create_job`, `create_video_from_url` | no | fetch a caller-supplied URL, so `openWorldHint` is true |
| `generate_captions` | no | billable; idempotent per video and language |
| `create_preset`, `update_preset` | no | never affects a running or queued job — a job resolves its preset at create time |
| `set_spend_limit` | no | **browser OAuth session with an organization Owner or Admin role only**; an API-key session is refused |

Nothing on the server deletes or cancels anything, and nothing returns secret
material — an ingest rule's inbound secret is shown once when it is created or
rotated, and never by this server.[^20]

Two traps worth knowing: a spend limit resolves by **minimum** against the plan
ceiling, so setting one above the ceiling is a silent no-op and the tool echoes
the effective limit rather than what you asked for; and `update_preset` replaces
whole `video`/`audio` blocks, so a setting inside one cannot be cleared through
the tool, only replaced.[^20]

## What not to do

- **Never put an API key in a URL, a query string, a log line or a transcript.**
  It goes in the `Authorization` header and nowhere else. If one has leaked,
  revoke it — a revoked key never comes back.[^21]
- **Never branch on an error message.** Branch on `error-code`.[^15]
- **Never poll `Get` in a tight loop**, and never reconnect a finished `Watch`
  stream. Both earn a refusal and neither makes the encode finish sooner.[^11]
- **Do not enable hosting first.** `managed: true` and every `VideoService`
  create provision the app's storage, origin and CDN zone on first use. If
  provisioning fails you get `hosting_provisioning_failed`, which is ours and
  clears on a retry of the same request.[^1]
- **Do not write code for what this API does not do**: live streaming, editing
  or clip assembly beyond a single `clip` range, dubbing or translation.
- **Content-aware / per-title encoding is not purchasable today.** The schema
  accepts a `content_aware` config and the rate card has rows for it, but
  `CreateJob` rejects it with `parameter_unsupported`. Do not offer it.[^22]
- **Dolby Vision and HDR10+ are accepted and priced, and the worker does not yet
  produce their dynamic metadata.** Say so rather than promising the output.[^22]

---

[^1]: `docs/reference/api-conventions.md`, "Limit-related error codes" — `JobService.Create` with `managed: true`, and every `VideoService` create, enable managed hosting for the app on first use.
[^2]: <https://www.transcodely.com/docs/getting-started/quickstart>
[^3]: api `internal/apiversion/apiversion.go` — `Header = "Transcodely-Version"`, `Current = "2026-05-03"`, and `versions` holds that one entry.
[^4]: `docs/reference/api-conventions.md`, "Entity hierarchy (multi-tenancy)".
[^5]: `docs/reference/api-conventions.md`, "snake_case JSON" and "Lowercase enums"; enforced by `internal/connect/codec.go`.
[^6]: `proto/transcodely/v1/common.proto` — `VideoCodec`, `AudioCodec`, `Resolution`, `QualityTier`, `OutputFormat`; `proto/transcodely/v1/job.proto` — `JobStatus`.
[^7]: `proto/transcodely/v1/job.proto`, `CreateJobRequest` and `OutputSpec` validation rules.
[^8]: <https://www.transcodely.com/docs/getting-started/quickstart>
[^9]: `proto/transcodely/v1/video.proto`, `CreateFromUrlRequest.app_id` carries `(buf.validate.field).required = true`; verified by running protovalidate against an empty value.
[^10]: `proto/transcodely/v1/video.proto`, the `Video` message and its playback-surface comments; `internal/connect/embed.go` builds `embed_url`.
[^11]: api `internal/realtime/reconnect_limiter.go` — capacity 5, one token every 2 s, keyed by caller identity plus resource; `internal/connect/watch_guard.go`.
[^12]: api `internal/domain/webhook.go`, `WebhookEventTypes()`. The live docs page currently says 16 and omits `video.ready` and `video.failed`; the Go list is the source of truth.
[^13]: <https://www.transcodely.com/docs/core-concepts/webhooks>
[^14]: <https://www.transcodely.com/docs/resources/idempotency>
[^15]: <https://www.transcodely.com/docs/resources/errors>; `docs/reference/api-conventions.md`, "Stripe-style error format".
[^16]: `docs/reference/api-conventions.md`, "Limit-related error codes".
[^17]: api `CLAUDE.md`, the ID-prefix table, including the documented `out_` collision.
[^18]: `docs/reference/pricing.md`, "Cost formula (per variant)" and "Feature pricing multipliers".
[^19]: `docs/reference/api-conventions.md`, "Output error codes".
[^20]: The server's own tool export, `go run ./cmd/mcp --dump-tools`, vendored as `tools.json` in `transcodely/mcp`.
[^21]: <https://www.transcodely.com/docs/core-concepts/api-keys>
[^22]: `docs/reference/pricing.md`, "Feature pricing multipliers" — per-title and auto-ABR rows are real and unreachable; api `CLAUDE.md`, "Status / future work".
