# Stage 142: content baselines and private sync review

A timestamp is not proof of shared history. Device clock differences, offline edits, and imports can produce a newer timestamp on a competing copy. This stage removes the last-write-wins policy for observed divergent content. SQLite version 11 adds an account-scoped table containing only the SHA-256 digest of the last agreed cloud-syncable notebook content. Original notes and all local study side tables remain unchanged on upgrade. These derived digests are not exported in study archives; a restored notebook has a new identity.

- Same content on both sides establishes an agreed baseline regardless of timestamp.
- With a shared baseline, only one-sided changes sync automatically. Compare-and-set guards from Stage 141 still apply; a newly changed local/remote snapshot is deferred.
- Two changed copies, different preexisting copies without history, and a missing previously synced side are conflicts. Neither is overwritten, deleted, or recreated automatically.
- A successful transfer records the exact transferred content as the baseline, not a later edit; successful downloads and baseline writes commit transactionally. If a remote request fails, local content/baseline updates are not applied.
- The review screen contains only account-owned notebook metadata (titles, last observed times, reason) and an action to reopen the current local notebook after rechecking ownership. Guest/foreign collision content is never loaded or shown. The last review is in memory only, and an account change invalidates it permanently. No remote content or destructive resolution is sent from review. A full visual three-way merge or explicitly retaining a cloud version as an independent copy remains a separate feature.

## Release gates

The source-only regression suite, mocked SDK/backend tests, and local PostgreSQL revision-engine check provide evidence of the implemented paths. They do not verify a deployed Supabase migration or its live RLS, actual Android install/upgrade, real-world network interruptions, TalkBack, stylus/frame latency, or English/Bangla handwriting accuracy. Before releasing: run the normal-server RLS fixture and staged sync against disposable synthetic users; verify version 10 to 11 SQLite migration on a device and offline reopen; use DEVICE_READINESS.md with physical testers; collect consented writer-separated examples before any OCR fine-tuning. Keep cloud features off until separately authorized and verified. No APK, main merge, live migration or spending in this stage.
