# Stage 92 — two-sided written equation solving

Students can enter `solve 2x+3=x+7` or `solve x²=2x+3` in Text to Visualize, including a selected recognized handwriting line. The review preserves both sides, explicitly constructs **difference = (left) − (right)**, and solves the balance condition difference = 0 within the editable model interval. It does not replace the original equation or apply a numerical solution to the notebook.

The graph displays the actual left-minus-right residual, not both original curves. The root marker and independent numeric probe show where balance occurs. The zero target is fixed; allowing a different target would change the question. Saved studies keep the original question, nested exact interpreted source, unknown and bounds; they recompute on reopen and archive restore and reject altered targets or mismatching questions. Reports explicitly name the balance condition.

## Supported subset and correctness

- A single shared variable (x, y or z, including uppercase); explicit solve prefix, one equality, balanced parentheses on each side.
- Bounded integer polynomial expressions of degree at most two, with ordinary integer literals (up to six digits), unary minus, addition, subtraction, multiplication, powers 1 and 2, and exactly divisible constant denominators (e.g. 2x/2).
- An independent BigInt structural check bounds every intermediate coefficient at magnitude 1,000,000, rejects loss of polynomial degree or precision, and compares the resulting exact coefficients with the existing numeric model. Variable denominators and exponents, fractional intermediate coefficients, higher degree terms, multi-variable expressions, implicit constraints and units are outside this initial scope.
- With small integral coefficients, the solver calculates the unscaled discriminant before dividing by the square of its normalization scale. This avoids artifacts caused by subtracting nearly equal scaled values.
- The existing numerical solver verifies candidates against the original unsimplified difference expression and its interval. Numerical probes are approximate; the app reports uncertainty instead of guessing if candidate verification fails. Identity, no solution within the interval, repeated roots, and two roots are distinct outcomes.
- This is not a general symbolic algebra system. Fractional-coefficient two-sided equations, arbitrary prose, and real-device handwriting recognition accuracy remain separate future work.

Source-only; no APK, deployment, paid provider, or merge to main.
