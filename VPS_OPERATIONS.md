# VPS operations runbook

**Current state:** HTTPS API deployment is active. The owner confirms root-password
rotation. Certbot timer and daily local expiry-monitor timer are enabled; the
renewal dry-run passed. Authenticated RLS, external alerting, and rollback
rehearsal remain open. Re-audit before repeating changes.

## DNS and TLS

Authoritative and public DNS resolve `api.kainara.my.id` to `191.222.32.197`.
The record is DNS-only; apex (`@`), `www`, mail records, and nameservers were
left unchanged. Let's Encrypt certificate is active and expires 2027-03-09.
Nginx redirects HTTP to HTTPS. Verify with:

```sh
nginx -t
systemctl is-active certbot.timer kainara-cert-expiry.timer
certbot renew --dry-run --no-random-sleep-on-renew
systemctl start --wait kainara-cert-expiry.service
curl --fail --silent --show-error https://api.kainara.my.id/api/ready
```

The expiry service writes to the system journal and fails when 30 days or less
remain. Certbot was registered without email, so expiry notices are not sent
externally.

## Server audit before modification

Record the initial state before package upgrades or firewall changes:

```sh
hostnamectl
lsb_release -a
uptime
free -h
df -h
ss -lntup
systemctl --failed
```

Keep an active provider console session while configuring SSH/firewall. Permit
TCP 22, 80, and 443 before enabling UFW; do not disable password/root access
until a separate SSH-key login and sudo session have both been verified. Add
only these inbound rules and verify port 8000 is not externally reachable.
Install the SSH jail from `deploy/vps/fail2ban-sshd.local` and unattended
security updates after checking the existing configuration. The proposed
systemd journal retention file is `deploy/vps/journald-kainara.conf` (100 MiB,
30 days); review current journal use before applying it. Set timezone to
`Asia/Jakarta`. Decide on swap only after
observing memory pressure and available storage; do not create it blindly.

## Service and health checks

The intended service user is non-login `kainara`; the systemd unit listens on
loopback port 8000. Keep port 8000 closed externally. Store runtime settings in
`/etc/kainara/backend.env`, owned by `root:kainara` with mode `0640`; never put
secrets into release archives, logs, or Git.

```sh
systemctl status kainara-backend --no-pager
journalctl -u kainara-backend -n 100 --no-pager
curl --fail --silent --show-error http://127.0.0.1:8000/api/health
curl --fail --silent --show-error http://127.0.0.1:8000/api/ready
```

After Nginx and TLS are configured, also request `https://api.kainara.my.id/api/health`
and `/api/ready` from an external network. Readiness requires the Supabase
motifs read path; a 503 must block traffic cutover.

## Optional Gemini runtime

The backend selects Gemini by default, but the feature flag must remain
`GEMINI_FEATURES_ENABLED=false` until the owner has reviewed Google AI Studio
project billing/quota state, current API key rotation, user disclosure/consent,
and free-tier data-use terms. The secret belongs only in
`/etc/kainara/backend.env`; never put it in Flutter, an APK, shell history,
logs, or Git. Set `AI_PROVIDER=gemini`, `GEMINI_MODEL=gemini-3.8-flash`, and
`GEMINI_API_KEY` only through the protected server environment after that review.
Do not enable billing. Provider status can be checked without revealing the key
through `GET /api/ai/status` after a reviewed deployment.

The current service has two Gunicorn workers, while its request quota and chat
cache are process-local. Do not rely on those limits as a project-wide quota;
install a reviewed shared quota/cache service or otherwise establish global
quota enforcement before enabling Gemini traffic. Production source and systemd
were not changed as part of the local provider integration.

## Backup and rollback

- Keep each deployed source release in a versioned directory; retain the
  previous known-good release until health and API smoke checks pass.
- A dated backup containing source and non-secret server configuration was
  created on the VPS and copied to `D:\KAINARA\Backup\kainara-deployment\`.
  It excludes `/etc/kainara/backend.env`, SSH private keys, and the venv.
- Back up Nginx, systemd, UFW, and Fail2ban configuration without bundling
  `/etc/kainara/backend.env` into an ordinary archive.
- Store the environment file and SSH private key separately in an approved
  encrypted secret store. Do not copy them into project backups or chat.
- Roll back by switching the service to the previous source release, restarting
  `kainara-backend`, then checking local `/api/health`, `/api/ready`, and HTTPS.
  Do not run destructive database rollback commands; database schema/data are
  managed separately in Supabase.
- Keep a dated release identifier and a text record of the commands and test
  results. No rollback has yet been tested.

## Migration and temporary VPS shutdown

To migrate, provision a replacement Ubuntu host, install the reviewed source
and environment through secure channels, reproduce the Nginx/systemd/TLS
configuration, and verify health/readiness before changing only the `api` A
record. Keeping `https://api.kainara.my.id` stable avoids rebuilding Flutter
solely for a host IP change. After DNS cutover and an observation period, stop
the old service only after confirming no traffic remains. Export non-secret
configuration and preserve encrypted secret backups before canceling the VPS;
do not alter the main website DNS or Supabase data as part of shutdown.

Monitoring currently consists of health/readiness endpoints, systemd logs,
UFW, Fail2ban, and bounded journal retention. No external uptime monitor,
alerting, resource monitoring, or tested restore/rollback job is configured.


## AI service rollout gate (2026-12-10)

No AI-provider or VPS change was deployed in this session. Keep `GEMINI_FEATURES_ENABLED=false` until the production venv installs the pinned SDK, the key is provisioned through the protected server environment and rotation is verified in the provider console, data-use tier/consent language is reviewed, and global quota controls are in place. Validate with staging credentials first. Do not put provider keys in the Flutter build or enable billing without owner approval.


For the optional OpenAI provider, set an explicitly verified API model identifier in protected server configuration; there is no default model. Keep its feature flag off unless separately authorized and tested.


## Local Gemini runtime verification and deployment gate (2026-12-10)

`google-genai==3.8.0` is pinned in requirements and installed in the local Flask venv. Local loopback health and AI status were verified, but no VPS change was made. The owner's billing/tier state is uncertain, so do not issue live Gemini requests or deploy this enabled local configuration until that is confirmed and consent/privacy language has been reviewed. Production HTTPS probes from this workstation returned no HTTP response; inspect from an authorized host before deployment.
