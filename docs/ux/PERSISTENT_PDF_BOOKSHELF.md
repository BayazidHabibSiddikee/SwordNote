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
reopen; actual PDFium page count must still match. No remote upload, no
automatic document import, no cloud sync or archive inclusion. Explicit
removal deletes the local saved copy, never existing citations. A backup
retains citations but not these PDF copies or reading positions; keep the
original documents separately. No encryption/OS security claim.

Additive v10 SQLite migration, owner-scoped note access and atomic chunk
writes/removal, explicit guest claim transfers local PDF ownership with
the notebook. No other account may list, read, modify or remove owned PDFs.
Tests cover real SQLite persistence, deduplication, corruption, ownership,
resume, actual PDFium reopen, and explicit compact UI confirmation.
Native handset picker/storage and large-document performance remain separate.

Verified on Linux host: 169 Flutter tests and 12 SQLite checks passed.
Actual PDFium reopens stored bytes at the recorded page, and the original
extracted citation survives copy deletion and archive restore. The existing
dependency lock is unchanged. The cloud workspace was restored from the
previous verified source tree and the exact pinned toolchain before testing.
No Android/iOS build or native handset test was performed.
