# Stage 143: source release preflight

Run `tools/verify_source_readiness.sh` from a prepared local checkout. It needs
Flutter 3.50.4, the cached packages from `pubspec.lock`, native test build tools
(including Clang for PDF tests), Python 3 and the installed backend test
dependencies. Set `FLUTTER_BIN` and `PYTHON_BIN` if needed. It does not install
dependencies, package an APK, deploy, or exercise a live cloud service.

The command checks the ignored, untracked Flutter config asset and the blank
template; verifies the Flutter version; runs analyzer, Flutter tests, SQLite
storage and Python tools tests, and the mocked backend suite; then checks the
lockfile and config again. Analyzer errors and test failures stop the command;
existing analyzer warnings and infos remain nonfatal and visible. A local
test environment must be prepared using the locked dependency versions.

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

- Review analyzer warnings and the source test results; a passing command is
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
