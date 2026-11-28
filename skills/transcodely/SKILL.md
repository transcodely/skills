---
name: transcodely
description: Transcode, package and host video through the Transcodely API. Use when a task involves converting video, producing HLS or DASH, generating captions, transcripts, AI insights or thumbnails, applying DRM or HDR, writing renditions into the user's own S3/GCS/R2 bucket, or serving video from a CDN.
---

# Transcodely

An API that turns a source video into renditions you can stream, written either
into Transcodely-managed storage or into the customer's own bucket.

Every claim below carries a `[^n]` pointer to the page or file that proves it.
If something here disagrees with the live docs, the docs win. Say so rather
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
  path parameters. Every argument goes in the JSON body.[^2]
- `Authorization: Bearer ak_...`[^2]
- `Content-Type: application/json`
- `Transcodely-Version: 2026-05-03` pins the calendar API version. **That is the
  only version the API accepts today**; omit the header to get the current one.
  Sending anything else answers `invalid_argument` with `error-code:
  invalid_api_version`, and the `Transcodely-Supported-Versions` response header
  lists what is accepted.[^3]

An `ak_` key authenticates exactly one app, so every read and write is scoped to
that app implicitly. A request that names a **different** app's `app_id` with an
`ak_` key is refused with `forbidden` (Connect `permission_denied`, HTTP 403).
That refusal is decided from the request alone, so it never reveals whether the
other app exists. The not-found answer for a foreign app belongs to signed-in
dashboard sessions, not to API keys.[^4]

## Wire format: the two rules that break generated code

1. **All JSON field names are snake_case**: `input_url`, `output_origin_id`,
   `total_actual_cost`.[^5]
2. **All enum values are simple lowercase strings**: `pending`, `h264`, `1080p`,
   `hls`. Never `JOB_STATUS_PENDING` or `VIDEO_CODEC_H264`.[^5]

## Enum values, exactly

| Enum | Values |
|---|---|
| video codec | `h264`, `h265`, `vp9`, `av1`. Note **`h265`**, not `hevc` |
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
  -d '{
    "input_url": "https://example.com/source.mp4",
    "managed": true,
    "idempotency_key": "order-4711-transcode",
    "outputs": [{
      "type": "hls",
      "video": [
        {"codec": "h264", "resolution": "1080p", "quality": "standard"},
        {"codec": "h264", "resolution": "720p",  "quality": "standard"}
      ]
    }]
  }'
```

The idempotency key is derived from the caller's own work item, so a retry of
the same request sends the same key. A fresh random key per attempt defeats the
point: a retry would create a second job. See [Idempotency](#idempotency).

Exactly one input source: `input_url`, or `input_origin_id` (+ optional
`input_path`), or `input_video_id`. `output_origin_id` is required unless
`managed` is true or the input is an existing video.[^7] At most 10 outputs per
job, at most 20 video variants per output.[^7] The input URL must be a public
http(s) address; private and internal hosts are refused at create with
`invalid_input_url`.[^15]

With `managed: true` the response also carries a `video_id`: the job writes into
managed storage and a hosted video record is created beside it.[^8]

**Delayed start.** With `delayed_start: true` the job probes the source and then
parks in `awaiting_confirmation` with its cost estimate. `JobService/Confirm`
starts the encode. Canceling instead is **not free**: the job already ran on a
real machine, so the processing fee is billed.[^19]

## Hosting a video in one call

`VideoService/CreateFromUrl` ingests a remote `https://` URL and hosts it.
**It requires an explicit `app_id` even when you authenticate with an `ak_`
key.** The field is `required` in validation, so an empty one is refused before
the handler ever resolves the key's own app.[^9] `JobService/Create` has no such
requirement; its `app_id` is optional.[^7]

Poll `VideoService/Get` until `status` is `ready` (`uploading` → `processing` →
`ready`, or `error`), or use `VideoService/Watch`. The link to hand a person is
**`embed_url`** (`https://play.transcodely.com/v/vid_...`), populated only for a
ready video that is not private. `playback_url` is the HLS manifest for your own
player. On apps with CDN token auth it is signed and expiring and is re-issued
on every read, so use the value from the latest response rather than caching it.
There is no field called `player_url` on the API. That name exists only on the
hosted MCP server.[^10]

