# Stage 117 — gain and phase margin mathematics

Abstract unity negative-feedback loop L(s)=N(s)/D(s), real proper rational
orders 0–8. Example:
Margins: [2]/[1,3,3,1]; min=0.01; max=100; probe=1.
Use the exact reduced external transfer and keep canceled original
singularities distinct. Exact gain/crossover equations from Stage 113
are isolated globally by square-free Sturm variations and a strict
Cauchy root bound, not the visible Bode samples. Counts exclude DC;
the displayed range is separately tested by exact interval intersection.
Negative-real axis roots require I(t)=0, R(t)<0; positive-real and zero/pole
roots are excluded. Continuum or tangent points cannot be silently
treated as one isolated simple crossing. Exact unity/negative-real
common root is a critical −1 hit. DC unity or negative real and
high-frequency limiting unity/negative real are separately reported.

At each finite negative-real point, approximate candidate gain factor
g=1/|L|; gain margin dB=−20 log₁₀|L|. At each unity root, compute principal
phase from exact real and imaginary product polynomials at the isolating
interval midpoint, with a defining unity-gain tolerance. Do not substitute
principal phase for conventional continuous phase. This worksheet anchors
φ(0)=0 only for positive finite nonzero DC and no reduced frequency-axis
zero/pole. Exact isolated negative-real crossings before the unity point
determine the continuous phase lift: negative-to-positive imaginary
(rising) crossing subtracts 360°, positive-to-negative adds 360°;
tangencies do not alter the lift. Root ordering is verified by exact
Sturm intervals. The branch-relative offset is then 180°+φ. A critical
point is shown separately rather than assigned a stable-loop margin.
Estimates may be withheld if numerical midpoint precision does not obey
the defining condition. Exact root intervals remain authoritative.

Single conventional classroom values require a strictly proper loop,
positive finite nonzero DC phase anchor, no frequency-axis zeros/poles,
well-posed strictly stable reduced open-loop and characteristic root
counts, no canceled original factors or ambiguous endpoint conditions.
A gain margin requires one simple negative-real crossing in the descending
phase direction and positive gain-margin dB. A phase margin requires one
simple falling unity crossing with anchored phase in (−180°,0°].
Multiple crossings, continuum, boundary, unsuitable direction, or
missing roots withhold the scalar summary. "Withheld" is neither zero
nor infinite. The candidate table may still be informative as math.
The Nyquist criterion independently provides root counts; no margin
establishes internal stability of an unspecified realization.

Example L=2/(s+1)^3: gain factor 4, ≈12.0412 dB; unity ω=√(2^(2/3)−1),
phase about −112.402°, offset 67.598°. At K=8 the loop hits −1 and the
usual summary is withheld. At K=27 the principal phase at unity looks
positive, but the anchored continuous phase is approx −211.586°;
the branch-relative offset is negative, and the exact reduced
characteristic has two right-half-plane roots. The root ordering lesson
is separate from any real-world system application.
