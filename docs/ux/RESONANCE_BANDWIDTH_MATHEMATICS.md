# Stage 116 — resonance and bandwidth

General proper rational H(s), real exact coefficients of order 0–8; written
entry: Resonance: [1]/[0.1,1]; min=0.1; max=1000; probe=10.
On the reduced transfer define t=ω², A(t)=|N(jω)|², B(t)=|D(jω)|².
These are real rational polynomials of degree at most eight. The internal
bounded polynomial product permits degree 16; existing block/transfer
input limits are unchanged. The derivative of A/B in t has numerator
S=A'B−AB' and denominator B². Finite positive stationary candidates are
isolated exactly by square-free Sturm arithmetic; all common roots with
B are removed (poles are not finite extrema). Classify exact sign changes
as local peaks (positive→negative), minima (negative→positive), or
stationary touches. A zero notch is an exact finite magnitude of zero,
whose logarithmic gain is −∞. Identically zero S means flat magnitude
where defined. Global distinct positive stationary counts are separated
from displayed roots. DC, high-frequency limit and pole counts are
separate. A pole on the frequency axis makes reduced magnitude unbounded;
otherwise a finite global maximum needs comparison of stationary and
endpoint values, which is not asserted from samples here.

If finite nonzero DC magnitude exists, half power means
A(t)/B(t)=A(0)/(2 B(0)), so 2A(t)B(0)−A(0)B(t)=0. This is exactly half
the squared magnitude, approximately −3.0103 dB relative to DC. Exact root
counts and sign transition classify downward/upward roots and tangencies.
The first downward root globally connected to DC without a preceding
reduced pole is the conventional DC-connected cutoff in this worksheet.
A touch from above does not terminate the passband, and a later recovery
does not replace its earlier endpoint. A strict Cauchy bound and exact
Sturm isolation find it even outside the viewport. A prior pole, zero or
undefined DC, or no finite downward crossing is handled explicitly, never
as a fabricated zero or infinite numeric bandwidth. Original canceled
singularities are marked and results describe reduced external response.

The graph uses actual frequency samples, preserves logarithmic zero/pole
gaps, and displays the half-power reference and approximate isolated-root
markers. Exact interval text is authoritative; near-root gain estimates
are not a certified global maximum. Computational bounds can withhold
extrema or bandwidth. Snapshots preserve exact input and original source,
not calculated output. Report and comparisons recompute.

Original examples: RC low-pass corner at 10 rad/s, H=10/(s²+2s+10) peak
at √8 rad/s, all-pass flat magnitude, high-pass zero DC, axis pole,
two crossings around a zero notch, and half-power tangency with no
downward cutoff. No physical system or controller synthesis is implied.
