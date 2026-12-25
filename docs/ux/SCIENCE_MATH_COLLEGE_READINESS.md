# Stage 102 — math/physics re-audit and college learning foundations

## Verdict and scope

The current supported math and physics models are suitable for **bounded,
introductory study** subject to their stated assumptions. This is not a
complete university syllabus, physical-device validation, arbitrary OCR
understanding, or a general symbolic mathematics package.

The checked source catalog has 71 entries: 25 mathematics, 19 physics,
3 electrical, 6 measurement, 2 data, 14 chemistry and 2 biology. The
original question bank now holds 141 examples (21 introductory college
examples, 93 model-linked across all levels). These are entries, not the
number of scientific laws or a count of completed chapters. The existing
catalog and question-bank tests exercise actual composer navigation,
save/reopen where supported, and exact retrieval on normal prompts.

### Independent scientific reference gate

The new test suite verifies 14 named physical relationships against
independently specified changed SI values (weight, net force, kinetic
energy, work from rest, gravitational potential energy, resistance,
electrical power, momentum magnitude, density, average speed, Hooke-law
magnitude, contact pressure, wavelength/frequency and reciprocal period).
It checks units, domain limits, invalid numbers and graph finiteness.

Across bounded parameter/time grids it checks conservation of ideal
spring energy and the restoring-force relation, RC voltage sum and
current/charge/energy, cooling/heating monotonicity and half-gap value,
wave superposition against a separate trigonometric expression, and
ideal gas scaling. Mathematical cases include independent derivatives,
integral orientation and sign, undefined poles and zero-vector angles,
orthogonality, binomial normalization/moments, fitted slope/intercept,
RMSE and correlated measurement uncertainty. Numerical derivatives are
compared within a numerical approximation tolerance, not claimed exact.

**Defect fixed:** the generic function parser previously interpreted
`1e-3*x` as multiplication by Euler's constant followed by subtraction,
rather than scientific notation. Compact scientific numbers are now
expanded atomically to exact decimal text before implicit multiplication
(with bounded mantissa/exponent). Examples: `1e-3*x`, `2E2+1.5e-1`.
Malformed or ambiguous notation is rejected; use explicit `2*e-3` for
Euler's number. Incorrectly interpreted older saved formulas fail the
existing interpretation-consistency check instead of silently changing
their meaning. No source note is overwritten. Spring energy and binomial
moment college examples now link to the verified existing models.

## First introductory ML lesson: real gradient descent

From the paired-data worksheet, **Learn ML: train a regression model**
opens a local educational training session. The student chooses a
visible first-rows training/remaining-rows held-out split and learning
rate. The model is a single-feature affine regressor, with normalization
computed only from training rows. Each button performs actual batch
gradient descent, displaying the original-unit prediction equation,
training vs held-out MSE, a calculated training-loss curve, and observed
versus predicted values for every labeled row. The updates do not use
held-out features or labels. Changing the split/rate resets the temporary
training run. The original data worksheet is unchanged and remains
saveable. Lesson settings and weights are temporary in this stage;
no research-grade evaluation or persistent trained asset is claimed.

Example from the new original college ML exercise: train on (0,1),
(1,3), (2,5), evaluate on (3,7). At learning rate 0.1, after one update
the slope is 0.4, intercept 0.2, training MSE 22.4/3 and held-out MSE
31.36. Continued training converges to y=2x+1. Tests independently verify
the first update, convergence, training-versus-held-out separation,
constant-feature rejection, iteration bounds, and the actual UI flow.

## Undergraduate learning roadmap (not a research syllabus)

The following comparison uses common introductory teaching sequences;
it is **not** an accreditation claim or exhaustive international match.
Use original problems, real algorithms and explicit assumptions.

| Learning area | Current coverage | Next undergraduate additions |
|---|---|---|
| Algebra/functions/trigonometry | Arithmetic, fractions, proportions, geometry, explicit real graphs, bounded single-variable linear/quadratic equations with exact steps | Systems of equations, polynomial factorization, exponentials/logarithms, complex numbers; limits and asymptotes with explicit domains |
| Linear algebra | 2D Cartesian vector addition, dot/cross, angles; descriptive single-feature least squares | 2×2 and 3×3 matrices and operations, linear transformations, elimination, determinant and rank, orthogonal projection, introductory eigenvalues/eigenvectors |
| Calculus | Numerical one-variable slopes, bounded ordinary signed and geometric integration | Limits and derivative rules, optimization, common integration techniques, sequences/series, partial derivatives/gradients, simple multiple integrals and elementary ODEs |
| Probability/statistics | Binomial probabilities, sample statistics, residuals, correlation, fit error, uncertainty | Conditional probability, Bayes, discrete/continuous distributions, expectation/covariance, introductory confidence intervals and inference with assumptions |
| Physics | Bounded mechanics, pressure/density, ideal wave/oscillation and thermal models, gas law, electrical DC relationships and RC transient | Rotational motion, conservation problem families, fluids, thermodynamic work/heat, geometric optics, electrostatics/magnetism and simple circuits; modern physics concepts later |
| Machine learning | Descriptive least squares, actual one-feature gradient descent with held-out evaluation, separate trained hint classifier | Matrix/vector foundations, classification with logistic regression, threshold/confusion metrics, nearest neighbors, data splitting and overfitting, simple small neural-network visualization |

Implementation order after this gate: (1) matrix/vector operations and
linear systems, (2) derivative/gradient and optimization lessons, (3)
intro classification and model evaluation, (4) selected statistics and
physics gaps, (5) integration and usability review. Repeat the reference,
domain, mobile-layout, save/reopen and privacy tests for each milestone.
Defer research algorithms, high-dimensional numerical solvers, unrestricted
symbolic expressions, advanced proofs, engineering safety analysis and
expensive model training.

### Curriculum reference map

- [OpenStax University Physics, scope and sequence](https://openstax.org/books/university-physics-volume-1/pages/preface)
- [OpenStax Calculus, Vol. 1](https://openstax.org/books/calculus-volume-1/pages/preface)
  and [Vol. 3](https://openstax.org/books/calculus-volume-3/pages/preface)
- [MIT OpenCourseWare Linear Algebra syllabus](https://ocw.mit.edu/courses/18-06-linear-algebra-spring-2010/pages/syllabus/)
- [Google Machine Learning Crash Course prerequisites](https://developers.google.com/machine-learning/crash-course/prereqs-and-prework),
  [linear regression](https://developers.google.com/machine-learning/crash-course/linear-regression),
  and [datasets and generalization](https://developers.google.com/machine-learning/crash-course/overfitting)

These sources guide topic coverage only; examples and implementation
are original. No external model calls, APK build, main merge, new OCR
training or chemistry expansion. Real handwritten recognition and
physical Android/iOS usability remain separate validation work.
