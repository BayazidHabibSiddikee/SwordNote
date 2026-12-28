# Transfer functions and Laplace response (Stage 108)

General educational, offline first- and second-order real LTI equations.
No controller deployment, plant validation, external service or hardware
integration. Input is a *strictly proper* transfer expression (numerator
coefficient list shorter than denominator list), descending powers of s,
with a nonzero leading denominator coefficient. Zero numerator is valid.
Direct feedthrough/improper functions, delays and arbitrary-degree
polynomials are not yet supported.

Written input:
`Transfer: [1] / [1,2]; input=step; amplitude=1; initial=[0]; t=5`.
Second order uses `initial=[y0,dy0]`: values immediately before excitation.
An impulse with relative degree one can create an output jump; the
plotted t=0 is the right-hand value. A free response requires amplitude 0.

## Calculations

For the original ODE, use the unilateral Laplace transform with pre-input
initial conditions, displaying the actual coefficient polynomial and
initial-condition term. Separate G(s)U(s), the zero-state response, from
the initial-condition polynomial divided by the original denominator.
The total is their sum. The unit impulse expression uses exact rational
residues for rational real poles (including repeated roots), a symbolic
radical-residue form for distinct irrational roots, and sine/cosine
expression for conjugate roots. Step is the integral of the impulse.

Poles/zero and cancellation use exact canonical decimal rationals. For
a linear numerator with a common factor, evaluate the original
denominator at the exact zero and perform exact synthetic division.
A zero transfer has no external poles. The external reduced denominator
determines BIBO stability: all remaining poles must have negative real
parts (the zero transfer is stable). The *original* ODE denominator
determines free-mode stability, so a canceled unstable pole can still
appear with nonzero output initial conditions. DC gain and stable
zero-state step limits are exact; the last plotted total is not treated
as a steady-state proof.

Finite-time numeric response uses a 1×1 or 2×2 companion state
realization, with an additional constant-input state for steps. Compute
the matrix exponential using scaling to infinity norm ≤ 1/2, a
24-term Taylor expansion and repeated squaring; no Euler time-step
approximation. Impulse applies the input column as an initial state,
and free response uses the original ODE companion. This is a numerical
inverse Laplace evaluation, not a symbolic general-purpose solver. It
has magnitude, normalized coefficient and fast-oscillation display
guards. Extremely stiff/ill-conditioned models may be inaccurate;
classroom figures are labelled approximate, exact algebra is retained.
Fast transient detail between samples may not be resolved.

The notebook opens the original equation, complete Laplace derivation,
symbolic impulse expression, external and original poles, pole-zero
figure, forced/free/total curve with a sample scrubber. Edits explicitly
invalidate results until Calculate. Persistent save footer avoids
notification collision; immutable snapshot stores only original input
and canonical edited parameters; restored calculations/reports recompute
outputs. Five original college exercises cover first order, underdamped
second order, critical impulse, cancellation and hidden free mode,
and free oscillation.

Next: time-response measurements (rise time, settling, overshoot,
damping, time constant, steady-state definitions); then block algebra,
feedback characteristic equations and Routh stability.
