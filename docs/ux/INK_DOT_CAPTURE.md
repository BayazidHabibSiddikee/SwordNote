# Preserve standalone ink points

Before recognition, a stationary tap in pen mode must become a one-point
stroke. Previously only pan gestures committed ink; isolated decimal dots or
punctuation could be lost at input before the recognizer saw the strokes.

A winning tap now goes through the same pen-stroke initialization and commit
path as a drag, preserves its sampled down pressure and timestamp, invalidates
old recognition, indexes the point, schedules autosave and reanalysis, and
supports undo/redo and reopen. Losing/canceled taps and taps in pan, eraser or
CAD selection mode do not create strokes. Normal drags still commit once.

The regression deliberately checks the original one-point recognizer input and
persisted coordinates/timestamp, not a fabricated model result. This is a
source/widget-test fix; actual handwriting model accuracy and physical stylus
behavior remain unmeasured. The stage 43 recognition benchmark is unchanged.
