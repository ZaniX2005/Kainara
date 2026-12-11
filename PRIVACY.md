# Privacy notes

- Keep access tokens, publishable/secret keys, OTPs, passwords, and `.env`
  contents out of logs and reports.
- Profile API requests use the verified Supabase user JWT and a request-scoped
  client. Actual database RLS policies still need independent verification.
- The optional `POST /api/ai/scan-motif` route accepts an image only after an
  explicit `consent_to_provider=<provider>` field, validates JPEG/PNG/WebP signatures,
  and caps uploads at 5 MiB. It is disabled unless both the provider feature flag
  and key are configured. Bytes are not saved by KaiNara but are sent to the
  configured provider; its processing and retention terms must be reviewed
  before enabling this route. Google currently states that free-tier submitted
  content may be used to improve products. Flutter currently does not call this
  route and has no consent UI for external image processing.
- Optional generated chat and agent routes also require matching provider
  consent in the request. Until Flutter explains provider processing and obtains
  user consent, keep the provider feature flag false. Do not send face images to
  the remote provider; the feature is limited to textile analysis.
- The skin-tone model runs locally in Flutter; no remote skin-tone image
  analysis route is implemented.
- Avoid retaining temporary images beyond inference. Do not claim provider-side
  deletion or retention behavior without verifying the provider terms and
  account settings.
- Do not claim privacy or deletion guarantees that have not been implemented
  and verified.


## Optional Vision processing (2026-12-10)

The scan-result screen only uploads the selected fabric image to the configured AI provider after the user accepts a consent dialog and confirms the image contains fabric only, without faces or personal data. The upload uses a verified Supabase JWT; Flask validates the image signature/size and does not persist image bytes. The provider may apply its own processing/retention terms. Live use remains unverified pending owner confirmation of billing/tier.
