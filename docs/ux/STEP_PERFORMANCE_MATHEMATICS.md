# Canonical step-response performance (Stage 109)

A separate offline educational lesson built on the Stage 108 transfer
model. Accepts stable first-/second-order external transfer functions
with a constant numerator after exact cancellation, nonzero step output
change and zero initial conditions. It does not apply textbook formulas
to arbitrary transfer zeros, unstable/marginal models, zero amplitude
or nonzero-initial total responses. A prior transfer study can launch a
new explicitly zero-state performance lesson while leaving the original
study unchanged.

Written input:
`Performance: [4] / [1,2,4]; amplitude=1; t=8; tolerance=2`.
Tolerance is one of 1%, 2%, 5%, 10%. Horizon is 0–100 seconds; it defines
the plot only, not the analytical measurement window.

## Definitions and calculations

Normalize by the signed nonzero final output (y∞) so a downward
step has the same progress convention as an upward step. Exact final
value is amplitude times reduced DC gain. This is not automatically a
tracking error since input/output units may differ.

* First-order pole (-p), (p>0): (e(t)=exp(-pt)), normalized output
  (1-e(t)), time constant (1/p), 10% and 90% crossings
  (-ln(0.9)/p) and (-ln(0.1)/p), rise (ln 9/p);
  settling (-ln(ε)/p), no finite peak, zero overshoot.
* Second order (s^2+ps+q), (p,q>0): (ωₙ=√ q),
  (ζ=p/(2ωₙ)). The exact rational discriminant
  (p^2-4q) distinguishes under-, critical and overdamping rather
  than comparing rounded damping values to 1.
* For underdamping (α=p/2), (β=√{q-α^2}),
  (e(t)=e^{-α t}[cosβ t+(α/β)sinβ t]).
  First peak (π/β), overshoot (100exp(-απ/β)%).
  A positive overshoot below numerical range is explicitly labelled.
* Critical (e(t)=e^{-α t}(1+α t)). Overdamped, using
  positive decay rates (r_s=q/r_f), (r_f=(p+√{p^2-4q})/2),
  (e(t)=e^{-r_s t}[1+r_s(1-e^{-(r_f-r_s)t})/(r_f-r_s)]).
  A stable small-argument series avoids catastrophic cancellation
  near repeated roots. Both responses are monotone, no finite peak.
* 10–90% rise is first 90% crossing minus first 10% crossing,
  found by bracketing on the monotone initial segment. For real
  monotone modes, settling is the threshold crossing (e(t)=ε).
* For oscillatory modes, the absolute error at extrema (kπ/β)
  is (e^{-α kπ/β}). Locate the last extremum outside the
  band and bracket the following last crossing; no reliance on plot
  samples. Very large oscillation counts or ambiguous numerical
  brackets omit the crossing estimate and keep a sufficient bound.
  Both (e^{-α t}√{1+(α/β)^2}) and
  (e^{-α t}(1+α t)) bound absolute error for all subsequent
  times; solve each for the threshold, report the smaller sufficient
  bound (not the earliest possible settling time).

Metrics are derived from the analytical model; threshold crossings,
transcendental quantities and plots are numerical approximations.
The marked normalized plot displays signed-final progress, tolerance
band, first crossings and peak/settling when within the horizon.
Too-rapid oscillation can be withheld from the plot while metrics
remain available. A zero time plot is valid. For a canceled pole,
only the reduced external zero-state model is measured, not the
original free modes. Preserve original source and edited tolerance in
immutable notebook snapshots, recompute outputs and provide bounded
reports; no derived time is trusted from storage.

Next: elementary feedback block algebra and characteristic equations,
then Routh-Hurwitz and frequency-domain mathematics.
