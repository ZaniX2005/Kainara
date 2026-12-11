# Repository guidance

- Preserve existing local changes; inspect `git status` before edits.
- Never print `.env`, tokens, user data, or key material.
- Do not change production Supabase schema/data or deploy without explicit approval.
- Backend tests: `python -m unittest discover -s tests -v`.
- Keep profile operations scoped to the verified Supabase Auth user JWT.
- Never use the administrative Supabase key for ordinary user requests.
- Document only behavior verified in source or by a named test/command.
- Public motif color matching is deterministic metadata ranking, not AI inference.
