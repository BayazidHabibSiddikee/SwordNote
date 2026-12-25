# Stage 94 — exact fractional and decimal equation balances

The prior two-sided balance worksheet now accepts bounded rational polynomial coefficients. For example:

- `solve x/2=(x+1)/3`: multiply the difference by 6, obtaining x−2=0. The root is 2.
- `solve .25x=.5x-1`: multiply by 4, obtaining 4−x=0. The root is 4.
- `solve .1x²=.2x-.1`: multiply by 10, obtaining x²−2x+1=0. The repeated root is 1.
- `solve .1x+.2x=.3x`: exact identity, not a floating-point linear equation.
- `solve .1x+.2x=.3x+.000001`: exact nonzero constant difference, no real solution.

**Implementation.** The existing grammar parses each original side and its unsimplified residual. Literal tokens have at most six integer and six fractional digits; no scientific notation in this subset. Reconstruct each decimal literal exactly from its unambiguous six-place representation, then extract structural degree-at-most-two coefficients as reduced BigInt fractions. Every intermediate reduced coefficient has denominator at most 1,000,000 and magnitude at most 1,000,000. The final common positive denominator and each cleared integer coefficient are also bounded by 1,000,000. These conservative limits avoid unrepresentable scaled coefficients. Division by a nonzero constant is supported, including written fractions and the half glyph; variable-dependent denominators and exponents, zero denominators even if floating evaluation rounds them nonzero, higher-degree terms and variable ambiguity are rejected.

The solver uses exact cleared integer coefficients for degree, identity, discriminant sign and endpoint membership checks, with numerical candidate verification against the original evaluated expression. No extra root is inferred from rounded equality or plotted crossings. At an exact root, small floating residual is evaluated using the magnitude of the original sides, not only the canceled coefficients. If the original evaluation is unresolved, the solver reports uncertainty. The worksheet clearly explains the multiplier used to clear denominators; original and saved question are unchanged. Saved and restored results are recomputed.

Both original side graphs and probes remain numerical and keep raw side evaluations, even at exact identities (small rounding differences can remain). Stationary-point anchors use the exact polynomial coefficients. No variable-denominator cancellation, general symbolic solving, or arbitrary prose support. The older one-sided/physics numerical path remains available. Source only; no APK, main merge, chemistry expansion, or paid APIs.
