# Preserve equation meaning after handwriting correction

The educational formula catalog recognizes only declared relationships. Its
multiplication boundaries accept compact textbook notation, explicit asterisks,
and typographic multiplication signs. Operators are never removed globally.

- `F = m × g` retains the weight model with units and the real weight graph.
- `W = ½mv²` and `W = 0.5 × m × v²` retain the conditional net-work-from-rest
  model. At 2 kg and 3 m/s the computed value is 9 J.
- `W = 0 × .5 × m × v²` is a different expression. It produces a generic
  relationship with value zero, without inferred physical units.
- `F * g = mg` and `v = f * la * mbda` cannot be converted into named models.
- Separate numeric tokens must have operators; the generic parser does not
  combine split symbols into constants or functions. Leading decimal points
  remain numeric, and the fraction glyph ½ is grouped as (1/2) to preserve
  division and exponent precedence.

Saved formula metadata is revalidated against the original source when opened.
A legacy payload containing an incorrect interpretation is rejected rather than
silently displaying the old result or rewriting the stored notebook. A student
can recreate the visualization using the correct original equation.
