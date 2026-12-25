# Stage 95 — worked algebraic steps

A reviewed two-sided polynomial balance now has an expandable **Show algebraic steps** card between the numerical result and graph. It is generated directly from the student's original parsed sides, not from a generic example or a language model.

For `solve x/2=(x+1)/3`, the derivation collects both sides as exact polynomials, subtracts the right side, obtains (1/6)x − 1/3 = 0, multiplies both sides by 6, and isolates x = 2. It then reports the numerical verification in the selected interval. Changing the bounds updates the verification without changing the exact algebra or the original written question.

- Each side and the combined residual is independently extracted using Stage 94's bounded exact rational polynomial arithmetic. Cross-multiplied BigInt coefficient comparisons verify that the displayed difference matches the exact residual and that the cleared coefficients agree with the numerical solver.
- A linear balance isolates the unknown and divides by its nonzero coefficient, reducing the exact rational answer. For a quadratic balance, calculate the integer discriminant and substitute into the quadratic formula. Perfect-square discriminants are checked exactly; reduce rational roots or retain the radical without guessing a simplified form. Negative discriminants, repeated roots, identities and contradictions have separate explanations.
- Algebraic candidates are explicitly separate from numerical verification inside the selected interval. No root is added to the solver, no value is automatically applied. Uncertain interval/precision outcomes remain uncertain. Invalid and unsupported solving requests have no worked card.
- The view uses an explicit controlled expand/collapse state, avoiding page-storage collisions between nested selectable expressions and scroll offsets. The compact phone flow is tested at 360 px with 1.2x text.
- Saved reports recompute the same steps from the stored original question, formula and bounds. The view state is not persisted and the student's notebook input is unchanged. No new persisted schema or generated guess.

Scope: the Stage 94 two-sided, single-variable, bounded rational polynomial subset only. Ordinary one-sided numerical/physics solvers are unchanged. Source-only; no APK, main merge, paid service, OCR training or chemistry expansion.
