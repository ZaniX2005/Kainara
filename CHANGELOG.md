# Changelog

## Unreleased

- Restricted browser CORS to explicitly configured origins; default is no
  browser origins.
- Hardened the one-off admin password reset utility with an explicit target,
  confirmation, password validation, and sanitized output.
- Added backend setup, API, architecture, security, database, testing, and
  production-readiness documentation.
- Added tests for CORS behavior and reset utility invocation safety.
