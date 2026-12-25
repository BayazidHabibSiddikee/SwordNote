# Solve for an unknown formula input

The interactive formula workbench has an explicit **Solve for an unknown**
control. Select the unknown input, enter the desired output with its existing
unit, and choose a bounded interval. Other variables remain the student's
current worksheet values. Examples: F=mg for m given F and g, K=½mv² for
speed, V=IR for resistance, v=d/t for time, y=x² for both ± roots.

The solver uses coefficients from the original parsed expression tree, not
sampled interpolation. It supports polynomials of degree at most two and a
single quotient of such polynomials. For a quotient, it moves the target to
the left and cross-multiplies, then verifies every candidate against the
original domain and numeric equation. A zero denominator cannot be a
solution. A stable quadratic formula reduces cancellation; unresolved
numerical degeneracy reports uncertainty rather than guessing. Distinguish
one verified root in the selected interval, multiple verified roots, no
admissible roots, an identity for admissible inputs and unsupported/uncertain
or invalid input. No global symbolic completeness, arbitrary equations or
complex roots are claimed.

The solver is read-only until the learner explicitly chooses a candidate.
That changes only the selected input in the original live formula, allowing
its graph and numerical readout to update and its normal snapshot to be saved.
It does not replace the original notebook text or ink, and does not yet store
the entire root set as a separate study. Inputs remain within existing model
limits, the output and unknown units are explicit, and no network model or
OCR training is used.
