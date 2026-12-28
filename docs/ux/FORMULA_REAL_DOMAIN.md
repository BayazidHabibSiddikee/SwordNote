# Real-domain evaluation and sampled graphs

The formula workbench now checks the original expression tree before numeric
evaluation. It never simplifies away a denominator. Undefined real
expressions do not turn into a finite display value:

- An odd half-turn tangent argument is a pole (with a conservative
  two-machine-epsilon-scaled resolution margin). Distinguishable near-pole
  inputs remain valid.
- Zero denominators, zero to a nonpositive power (including 0⁰ in this
  school-maths real worksheet), invalid negative-base noninteger powers and
  invalid logarithm arguments/bases are rejected.
- Arithmetic precedence, ordinary physics formula units and editable fixed
  inputs are retained.

Before connecting adjacent graph samples, the domain guard checks original
denominator factors, nonpositive-power base zeros, logarithm boundaries and
tangent poles. Affine/quadratic subexpressions with the student's fixed
parameters use endpoint/vertex ranges, with roundoff margins. Products,
integer powers and sine/cosine factors preserve potential roots even when a
singularity is removable or has even multiplicity. Other functions use
bounded five-point sampling and existing plot clipping; this is **not** a
symbolic continuity proof and can miss complicated narrow breaks. A suspected
break is split conservatively rather than drawn as continuous.

Ordinary integral estimates reject intervals containing a known forbidden
point; this is not an improper integral calculator. Numerical local-rate
stencils also reject known domain breaks. Point-to-point finite differences
remain comparisons of defined endpoint values, not claims of differentiability.

The regression suite covers exact/near tangent poles, off-grid removable holes,
quadratic/factor and periodic boundaries, varying fixed parameters, valid
continuous controls, precedence, integral and local-rate rejection, and
actual composer/saved-formula readout. No arbitrary symbolic theorem or
OCR accuracy is claimed.
