# Active blockers

| ID | Priority | Blocker | Evidence / impact | Resolution needed |
|---|---|---|---|---|
| B-01 | High | Supabase RLS and cross-user isolation are unverified | Workspace contains no authoritative policies; a successful public query is insufficient | Run approved tests with two test accounts and inspect deployed policies |
| B-02 | High | OTP delivery and full registration/login lifecycle are unverified | Requires an authorized mailbox and Supabase Auth/provider logs | Run end-to-end test with a test mailbox; do not expose account data |
| B-03 | High | Skin-tone classification cannot be trusted yet | Current model variant failed prior Android output checks; two distinct TFLite hashes exist locally, with no training mapping or representative labeled skin images | Preserve both variants; obtain original export, test data, and class-index mapping before selection |
| B-04 | High | Physical Android test on the target Infinix is unverified | ADB briefly showed Infinix X6725/Android 15/API 35 as authorized with 4.9GB free; its app package was absent. Windows still sees its USB composite and ADB interfaces, but `adb devices -l` is empty after ADB server restart. No install/uninstall/clear-data action was run | Unlock the phone, accept/reapprove the USB-debugging RSA prompt or replug in File Transfer mode. Install only after the physical serial appears; leave emulator untouched |
| B-05 | Resolved for prior artifact generation | Signed release APK/AAB for the then-current source | Earlier APK/AAB built after AuthGateway/login changes; APK v2 signature valid, AAB `jarsigner -verify` exits 0, signer fingerprints match, and APK ID is `id.my.kainara`. These artifacts are stale for the current LiteRT/UI source; see B-20 | Install validation remains blocked separately by B-17; JAR verification reported non-fatal timestamp/POSIX-attribute warnings |
| B-06 | Medium | Generative LLM agent absent | A clearly labeled knowledge-based assistant exists, but no authorized LLM provider/key or tool interface is configured | Select an approved provider and configure credentials through a protected environment channel; do not enable paid service without approval |
| B-07 | Medium | Dependency vulnerability scan unavailable | `pip-audit` not installed/configured | Add approved scanner in a future dependency/security pass |
| B-08 | Medium | Full outfit catalog and scan history are not backed by Flask | Flutter uses actual published motif colors for deterministic motif matching, but the live schema/API has no apparel inventory or scan-history contract | Supply/approve actual garment data and a data contract before implementing a full outfit catalog or history |
| B-09 | High | Android motif inference after LiteRT migration is unverified; source dataset has 11 classes but classifier has five outputs | Python LiteRT returned finite nonzero probabilities on real motif images. The notebook combines two sets and omits three source labels as independent outputs; previous Android runtime returned zeros. Flutter now compiles with `flutter_litert`, but has not been tested on-device | Test on separately approved clean/physical device; define unsupported-label behavior; evaluate on labeled holdout data; keep predictions gated |
| B-10 | High | SkinTone Android runtime and model provenance/validation remain incomplete | Notebook declares `dark,fair,light` and records 71.91% test score, but this has not been reproduced or tied cryptographically to either local binary. Python synthetic inference returns finite outputs; prior Android runtime returned zeros. No labeled skin images were supplied | Test migrated runtime on authorized clean/physical device; supply representative labeled skin images and verify binary/export identity before exposing predictions |
| B-11 | Resolved (owner-confirmed) | Root password rotation | Owner confirms rotation through Awan console; replacement password was not shared. Key-based SSH is required. | None; retain provider recovery access |
| B-12 | Resolved | Android application ID | Gradle and emulator package use owner-approved `id.my.kainara` | None |
| B-13 | Medium | Docker image has not been built locally | Docker CLI is unavailable in this environment | Build and smoke-test the container on an approved Docker/CI host |
| B-14 | Low | Local environment cannot reach Supabase readiness directly | Local probe returns 503 due restricted network; deployed VPS `/api/ready` and external HTTP route return 200 | Use the VPS readiness probe for production checks; this is not currently blocking HTTP service |
| B-15 | Deployment configured; latest reachability not reverified | HTTPS API deployment | Earlier endpoint checks, HTTP→HTTPS redirect, and Certbot renewal dry-run passed. Latest DNS resolves to the VPS, but this environment could not connect on TCP 443; see B-21 | Recheck health/readiness externally and investigate only if unreachable from an authorized network |

