# Stage 33 — recall from typed study text
Inside a typed section, select a passage or use the whole section if short.
Choose **Create recall card**. Long sections require a selection of at most
1500 characters; no silent truncation. The original passage must save
successfully before opening the card composer. The student authors the
question (up to 300 characters) and sees the exact excerpt as the answer.
No generated premise, answer, grading or remote AI. The answer is a snapshot
and remains unchanged if the source section is later edited.

Save explicitly into the notebook's existing flashcard deck. The owner-scoped
database transaction appends only the card column, deduplicates the exact
question/answer pair, preserves other cards, ink and review history, and
refuses malformed existing cards or a deck at the 500-card creation limit.
Pending autosaves wait for the new deck to be reflected in memory. The
composer keeps the question on failure and asks before discarding it;
profile changes invalidate the draft. The card is available through existing
Study cards and the revision planner; practice requires the student to reveal
and rate their recall. Existing backup/restore works without schema changes.
No new dependency, paid service, APK or release.
