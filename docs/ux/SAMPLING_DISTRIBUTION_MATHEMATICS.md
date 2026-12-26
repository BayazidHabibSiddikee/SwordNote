# Stage 125 — Exact finite IID sampling distributions

A specified discrete population distribution has 1–6 distinct rational
support values. Probability weights must sum exactly to one; explicit integer
population counts are normalized to relative proportions. These are IID
draws with replacement (not finite-population sampling without replacement
or estimation from an unknown population). n=1–12.

Construct integer lattice coordinates by the LCM of the support denominators.
Likewise scale all rational weights to integer masses with a common denominator.
Beginning with sum=0 and weight=1, successively convolve the sum map with the
population masses, merging identical sums exactly. Divide final integer sum
coordinates by lattice scale and n, and final weights by totalWeight^n.
There is no enumeration of ordered individual draws or approximation. The
worksheet rejects more than 2048 distinct sum states at any step without
discarding probability. Zero-weight values are excluded from attainable means.

Verify the probability total equals one and independently calculate sample
mean moments from the entire output distribution: E[X̄]=E[X], and
Var(X̄)=Var(X)/n. Standard error is the approximate square root of the
exact variance. A threshold need not be attainable: equality mass can be
zero while either inclusive tail can be positive. Verify
P(X̄≤c)+P(X̄≥c)=1+P(X̄=c). Selecting a mean by slider/table or editing
sample size preserves the exact threshold and canonical input.

Stems are at actual numeric mean positions, not bins or a normal curve.
Very close positions may overlap at phone scale; exact table pagination
retains every mass. A finite IID model does not imply normality for small n,
and a constant distribution stays constant. No confidence or causal
inference is made about a real population.

Example: Sample mean: X=[0,1]; p=[1/2,1/2]; n=2; at=1/2
