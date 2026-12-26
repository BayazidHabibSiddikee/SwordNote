# Stage 113 — crossover mathematics

General proper real rational transfer H=N/D, degree ≤8, exact original and
reduced coefficients as in the Bode worksheet. Work in t=ω² with ω>0.
For either polynomial P(jω)=E(t)+jω O(t):

- Unity magnitude Q(t)=En²+t On²−Ed²−t Od²=0.
- Imaginary part of N(jω) conjugate(D(jω)) is ω I(t), where
  I=On Ed−En Od. Real part R=En Ed+t On Od. A negative-real response
  requires I=0 and R<0. Common roots of I and R are excluded (zero or pole),
  and positive-real intersections are not phase crossovers.

The reduced transfer has no common numerator/denominator factor. A
square-free Sturm sequence counts distinct roots exactly (at positive
infinity the leading coefficient signs determine variation). Positive
unity-gain roots globally exclude DC and include tangencies. For phase,
the global count is the number of nonzero real-axis candidates, not the
number on the negative axis. Both endpoints of the displayed range are
included exactly. Rational bisection separates each distinct root;
intervals exclude other roots and, for phase, roots of R. An exact
rational singleton or certified narrow interval in t is retained.
Multiplicity is checked against successive derivatives; even means
tangency, odd means a sign crossing. Signs are those of Q or I, not a
sampled plot. Original denominator singularities are checked by exact
common roots even after cancellation. Identically zero Q signifies a
unity-gain continuum; identically zero I signifies an everywhere-real
response where defined. Zero response has undefined phase.

Numerical midpoint frequencies and near-root phase/gain are approximate.
The crossovers appear as dotted markers independently of the finite
sampled curves. The existing Bode save input entirely defines these
calculations; reports and reopening recompute results. Bounded exact
arithmetic may withhold crossover analysis without invalidating the
underlying Bode worksheet. No global negative-real count is inferred
from a finite viewing range.

For K/(s²+2s+10), |D|²=(t−8)²+36. K=5 gives zero positive unity roots,
K=6 has a tangency at t=8, and K=7.5 has two roots t=3.5,12.5. The narrow
range 2–3 rad/s has no unity root but the global count is still two.
For 8/(s+1)³, ω=√3 has H=−1, so both conditions hold. These are original
classroom examples. Crossover facts alone do not determine feedback
topology, a single stability margin, or internal stability.
