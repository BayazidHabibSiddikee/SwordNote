# Cross-subject study projects and links — branch 13

Study projects are student-defined collections of existing notebooks. From
Home → Study projects, create/rename a project, add visible saved notes from a
searchable picker, and open any member. A note can belong to multiple projects.
Removing membership or deleting a project never deletes the note or its ink,
sections, cards, saved models or review history. Empty projects are real empty
state, not fabricated examples.

From a notebook's Study tools → Connected notes, explicitly select another
visible note and choose a relationship (Related, Explains, Prerequisite,
Applies to, Contrasts with). List outgoing and incoming links with clear
direction and live note title. Open the linked notebook directly; no duplicate
notes or automatically guessed associations. Self-links rejected; duplicate
same-direction relation is one edge. Remove link with confirmation.
Cross-disciplinary example: connect maths "Vectors" to physics "Forces" with
Applies to, and group both in "Robot dynamics." The notes remain independent.

Storage: additive v8 local-only tables for projects, memberships and links
scoped to current device guest profile or signed-in account. Both endpoints
must be visible before linking or opening; hidden/missing notes excluded from
lists. Membership and links store IDs, not copied note content or titles.
Guest and account project scopes remain distinct (signing out shows guest
projects only); unlike note-owned pins there is no automatic transfer of
collections to an account. This avoids copying grouping data across accounts
and leaves existing data recoverable in its original profile. The cloud
note sync cannot erase local project records. No network/model calls, APK or
release; verify at compact/tablet layouts and against old SQLite rows.