| B-16 | Resolved | Release compile references dev-only integration plugin | --no-pub left the generated registrant with dev-only integration_test; release-mode regeneration excludes it | Release Java compilation and signed artifact builds passed after removing --no-pub |
| B-17 | High | Current-source release APK installation is unverified | Previously signed release is stale; current Android device disconnected before any install. Earlier emulator signature/storage incident remains documented in B-18. This turn made no device changes | Build/sign current source and install/update only on the authorized physical phone after it appears as `device`; stop if signature mismatch occurs |
| B-18 | High | Historical emulator package/data cleanup incident | Earlier integration-test retry logged `INSTALL_FAILED_INSUFFICIENT_STORAGE`, followed by Flutter reporting uninstall of the old package; read-only checks then confirmed `id.my.kainara` cleanup. No recovery or further emulator modification has been attempted | Preserve this incident record. Owner should inspect their backup options; do not run more emulator commands |
| B-19 | High | GitHub synchronization cannot be verified or completed | Both configured `origin` remotes are known locally, but read-only `git ls-remote` failed to connect to `github.com:443`; extensive local changes remain unstaged | Restore GitHub network access; then review exact files, scan secrets, commit and push only verified changes |

| B-20 | High | Current-source release installation and physical inference are unverified | Fresh APK/AAB were built and signature-verified after the LiteRT and UI changes; signer fingerprints match. APK SHA-256 `DD49963170F9DB56AF9CC5E77AD30E4D2BAC78860461C63B847D341E0C955A5D`; AAB SHA-256 `7B53772DCBC39914E283241F4D2E29EC00BC1424176962BE556E21E226A744F1`. Physical install/inference remain unverified because the Infinix disconnected | Reconnect Infinix, verify physical serial, install/update current APK, and run smoke plus both model inference checks |
| B-21 | Medium | Production API health is intermittent/unverified | DNS resolves to the VPS. A GET to `/health` returned Nginx 404 (the documented path is `/api/health`); subsequent requests to `/api/health`, `/api/ready`, and `/api/motifs` failed to connect. SSH key path is inaccessible to the sandbox | Recheck correct paths from authorized network and inspect VPS/service via owner terminal if failures persist; do not deploy changes until host status is known |
| B-22 | Resolved | Current release build awaited secure signing prompts | Owner ran the release script in visible PowerShell; fresh APK and AAB were produced and verified without exposing passwords in chat | None |
| B-23 | Critical | Raw 11-class motif dataset has conflicting source labels | Read-only SHA-256 audit of 1,154 images found 209 identical-image groups spanning multiple class folders (527 copies). A single-label training run would learn contradictory labels; pipeline refuses to proceed | Owner/data curator must review the conflicting annotations and provide a corrected dataset or verified label manifest. Do not rewrite labels or train until resolved |

## Current continuation status (2026-12-09, Asia/Jakarta)

The historical rows above are preserved. Current evidence updates:

- **B-04 / physical device:** Resolved for ADB connectivity. Infinix X6725 is online as serial `1494233579000274`, has 4.7 GB free, and has `id.my.kainara` v1.0.0/code 1 installed. Process is alive; filtered AndroidRuntime output contains no fatal/ANR marker. Device is currently covered by NotificationShade. Earlier smoke navigation reached Home, published catalog, and a published motif detail. The installed APK matches the previously verified artifact, but is stale relative to current UI source edits.
- **B-17/B-20 / release:** Reopened for current source. History, notification, scan placeholder, and Home notification indicator changed after the verified release. Build/sign a fresh release and update the physical device. Owner must enter the existing signing passwords in visible PowerShell; no credential should be shared in chat. Do not uninstall or clear data; stop if signing differs.
- **B-21 / production API:** Still unverified from this workstation. DNS resolves to `191.222.32.197`; `Test-NetConnection api.kainara.my.id -Port 443` failed. No endpoint response was received; no production change was made. Use owner-authorized network/SSH checks when available.
- **B-09/B-10 / Android models:** Still blocked. Host-side/Flutter unit tests do not establish TFLite inference on this device; no camera/gallery representative-image or Python-vs-Flutter comparison was performed in this run. Keep model claims gated.
- **B-01/B-02:** RLS isolation and actual email OTP lifecycle remain unverified; no test accounts/mailbox were provided.
- **B-08:** Outfit catalog and scan-history API/data are absent. History UI now reports unavailability instead of showing fabricated results. No database schema/data changes made.
- **B-06:** Generative provider remains unconfigured; the assistant stays explicitly knowledge-based.

