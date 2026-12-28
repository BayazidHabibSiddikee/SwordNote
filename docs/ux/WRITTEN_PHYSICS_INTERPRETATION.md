# Reviewed written physics problems

The composer can interpret complete, bounded English templates with explicit
SI quantities (Latin or Bangla digits):

- Calculate the weight of a mass of 7 kg at gravitational acceleration
  10 m/s² (F = mg).
- A 5 kg mass is in a region where gravitational acceleration is 9.8 m/s².
  Calculate its weight.
- Calculate the net force on a 3 kg mass accelerating at 4 m/s² (F = ma).
- Calculate the kinetic energy of a 3 kg mass moving at 4 m/s (K = ½mv²).
- Calculate the voltage across a 5 Ω resistor carrying 2 A (V = IR).

The preview states the named formula, values, units, output and model
assumptions. Explicit acceptance opens the existing interactive formula
workbench with those exact values; the source question is unchanged. Original
values remain visible in the worksheet, and reset restores them rather than
the generic sample. Saved values may be edited independently, but the original
question is still validated against the interpreted formula on decode.
Both integral exploration and formula snapshots retain the existing validated
source contract.

No unit conversion, missing value, unsupported extra condition, negative
magnitude, or out-of-range worksheet input is inferred. SI unit spellings are
case-sensitive; mA, km/h, grams and alternate units are not silently treated as
the required SI units. Work is not silently treated as kinetic energy. This
is a limited grammar, not general semantic recognition or OCR training.
