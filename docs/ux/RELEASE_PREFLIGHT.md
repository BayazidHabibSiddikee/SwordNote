# Stage 143: source release preflight

Run `tools/verify_source_readiness.sh` from a prepared local checkout. It needs
Flutter 3.50.4, the cached packages from `pubspec.lock`, native test build tools
(including Clang for PDF tests), Python 3 and the installed backend test
dependencies. Set `FLUTTER_BIN` and `PYTHON_BIN` if needed. It does not install
dependencies, package an APK, deploy, or exercise a live cloud service.

The command checks the ignored, untracked Flutter config asset and the blank
template; verifies the Flutter version; runs analyzer, Flutter tests, SQLite
storage and Python tools tests, and the mocked backend suite; then checks the
lockfile and config again. Since Stage 145, analyzer errors **and warnings**
stop the command before regression tests. Informational diagnostics such as
style and deprecation debt remain visible and nonfatal; this does not mean
the analyzer reports zero informational findings. Async BuildContext safety,
direct dependencies and unnecessary imports are promoted to warnings.
A local test environment must be prepared using the locked dependency versions.
The HTTP test library is now declared directly as a dev dependency; its
version and content hash are unchanged from the existing lockfile.

The source-gate fixture tests exercise the real shell entry point with
synthetic Flutter warning and wrong-version exits, confirming neither can
reach tests or print a success message. Stage 145 also temporarily introduced
a real unused-import warning and confirmed the pinned analyzer stops before
running regressions; the temporary probe is not part of the source tree.

## Bundled client configuration

The entire Flutter `.env` asset is readable from an installed application,
including comments. Copy `.env.example` only if you do not have a local file.
Leave optional values blank for offline mode. The validator accepts only the
five supported public configuration names, literal unquoted values, blank
lines, and exact template comments. Duplicates, unknown names, interpolation,
secret/service-role Supabase keys, unpaired Supabase config, credentials or
query/fragment in URLs, and malformed endpoint syntax are rejected. A legacy
Supabase JWT must contain an anon role and a known signing-algorithm header.
The validator does not cryptographically verify keys, prove URL ownership,
check account entitlement, identify every possible credential, or scan Git
history. The optional Desmos key must be a browser-public key, not a server
secret; it cannot be authenticated by the offline checker. Never put
credentials anywhere in client assets, including comments and URL paths.
No config values or raw invalid lines appear in its diagnostics.

For configuration-only verification run `python3 tools/check_client_config.py`.
This also fails on missing, unreadable, oversized or symlinked files. A blank
regular file is valid for the offline application. Do not commit the real
`.env`; keep server credentials exclusively in server-side secret storage.

## Outstanding release gates

- Review remaining analyzer informational diagnostics and source test results; a passing command is
  not a release certification.
- Follow [DEVICE_READINESS.md](DEVICE_READINESS.md) on actual phone and tablet,
  including migration, recovery, offline reopen, stylus use and accessibility.
- Complete writer-separated, consented handwriting evaluation; synthetic
  tests do not establish real English/Bangla recognition accuracy.
- Keep cloud features disabled until the normal-server RLS fixture and the
  staged synthetic-user sync scenarios are verified. See
  [SYNC_CONFLICT_REVIEW.md](SYNC_CONFLICT_REVIEW.md).
- Perform artifact secret/dependency checks and signing, build and install
  verification only when packaging is explicitly authorized.

This stage does not merge into main, trigger GitHub Actions, build an APK,
enable billing, or deploy a cloud migration.
