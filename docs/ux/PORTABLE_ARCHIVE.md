# Portable study archive (schema 4)

The notebook belongs to the learner. Schema 4 retains the existing portable
backup format and records the recognizer source for reviewed notebook text and
per-page marks for saved PDFs.
The source is local notebook metadata; it is included in student-approved
archives and does not enable or require cloud sync.

## Contents and safety
- UTF-8 JSON envelope: format swordnote-study-archive, integer version 4, ten
  fixed tables. Explicit saved-notebook fields: handwriting, recognized text,
  recognizer source, diagrams and student flashcards; typed sections/subjects, exact formula
  snapshots, recall progress including historical card keys, source texts and
  line annotations, current-profile project collections/membership and directed
  links, plus the original saved PDF bytes and last reading page. It uses the
  same visible-note policy as the local notebook (account plus guest drafts;
  guest alone when signed out). It never reads another account's
  records, detached rows or account settings.
- No owner IDs, stored credentials, server settings, thumbnail paths or opaque
  database copies. Student-authored text may itself contain sensitive content;
  the full archive is **plain private study data**, not encrypted or anonymous.
  Embedded diagrams are content-addressed by SHA-256, with bounded single-frame
  PNG decoding, no external fetch or local arbitrary file access; existing two
  bundled biological diagram assets are allowed. Unknown types fail explicitly.
- 80 MiB encoded limit, maximum 500 notebooks and 20,000 records; existing
  per-source/pin bounds and bounded ink/images/payloads. Estimate SQLite cell
  size before reading data; check final escaped JSON size too. Reject malformed
  UTF-8, unsupported versions, unknown fields, invalid payloads, duplicates,
  dangling identities, changed source hashes and altered exact excerpts. This
  is a data integrity check, not cryptographic authentication of authorship.
  Never execute content. Oversize/unsupported/corrupt saves fail as a whole,
  rather than silently omit student content.
- Schema 1–3 archives remain readable. Older notes receive an empty
  recognizer-source field and older PDF copies receive no page marks; no
  existing transcript or ink is changed.
- Saved PDFs retain their bytes, name, digest, page count and last reading page.
  PDF page pen/highlighter paths travel inside each PDF archive record and are
  restored against freshly generated PDF document IDs.
  Each notebook keeps its existing four-document and 32 MiB storage limits;
  imports reconstruct the existing chunked SQLite rows transactionally. Schema
  1 JSON backups remain readable and simply contain no saved PDF copies.
- Read one consistent saved snapshot, without modifying originals. No automatic
  export; UI must ask the student before saving or sharing the plain archive.
  Unsaved edits are not included: the UI must require notebook saves complete.
- Restore is an additive copy, not sync or replacement. All entity IDs are
  freshly generated, including PDF document IDs; relationships remap to those
  IDs. New rows take the
  active local owner only. Keep copied exact citation text (including historical
  source ID), the original content digest, origin, title and line range verbatim.
  Restored source rows have new local IDs; digest + title + origin + line range
  still identify the exact excerpt. No silent rewriting of student notes.
  Existing base-note cloud sync policy may apply to restored notes in a signed-in
  account later; do not describe these as permanently offline or encrypted.
- One SQLite transaction inserts all records with abort-on-conflict. Any failure
  rolls back the entire copy, including all PDF chunks. No deletion, replacement
  or migration. Repeated
  restore yields distinct copies; upcoming UI must display counts and an explicit
  restore-as-copy confirmation. Never imply the archive is a synchronizer.

## Verification and next stage

Earlier domain tests exercise a mixed two-notebook snapshot, ink, a real force model
(57 N), tags, recall history, source digest and exact lines, links and projects,
malformed data and privacy. The repository uses real host SQLite in the test
bridge: exact production SQL queries, own-account plus guest visibility, study
table joins, additive restore and an injected failing last insert with rollback.
That verifies the repository logic, **not** Android sqflite plugin execution.
The schema 4 PDF page-mark migration and archive round trip have not yet been
run through those tests or a native runtime.
Before treating schema 4 as verified, check on a supported runtime that a
student can mark a saved PDF page, leave and reopen the reader, undo/clear a
mark, export and restore the notebook as a copy, and reopen the restored PDF
with its marks. Also import schema 1, 2 and 3 fixtures and confirm they restore
without marks and preserve the existing notebook/PDF content.
The export destination and import preview use strict size checking and explicit
confirmation. This stage adds PDF bytes and reading positions to the archive;
native file-picker acceptance and Android database runtime remain separate
verification. The archive is not encrypted and is not a sync service. No
APK/release/paid calls in this phase.

## File workflow (stage 15b)

Settings → Backup & restore. Prepare a saved snapshot and inspect all ten
record counts, then explicitly approve the private-file warning before opening
a system destination picker. Restore likewise reads a selected JSON file,
checks size while streaming, validates structure, embedded images and PDF
hashes, shows counts, and requires an explicit restore-as-copies confirmation. Cancellation
is not success; a failed operation can retry without modifying originals.
Profile changes invalidate pending previews. After restore, the real notebook
library, projects, and due-review providers refresh.

The native Android and Darwin file picker implementations are pinned to
2.4.1 and 2.7.1, with platform interface 4.5.0 (official pub.dev archive
checksums). The top-level federated file picker was not adopted because its
Linux D-Bus dependency would have required changing the already tested math
parser dependency. Linux and Windows use the existing file_selector save
dialog; Android/iOS/macOS use the direct native picker. macOS has user-selected
read/write entitlement only. On web, file_selector uses the browser file input
for import and a browser download for export. Stage 184 exercised schema 2
export/import with a synthetic notebook containing a PDF in Chromium
157.0.8103.78, then disabled network access, reloaded the service-worker-
controlled app, and reopened the copied PDF. The synthetic PDF was supplied
through the browser input `change` path; native OS file dialog acceptance
remains untested. The web database uses the SQLite WASM adapter. The
destination is selected by the student; no default cloud upload, file sharing,
or arbitrary path write. Native handset/desktop picker acceptance remains
open; tests mock the OS picker, test real bounded file bytes, and use host
SQLite in the repository integration tests.
