# Stage 17: Explore mathematical change

**Entry:** existing validated formula relationship graph → Explore change.
A separate responsive, scrollable workspace holds the selected horizontal
axis, visible domain, exact formula, and all other variable values fixed.
A and B are student-controlled coordinates. The initial examples are clearly
identified as samples; the original formula settings and saved notebook pin
are not replaced. Use labeled numeric inputs (including reversed order),
a sampled graph with independent endpoint markers and dashed endpoint chord, and a worked numerical
readout: f(A), f(B), Δx, Δy, Δy/Δx. Rate units are labeled only for known
input/output units, with compound denominators parenthesized.

The local rate at A is a **numerical estimate**, not symbolic differentiation
or proof. Use two-sided finite differences at four decreasing bounded step
sizes. Extrapolate the left and right slopes to reduce first-order truncation,
check left/right agreement and convergence over two adjacent scales, reject
nonfinite samples, excessively large values, ill-conditioned or tiny steps,
domain edges and inconsistent slopes. State actual step size and observed
disagreement; this is a diagnostic, not a guaranteed error bound. A cusp,
undefined center or unstable result must not become a valid slope.
For secants, evaluating two valid endpoints establishes their average change
only, even if the function is undefined somewhere between them. Do not imply
continuous behavior or connect missing graph segments; the dashed chord is a
comparison line, not the sampled curve. No arbitrary code.

The graph is sampled and may clip values; endpoint results remain independently
evaluated. If a marker is outside the visible graph window, say so. No saved
change-analysis schema yet; returning leaves the original formula untouched.
Use compact phone layout, tablet max width, accessible controls and text
equivalents. Tests: weight, conditional net work, generic polynomial, reciprocal
domain and gap, cusp, boundaries, invalid values and exact input preservation.
No APK, external service, or release changes.

Verified source gate: 149 Flutter tests and 11 host SQLite checks, no
analyzer errors (lint/deprecation notices remain). Real compact phone and
large-text tablet widget routes tested; native device acceptance remains
separate.
