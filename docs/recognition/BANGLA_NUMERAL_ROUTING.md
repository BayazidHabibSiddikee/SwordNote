# Bangla decimal numerals in math worksheets (Stage 76)

This stage improves what the app does **after** the student has typed, pasted,
or reviewed a handwriting transcription. The recognizer itself, private
baseline scores and original ink remain unchanged. No training or model
download is involved.

Only Bengali decimal digits U+09E6–U+09EF become ASCII 0–9 in a calculation
copy. The original text remains in the composer, original note and saved
study source. Superscript/subscript digits, fractions such as ½, signs,
spaces, punctuation, letters and other numeral systems are not rewritten
by this mapping. Existing parser rules apply after translation. See the
[Unicode Bengali character chart](https://www.unicode.org/charts/PDF/U0980.pdf).

Supported in this pass:
- Fraction and small whole-number worksheets: `১/৩ + ১/৪` gives 7/12;
  `৮ + ৪ = ১২` is accepted; `১/০` and false written answers are rejected.
- Exact decimal comparison/multiplication, percentage and ratio:
  `০.৬ > ০.৫৮` is checked, `০.৬ < ০.৫৮` is rejected with the actual
  comparison. Bare nonnegative bounded comparisons are supported, but
  unsupported chained, signed-decimal or compound comparisons are not.
- Explicit plane geometry requests with existing English shape/unit words:
  `Geometry: rectangle ৭ cm by ৪ cm` gives 28 cm².
- Explicit supported formula: `y = ২x²` remains 2 times x squared, not 2x2.
  Signed values such as `−০.৫` work in the existing signed formula
  variable field. Existing bounds, grouping and operator checks remain.
- The corresponding editable value fields accept Bangla digits. Calculated
  values are displayed in canonical ASCII notation.
- Recognized line selection uses the same worksheet admission rules; related
  curriculum lookup uses the calculation copy for known examples. Student
  source text and model inputs remain separate. A related example is not a
  solution to arbitrary prose.

The validated composer shows the digit interpretation before the student
explicitly opens the worksheet. Incorrect, ambiguous or out-of-range inputs
do not produce a validated worksheet. The legacy English science prose
parser rejects Bengali input rather than possibly ignoring unfamiliar words
or extra digits. Category labels are not rewritten. Other science models,
free-form Bangla prose, all mixed-script recognition, image OCR, and physical
device accuracy are outside this stage. Exact raw recognition scoring in
Stage 75 is intentionally independent of digit routing.
