# Transcodely error reference

<!-- GENERATED FILE. Do not edit by hand.
     Source: transcodely/api, cmd/errors-export over internal/errorcatalog.
     Generated from api commit 8ededdbc4a5c824eb4dc235d1b76b84e35d693e2.
     Regenerate with `make errors` in this repo. -->

## How an error arrives

Every RPC error carries three things:

- a **Connect code** (`not_found`, `invalid_argument`, …), which says only the broad class;
- an **`error-code` response metadata header**, which is the stable machine-readable slug — this is what to branch on;
- a human `message`, which is for a person and may be reworded at any time.

Never branch on the message. Two codes can share a Connect code and mean
opposite things about whether to retry: `limit_exceeded` and
`queue_limit_exceeded` are both `resource_exhausted`, and only one of them
clears on its own.

Validation failures are reported **all at once**, never first-error-and-stop, with
field paths that carry array indices (`outputs[0].video[0].codec`). Surface the
whole list.

## Request errors

These come back from an RPC call. The `error-code` value is the one to branch on.

| `error-code` | Connect code | HTTP | What it means | Retry? | What to do |
|---|---|---|---|---|---|
| `already_exists` | `already_exists` | 409 | A resource with that identity already exists — a duplicate preset slug, app name, email, membership or plan name. An Idempotency-Key replayed with a DIFFERENT body answers this too. | after a fix | Read the existing resource instead of creating it. On an idempotency conflict, either reuse the original body or use a fresh key; the decoded request is compared by hash, so it must be semantically identical; formatting and JSON field order do not matter. |
| `api_key_expired` | `unauthenticated` | 401 | The API key passed its expiry. | after a fix | Mint a new key. |
| `api_key_not_found` | `not_found` | 404 | No API key with that id exists in this app. | no | Check the id. Keys are listed by id and prefix, never by their secret. |
| `api_key_revoked` | `unauthenticated` | 401 | The API key was revoked. | after a fix | Mint a new key. A revoked key never comes back. |
| `app_id_required` | `invalid_argument` | 400 | The RPC needs an app to act on and could not resolve one from the credential. | after a fix | Pass app_id explicitly. An API key carries its own app; a portal session does not. |
| `app_not_found` | `not_found` | 404 | No app with that id exists in this organization. | no | Check the id. An API key can only ever reach its own app. |
| `billing_email_invalid` | `failed_precondition` | 400 | The payment provider refused the billing email on the organization. | after a fix | Set a deliverable billing email. |
| `billing_email_required` | `failed_precondition` | 400 | A billing operation needs an email on the organization and none is set. | after a fix | Set the organization's billing email. |
| `billing_not_configured` | `failed_precondition` | 400 | The deployment has no payment-provider credentials, so a billing operation could not run. | no | Ours to fix. Report it. |
| `billing_past_due` | `failed_precondition` | 400 | Job admission is refused because the organization has an unpaid statement and the dunning ladder has reached soft-limited or beyond. Work already queued or running is unaffected. | after payment | Surface it to a human with the billing page. Enforcement lifts on the payment webhook, so the next create after payment is admitted. |
| `billing_provider_unavailable` | `unavailable` | 503 | The payment provider could not be reached. | backoff | Retry shortly. |
| `caption_manifest_busy` | `unavailable` | 503 | A caption change (SetDefaultCaptionStyle, DeleteCaptionStyle, CreateTextTrack, DeleteTextTrack) could not rewrite the video's HLS master playlist because it kept changing while it was being rewritten, typically while a caption job on the video was writing it too. Nothing was changed. | backoff | Retry the same request in a few seconds. |
| `caption_style_not_found` | `not_found` | 404 | SetDefaultCaptionStyle or DeleteCaptionStyle named a style the video's AI captions of that language do not have. VideoTextTrack.style_variant lists the styles a language has. | after a fix | Read the video's text_tracks and name one of the language's style_variant values, or add the style with RestyleCaptions first. |
| `captions_job_in_flight` | `failed_precondition` | 400 | Captions were restyled while another captions job of the same language (a regeneration, translation or restyle) is still running on the video. The two would replace the same caption track. The message names the running job. | after a fix | Wait for the named job to finish (JobService.Get or the job.* webhooks), then restyle again. |
| `captions_required` | `failed_precondition` | 400 | Insights were requested on a video that has no caption track to read. Insights are generated from captions. | after a fix | Generate captions for the video first, wait for the track to be ready, then request insights again. |
| `delivery_regions_update_failed` | `unavailable` | 503 | UpdateHostingConfig changed the app's delivery regions, and the CDN could not confirm the change (it was unavailable or did not answer in time). The change was not saved — nothing in the request was — and the previous delivery regions were restored on the CDN where possible. | backoff | Retry the same request shortly. |
| `email_not_verified` | `failed_precondition` | 400 | The free trial was requested by a caller that is not a signed-in user with a verified email address. API keys cannot use the trial. | after a fix | Verify the account's email address and sign in again, then retry. Over an API key, create the video without free_trial. |
| `forbidden` | `permission_denied` | 403 | The credential is valid and does not carry the permission the RPC needs. | no | Use a credential with the right scope. Organization-level writes need an owner or admin membership, which an API key never has. |
| `free_trial_already_used` | `failed_precondition` | 400 | The organization has already used its free trial (or spent its attempts), or the signed-in user already holds a free trial in another organization. | no | Create the video without free_trial; it is billed at the normal price. GetFreeTrial reports the trial's status. |
| `free_trial_duration_exceeded` | `invalid_argument` | 400 | A free-trial video is longer than the trial covers (FreeTrial.max_duration_seconds). Usually a job error_code at probe time, when the source's real length is first known: the video ends in status error, nothing is billed, and the trial is handed back. | after a fix | Send the source's length as free_trial.source_duration_seconds so only the first max_duration_seconds are processed, trim the video, or upload it without free_trial. |
| `free_trial_unavailable_today` | `resource_exhausted` | 429 | The platform's daily free-trial cap is reached. Nothing was claimed: the organization keeps every attempt. | backoff | Offer the trial again from the next UTC day (GetFreeTrial reports unavailable / daily_limit until then), or create the video without free_trial. |
| `highlights_no_moments` | `failed_precondition` | 400 | The video's insights picked no quotable moment inside the video, so there is nothing to cut highlights around. | no | Regenerate insights (a hint about the content can help), or cut clips yourself with a clip job. |
| `highlights_require_insights` | `failed_precondition` | 400 | Highlights were requested on a video that has no ready AI insights (in the requested language). Highlights are cut around the moments insights pick. | after a fix | Generate insights for the video (GenerateInsights, or auto_insights at upload), wait for video.insights.ready, then request highlights again. |
| `hosting_config_busy` | `unavailable` | 503 | UpdateHostingConfig waited too long for another change to the same app's hosting settings to finish; changes to one app are applied one at a time. Nothing in the request was saved. | backoff | Retry the same request in a few seconds. |
| `hosting_provisioning_failed` | `unavailable` | 503 | Enabling managed hosting for the app — its storage bucket, managed origin and CDN pull zone — did not complete. The request was well-formed; no job and no video row was created. | backoff | Retry the same request shortly. The provisioning step is idempotent and picks up where it stopped. |
| `import_invalid_state` | `failed_precondition` | 400 | The import's status does not allow this change: items can only be added to a draft, only a running import can be paused, only a paused one resumed, and a completed or canceled import cannot change. The message names the current status. | no | Get the import and act on its current status. To retry failed items, submit them again in a new import. |
| `import_not_found` | `not_found` | 404 | No import with that id exists in this app (or, for a dashboard session, in this organization). | no | List imports and use an id from the result. |
| `ingest_rule_not_found` | `not_found` | 404 | No ingest rule with that id exists in this app, or it has been deleted. | no | List ingest rules and use an id from the result. |
| `input_not_found` | `invalid_argument` | 400 | Nothing is at the input URL: a 404, a 410, or a host that does not resolve. Raised at create by the reachability probe, and again at fetch time if only the download could tell. | after a fix | Fix the URL. A signed URL that has expired produces this too. |
| `intake_paused` | `unavailable` | 503 | An operator has paused job intake platform-wide. Nothing about the request or the account is wrong. Existing jobs keep running; reads and cancel stay open. | backoff | Retry with backoff. There is no action available to the caller. |
| `invalid_api_key` | `unauthenticated` | 401 | The value presented is not shaped like an API key. | after a fix | Send the whole key, ak_ prefix included, after Bearer. Never put it in a URL or a log line. |
| `invalid_api_version` | `invalid_argument` | 400 | The Transcodely-Version header is not a calendar date, or names a version the API does not accept. The message lists the supported versions. | after a fix | Send a supported version, or omit the header to get the current one. |
| `invalid_concurrency_limit` | `invalid_argument` | 400 | A concurrency limit was set to a value that is not usable, or set and cleared in the same request. | after a fix | Send one of the two, with a positive value. |
| `invalid_credentials` | `invalid_argument` | 400 | Storage-origin credentials are the wrong shape. For Google Cloud Storage the credential must declare "type": "service_account". | after a fix | Supply a service-account key. Workload-identity-federation credentials are refused. |
| `invalid_input_url` | `invalid_argument` | 400 | The input URL is not a public http(s) address: a non-http scheme, or a host that resolves to a private, loopback or internal network. Raised at create, before anything is provisioned. | after a fix | Use a public http(s) URL, or a signed URL from your storage provider. Private-network and metadata addresses are always refused. |
| `invalid_webhook_event` | `invalid_argument` | 400 | An event type in enabled_events is not in the catalog. | after a fix | Use a type from the webhook event catalog, or the * wildcard. |
| `invoice_not_found` | `not_found` | 404 | No invoice with that id exists for this organization. | no | List invoices and use an id from the result. |
| `job_not_found` | `not_found` | 404 | No job with that id exists in the app the key is scoped to. | no | Check the id, and check the key belongs to the app that created the job. Ids are not shared across apps. |
| `limit_exceeded` | `resource_exhausted` | 429 | The app's recorded spend reached its effective monthly spend limit. Also appears as a job error_code when a job accepted at create reaches its probe after the limit was reached: the job fails before any encode, nothing is charged, and job.failed fires. Jobs already encoding are never stopped. A locked wire contract — SDK clients branch on exactly this string. | no | Surface it to a human. Retrying burns requests against a wall; the limit clears when the billing period resets or somebody raises it. |
| `max_upload_size_exceeded` | `invalid_argument` | 400 | The upload is larger than the app's configured maximum upload size. This is the per-app hosting cap, not a fixed platform ceiling. | after a fix | Raise the app's max upload size, or upload a smaller file. |
| `media_input_not_found` | `not_found` | 404 | No media input with that id exists in this app. | no | Check the id and the app scope of the key. |
| `membership_not_found` | `not_found` | 404 | The user is not a member of the organization. | no | Invite the user, or act as one who is a member. Portal surface. |
| `multipart_upload_not_found` | `not_found` | 404 | No multipart upload with that id is open. An upload that was completed or aborted is gone. | no | Start a new multipart upload. |
| `no_fields_to_update` | `invalid_argument` | 400 | An update request supplied no fields to change. | after a fix | Send at least one field. Partial updates only touch what is present. |
| `nothing_outstanding` | `failed_precondition` | 400 | A settlement was requested by an organization that owes nothing right now — the everyday outcome of pressing Pay twice. | no | Treat it as success. Nothing is owed. |
| `org_id_required` | `invalid_argument` | 400 | The RPC needs an organization to act on and could not resolve one from the credential. | after a fix | Send the X-Organization-ID header, or the request's organization id field. Portal surface. |
| `organization_not_found` | `not_found` | 404 | No organization with that id exists. | no | Check the id. Organization-scoped RPCs are portal surface, not API-key surface. |
| `origin_not_found` | `not_found` | 404 | No storage origin with that id exists in this app. | no | List origins and use an id from the result, or pass managed: true to write into Transcodely-managed storage instead. |
| `origin_not_readable` | `failed_precondition` | 400 | The origin an ingest rule was asked to watch cannot be read from, so a rule on it would accept events forever and never fetch a byte. | after a fix | Grant the origin's credentials read permission, then create the rule. |
| `output_duration_limit_exceeded` | `invalid_argument` | 400 | The job's effective encode duration exceeds the plan's output duration cap. Also appears as a job error_code when the source duration is only learned at probe time, in which case the job fails and job.failed fires. The cap applies to what would be encoded, so a clip range within the cap is accepted regardless of source length. | after a fix | Shorten the encode with a clip range, or raise the plan. Retrying unchanged fails identically. |
| `output_not_found` | `not_found` | 404 | No output with that id belongs to the job. | no | Read the job and use an id from its outputs array. |
| `outstanding_balance_exceeded` | `failed_precondition` | 400 | Job admission is refused because unbilled usage has passed twice the organization's trust threshold. There is no invoice yet — this is accrued usage, not a missed statement. Queued and running work, playback and cancel are unaffected. | after payment | Surface it with the outstanding-balance card. The gate reads the ledger live, so the next create after payment is admitted. |
| `preset_not_found` | `not_found` | 404 | No preset with that id or slug is visible to this app. | no | List presets and use a slug from the result. System presets are visible to every app; custom ones only to the app that owns them. |
| `quality_tier_not_allowed` | `invalid_argument` | 400 | An output or ABR variant asks for a quality tier outside the plan's allowed set. Always decided at create. An omitted tier defaults to standard, which may itself be outside the set. | after a fix | Name an allowed tier explicitly, or raise the plan. |
| `queue_limit_exceeded` | `resource_exhausted` | 429 | The app already has as many jobs pending, or as much work in flight, as its plan allows. Shares a Connect code with limit_exceeded and recovers on a completely different timescale, which is why you must branch on the code and never on the message. | backoff | Back off and retry. The queue usually drains in minutes. |
| `session_not_found` | `not_found` | 404 | No portal session with that id exists, or it has been revoked. | no | Sign in again. Portal surface. |
| `settlement_unavailable` | `failed_precondition` | 400 | Mid-cycle settlement was requested on a deployment with the settlement rail switched off. The RPC exists and the account is eligible; the configuration is missing. | no | Tell the customer the balance is billed when the period closes. |
| `storage_event_not_found` | `not_found` | 404 | No storage event with that id is visible to this app. | no | List ingest events and use an id from the result. |
| `storage_event_not_replayable` | `failed_precondition` | 400 | A replay was asked for on an event that is not waiting on anything. Only skipped and failed events can be replayed. | no | Read the event's status first. One that already created a job has nothing to redo. |
| `text_track_invalid` | `invalid_argument` | 400 | A caption file given to CreateTextTrack (or uploaded for CompleteTextTrackUpload) was refused: it is not SubRip or WebVTT, is not saved as UTF-8, has a cue that cannot be read, cues out of time order, a cue ending more than 5 seconds after the video, or more cues or text than the limits allow; or its URL is not a public http(s) URL or did not answer with the file. The message says what is wrong and where (cue or line number). Nothing was attached (an upload is marked failed). | after a fix | Show the message to whoever owns the file. Fix the file (or the URL) and call CreateTextTrack again. |
| `text_track_not_found` | `not_found` | 404 | No caption track attached with CreateTextTrack has that id on this video: it belongs to another video, was already removed, or is an AI caption track (remove those with DeleteCaptionStyle). | no | Read the video's text_tracks for the ids of its uploaded tracks (uploaded: true). |
| `text_track_too_large` | `invalid_argument` | 400 | A caption file given to CreateTextTrack (or uploaded for CompleteTextTrackUpload) is larger than 5 MB. Nothing was attached (an upload is marked failed). | after a fix | Remove unused cues or split the file into one file per language, then call CreateTextTrack again. |
| `text_track_upload_missing` | `failed_precondition` | 400 | CompleteTextTrackUpload found no caption file at the track's upload_url: nothing was PUT there yet, or the PUT failed (its Content-Length must be exactly source.upload.size_bytes). The track stays processing. | after a fix | PUT the file to upload_url before upload_url_expires_at, then call CompleteTextTrackUpload again; after the URL expires, create the track again. |
| `translation_busy` | `unavailable` | 503 | A caption translation could not start within its wait bound because other translations were being started at the same moment. Nothing was created or billed. | backoff | Retry the same request in a few seconds. |
| `unauthorized` | `unauthenticated` | 401 | No usable credential was presented. | after a fix | Send Authorization: Bearer with an ak_ key. JWT failures additionally carry a reason in the X-Auth-Error response metadata. |
| `user_not_found` | `not_found` | 404 | No user with that id exists. | no | Check the id. Portal surface. |
| `video_deleted` | `not_found` | 404 | The video existed and has been deleted. Distinct from video_not_found so a client can tell a wrong id from a real deletion. | no | Stop referencing the id. Re-ingest the source if the asset is still wanted. |
| `video_not_found` | `not_found` | 404 | No hosted video with that id exists in this app. | no | Check the id and the app scope of the key. |
| `watch_rate_limited` | `resource_exhausted` | 429 | Too many Watch (re)connects for the same caller and the same job or video. The bucket holds 5 connects and refills one token every 2 seconds. | backoff | Back off between reconnects instead of looping. A stream that ends because the job is terminal is finished, not an error to reconnect through. |
| `webhook_endpoint_disabled` | `failed_precondition` | 400 | The endpoint is disabled, so the operation asked for is meaningless. Endpoints auto-disable after a long failure streak. | after a fix | Fix the receiver, then re-enable the endpoint. |
| `webhook_endpoint_not_found` | `not_found` | 404 | No webhook endpoint with that id exists in this app. | no | List endpoints and use an id from the result. |
| `webhook_event_not_found` | `not_found` | 404 | No webhook event with that id exists in this app. | no | Check the id. Events are retained for a bounded window. |
| `webhook_health_window_invalid` | `invalid_argument` | 400 | The requested health window is outside the allowed range. | after a fix | Ask for a window inside the allowed range. |
| `webhook_secret_not_set` | `failed_precondition` | 400 | The endpoint has no signing secret, so nothing could be signed. | after a fix | Rotate the endpoint's secret to mint one. |
| `webhook_test_event_type_invalid` | `invalid_argument` | 400 | The event type asked for in a test delivery is not in the catalog. | after a fix | Use a type from the webhook event catalog. The * wildcard is subscribe-only and cannot be sent. |
| `webhook_test_rate_limit` | `resource_exhausted` | 429 | Test deliveries for this endpoint are rate limited to 10 per minute. | backoff | Wait and send fewer test deliveries. Only test sends are limited; real deliveries are not. |
| `webhook_url_invalid` | `invalid_argument` | 400 | The endpoint URL is not one we will deliver to — not https, or a private or internal target the SSRF guard refuses. | after a fix | Use a public https URL. Localhost and private address ranges are refused. |

