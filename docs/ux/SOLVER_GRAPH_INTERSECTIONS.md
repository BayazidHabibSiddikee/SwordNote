# Solver graph intersections

The bounded numerical solver remains authoritative. The graph uses the same
formula and fixed inputs, selected unknown, target and interval. Verified
roots are plotted at their actual evaluated coordinates; the target is a
dashed horizontal reference line, not the function. Repeated roots are
explicit sample anchors, so a root touching the target is not lost between
sampling points. Each consecutive sample still passes the domain-break and
midpoint checks; no curve bridges a pole or omitted sample.

The ordinary graph retains its existing default sampling and trimming.
The solver graph labels any off-screen target/roots and keeps the numerical
list visible. For supported magnitudes, a fit control includes the target and
verified roots in the vertical window and resamples the actual formula.
This changes neither the bounded solver interval nor a saved study. If the
graph is unavailable (e.g. the existing minimum-width rule) or the root is
beyond supported chart scale, the exact numerical evidence is still shown.

Identities have no isolated marker and only hold where the original formula
is defined. Uncertain, invalid, unsupported and no-root results do not infer
additional solutions from line-segment crossings. All charts are bounded
sampled explanations, not symbolic proofs of continuity or completeness.
