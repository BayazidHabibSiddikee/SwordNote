# Stage 97 — private practice attempts and focused retries

A completed algebra practice session can be explicitly saved to its current notebook. The existing owner-scoped experiment pin and archive flow is reused; it does not require a new database migration, model, dependency or paid service. Guest and account scopes follow the existing notebook ownership checks. Practice is still temporary until Save is pressed, and the original equation, ink, visualization and graph bounds are not changed.

## Evidence and validation

Version 1 of the algebraPractice worksheet stores the actual original question and ordered completed step kinds. Each completed step records:
- The highest hint level used, whether its answer was revealed, and counts of incorrect and invalid checks (capped at 999 each).
- The most recent valid incorrect numeric/choice submission, if any. Invalid arbitrary free text is never retained or copied into reports.
- The actual final checked correct numeric/choice submission, if any. Continuing with a revealed answer without checking is explicitly distinguished from a correct submission.

No stored score, answer key, generated hint text or mastery estimate is accepted. The current exact tutor reconstructs the original exercise sequence at snapshot validation and checks the saved last incorrect/correct submissions again. Unknown step kinds, duplicate/out-of-order records, inconsistent answer/reveal combinations, unbounded/raw invalid responses, mismatching questions and unsupported worksheet versions are rejected. A focused attempt may contain an ordered subset of the same canonical steps.

Saving is explicit, disables overlapping saves and preserves the completed attempt on failure for retry. After a successful save, the same session cannot save repeatedly; restarting is a new attempt.

## Review and retry

The private notebook's visual study library lists saved Algebra practice attempts under Mathematics. Reopen to see the recorded counts, hint/reveal use, last incorrect answer and checked correct answer. Retry one step, all difficult steps, or the whole equation. A difficult step means any incorrect or invalid check or requested hint/reveal, not a computed mastery level. Focused retry uses the same exact source and step definitions, starts with empty inputs, and can save as an independent new attempt; it never replaces the earlier attempt.

Saved study reports retain the evidence, exact question and assistance distinctions; comparisons show independent results instead of treating a difference in mistake counts as mastery. Archive restore and owner-scoped search are covered by repository tests. No invalid free text is included in saved or exported evidence.

The tiny deterministic hint model is unchanged except for selecting a validated ordered subset of its steps. No neural download, API charges, OCR training, chemistry expansion, APK or main merge.
