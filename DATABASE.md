# Database integration

No SQL schema, migration, seed, or RLS policy is checked into this repository.
Do not infer the complete production schema from the select-star queries.

## Tables and columns referenced by code

- `motifs`: `id`, `nama`, and `is_published` are queried. Responses currently
  select `*`, so all returned columns are determined by the Supabase table.
- `profiles`: `id`, `nama`, and `updated_at` are used. The code expects `id` to
  match the authenticated Supabase Auth user ID.

## Access behavior

Motif reads use the shared client and require published rows. Profile queries
use a per-request client with the verified user JWT, which supports RLS. Actual
RLS enablement and policies must be inspected and tested in Supabase before
production use.

## Not verified

Constraints, foreign keys, indexes, triggers, relationships, backups, retention,
storage policies, and transaction guarantees are unknown. No schema or data was
changed by this audit.
