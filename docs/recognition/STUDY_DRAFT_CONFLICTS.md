# Stage 178 — protect local study drafts

Stage 177 allowed two snapshots of a notebook to coexist in the same writable
database. A source-question append was atomic, but a later whole-editor save
could overwrite it with a stale snapshot. This is a local repository race, not
a report that any student's data was lost or a claim about cross-device sync.

The full typed-content save now requires its expected opening/last-successful
snapshot. The repository compares the decoded canonical current payload in
the existing owner-scoped transaction; an unavailable payload still refuses
overwrites, and an exact already-committed retry is safe. A mismatch raises
`StudyContentConflict` without writing. Normal explicit deletion using the
current snapshot remains supported. Source citations use the latest-row
atomic append path instead of replacing the cached canvas content.

The editor stops automatic and manual stale retries and retains the draft.
Review shows the version saved at the conflict and the unsaved draft. The
student can keep editing the draft, copy its human-readable text before
loading the saved version, or explicitly confirm discarding the draft.
A failed clipboard transfer leaves the draft intact. A draft change during
the asynchronous transfer prevents reloading. Subsequent saves compare
against the accepted saved snapshot, so another later change causes a new
conflict. This is not an automatic merge or durable storage of unsaved
drafts when the app process is killed.

No schema migration, paid service, release or new APK.

## Verification

The regression was run on unmodified Stage 177 with the new test against
real host SQLite. The stale replacement completed successfully, changing the
v2 row with a cited question to a v1 row containing only the old editor's
paragraph. The same scenario now rejects the stale save and preserves the
complete newer record. Current-snapshot edits, exact retries, confirmed
deletion and cross-owner refusal are also checked.

Focused runs covered the typed editor, saved PDF question/citation flows,
host SQLite and archive restoration, learning workspace, reports, recall,
summary and cloud-sync safety tests. The initial multi-file run passed 41
cases but a test tap missed an offscreen conflict control. The app now
offers the review action in the toolbar; six editor tests and six selected
PDF/canvas workflow tests passed on the corrected implementation. Together
these cover 46 distinct passing cases across runs (overlapping reruns not
counted twice). The final changed production code was analyzed: no errors
or warnings; 72 informational diagnostics. This does not establish a full
regression suite, real phone, browser, or cross-device verification.
