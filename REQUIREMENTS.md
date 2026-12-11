# Requirements captured from this repository

## Implemented API behavior

- Health response at `GET /api/health`.
- Public reads for published motifs, detail, and name search.
- Profile read and display-name update for the authenticated Supabase user.
- JSON errors for expected profile validation and authentication failures.

## Requirements not established here

- Flutter screen behavior and API compatibility cannot be audited from this
  backend-only repository.
- SQL schema, database constraints/indexes, RLS policies, storage policy, and
  backup/retention rules are not checked in.
- Signup, OTP delivery, email template, SMTP, account deletion, and password
  policy are owned by Supabase Auth/dashboard and are not configured here.
- AI inference endpoints and model metadata are not present in the Flask routes.

Treat the missing items as open requirements, not as implemented features.
