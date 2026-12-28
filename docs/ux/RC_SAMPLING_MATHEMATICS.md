# Stage 123 — Classroom RC sampling and numerical approximations

Use the existing college RC value R=1000 Ω, C=100 µF, τ=0.1 s
(not the older school default C=1000 µF). This is an ideal mathematical
scalar model dy/dt=(target−y)/τ with constant held target and explicitly
given initial value. y[0] is the given initial voltage. The first
advance is y[1] at T, not y[0]. No unknown or changing input is inferred.

Exact T, τ=R C×10⁻⁶, and r=T/τ are rational. The analytical solution is
target+(initial−target)exp(−t/τ), sampled at the very same kT as each
numerical recurrence. All exponential evaluations are approximate binary64;
small 1−exp(−x) is evaluated without cancellation. The ideal discrete
coefficient exp(−r) is analytically in (0,1) for positive r.

Forward Euler a=1−r, backward Euler a=1/(1+r), trapezoidal
a=(2−r)/(2+r) for constant held target. Each numerical recurrence uses
y[k+1]=a y[k]+(1−a)target with exact rational arithmetic and is checked
against target+(initial−target)a^k. Exact |a| relative to one classifies
deviation growth, boundary or decay. A negative a alternates a nonzero
deviation; if the deviation is initially zero, the sequence remains constant.
Numerical instability is not instability of the ideal RC system.

At r=1, ideal y[1]≈0.63212056 for unit step from 0, Euler y[1]=1.
At r=2 Euler a=−1; y[1]=2, y[2]=0. At r=5/2 Euler a=−3/2 and
y[2]=−5/4, while ideal a≈0.082085 and y[2]≈0.993262.
Backward Euler and trapezoidal poles are 2/7 and −1/9 at that ratio.

Plot the approximate ideal analytic curve and all sampled points at actual
kT with common scale, not interpolated numerical samples. Editable selection
and sample index are saved, including exact fractions. Error values compare
against an approximate analytic evaluation and are labeled approximate.
Schur handoff uses the exact selected numerical coefficient, not a rounded
ideal exponential. No hardware or physical controller claims.
