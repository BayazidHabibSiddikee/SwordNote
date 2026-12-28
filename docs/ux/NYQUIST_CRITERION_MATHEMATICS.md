# Stage 115 — mathematical Nyquist criterion
For an explicitly assumed abstract **unity negative-feedback** loop,
let L(s)=N(s)/D(s) be a proper real rational transfer of order 0–8.
The characteristic polynomial is D+N. The worksheet accepts, for example,
Nyquist criterion: [2]/[1,-1]; min=0.01; max=100; probe=1.
The frequency fields allow a separate handoff to the bounded locus, but
the criterion uses exact polynomial root counts globally, independent
of the displayed frequency range.

The direct-feedthrough algebra must be nonsingular. If D+N vanishes
identically, or its degree is less than D because leading terms cancel,
1+L(∞)=0 and the ordinary feedback problem is singular. Do not report
a winding count or a closed-loop stability verdict. Polynomial root
counts may still be displayed as algebraic facts (the zero polynomial
has no finite root count).

Retain the original and exact reduced rational function, with common
factor G removed from both N and D. Then D+N=G(Dᵣ+Nᵣ).
Use the Routh–Hurwitz table including exact shifted-polynomial checks
for zero pivots/rows to count left, axis, and strict right-half-plane
roots with multiplicity. Nonzero constants have zero roots. Verify
that the original denominator and characteristic counts equal the
reduced counts plus the common factor counts. Original canceled roots
are not poles/zeros of the reduced rational function; merely seeing a
strictly Hurwitz reduced characteristic polynomial cannot determine
internal stability of an unspecified realization.

For the reduced function F(s)=1+Lᵣ(s) with no poles or zeros on the
imaginary axis and a finite nonzero high-frequency limit, use the
clockwise right-half-plane contour from −j∞ to +j∞, returning on the
right semicircle. The argument principle gives clockwise winding
about zero for F (equivalently about −1 for Lᵣ):
Ncw=Z−P, where P is the reduced denominator RHP count and Z the reduced
characteristic RHP count. Counterclockwise winding is −Ncw. This is an
algebraic topology count from exact root counts, not an independently
measured winding from the finite sampled frequency locus. No ordinary
count is reported if an open-loop pole or characteristic root lies on
the axis; indented contours are outside the worksheet. If an original
canceled factor is on the axis, explicitly label only the reduced
continuation as eligible.

Original classroom examples illustrate zero, positive, and negative
winding (L=1/(s+1), −2/(s+1), 2/(s−1)), boundary roots, poles at DC,
canceled unstable factor and singular direct feedthrough. These are
generic polynomial mathematics, not physical-system analysis. The
notebook retains the exact canonical input and original criterion
source; reopening recomputes counts; the Routh tables and bounded
Nyquist locus are separately accessible. No sampled stability verdict
or internal-stability claim.
