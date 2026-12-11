# AI and multimodal feature status

## Gemini provider

- Gemini is selected by default with `AI_PROVIDER=gemini` and model
  `gemini-3.8-flash`. Calls require `GEMINI_FEATURES_ENABLED=true`, a
  server-side `GEMINI_API_KEY`, and the `google-genai` dependency. The default
  feature flag is false. OpenAI remains an optional explicit provider and is
  not used as an automatic paid fallback.
- Gemini requests use bounded output tokens, an HTTP timeout, two total SDK
  attempts with exponential backoff, structured JSON output, safe status mapping,
  and logs that exclude prompt/image contents and credentials.
- Per-user request limits and chat cache are in-process, bounded, and short-lived.
  They are not shared among Gunicorn workers or hosts; production needs a shared
  quota store such as Redis before relying on global limits.
- Current source code has unit tests with a mock SDK. No live call was made in
  this run. The user previously reported successful Gemini text and Vision tests;
  those results are owner-reported and were not repeated. The current backend
  virtual environment did not have `google-genai` installed; it is now pinned in
  `requirements.txt` for a later controlled install.

Google's current pricing page lists Gemini 3.8 Flash free-tier input/output as
free, but says free-tier content may be used to improve products; project quotas
and billing state remain account-specific. Do not send user data until the app
discloses provider processing and the user consents. Image-generation models
checked on the pricing page have no free-tier availability; generation remains
disabled absent cost approval.

## Agent and tools

`POST /api/ai/agent` is a bounded plan-and-execute orchestrator. The model may
select only the server-allowlisted `motif_reference_search`, `color_match`, or
`unavailable` action. The server executes motif search against published
Supabase rows using the verified user's request-scoped JWT client; color matching
is deterministic over published `warna_dominan` metadata. It cannot execute SQL,
arbitrary code, shell commands, URLs, or caller-defined tools.

The following are **not available as backend agent tools**: the five-class
ConvNeXt TFLite classifier, the skin-tone TFLite model, local color extraction,
an apparel inventory, user preferences, scan history, image generation, and
dataset image similarity retrieval. Flutter's local classifiers are not invoked
by Flask. Do not imply these actions ran.

## Grounding, vision, and safety

- `POST /api/assistant/tapis` remains deterministic retrieval over published
  motif data. It is the safe no-provider fallback and does not fabricate facts.
- `POST /api/ai/chat` uses structured output and limits source references to
  motifs returned by the request-scoped Supabase query. It requires a verified
  Bearer token and `consent_to_provider` matching the active provider.
- `POST /api/ai/scan-motif` requires a verified token and matching provider
  consent, validates JPEG/PNG/WebP magic bytes and a 5 MiB cap, and sends bytes
  to that provider without saving them in KaiNara. It is qualitative multimodal
  analysis, not the ConvNeXt classifier or proof of authenticity.
- The lexical domain/injection checks are defense in depth, not a complete
  prompt-injection detector. Tool authorization and response validation are the
  authoritative controls. Source metadata is treated as untrusted input.

## Not implemented or not verified

- Flutter has not yet been changed to call `/api/ai/*`; the current assistant
  uses the deterministic endpoint. Image-provider consent UI is absent.
- Gemini billing tier, quota, and whether the existing secret was rotated are
  not independently verifiable from the repository. No key is printed or
  modified here. Do not enable provider calls until account settings and privacy
  implications have been reviewed.
- No generation endpoint/queue/storage, 11-class model, reference image index,
  production RLS validation, or E2E Gemini test exists in this workspace.


## Verified capability boundary (2026-12-10)

The Flask agent is a bounded planner/dispatcher, not a general-purpose agent. It can select published motif reference retrieval or deterministic dominant-color metadata ranking. It may return `unavailable` for capabilities it cannot execute. Its server tools do not invoke the Flutter TFLite models, perform image similarity retrieval, retrieve preferences/history, select real apparel products, or generate images. Gemini chat/vision routes are separately gated by provider availability, verified user JWT, and per-request provider consent. These boundaries are covered by the backend contract tests; no live provider request was made in this verification run.


OpenAI remains disabled by default and now also requires an explicit `OPENAI_MODEL`; no implicit model identifier is presented as available.


## Current client integration (2026-12-10)

After provider status is explicitly checked and the user accepts provider-processing consent, Flutter sends assistant questions to `POST /api/ai/agent` with the current Supabase JWT. The response displays executed tool names; results are still limited to published motif retrieval and deterministic color-metadata matching. Without provider availability, the app uses the separately labeled catalog assistant.
