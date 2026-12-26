# Stage 119 — Real-axis root-locus mathematics

Educational, abstract strictly proper rational polynomials, with one to five real pole
factors and fewer real zero factors. The signed nonzero scale is explicit.
The model constructs the exact original and reduced numerator and denominator;
matching factors are removed with multiplicity only for the reduced rational
geometry. The original characteristic retains these factors.

For the reduced expression L₀(s)=N(s)/D(s), the positive-gain real locus is
K(s)=−D(s)/N(s)>0. Partition the real axis at the supplied reduced roots;
for positive scale the odd right-hand multiplicity intervals qualify,
and for negative scale the even ones qualify. Endpoints are not finite positive-gain
interior points. The original denominator can remain undefined even if the
reduced probe is defined.

The number of asymptotes is r=deg D−deg N; centroid is the exact difference
of pole and zero sums divided by r. Angles are (2q+1)180°/r for positive
scale and 2q180°/r for negative scale, q=0,…,r−1. The dashed rays
are limiting directions and **not** complex trajectories.

Differentiate K(s): K′=−(D′N−DN′)/N². Remove every factor of the
stationary polynomial at reduced poles/zeros, isolate distinct real roots
by square-free rational Sturm counting inside positive-gain intervals.
Use a strict Cauchy bound and bounded bisection. An exact rational root
is shown when obtained by bisection, otherwise an exact bracket and
approximation. Signs of K′ on both sides identify extrema or a
stationary point without sign change, not unique branch identities.
A stationary root at the initial repeated pole or at a zero is excluded.

The selected gain is separate from the real-axis probe. D+KN is evaluated
exactly for original and reduced polynomials with Routh counts; Nyquist
handoff uses the original factors at that same selected gain. K=0
has zero numerator; original characteristic roots still exist.
No arbitrary complex-root trajectory solver or physical controller model.

Example: Locus geometry: poles=[-1,-3]; zeros=[]; scale=1; gain=1; probe=-2
