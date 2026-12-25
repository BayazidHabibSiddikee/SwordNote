# Exact numeracy worksheets (Stage 72)

The same validated offline composer supports seven explicit operations:

| Input | Result |
| --- | --- |
| Decimal: compare 0.6 and 0.58 | 0.6 > 0.58; aligned 0.60 > 0.58 |
| Decimal: 2.5 × 3.2 | 8 |
| Percentage: 15% of 80 | 12 |
| Percentage change: 80 to 100 | +25% relative to 80 |
| Ratio: 3:2 | 60% and 40% of the whole |
| Ratio: 3:2, total=35 | 21 and 14 |
| Ratio: 2:3, first=8 | 12 for the corresponding second amount |

The input grammar is bounded to nonnegative decimal operands with up to six
digits on either side of the decimal point. Ratio parts must be positive;
percent-of-whole requires 0–100%, and percentage change requires a nonzero
initial value. Ratio splitting treats quantities as continuously divisible,
not rounded discrete objects. All calculations are exact BigInt rational
arithmetic, with repeating results displayed as fractions. Decimal spelling,
including trailing zeros, stays in the saved worksheet. Diagrams use labeled,
common-scale bars; floating-point geometry does not determine the answer.

Five curriculum cards use their actual operation and answer. The worksheet
can be saved, restored from an archive, searched and reported. Study comparisons
show approximate numeric deltas only and direct learners back to the exact
worksheet. No general semantic interpretation or OCR training is implied.
