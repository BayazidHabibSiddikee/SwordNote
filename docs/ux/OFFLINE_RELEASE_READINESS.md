# Stage 140: offline startup and optional-service boundaries

## Fixed

- The pinned Supabase SDK emits retryable refresh/network errors on its auth stream. The local notebook scope now follows only the SDK's current local user. A retryable failure no longer replaces a still-current local notebook with an account error; explicit sign-out or revoked/expired session removal still hides private notes. Other errors stay errors. An old event payload cannot restore the previous account. This is not a server authentication bypass: protected cloud requests still require the current bearer and server authorization.
- Missing or malformed optional configuration is safe for local startup. Account initialization requires an HTTPS URL and a public Supabase key type (publishable or legacy anon). Secret/service-role keys are not accepted. The app loads only an explicit allowlist of public `--dart-define` values; `.env` is not bundled. Every define is still visible in the client binary and must be public.
- The authenticated tutor, equation solver, billing and CAD clients reject missing, non-HTTPS, credential-containing or query/fragment base URLs before reading a bearer token or sending data. They disable redirects for protected requests. CAD no longer has a hard-coded cleartext emulator address or automatic health probe. It requires a separately configured HTTPS endpoint; absent configuration explains why the cloud function is unavailable. Paid Mathpix recognition routes and client integration have been removed; handwriting stays on the local OCR adapters.

## Evidence

Source tests exercise secure configuration, retryable network failure and actual notebook visibility on sign-out, invalid service URLs without requests/token reads, and authenticated mocked request options. The complete Flutter, SQLite and Python suites are rerun. Existing Python backend route tests run against their mocked dependencies, not paid or deployed provider endpoints.

## Remaining release risks

- Actual device airplane-mode launch, expired cached session handling, Android backup policy, stylus/frame timing, TalkBack, native model downloads and genuine handwriting accuracy require a physical pass (DEVICE_READINESS.md). Local SQLite is not an encryption guarantee.
- Stage 141 separates guest notebooks and guards sync against remote and local races (CLOUD_SYNC_SAFETY.md). The additive server revision migration is source-only; deployed sync still requires authorized staging verification.
- Keep all optional endpoints disabled unless separately configured and tested. Server entitlements and quotas remain server responsibilities; no live credentials or calls were used here.
- Confirm clean source verification and distribution policy before packaging; the app is not declared production-ready. No APK or main merge in this stage.
