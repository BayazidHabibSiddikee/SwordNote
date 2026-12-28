# Stage 96 — lightweight, offline algebra practice and hints

The learner can choose **Practice with hints** directly in the written balance review before seeing any numerical solution, or open practice from the solver. The practice session uses their own accepted equation, not a fixed bank of imitation problems.

## Tiny tutoring policy

The tutor is a deterministic, solver-backed rule model written in Dart. It has no trained neural weights, model asset, added package, network request or paid API. It reuses the exact polynomial and worked algebra already validated by Stages 94–95. This is intentionally not an LLM, and it does not pretend to recognize arbitrary prose or handwritten symbolic work. The rule-engine source is approximately 12 KB (not a measured compiled-app size).

The tutor constructs an exercise sequence from the exact polynomial:
- Collect the coefficients of left minus right, with zeros for missing terms.
- If necessary, find the least common positive denominator and multiply each coefficient by it.
- For linear equations, enter the exact root. For quadratics, calculate the discriminant and classify the distinct real-root count, then enter rational roots when all can be expressed exactly. For identities/contradictions, classify the canceled equation.
- For irrational roots, practice discriminant and real-root count only; the existing worked solver shows the radical. Practice root sets refer to algebraic candidates, not the solver's graph interval.

Each answer is checked as a reduced BigInt rational (bounded decimal or fraction syntax, Bengali digits and Unicode minus recognized). Equivalent fractions/decimals are accepted, not approximations. Two distinct roots may be entered in either order; a duplicate is not accepted.

The first hint describes the operation. The more specific hint selects the first mismatching field from the learner's input and uses its actual source-side coefficients, or the actual multiplier/discriminant operands. Wrong signs get targeted feedback. The answer is not silently filled in. An explicit reveal is available and counted as help; the learner decides when to continue. A changed answer invalidates earlier feedback. Session totals distinguish steps completed without hints/reveal from steps with help; no inferred mastery score. Practice state is temporary and does not change notes, saved studies, graph bounds, roots or OCR data.

Tests exercise the real composer and solver routes, narrow phone, targeted hints, wrong/correct/revealed answers, restart, exact fractions, denominator zero, duplicate roots, identities, contradictions, irrational and out-of-interval candidates.

No APK, main merge, chemistry expansion, OCR training or paid service.
