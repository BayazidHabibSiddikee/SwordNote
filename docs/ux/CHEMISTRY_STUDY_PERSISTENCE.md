# Stage 26 — persistent chemistry studies

Explicit text-to-visualize composition and concentration/dilution worksheets
can now be saved from recognized notebook text, typed study content or the
saved visualization library. The save button captures a new immutable copy
of the current inputs; opening it restores the original request, formula,
amount, amount unit and, for dilution, both exact volume values and units.
The reference edition is checked on reopening; results and visualizations
are recalculated from the validated local model, not copied from a stored
answer. Saving after edits creates another experiment instead of overwriting
the earlier record. Removing a study leaves the ink and original source
unchanged.

The existing local visualization table stores `kind: chemistry`, integer
schema 1, worksheet discriminator, original request, canonical formula,
atomic-weight reference edition and canonical round-trip decimal strings.
Both worksheet schemas reject unknown keys, noncanonical units, mismatched
reference or formula, invalid numbers and dilution domain violations. The
same owner checks, explicit guest claim, and combined 100-pin limit govern
formula, vector and both chemistry pin types; no database migration or
network sync was introduced. Portable archives include chemistry studies
and validate them before restore. Older clients reject unknown pin types
or archives rather than silently losing the content.

The shared save action blocks repeated submissions while a save is pending
and preserves the captured input even if other fields change. A failed write
can be retried without clearing student input. Reference data and results
remain educational arithmetic, not evidence of solubility or experimental
preparation. Physical device acceptance remains outstanding. No APK,
release, paid API or main merge.
