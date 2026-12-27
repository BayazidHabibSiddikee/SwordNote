# Graph-first study results (Stage 152)

The user reported improved on-device OCR in Stage 151, asked to stop producing
APKs for now, and specified the result reading order:

1. Graph, visible immediately.
2. Equation and calculated value, with the interpreted equation selectable.
3. Explanation, concise and grounded in the parsed relationship.
4. Editing, optional physical illustration, domain and advanced tools.

This first source-only pass applies the shared result section to ordinary
formula graphs (including supported physics and generic math), the implicit
equation preview, and the equation solver/balance workspace. It preserves OCR
review, saved values and source, graph sampling, domain warnings,
algebra/area/compare tools, and bookmark actions.
Unfamiliar expressions are not given guessed physical explanations. Exact
single-variable polynomials can explain the curve shape from parsed coefficients;
work-energy explanations retain their initial-speed qualification.

The next UI pass should apply the same hierarchy to other
specialized visual study screens, preserving their numerical and export
behavior. This change does not retrain OCR, change implicit sampling, build an
APK, or claim physical-device validation.

## Source verification

- Flutter 3.50.4: changed files analyzed, no errors or warnings
  (existing informational style/deprecation diagnostics remain).
- 110 distinct focused tests across 17 test files passed after the
  chemistry screen assertion was updated to the new visible title and
  its entire five-test file rerun. The first pass had 109 passes and
  that one stale-label assertion failure; the rerun passed all five.
- The graph-first tests exercise the real text-to-study route at
  390 and 360 dp, plus 320 dp with 2× text, edited values, the graph
  return button, implicit zoom, and expandable solver details.
- Tested source only; no physical-device UI test or new APK.
