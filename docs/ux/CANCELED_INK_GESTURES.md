# Canceled ink gestures

The canvas distinguishes raw pointer cancellation from normal gesture completion.
On the pinned Flutter SDK, an accepted pan can invoke its end callback when a
pointer is canceled, rather than invoking the pan-cancel callback. Without a
guard this added incomplete pen strokes to the saved note and could make an
unfinished recognition selection actionable.

The raw listener now discards provisional ink, pressure and timestamps or the
in-progress selection before the recognizer can finish the gesture. The flag
persists until the next independent pointer sequence; mixed-pointer gestures
with a cancellation are discarded conservatively because the pan callbacks
do not provide individual pointer identities. The previous committed ink and
its recognition remain unchanged. A valid pen-up or stationary dot still
commits, invalidates stale recognition and starts the normal save pipeline.

Widget regression tests exercise a raw cancellation after the drag threshold,
saved-note recovery and undo history, continued input, in-flight recognition
of committed samples, and cancellation and retry of a selection rectangle.
Existing dot, drag, eraser and CAD tests are controls. These exercise Flutter's
event handling, not a real Android stylus, palm-rejection classifier, or
native recognition accuracy. Eraser interaction is unchanged.
