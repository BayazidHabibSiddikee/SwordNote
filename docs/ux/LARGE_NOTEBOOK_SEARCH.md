# Stage 136: large-notebook search and accessibility

Cross-notebook search previously selected every complete canvas row, decoded every pen stroke and embedded diagram, then applied its 100-notebook limit in Dart. On a large notebook collection this did unnecessary data transfer and could fail on damaged ink unrelated to the search.

The search now reads the scoped count and deterministic newest 100 text-only records in one SQLite transaction. Original ink and diagram JSON are not selected. Titles, recognized writing, subject labels, typed content and flashcard prompts retain their existing meaning. Opening a result still loads the actual notebook, never the projected record. Guest/account visibility, the original 100-note/100-result bounds, and cancellation remain explicit. Exact saved-model decoding yields to cancellation every eight pins, and stops at the result cap.

The search result list builds visible cards on demand rather than constructing all 100 at once. Long titles and bounded excerpts wrap without truncation, the category selector can fit narrow layouts, and the result count is announced as a live region. Cards have button semantics.

Verification includes an actual host SQLite fixture with 120 owner records, a guest record, a different owner's record, deliberately unreadable large canvas fields, identical timestamps, and a normalized equation. Search returns the correct scoped total and deterministic first 100 without reading or changing the damaged fields. A widget test uses a 320dp viewport at twice the default text size and 100 results, confirming the first card is readable and the last is not built offscreen.

Limits: this is source-level and simulated-layout verification, not a physical Android performance or screen-reader certification. Stage 137 separates the broader notebook library from full canvas loading (NOTEBOOK_LIBRARY_PERFORMANCE.md). Full canvas load and handwriting still require physical-device validation. No migration, APK, network or paid model access is needed for these changes.
