# Stage 114 — Nyquist complex-plane frequency locus

A general proper real rational transfer H(s)=N(s)/D(s), orders 0–8, reuses
the exact Bode engine. Use a written request such as
Nyquist: [1]/[1,1]; min=0.01; max=100; probe=1. The saved original source
selects the Nyquist worksheet on reopening; canonical coefficient/range
inputs are shared with Bode. Bode also opens this worksheet directly.

On a square equal-scale complex plane, x=Re H(jω), y=Im H(jω). Real
coefficients give H(−jω)=conjugate H(jω), so the negative branch mirrors
the positive branch, and both branches use increasing |ω| in the bounded
range. The exact selected signed probe is evaluated by rational Horner
substitution, with the original versus reduced status displayed. A slider
selects an exact sample input for exploration; the saved probe is edited
in the request. The origin, unit circle and reference point −1+j0 are
separate landmarks. The full view fits representable sampled coordinates;
a fixed equal-scale zoom near −1 omits out-of-range segments instead of
clamping or joining screen edges. Numeric coordinates are approximate;
nonrepresentable or excessive values are withheld, exact probe text is
authoritative. Reduced imaginary-axis pole intervals (Sturm-counted) are
not joined, even if no sample lands on the pole. Unlike logarithmic gain,
a complex response of zero is finite and can be plotted. Original
canceled singularities remain explicitly distinct from the reduced locus.

For proper rational transfer, the DC limit (when defined) and high-frequency
limit (0 for strictly proper, leading-coefficient ratio for equal degree)
are computed separately, never joined by artificial segments. Exact −1
hits solve N(jω)+D(jω)=0 on the reduced model using the even/odd polynomial
GCD in t=ω² and exact Sturm isolation. If the sum is identically zero,
the reduced transfer equals −1 everywhere. Finite-range and global
positive-frequency counts are distinct; DC is separate. An exact
critical-point hit is not inferred from approximate phase or gain
values. Stage 113 crossover markers are approximate plane coordinates,
only drawn when the near-root estimate passed its guard.

Example H=1/(1+s): H(j)=1/2−j/2 and H(−j)=1/2+j/2, a circle centered at
(1/2,0) of radius 1/2. Other original examples cover the integrator, an
imaginary-axis pole, H=8/(1+s)^3 hitting −1 at ω=√3, and canceled constant
−1 response. Snapshot/report/reopen recompute the results.

This is a bounded frequency locus, not the complete Nyquist contour.
No sample-based winding number or encirclement/stability verdict is
reported. The criterion requires a specified feedback loop, appropriate
contour and open-loop pole counts, including treatment of on-contour
poles. No hardware application or internal-stability inference.
