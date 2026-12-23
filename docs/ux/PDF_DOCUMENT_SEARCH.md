# Stage 22 — offline PDF document search

From either the temporary reader or a saved notebook PDF, the app bar search
opens a local search workspace. Enter a literal word or phrase, search all
physical pages, then select a result to reopen the page. The reader reports
the exact extracted line so a student can compare it with the page preview
and explicitly save the page as a notebook source before annotating it.

- Matching is case-insensitive, within one extracted line; punctuation is
  literal, not a regular expression.
- Search uses the same normalized text and SHA-256 source digest as citations.
  It does not render each page, upload a document, or call an AI model.
- The existing 12 MiB / 300-page PDF bounds remain. A term is limited to
  120 characters; the first 100 matching lines are retained with short
  snippets. The count includes all matching lines in checked pages.
- Cancel stops after the current extraction; the screen distinguishes partial
  results, blank/scanned pages, and extraction errors. No OCR or claim of
  matching layout across lines. Reading position changes only on opening
  the selected result, not on scanning.
- Source creation stays explicit. Matching line numbers are extracted
  text line numbers, not printed PDF line numbers. A digest mismatch on
  reopening suppresses the old match and warns the student.
- No APK, deployment, paid services, or main-branch merge. Native host and
  compact widget tests are not substitutes for Android/iOS device testing.
