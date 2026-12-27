# Stage 167: review uncertain math symbols independently

Earlier local Math OCR could return an equation with more than one uncertain
position. Its five whole-string hypotheses may omit the combination the
student actually wrote. The Linux cross-platform evidence contains one
example: `X=Z+3` was ranked first while `X=2+3` appeared as an alternative.
This change does not assert lowercase x was actually retained in that sample.

- The bounded one-line mathematical recognizer now returns an immutable
  per-position map of its own retained alternatives with the existing
  whole-equation candidates. Basic mode and safety declines are unchanged.
- Selected math ink carries those exact alternatives into the review screen.
  With multiple uncertain positions, "Correct individual symbols" lets the
  student choose each independently. For example, when both x/X and Z/2 were
  retained, the student can explicitly form x=2+3 even if it is absent from
  the five whole-string hypotheses.
- Case and character alternatives are never invented. No automatic formula
  acceptance or note mutation occurs. Manual edits still require confirmation
  before replacement. The confirmation dialog is now scrollable, after
  reproducing a large-text overflow at 320x640 and 720x360.
- Full-note/text handwriting and the original recognition alternatives stay
  unchanged.

Fourteen distinct focused Flutter checks passed (six classifier/service, one
timing, two compact reviews, two symbol reviews and three notebook
entry-point/cancellation/landscape checks). Both new review workflows passed
at 200% text, including cancellation and preserving manual edits. Actual
learned-model alternatives are preserved through the ModelService isolate.
The multiple-position interaction uses explicitly injected OCR suggestions;
this does not measure model accuracy. The pinned model weights and training
are unchanged. No APK or deployment.
