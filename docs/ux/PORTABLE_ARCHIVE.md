# Portable study archive (schema 1)

The notebook belongs to the learner. This first engineering stage defines and
verifies the storage contract; the user-facing file chooser and restore preview
are the next stage. It does not introduce a server, SDK subscription, or database
migration.

## Contents and safety
- UTF-8 JSON envelope: format swordnote-study-archive, integer version 1, nine
  fixed tables. Explicit saved-notebook fields: handwriting, recognized text,
  diagrams and student flashcards; typed sections/subjects, exact formula
  snapshots, recall progress including historical card keys, source texts and
  line annotations, current-profile project collections/membership and directed
  links. Uses the same visible-note policy as the local notebook (account plus
  guest drafts; guest alone when signed out). Never reads another account's
  records, detached rows or account settings.
- No owner IDs, stored credentials, server settings, thumbnail paths or opaque
  database copies. Student-authored text may itself contain sensitive content;
  the full archive is **plain private study data**, not encrypted or anonymous.
  Embedded diagrams are content-addressed by SHA-256, with bounded single-frame
  PNG decoding, no external fetch or local arbitrary file access; existing two
  bundled biological diagram assets are allowed. Unknown types fail explicitly.
- 16 MiB encoded limit, maximum 500 notebooks and 20,000 records; existing
  per-source/pin bounds and bounded ink/images/payloads. Estimate SQLite cell
  size before reading data; check final escaped JSON size too. Reject malformed
  UTF-8, unsupported versions, unknown fields, invalid payloads, duplicates,
  dangling identities, changed source hashes and altered exact excerpts. This
  is a data integrity check, not cryptographic authentication of authorship.
  Never execute content. Oversize/unsupported/corrupt saves fail as a whole,
  rather than silently omit student content.
- Read one consistent saved snapshot, without modifying originals. No automatic
  export; UI must ask the student before saving or sharing the plain archive.
  Unsaved edits are not included: the UI must require notebook saves complete.
- Restore is an additive copy, not sync or replacement. All entity IDs are
  freshly generated; relationships remap to those IDs. New rows take the
  active local owner only. Keep copied exact citation text (including historical
  source ID), the original content digest, origin, title and line range verbatim.
  Restored source rows have new local IDs; digest + title + origin + line range
  still identify the exact excerpt. No silent rewriting of student notes.
  Existing base-note cloud sync policy may apply to restored notes in a signed-in
  account later; do not describe these as permanently offline or encrypted.
- One SQLite transaction inserts all records with abort-on-conflict. Any failure
  rolls back the entire copy. No deletion, replacement or migration. Repeated
  restore yields distinct copies; upcoming UI must display counts and an explicit
  restore-as-copy confirmation. Never imply the archive is a synchronizer.

## Verification and next stage

Domain tests exercise a mixed two-notebook snapshot, ink, a real force model
(57 N), tags, recall history, source digest and exact lines, links and projects,
malformed data and privacy. The repository uses real host SQLite in the test
bridge: exact production SQL queries, own-account plus guest visibility, study
table joins, additive restore and an injected failing last insert with rollback.
That verifies the repository logic, **not** Android sqflite plugin execution.
Next implement actual export destination selection and import preview with
strict size checking and confirmation; test canceled/failed/repeated import and
export. Native handset file picker, Android database behavior, encrypted backups,
PDF and sync remain separate tests. No APK/release/paid calls in this phase.
