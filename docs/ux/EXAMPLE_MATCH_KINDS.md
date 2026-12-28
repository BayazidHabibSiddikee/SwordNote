# Direct and related example retrieval

SwordNote's example browser now labels the evidence for a result:

- **Matching question**: the exact original bank question (outer whitespace
  ignored). This does not verify handwriting accuracy.
- **Matching model**: literal bank model request or validated matching
  operation and operands (whole-number arithmetic, fractions, numeracy,
  category counts) or the same parsed formula and physical interpretation.
  Several worked problems can link to the same equation. Their example
  inputs, conditions and answers must still be read independently.
- **Related practice**: a topic/keyword or worked-expression suggestion, not
  an answer to the user's question. Case-folding, punctuation normalization,
  lossy compact text and substring matches cannot establish a direct model
  match.
- **Browse example**: no query; no match claim.

Direct questions precede matching models, which precede related practice.
Subject, grade and model-link filters still apply. The detail page retains the
distinction; choosing a model still requires explicit confirmation before
replacing a different composer draft. No external service or OCR model runs.

The regression gate covers all 140 bank questions, all linked model requests,
ambiguous ratios, invalid assertions, different operands with equal numerical
answers, case-sensitive formulas and category labels, compact large-text
screens and draft recovery. Arbitrary prose understanding is not claimed.
