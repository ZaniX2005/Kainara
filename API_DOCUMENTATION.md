# API documentation

JSON response examples below describe the current Flask code. Motif fields
depend on the actual Supabase schema and are therefore shown as generic data.

## Health and root

### `GET /api/health`

No authentication. Returns HTTP 200:

```json
{"status":"healthy","application":"KAINARA Backend","version":"1.0.0"}
```

This is a liveness response; it does not check Supabase connectivity.

### `GET /api/ready`

Checks that the backend can perform a minimal `motifs.id` read from Supabase.
Returns HTTP 200 with `{"status":"ready"}` when available or HTTP 503 with
`{"status":"not_ready"}` otherwise. This is intended for deployment readiness
probes; it does not prove RLS isolation or user authorization.

### `GET /`

No authentication. Returns a success status and startup message.

## Motifs

All motif routes are public and return published records only.

### `GET /api/motifs`

Returns HTTP 200 with `status`, `message`, and `data` (array). A Supabase error
returns HTTP 500 with a generic message.

### `GET /api/motifs/{motif_id}`

Returns HTTP 200 with `data` (one record), HTTP 400 for a malformed UUID,
HTTP 404 if no published row matches, or HTTP 500 for a server/database error.

### `GET /api/motifs/search?name={keyword}`

`name` is required and trimmed. Missing/blank value returns HTTP 400. A valid
search returns HTTP 200 and `data` (array); backend/database errors return 500.

### `GET /api/motifs/recommend?color={color}&color={color}`

Returns published motif rows ranked by exact, case-insensitive overlap with
`warna_dominan` (JSON string array). Repeat `color` for each requested color;
comma-separated `colors` is accepted as a fallback. Blank palette returns 400;
more than eight colors or a color longer than 40 characters returns 400. A
successful response contains `data` rows augmented with `matched_colors` and
`match_count`. This is deterministic metadata matching, not skin-tone analysis
or machine-learning inference. Motifs without valid color-array metadata are
omitted. Database errors return a generic 500 response.

### `POST /api/assistant/tapis`

No authentication is required because this endpoint only searches published
motif records. JSON body:

```json
{"message":"Apa makna motif Pucuk Rebung?"}
```

Returns HTTP 200 with `assistant_type: "knowledge_based"` and
`generative: false`. `data` contains up to five published motif records ranked
by literal keyword overlap; each result includes matched terms. The response is
grounded in the returned records and does not generate unverified cultural
facts. Blank, overly broad, or over-500-character questions return 400. If the
Supabase catalog cannot be read, returns 503 so the client can display an
unavailable state. This is not an LLM agent.

## Optional Gemini/AI routes (disabled by default)

`AI_PROVIDER` defaults to `gemini`; Gemini calls require
`GEMINI_FEATURES_ENABLED=true`, `GEMINI_USAGE_APPROVED=true`, the `google-genai`
SDK, and a server-side `GEMINI_API_KEY`. Both approval flags default to false.
OpenAI is optional and only
selected with `AI_PROVIDER=openai` plus its separate feature flag/key. There is
no automatic provider fallback. Flutter currently uses the deterministic
assistant endpoint below; these `/api/ai/*` routes are local source only and
have not been deployed or tested against a live provider.

### `GET /api/ai/status`

Public. Reports selected provider, model, and availability only; it never
returns provider credentials. Image generation and conversation persistence
report unavailable.

### `POST /api/ai/chat`

Requires `Authorization: Bearer <Supabase access token>` and JSON
`{"message":"...","consent_to_provider":"gemini"}` (or the explicitly
selected provider). Message length is limited to 500 characters. The user JWT is
verified through Supabase Auth; published motif retrieval uses the
request-scoped user client. The structured provider result may reference only
retrieved motif IDs. Returns 401 for an invalid/missing token, 400 for invalid
message or missing consent, 429 for app/provider quota, 503 when disabled or
unavailable, 504 on provider timeout, and 502 for invalid provider output.
Out-of-domain or obvious instruction/key-exfiltration requests receive a fixed
refusal. The lexical guard is not complete prompt-injection protection.

The process-local per-user limit defaults to 4 requests/minute and 30/day; it is
not shared across workers. The short-lived cache is per process and scoped by
user/provider/model/prompt/source hash. These do not provide a global production
quota or durable conversation history.

### `POST /api/ai/agent`

