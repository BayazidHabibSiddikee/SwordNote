# Visual study library — interaction contract (branch 09)

Flow: existing notebook → Study tools / Saved visuals → empty state or saved
equations → open editable Text to visualize → validate formula → adjust values,
axis and domain → Save to notebook → return → reopen exactly that state.
Recognition's direct Visualize action also offers Save to notebook. A blank
note can start with typed text. The student can remove a saved model after a
confirmation; original ink and study cards are independent.

Phone: one focused list of saved equations with compact values/range and a
clear New visualization action. The formula screen uses its existing
readout, inputs and graph with a save icon in the app bar. Large screen uses
its existing constrained layout. Save has explicit progress/failure and
confirmation; the source equation is retained as typed/selected, no guessed
or automatically saved models.

Initial scope: formula and general math relationships from the validated
formula engine. Existing science animations remain available to explore, but
pinning their full state is a future extension. Save the original source,
canonical equation, version/type, exact variable numeric values, axis and
domain. Restore by re-parsing and checking schema, allowable variables,
finite bounds and a valid result or graph; unsupported/corrupt records stay
removable, not silently repaired. A singular sample may be undefined while
its valid graph is saved. No generated executable code.

Persistence: local-only SQLite table separate from canvas_notes (additive v5
migration, no changed old note rows). Read/write/remove require the linked
note to be visible to the current user. Existing cloud note sync cannot
overwrite this separate state; visuals are not yet synced across devices.
Save requires a successfully persisted note. Keep old source and pin state
when a computation is edited; another save creates a separate snapshot.
No release or physical device build.
