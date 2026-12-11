# Testing

## Run

```powershell
python -m unittest discover -s tests -v
```

The backend suite uses Flask's test client, mocked Supabase clients, and a fake
Gemini SDK client. It covers health/readiness, motif endpoints, profile JWT,
provider feature gating, consent, structured text/vision adapter behavior,
published-source allowlisting, bounded agent tools, process-local quotas/cache,
error validation, key classification, reset safeguards, and CORS. Latest result
on 2026-12-10: 41/41 passed using
`python -m unittest discover -s tests -v`; `python -m compileall -q app tests`
also passed. These tests do not make a live Gemini/OpenAI/Supabase call and do
not test deployed Gunicorn behavior.

## Flutter checks

From the Flutter repository (`D:\KAINARA\Kainara`):

```powershell
flutter analyze --no-pub
flutter test --no-pub <test-file-list-excluding-auth_golden_test.dart>
```

The non-golden suite passed 31 tests; three opt-in live tests skip unless
`KAINARA_API_LIVE_BASE_URL` is supplied. A separate local Flask/Supabase run
passed all three live API tests. The golden suite retains known pixel
mismatches and was not rerun during the latest integration pass. Flutter
preprocessing tests do not constitute real TFLite inference validation.

## Limits

Backend unit tests mock Supabase and Gemini. Separate Flutter live tests contacted the
configured project for public motif/color reads and invalid-JWT rejection; no
valid user token was available. Local rate limit tests do not establish a shared
quota across Gunicorn workers. No tests establish RLS/cross-user isolation,
SMTP/OTP, live provider behavior, API performance, or deployment TLS. `pytest` is not
installed or declared; unittest is the backend's current test runner.


## Latest verified run (2026-12-10)

- Backend: `venv\Scripts\python.exe -m compileall -q app tests` passed; `venv\Scripts\python.exe -m unittest discover -s tests -v` passed 41/41. Provider calls in these tests are mocked; no network request to Gemini/OpenAI/Supabase was made.
- Flutter: `flutter analyze --no-pub` passed with no issues. `flutter test --no-pub test/kainara_api_test.dart test/tapis_assistant_page_test.dart test/motif_classifier_service_test.dart test/skin_tone_inference_service_test.dart` passed 16/16. After the final AI capability parser adjustment, `test/kainara_api_test.dart` plus `test/tapis_assistant_page_test.dart` passed 10/10.
- Full Flutter suite, golden suite, Android device, release signing, production API, OTP, and RLS were not run in this update.


### Final delta

Backend `unittest discover -s tests -q` passed 42/42 after the explicit OpenAI model requirement. Final Flutter API and assistant tests passed 10/10 after capability status parsing was separated. Flutter analyzer remained clean.


## Latest continuation results (2026-12-10)

- Backend `python -m compileall -q app tests ai_training` passed; `python -m unittest discover -s tests -q` passed 46/46. Provider requests in tests are mocked. Training pipeline tests use synthetic archives and do not train a model.
- Flask loopback run: `/api/health` returned healthy; `/api/ai/status` returned HTTP 200 with Gemini chat/vision enabled, `gemini-3.8-flash` default, image generation disabled. SDK client construction succeeded without a provider network request.
- Flutter `flutter analyze --no-pub`: no issues. Focused API, AI Agent, scan Vision consent/upload, scan page, model service and assistant tests passed 20/20 in the broader focused run; after the AI Agent client switch, final focused API/scan-result/assistant subset passed 14/14.
- Android `flutter build apk --debug --no-pub`: passed in 120.3 seconds. It emitted Gradle/AGP/Kotlin support and SDK XML mismatch warnings. The APK is debug-signed and was not installed.
- No live Gemini call was made because owner billing status is uncertain. No production endpoint response, ADB device, release APK, RLS, OTP, or golden suite verification was obtained in this run.


The debug APK package metadata was read with Android SDK `aapt`: `id.my.kainara`, version 1.0.0/code 1. Artifact size 377,179,660 bytes; SHA-256 `86F6DED9BD2FACBE597FAB478A5056F74D0729F45D64FE05A94290386168020D`. Debug build only; no signature verification for release, installation, or device smoke was performed.
