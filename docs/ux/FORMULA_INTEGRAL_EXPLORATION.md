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
model is used. This exploratory panel is not yet a separate saved integral
snapshot; the underlying saved formula is unchanged.
