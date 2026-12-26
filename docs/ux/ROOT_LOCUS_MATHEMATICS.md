# Stage 118 — Root locus foundations

Offline abstract polynomial mathematics. The characteristic D(s)+K=0
has exact rational coefficients, and exact Routh root counts including
multiplicity. The selected gain and original study are retained.

* Monic quadratic D=s²+bs+c: roots −b/2±√(b²/4−c−K).
  At K=b²/4−c the two branches meet, if that gain is nonnegative.
  At K=−c there is an origin root, if nonnegative. For b=0 a
  complex pair lies on the imaginary axis; it is not strictly Hurwitz.
* D=(s+a)³, a>0: r=∛K, roots −a−r and −a+r/2±i√3·r/2.
  K=8a³ yields the imaginary pair. K=0 is a triple starting root.
* The shared-scale complex-plane plot includes exact event gains in
  its sampled tracks. Markers may coincide; no unique root identity is
  asserted through repeated roots. Numeric coordinates are approximate.
* Routh and Nyquist criterion use the same exact selected characteristic
  and loop. At K=0 external transfer cancellation does not erase roots
  of the original characteristic. No general higher-order root solver,
  no controller synthesis, and no physical-system claims.

Request example: Root locus: quadratic [1,4,3]; min=0; max=4; gain=1.
All values are bounded classroom fractions, decimals or integers.
