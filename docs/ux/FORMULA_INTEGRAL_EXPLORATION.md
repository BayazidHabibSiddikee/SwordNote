# Interactive formula integrals and area

Open any supported explicit formula in Text to visualize and choose **Explore
integral and area**. The workbench carries the chosen graph variable, fixed
inputs and current domain without altering the original notebook.
Edit the interval and choose 4, 8, 16, 32 or 64 midpoint rectangles to see
a real sampled approximation, compared with a more refined estimate.
Above-axis and below-axis contributions are distinguished; the signed
integral reverses when A and B are exchanged, whereas geometric area does not.
Units are output × input; no physical interpretation is inferred.

The bounded calculation evaluates the validated real formula using composite
Simpson quadrature for f and |f|, at 128, 256, 512 and an independent
510 subdivisions, with an additional shifted two-point Gauss check over 257 cells to catch many periodic aliasing cases. Undefined, excessive or unstable samples, unresolved
grid disagreement, invalid bounds and collapsed intervals suppress the
result and rectangle shading. The tolerance scales with geometric area to
handle cancellation. The result is approximate: observed agreement is not
a mathematical proof of continuity, integrability or an error bound.
Improper integrals and symbolic antiderivatives are not supported. Finite
sampling cannot detect every singularity or high-frequency oscillation.
Midpoint estimates can improve or worsen as rectangle count changes.

Tests use known polynomial, linear, trigonometric, reciprocal and force
relationships, reversed bounds, zero area, off-grid poles, invalid input,
immutability and actual compact-screen interactions. No network or paid
model is used. The underlying saved formula is unchanged.


## Saved integral worksheets (stage 54)

When opened from a notebook, **Save experiment to notebook** creates an
independent integral study in Saved visualizations. The existing owner-scoped
experiment storage and portable study archive hold the exact original formula
interpretation, fixed inputs, chosen axis, graph domain, ordered bounds and
rectangle count. They hold no derived outputs. On load, strict nested schema
and current numerical validity are checked; the integral is recalculated.
An invalid interval cannot be saved. Save errors leave inputs intact for retry.

A reopened integral restores the original ordered bounds and subdivision
count, not just a screenshot. Saved studies are searchable by formula,
axis, bounds and fixed values. A study report recomputes the numerical
signed/geometric area, midpoint comparison and observed disagreement with the
same limitations. Removing the saved integral doesn't remove the notebook
or an independently saved formula.
