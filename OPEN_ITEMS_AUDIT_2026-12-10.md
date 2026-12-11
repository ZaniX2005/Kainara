# KaiNara — Open Tests and Progress for Review

**Snapshot date:** 10 December 2026 (Asia/Jakarta)  
**Purpose:** Collect unfinished validation and deployment items for owner analysis. This is a standalone snapshot; it does not replace `PROGRESS.md`, `TESTING.md`, or `BLOCKERS.md`, which contain older entries and some conflicting status claims.

## Status key

- **PASS:** directly verified by the named command or response.
- **PARTIAL:** some component works, but acceptance is incomplete.
- **BLOCKED:** requires an unavailable account, device, input, or external access.
- **NOT VERIFIED:** no sufficient evidence in the available run.

## Current verified evidence

| Area | Status | Evidence |
|---|---|---|
| Backend unit suite | **PASS** | Latest reported command: `venv\\Scripts\\python.exe -m unittest discover -s tests -v` — 54/54 passed. These tests mock provider/database interactions and do not prove live service behavior. |
| Gemini + motif catalog smoke | **PARTIAL** | One earlier local Flask route smoke submitted `test_tapis.png`, read actual published Supabase motif metadata, and returned a Gemini result (Kapal; 30.48 s). The image has no independently verified ground-truth label. A later pair of calls timed out with HTTP 504 at about 20–22 s. Do not treat this as a validated classifier or stable SLA. |
| Production AI status and scans | **NOT VERIFIED / conflicting evidence** | Repository notes record production `/api/ai/status` returning 404, while a later operational report records it returning 200 with Gemini enabled. The most recent live scan attempts recorded here timed out. Recheck from an authorized network before relying on deployment state. |
| SkinTone live inference | **BLOCKED** | No authorized non-identifying skin-area test crop was available locally; no live result exists. Never use a face photo without appropriate consent and privacy review. |
| Flutter analyzer and focused scanner tests | **PASS (focused only)** | Latest recorded `flutter analyze --no-pub` was clean; focused scanner/API checks passed 24/24 after label alignment. This does not cover the full Flutter suite or on-device inference. |
| Full Flutter suite / goldens | **NOT VERIFIED** | Older full run recorded 20 auth golden pixel mismatches and other stale assertions. Later targeted tests passed, but no complete post-fix run is recorded. Official goldens were not approved for replacement. |
| Android release APK / Infinix | **PARTIAL** | Prior release APKs were signed and verified, and earlier smoke navigation reached Home/catalog/detail. The installed artifact may be stale relative to later source changes. No complete current-source scanner test on the physical device is recorded. |
| Backend ↔ Supabase public motif read | **PARTIAL** | Published motifs were read successfully in a route smoke. This does not verify RLS, authenticated profile access, or cross-user isolation. |
| Supabase Auth, OTP, JWT and RLS | **BLOCKED / NOT VERIFIED** | No valid test-user tokens, two-account isolation test, or authorized mailbox/OTP evidence. Unauthenticated protected routes correctly returned 401 in recorded probes. |
| Database schema / backup restore | **NOT VERIFIED** | No authoritative schema, migration, or RLS policy files are in this repository. No production database restore/recovery drill is recorded. |
| VPS host controls | **PASS for recorded checks; restore incomplete** | Prior checks recorded Nginx config valid, backend service active, firewall limited to SSH/HTTP/HTTPS, SSH password auth disabled, Fail2ban and unattended upgrades active, TLS renewal dry-run passed. Backup exists, but restore/rollback has not been rehearsed. |

## Remaining tests and evidence needed

