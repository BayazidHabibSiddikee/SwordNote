# Reviewed written measurement questions

This branch strengthens physics and maths measurement accuracy rather than
expanding chemistry. The composer recognizes complete, bounded English
templates for explicit unit conversions and standard-uncertainty propagation.
Numeric fields accept Latin and Bangla digits; unit symbols retain exact case.

- Convert an absolute temperature of 18 °F to °C ≈ −7.7778 °C.
- A temperature rises by 18 °F. Express the rise in °C = +10 Δ°C.
- Convert a temperature change of −18 °F to °C = −10 Δ°C.
- Convert 1 MΩ to Ω = 1,000,000 Ω. Unsupported mΩ must not be
  case-folded into megaohms.
- Add 1 m and 20 cm with independent standard uncertainties 0.02 m
  and 1 cm: 1.2 m ± √0.0005 m, using supplied standard uncertainties.
- Subtract 5 m from 8 m with standard uncertainties 0.1 m and 0.1 m,
  correlation coefficient 1: 3 m with zero first-order combined uncertainty
  (not a claim of physical exactness).

The preview explicitly identifies the quantity kind, actual units, operation,
and correlation. Only acceptance opens the existing live workbench. Unknown
units, mismatched dimensions, below-zero absolute temperature, ambiguous
uncertainties, tolerances/expanded intervals, missing correlation,
unmodeled statistics, unsupported compound units and extra clauses are not
silently converted. Uncertainty fields must use the same units as their
corresponding measured values; first-order engine limits remain in force.

The original question is immutable source; editable inputs remain separate,
and reset restores the actual written numbers, units and correlation even
after reopening saved edits. The current registry is verified with direct
gold fixtures and all compatible pair round trips plus incompatible-group
rejection. No OCR training or arbitrary language understanding is claimed.
