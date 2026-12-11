# Security notes

## Implemented safeguards

- Profile operations validate the Supabase access token and use the verified
  user ID rather than accepting a caller-supplied profile ID.
- Profile database requests use a request-scoped Supabase client with the user
  JWT, allowing configured RLS policies to enforce row access.
- CORS is disabled by default for browser origins. Set
  `CORS_ALLOWED_ORIGINS` to a comma-separated list of exact trusted origins if
  a browser client requires it. Native Flutter clients do not require CORS.
- `.env` is ignored by Git; `.env.example` contains placeholders only.
- The administrative password reset script requires an explicit UUID and a
  typed confirmation and does not print the password or account email.

## Required deployment controls

- `SUPABASE_PUBLISHABLE_KEY` (or legacy `SUPABASE_ANON_KEY`) is required by the
  Flask runtime. The configuration rejects secret and service-role key types.
- Enable and test RLS on the actual Supabase tables. No production schema or
  policies are available in this repository for verification.
- Keep `SUPABASE_SERVICE_ROLE_KEY` out of the Flask runtime and mobile builds;
  provide it only in a tightly controlled environment when running the reset
  utility.
- Terminate HTTPS at a trusted reverse proxy. Configure deployment firewall,
  secrets, rate limits, request size limits, and monitoring there.
- Review provider and Auth logs for OTP/email delivery; never log OTPs or
  bearer tokens.
- Gemini is disabled by default. Gemini requests require both
  `GEMINI_FEATURES_ENABLED=true` and `GEMINI_USAGE_APPROVED=true`; this session
  did not enable them. The user-reported successful test does not
  verify current account tier, remaining quota, billing status, or key rotation.
  Keep the key server-side, do not enable provider traffic until the Google AI
  Studio project state and free-tier data-use terms are reviewed, and never send
  user text/images without explicit app disclosure and consent.
- Optional AI routes use a bounded model plan and server-side allowlisted tools;
  the model cannot call arbitrary SQL, shell commands, or URLs. The lexical
  domain/prompt-injection check is only defense in depth. Per-user rate limits
  and cache are process-local and are not a global control across Gunicorn workers.

## Open security work

An invalid JWT was rejected with HTTP 401 in a live integration test. No valid
user token was available to test authenticated profile access or cross-user
authorization. No automated dependency vulnerability scan, RLS policy test,
penetration test, or production configuration review was completed.


## AI-provider safeguards and remaining checks (2026-12-10)

Provider requests require the feature gate, server-side key, verified JWT for user routes, and explicit provider-specific consent. Flutter contains no provider key. Logs omit provider response text and credentials. Uploaded images are size/type checked and handled in request memory; no app persistence is implemented by the scan route. The in-process limiter is not global across Gunicorn workers. Verify key rotation in the provider console, retention/privacy tier, RLS ownership with two real test accounts, and shared quota enforcement before production enablement.


OpenAI does not have an implicit model fallback: administrators must explicitly configure the provider model before it can be reported enabled.


## Flutter Vision consent and data flow (2026-12-10)

The optional vision call uses a modal consent action requiring the user to confirm the selected image contains fabric only and no face/personal data. It sends the image only after that confirmation, with the current Supabase JWT and provider consent. The app makes the uploaded image the only user image; the server does not persist it and the local TFLite result remains authoritative in the UI. The selected provider's processing/retention terms still apply. Live provider use remains gated pending owner confirmation of account billing/tier.