Requires the same JWT and JSON provider consent as chat. It asks the model to
choose one bounded action, then executes only a server allowlist:
`motif_reference_search` against published motifs or deterministic `color_match`
against actual `warna_dominan` metadata. The model cannot execute the database
query, provide arbitrary SQL, or create tools. It returns `tool_calls`,
`sources`, and actual catalog `data`; unavailable tool types return an empty
result and an explicit unavailable message. Only motif retrieval and motif
metadata color matching are implemented tools.

### `POST /api/ai/scan-motif`

Requires a verified Bearer token and multipart fields `image` plus
`consent_to_provider=gemini` (or the explicitly selected provider). JPEG, PNG,
and WebP files up to 5 MiB are accepted. The bytes are sent to the configured
provider for qualitative visual analysis, are not stored by KaiNara, and are
not a calibrated classifier prediction. Provider processing/retention terms
apply; on the free tier Google states submitted content may be used to improve
products. Returns 400 without consent, 413 when over size, 415 for an unsupported
file signature, 429 for quota, 503 when disabled/unavailable, 504 on timeout,
and 502 for an invalid provider result.

No image-generation endpoint, durable job system, or generation storage exists.

## Outfit data availability

No outfit table, outfit image catalog, or outfit recommendation endpoint exists
in the verified schema/source. Motif color matching is available through
`GET /api/motifs/recommend`; it does not constitute a complete garment/outfit
recommendation.

## Profile

Both profile routes require `Authorization: Bearer <Supabase access token>`.
The backend validates the token with Supabase Auth and scopes the database
client to that same JWT.

### `GET /api/profile/me`

Returns HTTP 200 with `data` (profile object), 401 for a missing/invalid token,
404 if the authenticated user's profile row is absent, or 500 for other server
errors.

### `PUT /api/profile/me`

JSON request body:

```json
{"nama":"Nama Baru"}
```

Returns HTTP 200 with the updated profile. Invalid/non-object JSON or a blank
name returns 400; invalid token returns 401; missing profile returns 404; other
errors return 500. The route derives the row ID from the verified JWT.

## Response caveats

Success bodies use `status`, `message`, and `data`. Profile errors currently use
`status` and `message`; motif routes use their own response construction. A
versioned, globally standardized error envelope is not implemented.


## Flutter AI integration state (updated 2026-12-10)

The Flutter scan flow checks `GET /api/ai/status` automatically when starting a scan. Motif uploads call `POST /api/ai/scan-motif`; SkinTone uploads call `POST /api/ai/scan-skin-tone`. Both require a logged-in Supabase access JWT and explicit provider-processing consent. SkinTone additionally requires the user to select/confirm a skin-area-only image. If Gemini is unavailable, the motif flow does not substitute an unvalidated local classifier; SkinTone offers manual category selection, clearly labeled as a user choice. The separate `TapisAssistantPage` retains its knowledge-based fallback and provider consent flow.


The status payload exposes chat and motif-vision availability independently. OpenAI status remains unavailable unless its feature flag, server-side key, SDK, and explicit model are configured.


## Flutter vision upload contract (2026-12-10)

The scanner sends multipart field `image` (JPEG/PNG/WebP, maximum 5 MiB), field `consent_to_provider`, and `Authorization: Bearer <Supabase access token>`. The typed client rejects unknown image signatures, applies a timeout, and supports request cancellation. The route validates structured output and grounds motif identity/history in published Supabase records; uncertainty never forces a motif label. Supabase catalog images are returned for display after classification but are not sent to Gemini as few-shot references. Upload bytes are not persisted by KaiNara.

### `POST /api/ai/scan-skin-tone`

Requires the same verified Bearer token and multipart consent/image fields, plus
`skin_area_only=true`. It accepts JPEG/PNG/WebP up to 5 MiB. Provider output
must match the structured schema; malformed field types return 502. Because the
SkinTone uses the owner-approved temporary visual labels `light`, `medium`, and
`deep`, plus `uncertain`; these are not objective measurements or calibrated
notebook classes. Recommendations are suppressed when provider output is
uncertain or image quality is not acceptable. No local
skin segmentation, exposure detector, blur detector, or face detector is
implemented; the user is instructed to provide a skin-area-only crop. Images
are request-scoped and are not persisted by KaiNara.

The AI Agent client uses `POST /api/ai/agent` with JSON `{message, consent_to_provider}` and the same Bearer JWT. It parses `agent_type`, `tool_calls`, answer and source records.