### Staff-only codes

Produced only by admin and worker-fleet RPCs. An `ak_` key can never reach them; they are listed so the catalog is complete.

| `error-code` | Connect code | HTTP | What it means | Retry? | What to do |
|---|---|---|---|---|---|
| `billing_account_missing` | `failed_precondition` | 400 | An admin billing control was aimed at an organization that has never linked to the payment provider. | after a fix | Link a billing account first. Staff surface. |
| `default_plan_conflict` | `aborted` | 409 | A concurrent default-plan swap won the race. The state is consistent. | backoff | Retry. Staff surface. |
| `dispute_open` | `failed_precondition` | 400 | A grace extension was refused because a chargeback is open. | no | Wait for the provider's verdict. Staff surface. |
| `invalid_app_status` | `failed_precondition` | 400 | The requested app status is not one the app can move to. | after a fix | Read the app's current status first. Staff and portal surface. |
| `invalid_limit` | `invalid_argument` | 400 | A non-positive limit value, an unrecognized quality tier, or a limit set and cleared in the same request. | after a fix | Send one of the two, with a valid value. Staff surface. |
| `invalid_organization_status` | `failed_precondition` | 400 | The requested organization status is not one the organization can move to. | after a fix | Read the current status first. Staff surface. |
| `invalid_plan_name` | `invalid_argument` | 400 | The plan name is not usable. | after a fix | Staff surface. |
| `invalid_rate_card_line` | `invalid_argument` | 400 | A rate-card line is malformed: an unknown charge, a component the charge does not have, a component both set and cleared, a price together with a discount, or a value finer than storage keeps. | after a fix | Fix the named line. Staff surface. |
| `invalid_rate_card_name` | `invalid_argument` | 400 | The rate-card name is blank. | after a fix | Staff surface. |
| `invalid_user_status` | `failed_precondition` | 400 | The requested user status is not one the user can move to. | after a fix | Read the current status first. Staff surface. |
| `invoice_not_payable` | `failed_precondition` | 400 | A statement was minted but could not be marked paid — something moved it out of open in between. | after a fix | Reconcile the statement's state. Staff surface. |
| `job_not_claimable` | `failed_precondition` | 400 | A worker tried to claim a job that is not claimable. | no | Internal to the worker fleet. |
| `org_written_off` | `failed_precondition` | 400 | A control was refused because the account is terminal: written off, statements uncollectible, ladder done. | no | Settle or deliberately restore the account, each its own control. Staff surface. |
| `plan_has_apps` | `failed_precondition` | 400 | A plan still assigned to apps cannot be deleted. | after a fix | Reassign the apps first. Staff surface. |
| `plan_has_orgs` | `failed_precondition` | 400 | A plan still assigned to organizations cannot be deleted. Distinct from plan_has_apps because the two are undone in different places. | after a fix | Reassign the organizations first. Staff surface. |
| `plan_not_found` | `not_found` | 404 | No plan with that id or handle exists. | no | Staff surface. |
| `pricing_rule_not_found` | `not_found` | 404 | No pricing rule with that id exists. | no | Staff surface. |
| `rate_card_conflict` | `failed_precondition` | 400 | The rate card changed since the read the edit was based on. The message carries the current updated_at. | after a fix | Re-read the card, reapply the edit to the current version, and resubmit. Staff surface. |
| `rate_card_in_use` | `failed_precondition` | 400 | A rate card still assigned to an app, organization or plan cannot be deleted. The message carries the assignment counts. | after a fix | Detach the card from everything it is assigned to first. Staff surface. |
| `rate_card_not_found` | `not_found` | 404 | No rate card with that id exists, including when assigning one to an app, organization or plan. | no | Staff surface. |
| `reason_required` | `invalid_argument` | 400 | An audited admin billing control was called with no reason. | after a fix | State a reason. Staff surface. |
| `system_plan_protected` | `failed_precondition` | 400 | A plan the platform resolves by handle cannot be deleted, assigned or made default. | no | Staff surface. |
| `trusted_requires_payment_method` | `failed_precondition` | 400 | billing_treatment = trusted was set on an organization with no payment method on file. | after a fix | Add a payment method, or choose exempt instead. Staff surface. |
| `worker_not_found` | `not_found` | 404 | No transcoding worker with that id is registered. | no | Internal to the worker fleet. A customer integration never reaches it. |