## Follow-up blockers (2026-12-09, Asia/Jakarta)

- **Production HTTPS/VPS visibility:** Workstation HTTPS/TCP443 fails while Infinix ping and TCP443 to the API IP succeed. VPS services could not be inspected because key-only SSH was denied from this session. Do not treat workstation failure alone as a production outage; recheck HTTPS from the phone or another authorized network and inspect Nginx/systemd from an authorized SSH session.
- **Android model validation:** Host ConvNeXt inference on three real dataset images was finite/nonzero, but one exact-class image was confidently assigned another class (0.867495). This is a diagnostic sample, not measured accuracy; Android parity and skin-tone real-image inference remain unverified. Keep confidence from being represented as accuracy and keep model acceptance blocked until adequate validation.
- **Current release:** Seven legacy screens/routes and favorites were updated to remove static outfit/classification data; release artifacts are stale. `scripts/build_release.ps1 -ApkOnly` is now available and PowerShell syntax parsed successfully. Owner must run it interactively to enter hidden signing passwords, then authorize an update/smoke test while keeping app data.
- **Device safety:** Physical device remains ADB-connected, but automated coordinate interaction was paused after a touch opened an unrelated app. Resume only when the owner has foregrounded KaiNara or confirms the screen is available for testing. No user content was retained.
- **GitHub:** Both read-only remote lookups failed to connect to GitHub port 443; no commit/push was made. Reattempt when network access is available and review unstaged changes before any commit.

## Latest verification delta (2026-12-09)

- Flutter analyzer clean; non-golden suite 41 passed, 3 live tests skipped; backend 23/23 passed. Full golden suite was not rerun; preserve the known 20 image mismatches and their comparison artifacts until visual review.
- Current shipped motif ConvNeXt host diagnostic: float32 RGB input `[1,224,224,3]`, five float outputs, hash `75a5b6430fe4e9842acbf958d262aaab4510e54cb7bcbe26845c8839832fabd2`. Three exact dataset folder samples yielded two matching labels and one confident mismatch (`Selendang ketik bolak balik` -> `Bintang perak - Koin50sen - Cucuk andak`, 0.867495). This is only a diagnostic, not an accuracy score; validation remains blocked.
- SkinTone notebook output verifies `dark/fair/light` index order; Dart mapping now uses this order. Current model metadata is float32 `[1,224,224,3]` to `[1,3]`; binary/notebook provenance and Android inference remain unresolved.
- From Infinix, ping and TCP 443 to API domain succeeded. Workstation TCP443/HTTPS failed. No direct phone TLS/JSON request or VPS service inspection was made; production-wide health remains unknown.
- Physical UI input paused after an ADB coordinate mismatch opened another app. A temporary screenshot created during this check was deleted. Do not resume tap automation until owner foregrounds KaiNara and confirms device use; no application data was cleared or app uninstalled.
- Legacy static outfit and ID-only scan result screens were replaced by actual motif API wrappers or honest unavailable states. Favorites now use published motif IDs and API data. Current build script offers APK-only mode; owner terminal signing remains required.

## Multimodal AI follow-up (2026-12-10, Asia/Jakarta)

- **New: OpenAI provider is not provisioned or cost-approved.** Optional backend routes are locally implemented and disabled by default. No provider request was made. Obtain explicit budget approval and configure a server-side key through the protected deployment environment before considering enablement. Never put provider keys in Flutter.
- **New: Flutter does not call `/api/ai/*`.** Current assistant stays knowledge-based; current image classification remains local TFLite. Do not claim remote multimodal features are active. Add client calls only with an approved provider, in-app disclosure/consent, and verified tests.
- **New: Image-generation feature is unavailable.** No route, queue, persistence/storage, or cost/rate controls. It is intentionally not enabled absent product/cost approval.
- **Existing: outfit inventory data contract is absent.** Deterministic motif color ranking exists; full apparel/outfit matching needs approved real catalog data and a schema contract. No production data/schema was changed.
- **Existing: production health, model device inference, OTP/RLS, release freshness, and GitHub connectivity remain as recorded above; no deployment or device operation was run in this update.**

## Gemini / multimodal blockers (2026-12-10, Asia/Jakarta)

