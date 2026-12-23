# Stage 18 — Compare real formula curves

**Flow:** an existing formula graph → Compare curves → primary scenario A
(read-only existing equation, held values and axis) → scenario B (same
equation by default, independently editable held inputs, or explicitly
apply another validated equation). The graph uses the intersection of the
existing domain and the second model's supported domain, a single y scale,
solid A / dashed B, independent split curve segments and distinct markers.
A shared x probe evaluates both expressions independently and reports B − A
only when both values and their difference are finite. A valid value outside
the graph's window remains a numerical result, not a visible marker.

Only identical axis symbols and compatible declared input/output unit labels
are allowed. Both pure mathematical models may have unspecified units;
a physical model cannot be compared to an unspecified-unit math model.
No conversion or physical interpretation is guessed. The second formula
is parsed only on explicit Apply; an invalid/incompatible draft clears the
comparison, not the original formula. Formula snapshots remain unchanged.
No need for an account or AI request.

Use the existing dark/light theme, one-column scrollable 360dp phone layout,
tablet width cap, labeled numeric inputs, color plus line/marker shape and
text equivalents. Each model retains its sampled gaps and clipping; the union
of finite sampled windows gives the common y scale. This is not an exact
continuity proof. Tests include weight at different gravitational accelerations,
x² against x, incompatible axes/units, invalid fixed input, reciprocal gaps,
probe outside shared domain, and preserving the parent formula state.

Source validation: 154 Flutter tests and 11 additional host SQLite checks
passed; analyzer reports no errors. Actual compact phone and large-text
tablet widget flows exercise the second formula Apply, same-scale probe,
invalid fixed input recovery, and unchanged original result. Native device
acceptance remains separate.
