# Stage 21 — Persistent notebook PDF bookshelf

Reading sources gains a separate **PDF bookshelf**. Explicitly select and
confirm a valid local PDF copy; reopen saved documents without the original
picker. Resume the last successfully read physical page. Existing transient
PDF import remains available. Extracted-page citations are saved only after
the existing confirmation, with their independent source digest.

Store verified bytes locally in bounded 192 KiB base64 chunks (one row
at a time, avoiding Android's large CursorWindow row limit). A notebook may
retain four documents totaling 32 MiB, and local saved PDF bytes are capped
at 128 MiB across the database. Each input remains limited to 12 MiB and
300 physical pages. Digest, byte length, sequence and count are verified on
reopen; actual PDFium page count must still match. Pen and highlighter marks
save per physical page and reopen with the PDF. Portable archive v4 includes
PDF bytes, reading position and page marks; v1-v3 backups restore without
marks. No remote upload, automatic document import, or cloud sync. Explicit
removal deletes the local saved copy and its marks, never existing citations.
Keep the original documents separately. No encryption/OS security claim.
Mark writes are serialized. Reader navigation waits for pending writes; a
failed write keeps the reader on that page and offers an explicit retry.
Page changes and search stay disabled until the pending write succeeds.

Additive v13 SQLite migration, owner-scoped note access and atomic chunk
writes/removal, explicit guest claim transfers local PDF ownership with
the notebook. No other account may list, read, modify or remove owned PDFs.
Tests cover real SQLite persistence, deduplication, corruption, ownership,
resume, actual PDFium reopen, and explicit compact UI confirmation.
Native handset picker/storage and large-document performance remain separate.

The earlier PDF bookshelf implementation was verified on Linux with 169
Flutter tests and 12 SQLite checks. The v13 page-mark persistence and archive
v4 additions have not yet been run through that suite because Flutter and
Dart are unavailable on this host. No Android/iOS build or native handset
test was performed for these changes.