- **Gemini runtime not ready in the current backend venv:** `google-genai` was absent; the dependency is pinned but was not installed because no cached wheel exists and no live call is needed for unit tests. The local `.env` contains a Gemini key, but the model variable was not configured and the feature flag is fail-closed. Do not print or copy the key. Rotation cannot be verified from repository state; owner must check/revoke any previously exposed key in Google AI Studio.
- **Billing/privacy gate:** do not enable billing. Account-specific tier/quota was not inspected. Google currently lists Gemini 3.8 Flash free-tier requests, but free-tier content may be used for product improvement; app disclosure and explicit consent are required. Image generation has no free-tier availability in the models checked and remains off.
- **Global quota protection missing:** current rate limit/cache is per-process; production has two Gunicorn workers. It is not a project-wide quota. Add a reviewed shared limiter/cache before enabling production provider traffic.
- **Flutter integration pending:** frontend still calls `POST /api/assistant/tapis`. The new provider chat route needs JWT and `consent_to_provider`; the vision route also needs provider-specific image consent. No Flutter source was modified in this update.
- **Agent tools limited by verified capabilities:** only motif reference retrieval and deterministic color-metadata matching are executable. There is no backend 11-class TFLite classifier, image index/similarity system, outfit inventory, preference retrieval, skin model service, scan history, or image generation job/storage system.
- **Dataset/model mismatch remains:** ZIP has 11 source class folders (class counts recorded in PROGRESS.md), while the shipped model/class mapping has five outputs. No retraining, relabeling, threshold calibration, confusion matrix, or device validation was done.
- **Production remains untouched:** no VPS deploy, live provider call, production schema/RLS change, test-account JWT, Flutter build, or physical-device test was performed.


## AI integration update (2026-12-10)

- **Resolved locally:** Flutter assistant API contract is wired to Flask `/api/ai/status` and consent/JWT gated `/api/ai/chat`; tests cover bearer token, consent field, typed status, response type, and catalog fallback. This is source-level integration only.
- **Gemini remains unavailable by default:** current backend venv did not have `google-genai` installed; the feature flag is fail-closed. Although the owner reports successful manual text and Vision requests, this run did not repeat them. Do not enable production traffic until runtime dependency, current key rotation, account tier/privacy and per-project quota are verified. Do not enable billing.
- **Worker-wide quota:** limiter/cache are in-process; production Gunicorn uses multiple workers. They do not enforce a global/project quota. Add a shared store/limiter before enabling production provider requests.
- **Agent capability gap:** server tools currently execute only published motif-reference search and deterministic matching against motif color metadata. Flutter local TFLite classifier and skin-tone model are not callable as server tools; no reference-image index/similarity retrieval, user-preference store, outfit inventory, scan-history contract, or image-generation job/storage exists. Unavailable tools must remain unavailable in responses.
- **Model validation:** shipped motif model has five outputs and does not represent all 11 dataset folders; no confusion matrix/held-out metrics. Android parity and quality gating remain unverified. Keep claims limited to five mapped outputs and do not present raw model probability as accuracy.
- **User data/security:** no account pair was available for JWT/RLS isolation tests. Supabase schema/Storage policy and OTP/email delivery were not changed or validated.
- **Production:** no deployment, DNS/TLS endpoint test, release build/install, physical device test, backup/rollback rehearsal, or monitoring check was performed in this session.


## Final verification delta (2026-12-10)

- Backend unit suite now passes 42/42, including a test ensuring OpenAI cannot report enabled without an explicitly configured model. Flutter analyzer is clean and the final API/assistant subset passes 10/10.
- Flutter status now treats chat and motif vision as separate capabilities; chat is not blocked solely because vision is disabled.
- These checks do not resolve live provider readiness, 11-class model validation, RLS/OTP, production deployment, or physical-device release validation.


## External availability check (2026-12-10)

Read-only HTTPS probes to API health/readiness/AI status/motif endpoints produced no HTTP response from this workstation. ADB currently lists no device. The local Flask AI status route returns HTTP 200 but reports chat, motif vision, and image generation disabled. No production or physical-device action was taken.


## 2026-12-10 implementation update