## Job failure codes

These do not come back from a call. They ride on `Job.error_code` and
`JobOutput.error_code` — read from a job, or delivered on the `job.failed` and
`output.failed` webhooks — because the job was accepted and then failed.

A failed job bills nothing. A job whose outputs partly succeed becomes
`partial`, emits `job.failed`, and the outputs that did succeed are
delivered and billed as normal.

The sentences below are the exact text the API puts on the wire.

| Code | What it means |
|---|---|
| `api_timeout` | The transcoding worker lost contact with the Transcodely API. Retrying usually succeeds. |
| `api_unavailable` | The transcoding worker lost contact with the Transcodely API. Retrying usually succeeds. |
| `captions_failed` | Automatic caption generation failed for this input. |
| `config_invalid` | The transcoding worker rejected this job configuration. |
| `credential_decrypt_failed` | The storage credentials for this job could not be used. Re-save them on the origin and retry. |
| `download_failed` | The input file could not be downloaded from the source storage. |
| `download_timeout` | Downloading the input file timed out. |
| `encoding_failed` | Encoding failed. The input could not be encoded with the requested settings. |
| `encoding_oom` | Encoding ran out of memory. Try a lower resolution or fewer outputs in one job. |
| `encoding_timeout` | Encoding ran past the maximum allowed time and was stopped. |
| `excessive_lease_loss` | This job was picked up repeatedly without ever completing and was stopped. |
| `free_trial_duration_exceeded` | The video is longer than the free trial covers. Nothing was charged and the trial is still available; trim the video or upload it without the free trial. |
| `hetzner_permanent_failure` | Transcoding capacity could not be provisioned for this job. |
| `input_access_denied` | Access to the input file was denied. Check the credentials and permissions on the source storage. |
| `input_clip_out_of_range` | The requested clip window falls outside the duration of the input. |
| `input_corrupt` | The input file could not be read. It appears to be corrupt or truncated. |
| `input_empty` | The input file is empty (0 bytes). The object exists in your storage but contains no data — verify the upload completed before creating the job. |
| `input_expired` | The source URL stopped answering after the job was accepted; re-submit with a fresh URL. |
| `input_no_speech` | No speech was detected in the input audio, so no captions were generated. Check that the file's audio track contains spoken words. |
| `input_no_video_stream` | The input file contains no video stream, but this job asks for video output. Supply a file with a video track. |
| `input_not_found` | The input file could not be found at the location provided. |
| `input_not_hdr` | The input is not HDR, so the requested HDR handling could not be applied. |
| `input_unsupported_codec` | The input file uses a codec that is not supported. |
| `limit_exceeded` | The app reached its monthly spend limit before this job started, so it was not run and nothing was charged. |
| `output_duration_limit_exceeded` | The job exceeded the output duration limit set by the app's plan. |
| `output_mismatch` | The encoded file did not match the format requested for this output. No charge was applied; please retry or contact support. |
| `output_verification_failed` | We could not verify the encoded file before delivering it, so the output was not produced. No charge was applied; please retry. |
| `packaging_failed` | The encoded media could not be packaged into the requested streaming format. |
| `per_title_source_too_short` | Per-title analysis needs at least two minutes of source; drop content_aware to encode with the standard ladder. |
| `quota_exceeded` | Transcoding capacity could not be provisioned for this job. Retrying usually succeeds. |
| `resource_unavailable` | Transcoding capacity was unavailable for this job. Retrying in a few minutes usually succeeds. |
| `storage_rate_limited` | The storage provider rate-limited this job. Retrying usually succeeds. |
| `subtitle_fetch_failed` | The subtitle file for this output could not be fetched from its URL, or is not a valid subtitle file. Check that the URL is public and points to an SRT, WebVTT, ASS or TTML file, then retry. |
| `upload_failed` | The encoded output could not be uploaded to the destination storage. |
| `upload_timeout` | Uploading the encoded output timed out. |
| `watermark_fetch_failed` | The watermark image could not be fetched from the URL provided. |
| `watermark_invalid` | The watermark image could not be decoded. Supply a PNG or WebP within the documented size limits. |
| `worker_panic` | The transcoding worker stopped unexpectedly. |
| `worker_timeout` | The transcoding worker stopped responding before the job finished. |

## Notes

- `input_*` codes appear in **both** tables. A source problem the admission
  probe can decide before the job is accepted comes back as a request error
  (`invalid_argument`); the same problem, learned only when the file was
  downloaded, arrives as a job failure code with a `job.failed` webhook. A client
  branching on the code never has to know which happened.
- Authentication failures over JWT additionally carry a reason in the
  `X-Auth-Error` response metadata (for example `token_expired`).
- The three routes outside the Connect subtree — the provider webhook receivers,
  the one-click unsubscribe link, and the storage-ingest endpoint — answer plain
  HTTP status codes rather than Connect codes.
