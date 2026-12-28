# Stage 144: keep a separate cloud edition

The sync review now lets a student explicitly download an available **reviewed
cloud revision** into a separate account-owned notebook. This is not a merge,
an overwrite, an implicit resync, or a deletion.

- The completed sync result carries an opaque revision for recoverable
  snapshots only; no revision or raw ID is rendered in the UI.
- The confirmation explains that only cloud-synced base content is recovered
  (title, ink, diagrams, recognized text, flashcards), not local-only typed
  sections, sources, pins, projects, practice history or study records.
- The SDK requests exactly the account, notebook ID and observed revision.
  A missing/changed revision, mismatched identity, offline request, lost Pro
  access or account change causes failure rather than silently recovering a
  different edition. A new sync review is required for a newer edition.
- A local SQLite transaction inserts a new randomly generated notebook ID,
  with a labelled title and fresh local timestamps, without replace/upsert
  or baseline changes. A collision fails; a mid-transaction account change
  rolls back. Both originals and their study data remain unchanged.
- Recovery makes no remote write. The recovered notebook belongs only to the
  current account and can be opened from review or the refreshed library.
  If the student later explicitly syncs all account notebooks, it can upload
  as a **new** note. The original conflict is not marked resolved.
- Review prevents repeat presses while the operation is running and after
  successful recovery within that review. A later review can intentionally
  create another independent copy; there is no global recovery deduplication.
  The review and its actions are invalidated when the account changes.

Source tests cover actual local SQLite recovery and rollback, stale or absent
revision, network failure, entitlement and account changes, a mocked actual
PostgREST request, and confirmation/cancel at 320dp with 200% text. Physical
device behavior, normal-server RLS, and real cloud sync are still release gates.
No deployed migration, network provider test, APK or main merge was performed.