- **Resolved locally:** manual interpreter was `D:\Development\Python\python.exe` with `google-genai 3.8.0`; installed that pinned SDK into the Flask `venv`. Added `AI_ENABLED` compatibility only when `GEMINI_FEATURES_ENABLED` is absent; the explicit feature flag can still fail closed. Actual `.env` key value was never read or printed.
- **Verified locally without a provider request:** loopback Flask health is healthy; `/api/ai/status` returns HTTP 200 and reports Gemini chat/vision enabled, image generation disabled. A Gemini SDK client object constructs successfully. The owner is unsure whether billing is disabled, so live Gemini text/Vision requests remain blocked.
- **Resolved in source/mock tests:** Flutter assistant now calls the bounded AI Agent with JWT/provider consent. Scan result page can request optional Gemini Vision with a consent dialog that requires confirmation that the image contains fabric only, multipart signature/size checks, JWT, timeout, retry, cancel, and explicit separation from local TFLite prediction.
- **No current 11-class model found:** `best.pt` is YOLO-format by static metadata and was not loaded; the existing `batik_resnet50` H5 is not ConvNeXt. The checked-in motif TFLite remains five outputs. A separate opt-in ConvNeXt-Tiny 11-class training/export pipeline and synthetic split-integrity tests were added; no training run or model export occurred.
- **Validation:** backend 46/46 tests and compileall pass; Flutter analyze is clean, focused tests 14/14 pass, Android debug APK compiled. The Infinix is not connected to ADB; the debug APK was not installed. No release artifact was built.
- **Still blocked:** billing/tier confirmation for live provider calls; reference image index and external-reference privacy review; production API HTTPS response; test-account RLS/OTP; mobile model inference; outfit product catalog; release signing credentials through owner terminal; ADB device.


## Gemini-first scanner validation (2026-12-10, Asia/Jakarta)

- Backend Gemini Vision motif and SkinTone endpoints are implemented and mock-tested, but live provider use remains blocked until the owner verifies billing tier, quota, retention terms, and explicitly approves usage. No live Gemini request or image upload was made.
- SkinTone categories are intentionally not reported as dark/fair/light: reviewed category definitions are absent. `GEMINI_SKINTONE_CATEGORIES_REVIEWED` remains a fail-closed gate; the API reports `uncertain` and suppresses personalized recommendations until reviewed.
- Motif few-shot references/retrieval are not implemented. Conflicting-hash dataset images remain excluded; the Supabase catalog grounds returned motif identity and facts, not Gemini's visual input. No 11-class accuracy claim is supported.
- Local image crop/segmentation, blur/exposure/color-cast detection, and face detection are not implemented. The Flutter UI requires a user-selected skin-area-only image, but that is not computer-vision verified.
- Verified this update: backend unit tests 52/52 and compileall pass; Flutter analyze clean and scanner/API focused tests 24/24 pass; Android debug APK compilation succeeded. No ADB device, provider/Supabase live E2E test, release APK, deployment, or image-classification metrics were verified.

## Owner Free-Tier authorization update (2026-12-10, Asia/Jakarta)

- Owner authorized non-sensitive Gemini image testing on Free Tier. Official model pricing lists `gemini-3.8-flash` standard image/text input and output as free on Free Tier, while submitted free-tier data may be used to improve Google products.
- **Project-specific billing remains unverified.** `gcloud` is not installed and no AI Studio/Cloud project connection is available. A model's published Free Tier price does not prove this API key's project is unlinked from billing or has free quota. Do not activate provider flags or send a request until the owner confirms the API-key project shows Free Tier / no linked billing in AI Studio.
- Current code uses `light` / `medium` / `deep` / `uncertain` as requested temporary visual labels. Real-image outputs and latency remain unmeasured.
- Owner subsequently confirmed that this exact project is Free Tier, has no linked active Cloud Billing, and has `gemini-3.8-flash` quota. Local `.env` feature flags were enabled and a real motif smoke call succeeded. This supersedes the earlier project-tier-unverified note; it does not apply to production/VPS configuration.
- Live motif smoke test returned HTTP 200 / `identified` / published catalog motif `Kapal` in 30.48 seconds from `test_tapis.png`. This is not an accuracy result. The route test used an in-process auth stub because no Supabase user JWT was available.
- ADB remains empty; debug APK was compiled but not installed. SkinTone live test still needs a non-identifying skin-area sample image; no face photo will be used.
- Production API checks: `/api/health` returns HTTP 200; `/api/ai/status` returns HTTP 404. The AI implementation is not deployed. Read-only SSH as `kainara-deploy` failed with `Permission denied (publickey)` and the SSH agent is unavailable in this environment; no VPS changes were made.
