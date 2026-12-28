# Stage 173: fix common handwriting layout failures before expanding features

## Fixed behavior
- The bundled recognizer previously declined decimal dots and all raised
  exponents, or a secondary text reader could flatten a raised numeral into
  a baseline digit. A narrowly bounded layout pass now detects a compact
  decimal between digits or one clearly raised digit in a complete
  single-line equality. This runs only after ordinary recognition fails;
  the existing complete acceptance decisions are preserved.
- A dot is allowed only near the digit baseline, with adjacent digit
  candidates and bounded gaps. Raised digits require coherent baseline
  glyphs and an adjacent base. Detached upper/lower rows, overlapping
  strokes, unsupported multiple decorations and ambiguous geometry decline.
- Ambiguous letter/digit readings are never forced into numbers. For
  example, `X^□=3` preserves the model's suggestions 2, Z and z and blocks
  the solver until the student explicitly corrects the unknown. A native
  recognition that loses the decimal/exponent mark cannot override this
  review-only draft. This is partial recovery, not complete OCR accuracy.
- Even a single unclear symbol with reported alternatives gets the review
  control. A bare, supported single-variable equality now offers **Review
  to solve equation** rather than requiring the word “solve.” The original
  ink or PDF excerpt is unchanged; only the editable input is modified
  upon explicit selection. Multivariable equations and unresolved symbols
  do not offer this shortcut.

Stacked fractions, arbitrary 2D formulas, matrices, Bangla full-equation
recognition and scanned-page OCR remain outside this bounded recognizer.
No model threshold was relaxed.

## Verification
- 29 focused layout, OCR, selection, timing and PDF-question tests passed.
- 9 graph-first/solver/source-review checks passed, including correcting a
  raised ambiguous symbol and solving x²=4 with roots −2 and +2. Three
  source tests overlap the first run (35 distinct tests).
- All 198 baseline synthetic stroke variants produce identical decisions
  to Stage169: 98 exact top readings, 141 retained, 43 declines, 14 wrong
  accepted. They are variants of one equation, not measured classroom accuracy.
- Decoder tests include confident decimal and exponent, ambiguous digit
  placeholders, stray dot, detached line, and right-hand exponent. No
  physical device result is claimed.

## Next candidate
The CPU training experiment `tools/train_math_symbol_cnn_v4.py` tests a
quantized 12/24-channel 16×16 convolutional glyph classifier using the
same pinned, writer-separated FEMNIST and BHMSDS sources as Stage169.
Its model is selected on validation data; `evaluate_math_symbol_cnn_v4.py`
compares it to the shipped v2/v3 system and reports the held-out partitions
separately. Training is not an app release. Do not promote without proving
improved exact glyph recognition and retained/correct complete stroke
equations, no regressed basic arithmetic or case fidelity, and acceptable
local runtime. An isolated-glyph improvement alone is not proof of
full-equation accuracy.
