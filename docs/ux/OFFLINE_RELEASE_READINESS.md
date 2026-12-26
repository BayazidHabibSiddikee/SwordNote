# Stage 140: offline startup and optional-service boundaries

## Fixed

- The pinned Supabase SDK emits retryable refresh/network errors on its auth stream. The local notebook scope now follows only the SDK's current local user. A retryable failure no longer replaces a still-current local notebook with an account error; explicit sign-out or revoked/expired session removal still hides private notes. Other errors stay errors. An old event payload cannot restore the previous account. This is not a server authentication bypass: protected cloud requests still require the current bearer and server authorization.
- Missing or malformed optional configuration is safe for local startup. Account initialization requires an HTTPS URL and a public Supabase key type (publishable or legacy anon). Secret/service-role keys are not accepted. Runtime checking does not remove keys from a shipped asset; only public configuration may be placed in the client .env in the first place.
- The authenticated tutor, equation solver, Mathpix, billing and CAD clients reject missing, non-HTTPS, credential-containing or query/fragment base URLs before reading a bearer token or sending data. They disable redirects for protected requests. CAD no longer has a hard-coded cleartext emulator address or automatic health probe. It requires a separately configured HTTPS endpoint; absent configuration explains why the cloud function is unavailable. None of these changes enable paid services.

## Evidence

Source tests exercise secure configuration, retryable network failure and actual notebook visibility on sign-out, invalid service URLs without requests/token reads, and authenticated mocked request options. The complete Flutter, SQLite and Python suites are rerun. Existing Python backend route tests run against their mocked dependencies, not paid or deployed provider endpoints.

## Remaining release risks

- Actual device airplane-mode launch, expired cached session handling, Android backup policy, stylus/frame timing, TalkBack, native model downloads and genuine handwriting accuracy require a physical pass (DEVICE_READINESS.md). Local SQLite is not an encryption guarantee.
- Audit cloud sync's guest-claim and remote-failure behavior separately before enabling sync for release. The current sync flow can move guest drafts into an account before a remote read succeeds; this needs explicit handling so a failed network operation does not change local ownership.
- Keep all optional endpoints disabled unless separately configured and tested. Server entitlements and quotas remain server responsibilities; no live credentials or calls were used here.
- Confirm clean source verification and distribution policy before packaging; the app is not declared production-ready. No APK or main merge in this stage.
