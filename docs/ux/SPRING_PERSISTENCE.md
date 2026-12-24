# Stage 36 — durable spring experiments
Spring worksheets reached from a notebook can pin an immutable copy of
the exact original input, edited mass/stiffness/amplitude and current phase.
Saving pauses playback; reopening resumes at the saved phase but stays paused.
Existing local experiment storage, owner scoping, limits and archive format
are reused. The new spring subtype rejects unknown keys, source mismatch,
noncanonical decimals, out-of-range inputs or phase, and unknown versions.
No output or executable code is serialized; the model recomputes from input.

The saved visualization library displays spring settings. Study search indexes
original text and current edited settings. The study report recomputes
period, simulated time, position, velocity, acceleration, energy and
assumptions; it flows into editable typed notes, exports and active recall.
Existing diffusion, data, chemistry, formula and vector worksheets are unchanged.
Older app versions do not understand this subtype and may refuse newer
archives. No schema change, paid inference, APK, or release.
