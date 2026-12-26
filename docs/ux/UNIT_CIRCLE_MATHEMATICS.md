# Stage 122 — Exact unit-circle classification and strict Schur test

A real nonzero polynomial P(z), degree 0–8, is strictly Schur if every root
lies inside |z|<1. A nonzero constant has no roots and vacuously passes.
Exact rational coefficient input; no approximate boundary classification.
Remove all z=−1 factors by exact division before using z=(1+s)/(1−s).
For remaining polynomial R of degree m, construct
F(s)=(1−s)^m R((1+s)/(1−s)) exactly by polynomial products.
Verify degree m and F(1)=2^m times R's leading coefficient.
The Möbius map takes the open left half-plane to the unit-disk interior,
imaginary axis to the unit circle except −1, and the right half-plane
to the exterior. z=−1 is counted separately because it maps to infinity.
z=1 maps to s=0; z=0 maps to s=−1. Routh–Hurwitz counts the finite
mapped roots including multiplicity, zero pivots and complete zero rows.

For an independent strict real Schur recursion, normalize P to monic;
if |constant|<|leading|, form (lead·P−constant·reversed(P))/z,
a degree-one-lower polynomial and normalize again. Strict pass at every
step is equivalent to having all roots strictly inside. Failure or equality
alone does not reveal whether roots are outside or on the circle.
Compare exact mapped counts with Schur's strict Boolean and reject disagreement.
The original coefficient list and edited request are saved. The recurrence
worksheet links its original characteristic (not a canceled transfer).
Counts are region counts, not guessed complex locations. Only exactly
verified roots at −1, +1 and 0 are marked in the diagram.

Example: Schur: [1,-5/2,1] has one root inside and one outside, no circle
roots, despite equality in the first strict Schur inequality.
This is abstract polynomial mathematics, not physical controller design,
arbitrary internal-stability claims or bilateral ROC inference.
