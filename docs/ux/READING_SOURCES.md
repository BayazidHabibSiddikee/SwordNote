# Local reading workspace — branch 14

Notebook → Study tools → Reading sources. Explicitly paste text or import a
UTF-8 .txt/.md file through a native picker. Title and source origin clearly
labeled. Source text is immutable once saved, with normalized line endings only
and a SHA-256 digest. No URL fetching, no AI, no executable Markdown/HTML, no
file upload. Search original text with every result retaining its original
one-based line number; selecting a line opens a bounded range annotation.
Preview the exact quote before saving an annotation and optional commentary.
Annotations store source ID, digest, exact range and exact quote; validate
against original source at storage boundaries. From saved annotation, explicitly
add a typed study section including title, origin, ID/digest, line range,
original words and separately labeled own commentary. Never overwrite existing
ink, typed sections or other annotations. Repeated identical section copy is
deduplicated. Local sources can be removed only after their annotations are
removed; typed copies remain. Source deletion is confirmed and never removes
a whole notebook. PDF import/render/OCR is not claimed in this branch: a
student may paste an excerpt from an external PDF, but its anchors are lines
of that excerpt, not original PDF page numbers. A true PDF reader and native
picker acceptance require a separate verified device pass.

Storage: additive SQLite v9 local-only owner-scoped immutable sources and
annotations, with note-visible access, guest claim transfer matching source
and associated annotations, old canvas rows unchanged. 12 sources maximum
per notebook, 120000 UTF-16 code units per source, at most 5000 lines and no
binary controls. Annotation spans at most 20 lines/4000 code units, commentary
2000 units, up to 100 annotations per source. Read using lazy line list with
compact search/selection; support tablet width. Reject invalid, oversize or
corrupt content without guessing. Source-text library data stays separate
from cloud sync. Explicit imports only; source file path not persisted.