## Captions, transcripts and AI insights

- **Captions in the same call.** `auto_captions: true` on `CreateFromUrl`
  generates a WebVTT caption track inside the transcode job, language
  auto-detected. It is billed per source minute, and only when a track is
  actually delivered.[^9]
- **Captions for a video you already have.** Create a job with
  `input_video_id` and one output that has no video variants and a single
  subtitle track, `{"operation": "generate", "language": "auto",
  "output_format": "webvtt"}`. This needs the video's original source to still
  exist. Once the source has been deleted, a hosted video usually has only
  streaming renditions, and the request is refused at create on
  `input_video_id`. Prefer `auto_captions` at ingest when captions may be
  wanted later.[^11]
- **Transcripts.** Generated caption tracks carry transcript renditions in
  `txt`, `md` and `json` on the video's `text_tracks`.[^10]
- **Insights** are title suggestions, a summary, key points, chapters,
  questions, key terms, quotable highlights and topics, produced from the
  captions. Ask for them with `auto_insights: true` (which requires
  `auto_captions: true`) or, for a video that already has captions, with
  `VideoService/GenerateInsights`. No re-transcription happens. A video with no
  captions is refused with `captions_required`. They surface on
  `Video.insights`, and the `video.insights.ready` / `video.insights.failed`
  webhooks fire when they finish. The transcript text is processed by
  Anthropic.[^12]
- **SEO markup.** `VideoService/GetSeoMarkup` returns schema.org `VideoObject`
  JSON-LD, a video sitemap entry and an HTML fragment for a ready public or
  unlisted video.[^12]

## Waiting for a job

Do not poll in a tight loop. In order of preference:

1. **A webhook endpoint** subscribed to `job.succeeded` and `job.failed`.
   Deliveries are signed; verify against the **raw request body** (in Express
   that means `express.raw()`, not `express.json()`).
2. **`JobService/Watch`**, a server-streamed async iterator exposed by all
   three SDKs. Reconnects are throttled per caller and per resource: a bucket of
   5 with one token back every 2 seconds, so a reconnect loop earns
   `watch_rate_limited`. A stream that ends because the job is terminal has
   finished; do not reconnect through it.[^13]
3. **`JobService/Get` on a backoff**, if neither is available. No per-request
   rate limit is published for reads, but nothing about a transcode changes in
   under a second. Five seconds between polls is already generous.

Terminal statuses are `completed`, `partial`, `failed` and `canceled`. A
delayed-start job stops at `awaiting_confirmation` and waits for a person, so a
wait loop has to exit there too.

Webhook event types, all 22:[^14]

`job.created`, `job.progress`, `job.succeeded`, `job.failed`, `job.canceled`,
`job.insights.ready`, `job.insights.failed`,
`output.created`, `output.progress`, `output.ready`, `output.failed`,
`video.uploaded`, `video.ready`, `video.failed`, `video.deleted`,
`video.source_scheduled_for_deletion`, `video.insights.ready`,
`video.insights.failed`, `app.created`, `app.updated`,
`app.spend_limit_warning`, `app.spend_limit_exceeded`.

`*` is a subscription value only and is never the `type` of a delivered event.
There is no `job.updated`; the legacy names `job.completed` and
`output.completed` are now `job.succeeded` and `output.ready`.[^14]

Signature: header `Transcodely-Signature`, format
`t=<unix_seconds>,v1=<hex_hmac>`. Compute
`HMAC-SHA-256(secret, t + "." + raw_body_bytes)`, hex-encoded, and compare in
constant time. **The HMAC key is the whole secret string including the `whsec_`
prefix.** Default timestamp tolerance is 300 seconds. During a rotation two `v1=`
values are sent for 24 hours, so accept a match against any of them.[^14] All
three SDKs ship a verifier. Use it instead of hand-rolling one.

## Idempotency

Two mechanisms, and they behave **differently on a replay**:[^16]

- **`Idempotency-Key` HTTP header**: a replay answers `409 already_exists`. It
  does **not** hand back the original response; fetch the original with
  `JobService/Get`. Records are kept 24 hours.
