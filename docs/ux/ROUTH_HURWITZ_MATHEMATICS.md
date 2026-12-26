# Routh–Hurwitz (Stage 111)

General offline educational polynomial mathematics. Input is a real
characteristic polynomial of degree 1–8 with descending coefficients,
including explicit zeros. Integers and ratios of integers are exact;
Stage 112 preserves typed bounded decimal/scientific coefficients directly as exact fractions. Previously saved canonical inputs remain unchanged. The nonzero leading coefficient is normalized
to one. This is not a numerical pole-location solver or a hardware
controller. Count roots including multiplicity.

Example written requests:

- `Routh: [1,6,11,6]`: strictly Hurwitz; first column 1,6,10,6.
- `Routh: [1,2,-5,-6]`: one strict right-half-plane root.
- `Routh: [1,2,3,6,5]`: zero first element in a nonzero row;
  symbolic positive infinitesimal, two strict right-half-plane roots.
- `Routh: [1,2,2,2,1]`: entire zero row; auxiliary derivative,
  two left-half-plane and two imaginary-axis roots.
- `Routh: [1,3,2,0,0]`: origin factors counted separately, then Routh.

## Exact table

The first two rows are alternating coefficients. At each step the next
entry is (b₀aⱼ − a₀bⱼ)/b₀, using the preceding upper row a and lower
row b. A nonzero row with a zero lead uses ε > 0 symbolically. Finite
rational polynomials in ε are reduced with exact polynomial GCD; their
sign as ε approaches zero from the right is determined from the lowest
nonzero power in numerator and denominator, not a chosen tiny float.
For an all-zero row, the row above specifies the auxiliary polynomial;
its derivative coefficients replace the zero row. The UI displays the
selected row and actual replacement explanation. Exact trailing zeros
are factored first and counted at the origin.

## Strict right-half-plane and axis counts

For regular tables the sign changes count the strict right-half-plane
roots. A special case also uses two independent exact shifted-polynomial
first-column sign sequences: P(s+ε) shifts every root left by ε; P(s−ε) shifts them right.
For sufficiently small positive ε, the first count is the strict
right-half-plane count of P, and the difference is the count of its
imaginary-axis roots. Origin roots have been factored and are added
separately. Coefficients of P(s±ε) are built with exact binomial expansion.
For the shifted polynomial, signs of Routh first-column ratios are
obtained from consecutive leading Hurwitz determinants using exact
fraction-free Bareiss polynomial elimination, avoiding rational-function
coefficient swell; limit signs are evaluated symbolically. The shifted array
cannot have an identically zero pivot for a nonconstant polynomial:
for sufficiently large positive shift all roots lie strictly left
(and for large negative shift strictly right), so the relevant
rational pivot is not identically zero. Any unexpected unresolved
symbolic operation or coefficient/degree limit fails explicitly.

The root count bars are counts, not invented pole locations. Axis
roots do not establish asymptotic stability; multiplicity and realization
matter for marginal boundedness. The original characteristic polynomial
from the block algebra lesson and the reduced external denominator
can be analyzed separately, without rounding their exact coefficients
or ignoring canceled candidate modes.

Saved studies preserve original and canonical edited coefficient lists,
recompute table/counters, report bounded evidence, preserve owner
isolation and allow comparisons of same-degree root counts. Five
original college prompts connect to the actual worksheet.

Next: frequency-domain response, Bode magnitude/phase, Nyquist and
root locus in educational examples.
