# Offline revision planner — branch 12

Home's real Review planner entry shows due now across visible notebooks, not
a demo count. A dedicated screen groups current due cards and future reviews,
shows source note, last self-rating, count and next review time. Start a
due-only review round: reveal answer, choose Practice again or I recalled it,
persist the rating before advancing. Retry failed writes without advancing.
Existing note-level recall practice also records real ratings; it can practice
ahead of schedule. No claim that a self-rating establishes mastery.

Transparent starting schedule: new cards due now; Again resets consecutive
recall streak and is due now; recalled when due schedules 1, 3, 7, 14 or 30
days after the recorded time. Repeated recall before a due time records a
real attempt but cannot artificially advance the streak. At most 30 days.
UTC timestamps (24-hour elapsed days) avoid daylight-saving ambiguities;
display local time. If the clock moves backward, keep recorded time monotonic.
The app refreshes its visible count at resume/periodically and after ratings.
No notifications or calendar actions.

Identity: SHA-256 of the exact serialized question/answer pair, within note
and owner scope. Identical cards in one note are one review item, while
different notes remain separate. Editing content creates a new review item;
old history stays local and hidden. Re-creating the exact same card resumes
its history. This approach needs no change to the cloud flashcard schema and
cannot assign old ratings to an edited question/answer. Corrupt stored
progress is surfaced as unavailable, not silently reset.

Additive SQLite v7 owner-scoped review table, versioned record with all-time
attempt counts, recall streak and most recent 50 actual rating events. Store
current due and review timestamps, validate before reading/writing. Recheck
linked note ownership and exact current card on rating. Local-only data never
overwrites or adds fields to existing cloud note content; guest claim
may transfer guest progress without moving account-owned records. No build,
release, paid service or background network.
