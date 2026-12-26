# Stage 137: notebook library performance

Home, the saved-notes library, project note pickers and revision planning formerly loaded every full canvas, including all ink coordinates and diagram images, before presenting lists. They now use an owner-scoped read-only summary projection with titles, dates, recognized text, typed sections, subject labels and flashcards. The projection is explicitly marked summary-only, and both local and cloud serialization reject attempts to save it. Full note opening and cloud sync still load full original notes; no storage schema migration or new services are required.

Saved-note cards request individual previews only as their tiles are built. SQLite omits ink fields over 128 KiB and diagram fields over 256 KiB, displaying an explicit accessible placeholder for a large canvas. It does not truncate original strokes or substitute partial visual evidence. Small previews retain the first diagram or exact ink; embedded images ask the renderer for a small decoded width. An unavailable preview does not prevent opening the full notebook. Preview keys include note ID, account and update time; account reloads do not reuse the previous owner's preview.

Tests exercise real SQLite with a 15,000-point notebook, small ink, typed study content/cards, guest and separate account scopes; summaries cannot overwrite full rows, full opening preserves all points, and cloud serialization rejects summaries. A 100-notebook simulated screen verifies only visible previews are requested and searching brings a previously offscreen preview into view.

This is a source and widget-level performance improvement, not an Android benchmark or a screen-reader certification. The full-canvas drawing and physical-device input performance still need testing.