| Priority | Test / progress item | What remains to establish completion | Prerequisite |
|---|---|---|---|
| **P0** | Production route/version verification | From an authorized network, record HTTP status and sanitized JSON for `/api/health`, `/api/ready`, `/api/ai/status`, motif scan, and SkinTone scan. Confirm running release/source version. Health alone does not prove scanning works. | Reachable production API and a test image; valid JWT/consent for protected routes. |
| **P0** | Live Gemini motif request | Repeat one controlled request and record provider outcome, latency, and returned published motif ID/name. Include timeout/429/503 behavior. Do not report accuracy without an independently labeled image. | Authorized non-sensitive motif test image; confirm project quota/billing remains free-tier. |
| **P0** | SkinTone end-to-end | Submit an approved crop containing only a non-identifying skin area; validate category, `uncertain` behavior, color recommendations, and safe error handling. | Owner-approved crop, valid JWT, explicit consent; reviewed category semantics. |
| **P0** | Gemini category gate | Production `GEMINI_SKINTONE_CATEGORIES_REVIEWED` was not confirmed as explicitly set. Source has a default-to-true behavior noted in the audit, which conflicts with fail-closed documentation. Verify production value and resolve this discrepancy before treating SkinTone labels as usable. | Authorized read-only server configuration inspection; source review/change approval if needed. |
| **P0** | Auth and RLS | Test signup, email OTP delivery/verification, login/session refresh, JWT rejection/acceptance, profile read/update, and user A/B isolation. Verify actual deployed table policies. | Two test accounts, test mailbox, valid tokens, read-only policy inspection. |
| **P1** | Current full Flutter tests | Run the whole suite after recent focused fixes. Report pass/fail/skip counts; classify remaining golden mismatches without mass-updating official baselines. | Flutter workspace and SDK. |
| **P1** | Current-source APK and device smoke | Verify APK timestamp/hash against source, signature and package ID; install only with signature-compatible `adb install -r`; smoke-test Home/catalog/detail/camera/gallery and both scanners on Infinix. Do not uninstall or clear data. | Current physical device authorized in ADB; signing prompt if rebuilding is necessary. |
| **P1** | Android TFLite/LiteRT validation | Establish finite, nonconstant outputs and correct output-to-label mapping on representative labeled images for both models. The five-output motif model is not an 11-class model. Notebook metrics are historical, not independently reproduced. | Model/export provenance, class mapping, labeled holdout images, physical device. |
| **P1** | Backup and rollback rehearsal | Verify backup contents/checksum without exposing secret values; rehearse service rollback/restore in a safe staging location. Do not run destructive database rollback. | Authorized server access and isolated restore target. |
| **P2** | Shared Gemini quota | Current limiter/cache is process-local; with multiple Gunicorn workers, aggregate traffic limits are not global. Decide whether acceptable for internal demo or implement shared throttling before broader exposure. | Traffic policy and approval for a shared store if required. |
| **P2** | Database query least privilege | Motif/profile paths use broad `select("*")` in the audited source. Once the actual schema is documented, constrain selected columns and verify user-scoped profile access. | Authoritative schema and compatibility review. |
| **P2** | Documentation reconciliation | `PROGRESS.md`, `TESTING.md`, `BLOCKERS.md`, `SECURITY.md`, and `VPS_OPERATIONS.md` contain entries from different runs (for example Gemini disabled/404 versus later enabled/200). Establish one evidence timestamp and reconcile them. | Owner review of this snapshot and current production probes. |

## Important implementation/security observations

1. **RLS is an open high-priority risk.** The repository has no authoritative SQL schema or policy definitions. Per-request user-JWT scoping in source is useful but does not prove deployed policies or cross-user isolation.
2. **SkinTone gate needs explicit verification.** Do not infer that categories have been reviewed merely because the server reports Gemini enabled. Confirm the production flag and fail-closed behavior.
3. **Gemini results are not established as accurate.** One successful smoke is unlabelled, and subsequent requests timed out. No accuracy or reliability claim is supported.
4. **Provider data handling needs owner-facing privacy confirmation.** Scan code handles image bytes in the request and reports that KaiNara does not persist them; third-party provider retention/use remains governed by the provider’s active terms and project tier.
5. **Process-local quotas are not fleet-wide.** Limits may multiply across Gunicorn workers/restarts.
6. **No production schema/data migration was performed as part of this snapshot.**

## Suggested review order

1. Confirm current production `/api/ai/status` and scanner route availability from a network that can reach the VPS.
2. Resolve SkinTone category-review gate and run only an approved non-identifying crop.
3. Schedule test accounts/mailbox and perform OTP/JWT/RLS isolation checks.
4. Re-run full Flutter tests, then verify the current release APK and scanner behavior on Infinix.
5. Rehearse application backup/rollback and reconcile status documents against dated evidence.

## Scope and limitations

This report records available evidence and known gaps; it does not claim that every historical status document is current. It contains no credentials, tokens, user records, or `.env` contents. No tests were run and no existing project files were changed to prepare this report.
