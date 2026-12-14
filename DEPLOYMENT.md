# Deployment notes

## Current deployment state

- Flask app factory/entry module: `app.py` (`app` WSGI object).
- Gunicorn import target: `wsgi:app` (`app` package name conflicts with the
  root `app.py`, so `app:app` would resolve incorrectly).
- `requirements.txt` pins runtime packages, including Gunicorn.
- `.env.example` lists required runtime configuration without real credentials.
- Debug mode defaults off; local bind defaults to `127.0.0.1`.
- A Linux `Dockerfile` now packages only the Flask runtime and exposes `/api/ready`
  as its container health check. `.dockerignore` excludes local secrets, tests,
  Postman assets, datasets, and model files.

## VPS/ArenHost preparation (Ubuntu/Debian)

The selected target is the Ubuntu 24.04 VPS at `191.222.32.197:22` and API
domain `api.kainara.my.id`. The owner confirmed SSH host fingerprint
`SHA256:J6Ua09ervsXKTgPmeJENINcPc7vrOWfzY20qZRsVR6g`. The deployment key is
installed; both root-key recovery and `kainara-deploy` logins were verified.
SSH password authentication is disabled. The owner confirms the root password
was rotated through the Awan console; no password was used for SSH.

The Flask backend is deployed at `/opt/kainara/backend`, runs as non-root user
`kainara` under Gunicorn/systemd, and is reverse-proxied by Nginx over HTTPS.
Authoritative nameservers and public resolvers return `191.222.32.197`; HTTPS
readiness returns 200. The Let's Encrypt certificate expires 2027-03-09,
Certbot renewal timer is enabled and active, and `certbot renew --dry-run
--no-random-sleep-on-renew` passed. HTTP redirects to HTTPS. A daily systemd
check logs expiry and fails when fewer than 30 days remain. Certbot has no email
contact, so no external expiry notification is configured. UFW, Fail2ban,
unattended-upgrades, timezone, bounded journal retention, and loopback-only
Gunicorn are configured. `deploy/vps/` contains the active TLS vhost and monitor.

1. **Owner-confirmed:** root password was rotated through Awan. The replacement
   was not shared in chat; retain provider-console recovery access.
2. **Done:** DNS-only A record `api` to `191.222.32.197` resolves via authoritative and public resolvers; no other DNS records changed.
3. **Done:** non-root runtime/deploy users, backend source, and Python venv
   are installed on the VPS.
4. **Done:** dependencies installed and all 20 backend unit tests passed on
   Ubuntu.
5. **Done:** `/etc/kainara/backend.env` contains only Supabase URL/publishable
   key and non-secret runtime settings, owned `root:kainara` at mode `0640`.
   Service-role/secret keys were not transferred.
6. **Done:** systemd/Gunicorn is enabled and binds only to `127.0.0.1:8000`.
7. **Done:** Nginx API vhost and request rate limit are active; `nginx -t`
   passes. HTTPS certificate, HTTP redirect, Certbot timer and renewal dry-run
   are verified.
8. **Done:** UFW permits inbound 22, 80, and 443 only; port 8000 is private.
   HTTPS health/ready/motif/search/color return 200; profile without JWT returns
   401. Authenticated profile/RLS validation with two accounts is pending.
9. **Done:** a secret-excluding backup is also stored locally at
   `D:\KAINARA\Backup\kainara-deployment\`. **Pending:** restore/rollback test.

For the signed Flutter production build, set `KAINARA_API_BASE_URL` to the
approved HTTPS API origin using `--dart-define` or a protected define file.
The current Flutter default `http://10.0.2.2:5000` is only the Android
emulator-to-host bridge and must not be used in a production release. The
current Supabase URL and publishable key are already build-time Dart defines;
continue supplying them through the approved configuration channel.
See [VPS_OPERATIONS.md](VPS_OPERATIONS.md) for server audit, health checks,
backup, rollback, migration, and temporary shutdown procedures.

## Remaining production checks

1. Provide `SUPABASE_URL` and a `SUPABASE_PUBLISHABLE_KEY` (or legacy
   `SUPABASE_ANON_KEY`) through the platform's configuration manager. The Flask
   app intentionally refuses secret/service-role keys.
2. Configure exact `CORS_ALLOWED_ORIGINS` only if serving browser clients.
3. Run Gunicorn behind HTTPS termination; do not expose Flask's development
   server to the public internet.
   Start it with `gunicorn wsgi:app`.
4. Configure firewall, request limits, operational logs, alerting, and backups.
5. Verify Supabase JWT, RLS, SMTP/email template, and production database
   behavior against staging credentials.
6. Record a rollback method; no host-specific deployment or rollback pipeline
   is configured here.

## Container build smoke test

```sh
docker build -t kainara-backend:local .
docker run --rm -p 8080:8080 \
  -e SUPABASE_URL="$SUPABASE_URL" \
  -e SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  kainara-backend:local
```

Use a platform secret manager for production values. Do not copy `.env` into the
container image. Configure `PORT` and `WEB_CONCURRENCY` through the platform.

The backend API is deployed and verified over HTTPS. Full mobile production
readiness remains open: signed release APK/AAB, approved Android application
ID, authenticated profile/RLS tests, physical-device testing, and validated AI
model outputs.

## Android preview releases

Pushing a `v*` tag runs `.github/workflows/android-release.yml`. The workflow
builds a signed Android APK and publishes it as a GitHub prerelease. It requires
these repository variables:

- `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`: public client configuration.

It also requires these GitHub Actions secrets:

- `ANDROID_KEYSTORE_BASE64`: base64 encoding of the upload keystore.
- `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS` (`kainara`).
- `ANDROID_KEY_PASSWORD` only if the key password differs from the keystore
  password; otherwise the workflow reuses the keystore password.

Create an upload keystore locally outside the repository. In PowerShell, run:

```powershell
$releaseKeyDir = Join-Path $env:LOCALAPPDATA 'KAINARA\android-release'
New-Item -ItemType Directory -Force -Path $releaseKeyDir | Out-Null
$releaseKeyPath = Join-Path $releaseKeyDir 'kainara-upload.jks'
keytool -genkeypair -v -keystore $releaseKeyPath -keyalg RSA -keysize 4096 -validity 10000 -alias kainara
[Convert]::ToBase64String([IO.File]::ReadAllBytes($releaseKeyPath)) | Set-Clipboard
```

Let `keytool` prompt for passwords; do not put passwords in shell arguments.
Add the clipboard content as `ANDROID_KEYSTORE_BASE64`, and enter the prompted
store password and alias `kainara` as Actions secrets. If you entered a
different key password, also add it as `ANDROID_KEY_PASSWORD`. Keep a separate
secure backup of the keystore.

The Android application ID is fixed to `id.my.kainara`. Use the same signing
key for every update. The workflow refuses missing signing configuration.
Do not create the first release tag until the GitHub variables and secrets are
set and a signed release build has succeeded.
