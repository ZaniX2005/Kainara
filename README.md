# KaiNara Backend

Flask REST API for KaiNara AI. The backend reads published motif records from
Supabase and validates Supabase Auth access tokens for profile endpoints.

## Requirements

- Python 3.12 (the active local virtual environment is Python 3.12)
- Dependencies from `requirements.txt`
- Supabase project URL and a publishable/anon key in local environment variables

## Local setup

```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in the local `.env`. A legacy
JWT-style project may use `SUPABASE_ANON_KEY`. The backend rejects secret and
service-role keys. The `.env` file is ignored by Git.

Run locally:

```powershell
python app.py
```

The development server defaults to `127.0.0.1:5000` with debug disabled. For a
deployment, run behind a production WSGI server such as Gunicorn and terminate
TLS at a trusted reverse proxy.

Use `gunicorn wsgi:app` for Gunicorn. The root `app.py` name conflicts with the
`app/` Python package, so `gunicorn app:app` does not target the Flask instance.

## Flutter integration

Use the same Supabase project as the Flask backend. Run from the repository root
with a project URL and a publishable key. Keep privileged keys on the server.

```powershell
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY --dart-define=KAINARA_API_BASE_URL=https://api.kainara.my.id
```

- Enable email confirmations. Use `{{ .Token }}` in both the **Confirm signup**
  and **Reset password** email templates, and set the email OTP length to six.
  Configure custom SMTP to deliver outside the Supabase project team.
- Sign-up stores the submitted name in Supabase Auth metadata. The profile screen
  loads the database name through Flask and displays the sign-up name when a
  database row is missing. Saving the name upserts the profile for the verified
  user. The `profiles.id` column must be unique, with SELECT, INSERT, and UPDATE
  allowed for the owner under RLS. Review the actual schema and policies before
  deploying the profile route.
- To verify on Android, register with a test address, enter the emailed OTP,
  sign out and sign in again, request a recovery OTP, and confirm the new
  password works. Reopen the app and confirm the edited profile name persists.
  Compare the homepage, catalog, and detail with `GET /api/motifs` and
  `GET /api/motifs/<id>` on the configured backend.

## Tests

The checked-in tests use Python's standard `unittest` runner:

```powershell
python -m unittest discover -s tests -v
```

`pytest` is not currently a project dependency. The current suite mocks Supabase;
it does not verify production credentials, RLS policies, SMTP, or delivery.

See [API_DOCUMENTATION.md](API_DOCUMENTATION.md), [SECURITY.md](SECURITY.md),
and [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md) for current limits.