- **`idempotency_key` request-body field** on `JobService/Create`: a replay with
  the same body returns the original job directly. The key is reserved as long
  as that job exists, and is at most 128 characters.

With either mechanism, the same key with a **different request** is a `409`.
The decoded request is compared by hash, so it must be semantically identical;
formatting and JSON field order do not matter. Keys are scoped to the app.[^16]

The JavaScript and Python SDKs send a fresh `Idempotency-Key` header on every
write call and reuse it across their own automatic retries. On `jobs.create`
they also fill the body field with a random value unless you supply one. That
protects the SDK's retries, not yours: to make **your** retry of a job create
safe, set the body field (`idempotencyKey` / `idempotency_key`) to a value
derived from your own work item.[^27]

## Errors

Every error carries a Connect code (the broad class), an `error-code` **response
metadata header** (the stable slug to branch on), and a human message (do not
branch on it).[^17] Validation failures come back **all at once**, never
first-error-and-stop, with field paths carrying array indices such as
`outputs[0].video[0].h264.crf`.[^17]

Two codes share one Connect code and mean opposite things: `limit_exceeded` (the
app's monthly spend cap: stop and surface it) and `queue_limit_exceeded` (the
plan's queue ceiling: back off and retry) are both `resource_exhausted`.[^18]

The full catalog, with the Connect code, HTTP status, retry answer and remedy for
every code, is generated from the API itself:
[`reference/errors.md`](reference/errors.md).

## Ids

Stripe-style prefixed NanoIDs: `job_`, `out_`, `vid_`, `app_`, `ori_`, `pst_`,
`ing_`, `whe_`, `evt_`, `ak_`.[^20] Never parse meaning out of the suffix, and
never key on the prefix alone: job outputs and outbox events both use
`out_`.[^20]

## Pricing, so you can tell the user what something costs

**Read the account's real prices from `AppService/GetPricing`.** An account can
have custom rates, so the public list price is not always what it pays. The
response lists every chargeable item with its rate and unit, flags `custom:
true` where the account has its own rate, and shows the list price beside it.
Prices are fixed when work is created, so a change applies only to work created
after it.[^19]

```
variant_cost = (duration_seconds / 60)
             × base_price × codec_mult × resolution_mult
             × framerate_mult × quality_mult × feature_mults…

billed_total = processing fee + Σ output costs + Σ confirmed fees
```

- Multipliers are cumulative, and a feature multiplier applies to the whole
  output, not to one variant.[^19]
- Thumbnails, subtitle passthrough/convert/extract and HDR passthrough are free.
  DRM is 1.25×, Dolby Vision 2.0×, per-title encoding 1.5×, and any
  pixel-burning overlay (a watermark or burned-in subtitles) 1.1× applied once
  per output.[^19]
- AI captions are a per-source-minute fee. AI insights are a per-video fee plus
  a per-source-minute fee, charged only when the insights are ready.[^19]
- **The processing fee** is a flat per-job charge scaled by the job's size
  class. It is billed once an encoder picks the job up. Canceling a job still
  `pending` costs nothing; canceling after it left `pending` bills the fee, and
  so does declining a delayed-start job.[^19]
- A failed job bills nothing, and a failed output inside a partly-successful job
  bills nothing.[^21]

Quote amounts from `GetPricing` rather than from memory. The public list is at
<https://www.transcodely.com/pricing>.

## Feature availability today

- **Per-title encoding is available.** Set `content_aware: {"mode":
  "per_title"}` on an output. It needs at least one rendition that is not pinned
  to an explicit bitrate, and an effective encode window of at least two
  minutes; shorter sources are refused at probe with
  `per_title_source_too_short`. An output whose search did not choose a CRF is
  billed at 1.0× instead of 1.5×.[^22]
- **`auto_abr` is not available.** `CreateJob` rejects it with
  `parameter_unsupported`. Do not offer it.[^22]
- **HDR tone mapping (`hdr.mode: tonemap`) is not available.** It is refused at
  create with `parameter_unsupported`. HDR `passthrough` and `force` work.[^23]
- **HDR10+ encodes as static HDR10.** The format is accepted and priced like
  HDR10, and the per-scene dynamic metadata is not produced.[^23]
- **Dolby Vision is accepted and billed at 2.0×, and the worker does not yet
  produce Dolby Vision metadata.** Say so rather than promising the output.[^24]

## The hosted MCP server

`https://mcp.transcodely.com/mcp`, over streamable HTTP. Two ways in: an `ak_`
key, or browser OAuth. It exposes **27 tools, 13 of which only read**.[^25]

| Tool | Reads only | Notes |
|---|---|---|
| `get_import`, `get_ingest_rule`, `get_job_status`, `get_output_report`, `get_pricing`, `get_seo_markup`, `get_transcript`, `get_usage`, `get_video`, `list_ingest_events`, `list_ingest_rules`, `list_jobs`, `list_presets` | yes | |
| `create_job`, `create_video_from_url` | no | fetch a caller-supplied URL, so `openWorldHint` is true |
| `generate_captions` | no | billable; idempotent per video and language |
| `generate_insights` | no | billable; needs existing captions, and does not re-transcribe |
| `generate_highlights` | no | billable at the encoding rate on the clipped minutes only; needs ready insights |
| `translate_captions` | no | billable per source minute per language; translates existing AI captions, nothing is re-transcribed |
| `restyle_captions` | no | free; re-cuts existing AI captions into another cue style and replaces that style's track when the job completes; listed only while the deployment has cue styles switched on |
| `set_default_caption_style` | no | free and immediate; picks which existing caption style the player selects; listed only while the deployment has cue styles switched on |
| `upload_captions` | no | free; attaches a caption file you already have (SubRip or WebVTT, UTF-8, at most 5 MB) by public URL; a second uploaded track for the same language and kind is refused with `already_exists` unless `replace` is true; a bad file is refused with `text_track_invalid` or `text_track_too_large`; a signed-in user needs the organization **member** role |
| `create_import` | no | free; quotes a bulk import of 1 to 1000 source URLs and leaves it in `draft`, so nothing is fetched, encoded or charged; a signed-in user needs the organization **member** role |
| `start_import` | no | **billable**; every item of a draft import becomes a billed hosted video, stopped by the spend cap you pass (`max_spend_eur`) and by the app's monthly limit; show the `create_import` quote and agree the cap first; a signed-in user needs the organization **member** role |
| `create_preset`, `update_preset` | no | never affects a running or queued job, because a job resolves its preset at create time |
| `set_spend_limit` | no | **browser OAuth session with an organization Owner or Admin role only**; an API-key session is refused |

Nothing on the server deletes or cancels anything, and nothing returns secret
material. An ingest rule's inbound secret is shown once when it is created or
rotated, and never by this server.[^25]

Two traps worth knowing. A spend limit resolves by **minimum** against the plan
ceiling, so setting one above the ceiling is a silent no-op and the tool echoes
the effective limit rather than what you asked for. And `update_preset` replaces
whole `video`/`audio` blocks, so a setting inside one cannot be cleared through
the tool, only replaced.[^25]

## What not to do

- **Never put an API key in a URL, a query string, a log line or a transcript.**
  It goes in the `Authorization` header and nowhere else. If one has leaked,
  revoke it. A revoked key never comes back.[^26]
- **Never branch on an error message.** Branch on `error-code`.[^17]
- **Never poll `Get` in a tight loop**, and never reconnect a finished `Watch`
  stream. Both earn a refusal and neither makes the encode finish sooner.[^13]
- **Do not enable hosting first.** `managed: true` and every `VideoService`
  create provision the app's storage, origin and CDN zone on first use. If
  provisioning fails you get `hosting_provisioning_failed`, which is ours and
  clears on a retry of the same request.[^1]
- **Do not write code for what this API does not do**: live streaming, editing
  or clip assembly beyond a single `clip` range, or dubbing. Caption
  translation exists (`translate_captions`); audio translation does not.

---

[^1]: `docs/reference/api-conventions.md`, "Limit-related error codes": `JobService.Create` with `managed: true`, and every `VideoService` create, enable managed hosting for the app on first use.
[^2]: <https://www.transcodely.com/docs/getting-started/quickstart>
[^3]: api `internal/apiversion/apiversion.go`: `Current = "2026-05-03"`, and `versions` holds that one entry. `internal/connect/version_interceptor.go` sets `Transcodely-Supported-Versions` on the refusal.
[^4]: api `internal/connect/scope.go`, `requireOwnAppForKey` (API key: `PermissionDenied` with `domain.ErrForbidden`) and `resolveAppScoped` (portal session: `NotFound`).
[^5]: `docs/reference/api-conventions.md`, "snake_case JSON" and "Lowercase enums"; enforced by `internal/connect/codec.go`.
[^6]: `proto/transcodely/v1/common.proto`: `VideoCodec`, `AudioCodec`, `Resolution`, `QualityTier`, `OutputFormat`; `proto/transcodely/v1/job.proto`: `JobStatus`.
[^7]: `proto/transcodely/v1/job.proto`, `CreateJobRequest` and `OutputSpec` validation rules.
[^8]: <https://www.transcodely.com/docs/getting-started/quickstart>
[^9]: `proto/transcodely/v1/video.proto`, `CreateFromUrlRequest`: `app_id` carries `(buf.validate.field).required = true`; `auto_captions` and `auto_insights` field comments.
[^10]: `proto/transcodely/v1/video.proto`, the `Video` message, its playback-surface comments, `text_tracks` and `transcript_renditions`; `internal/connect/embed.go` builds `embed_url`.
[^11]: `proto/transcodely/v1/subtitles.proto`, `SubtitleTrack` and `SubtitleOperation.GENERATE`; the hosted MCP server's `generate_captions` composes exactly this job (`internal/mcpserver/tools_videos.go`); the source requirement is `ResolveVideoInput` in `internal/services/videos/impl.go`.
[^12]: `proto/transcodely/v1/video.proto`, the `GenerateInsights` and `GetSeoMarkup` RPC comments.
[^13]: api `internal/realtime/reconnect_limiter.go`: capacity 5, one token every 2 s, keyed by caller identity plus resource; `internal/connect/watch_guard.go`.
[^14]: api `internal/domain/webhook.go`, `WebhookEventTypes()`; `internal/services/webhooks/signing.go`. Signing is also described at <https://www.transcodely.com/docs/core-concepts/webhooks>.
[^15]: api `internal/services/jobs/input_admission.go` and `internal/services/videos/impl.go`, both refusing with `domain.ErrInvalidInputURL`.
[^16]: <https://www.transcodely.com/docs/resources/idempotency>; api `internal/connect/idempotency_interceptor.go` (hashes the deterministic proto encoding of the decoded request); `job.proto` `idempotency_key` `max_len = 128`.
[^17]: <https://www.transcodely.com/docs/resources/errors>; `docs/reference/api-conventions.md`, "Stripe-style error format".
[^18]: `docs/reference/api-conventions.md`, "Limit-related error codes".
[^19]: `docs/reference/pricing.md`: "Custom pricing (rate cards)", "Cost formula (per variant)", "Feature pricing multipliers", "Processing fee" and its "The cancel boundary", and "Additive fees"; `proto/transcodely/v1/app.proto`, `GetPricing`.
[^20]: api `CLAUDE.md`, the ID-prefix table, including the documented `out_` collision.
[^21]: `docs/reference/api-conventions.md`, "Output error codes".
[^22]: `docs/features/content-aware.md`, "Status", "Modes" and "Rules"; api `internal/validation/feature_content_aware.go`.
[^23]: `docs/features/hdr.md`, "`hdr10_plus` currently encodes as static HDR10" and "Modes & pricing"; api `internal/validation/feature_hdr.go`.
[^24]: `docs/features/hdr.md`, "Dolby Vision always bills at 2.0×"; api `CLAUDE.md`, "Status / future work".
[^25]: The server's own tool export, `go run ./cmd/mcp --dump-tools`, vendored here as [`reference/mcp-tools.json`](reference/mcp-tools.json) and checked against this table by `make check-mcp-tools`.
[^26]: <https://www.transcodely.com/docs/core-concepts/api-keys>
[^27]: `@transcodely/sdk` 0.3.14 `dist/index.mjs`, the transport's `unary` (header per call, outside the retry loop) and `jobs.create`; `transcodely` 0.3.14 `resources/jobs.py` `create` and `_transport/transport.py`.
