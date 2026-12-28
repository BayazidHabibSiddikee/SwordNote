# Stage 149: natural writing and handwriting setup

Owner phone feedback: the app opens; selected ink reported a missing
handwriting model; an equation of the form y = sin(xy) required explicit
multiplication and then failed because y occurs on both sides.

- Tokenize classroom products before entering the formula evaluator. Examples
  include xy, x y, 2x(y+1), (x+1)(y-1), and named physics presets F=mg.
  Preserve the original question and present the interpreted equation.
  Unknown words, split function names, subscripts and malformed numbers
  are not automatically guessed.
- Explicit y=f(x) plots and implicit y=f(x,y) relations are different.
  The implicit preview evaluates a bounded two-variable residual at
  numerically verified points, samples both orientations and does not join
  discontinuities. Point samples can miss narrow or tangent branches;
  no root completeness, arbitrary implicit equation support or saved
  implicit study is claimed.
- A missing model offers explicit one-time Wi-Fi setup within selected ink.
  The exact original strokes, timestamps and selection survive setup.
  Model loading does not start automatically when writing, and canceled
  or stale selections cannot open a result.
- This is not training or evaluating an OCR model. Native handwriting
  model download and actual math recognition accuracy require phone tests.

Manual checks: select a fresh handwritten equation, tap Set up handwriting
on Wi-Fi, review recognized text and alternatives; retry offline once
ready. Enter y=sin(xy) without a star and inspect the implicit graph.
Enter z=2x(y+1) and verify the computed value at x=2, y=3 is 16.
