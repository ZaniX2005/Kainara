# Production readiness review

**Status: PARTIALLY COMPLETED.** This assessment includes backend checks and
the available Flutter API integration checks; it does not certify production.

## Audit summary

| Priority | Finding | State |
|---|---|---|
| High | CORS previously allowed every origin | Fixed: exact configured origins only; default is none |
| High | Admin reset script had a hard-coded user ID and ran immediately | Fixed: explicit UUID and typed confirmation required; no email/password output |
| High | Runtime could select a privileged or ambiguous Supabase key | Runtime prefers publishable key then legacy anon and rejects secret, service-role, and unknown classes; local `.env` is Git-ignored |
| High | RLS policies and cross-user access cannot be confirmed here | Open: live public reads and invalid JWT rejection passed, but verify with separate test accounts |
| High | SMTP delivery, email template, OTP, and full authentication lifecycle lack live mailbox verification | Open: requires provider/dashboard logs and test mailbox |
| Medium | Health route checks process liveness only | Open |
| Medium | Motif endpoints select all columns and do not paginate | Open; schema/consumer contract needed before changing |
| Medium | Profile name has no documented maximum length | Open; confirm product/schema limit |
| Medium | No global error envelope, API versioning, or OpenAPI spec | Nginx edge rate limiting is configured and exercised; other items remain open |
| Medium | No backend outfit, scan-history, skin-tone inference, or AI-agent feature | Open; existing UI/deterministic matching is not equivalent to these features |
| High | Shipped motif model has not completed actual inference validation | Windows runtime is missing the TFLite native library; the current emulator run has not verified a valid prediction |
| High | Skin Tone model cannot yet produce a trusted user-facing class | Model asset/preprocessing are verified, but Android output fails Softmax validation and class-index labels are missing |
| High | Android release signing is not configured | Gradle now requires protected release signing environment variables and will not fall back to the debug key |
| High | Flutter release API define not yet packaged | Debug APK uses `https://api.kainara.my.id`; signed release artifact still awaits signing and package ID decisions |
| Resolved | Production API DNS/HTTPS deployment | Authoritative/public DNS points to VPS; HTTPS, redirect, Certbot timer, renewal dry-run, and daily expiry check verified |
| Medium | Debug APK includes a large local model asset | Latest final-ID debug build is 326,884,678 bytes; measure optimized release packaging after signing is fixed |
| Medium | SQL schema, migrations, indexes, backup/retention, and RLS definitions are absent | Open |
| Low | Dependency vulnerability scan not installed/configured | Open |
| Low | No CI/CD, external uptime alerting, or tested VPS rollback | Open; systemd and health/readiness checks are active |

## Verification

- Backend `python -m unittest discover -s tests -v`: **20/20 passed locally and on the VPS**.
- Backend `compileall`: passed.
- Backend `pip check`: no broken requirements.
- `.env` Git-ignore check: passed; values were not printed.
- External HTTP smoke checks through the dedicated IP: root, health, ready, motif list/search/detail, and color recommendation returned 200; malformed UUID returned 400; missing search name returned 400; profile GET/PUT without JWT returned 401. Valid-account profile/JWT isolation and RLS remain unverified.
- Flutter analyze: no issues. This turn production API live tests passed 3/3. Earlier non-golden run passed 34 tests and skipped 3 optional live tests; focused auth/settings/model run passed 20 tests.
- Debug APK built with the production API URL and Supabase publishable defines, installed and launched on `emulator-5554`; size 326,884,678 bytes; package ID `id.my.kainara`. No physical Infinix test was run. Gradle/AGP/Kotlin deprecation compatibility warnings remain.
- Android main manifest now declares `INTERNET`; Gradle `:app:processReleaseMainManifest` succeeded and the merged release manifest contains the permission.
- Golden suite was intentionally not rerun; existing audit has 20 pixel mismatches. No official golden or failure artifact was changed.
- Dependency vulnerability scan: not run (`pip-audit` unavailable).
- Supabase database schema/data were not changed. Backend is deployed through Nginx over HTTPS.
- Dockerfile and `.dockerignore` are present; Docker CLI is unavailable locally, so image build was not verified.
- Supabase-backed `/api/ready` has mocked success/failure coverage and returned 200 from the VPS/external HTTP check. The restricted local direct probe still returns 503.
- Ubuntu 24.04 VPS configuration is applied: key-only SSH, non-root Gunicorn, `kainara-deploy` with restart-only sudo, UFW inbound 22/80/443, Fail2ban, unattended upgrades, Asia/Jakarta, bounded journald, and loopback-only port 8000. Nginx validates; HTTPS health, ready, motifs, search, and color return 200. HTTP redirects to HTTPS; profile without JWT returns 401. Certbot renewal dry-run and daily expiry-check service passed.
- Authoritative/public DNS resolves `api.kainara.my.id` to `191.222.32.197`; HTTPS is active, HTTP redirects to HTTPS, Certbot timer is enabled, and renewal dry-run passed. Daily expiry monitoring passed; no external notices are configured. Owner confirms root-password rotation. The secret-excluding backup checksum matched; restore/rollback remains untested.
- Docker CLI is unavailable, so the container image build is unverified; the direct systemd deployment does not depend on Docker.

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md), [API_DOCUMENTATION.md](API_DOCUMENTATION.md),
and [DATABASE.md](DATABASE.md). Flask has public motif read/search/color-match
routes and authenticated profile routes. The backend workspace contains no AI
model or inference route.

Production readiness cannot be claimed until RLS and cross-user access are
verified, OTP is received in a test mailbox, dependency scanning is performed,
and VPS TLS, valid-account RLS checks, and rollback/
monitoring controls are reviewed. Flutter release signing, final signed APK/AAB,
application ID approval, production API URL, and physical device verification
are outstanding.
