# Architecture

## Current runtime

`app.py` creates one Flask application, registers the motif and profile
blueprints, configures browser CORS, and exposes root and health routes.

- `app/routes/motif_routes.py`: public, published motif list/detail/search.
- `app/routes/profile_routes.py`: profile read/update after Supabase Auth JWT
  validation.
- `app/config/supabase_client.py`: creates a shared client for public reads and
  a per-request client for user-scoped profile operations. The user's verified
  JWT is applied to PostgREST so database policies can evaluate that identity.
- `reset_password.py`: separate, manually invoked administrative utility; it
  is not imported by the web application.

## Request paths

Motif request: Client → Flask motif route → shared Supabase client → `motifs`.

Profile request: Client sends `Authorization: Bearer <Supabase access token>` →
Flask validates the token with Supabase Auth → profile query uses the same
request-scoped client/JWT → `profiles` under the database's configured policies.

## Boundaries and unknowns

The Flutter project, AI model source, SQL schema, migrations, and Supabase
dashboard configuration are not present in this repository. The backend uses
the tables and columns referenced by its queries; this repository alone cannot
prove their full schema, indexes, RLS policies, or production values.
