# Interactive solver input probes

Students can type or slide an input coordinate inside the actual solving
interval, choose its midpoint, or jump to a verified root. The square
represents only an evaluated function point; the ring represents a verified
numerical solution. The signed output-minus-target residual is displayed
with the original output units. A zero rounded residual is not by itself
proof of a root; only the current solver's exact candidate/output pair is
identified as verified. Undefined, out-of-range, off-screen and unplottable
values are distinguished, and no square is clamped to the chart edge.

Probes use all actual fixed inputs without changing them. Edits to the
target recompute the residual; changing unknown or interval resets the
probe to its midpoint. Graph fitting changes display only. A probe is a
temporary learning aid, not an applied root or a saved study input. Saving
retains the original formula, exact target/interval, fixed values and the
recomputed root set, just as before. No probe or slider change alters the
original notebook.
