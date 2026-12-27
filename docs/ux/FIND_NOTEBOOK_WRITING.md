# Find notebook writing (Stage 161)

A saved notebook uses a large logical canvas. Previously, opening one always
centered the board, even when a student had written far from that center.
That could make intact ink appear to have disappeared.

The screen now waits until the local note has loaded. If its last valid saved
stroke endpoint is outside the original centered viewport, it opens with
that point at the center. A last diagram's center is the fallback if no ink
point is available; empty and already-visible notes retain the normal
centered starting view.

The writing toolbar has a **Find writing · reset zoom** button whenever ink
or diagrams exist. It returns to the last valid stroke endpoint (or last
diagram center) at 1× zoom. It is not a fit-all operation or a saved viewport.
It cannot run while an ink/region gesture is active. It changes only the
viewport, not the note, current study results, strokes, undo history or
saved recognition. This makes recovery after panning or rotating possible
without clearing the canvas.

The regression opens a note around (81042, 22020) on the logical board,
checks its initial focal point, switches to landscape, pans/zooms away,
uses Find writing, starts/cancels selection, and verifies unchanged saved
stroke data. This is a Flutter widget test, not a physical-device test.
No new APK or deployment is required.
