# Stage 99 — five more physics problem families

The tiny offline physics tutor now supports nine explicitly reviewed SI inverse relationships, with five new configurable question patterns:

| Quantity to find | Original relation | Example givens | Verified result |
|---|---|---|---|
| Contact area | P = F/A | 120 N, 60 Pa | 2 m² |
| Current from electrical power | P = VI | 30 W, 12 V | 2.5 A |
| Volume from density | ρ = m/V | 6 kg, 15 kg/m³ | 0.4 m³ |
| Mass from momentum magnitude | p = mv | 8 kg·m/s, 2 m/s | 4 kg |
| Wavelength | v = fλ | 6 m/s, 2 Hz | 3 m |

The numbers can be edited within the existing formula model's supported ranges. The grammar preserves unit case, accepts kg/m³ or kg/m^3 and kg·m/s, kg m/s or kg*m/s for the corresponding quantities, and uses the established Bangla decimal digit normalization. It does not silently convert kPa, mV, g/cm³ or kHz, infer missing measurements, or guess a result outside the model's bounds. Power here is electrical power, not mechanical work divided by time; pressure is average contact pressure, not structural strength.

Pressure and density require a different rearrangement from the previous product equations: the unknown is the original positive denominator, so multiply by that denominator and divide by the nonzero given output. The actual fixed force or mass becomes the numerator, and actual given pressure/density becomes the divisor. The known-quantity review, hints and exact substitution checks explicitly preserve that distinction. Zero divisors, nonunique, unsupported or out-of-model outcomes do not receive a coached answer. Wavelength is displayed as λ; the underlying graph model uses L.

**Browse physics practice questions** in the composer opens nine original example starting points (including the previous four). Selecting one asks before replacing a nonempty temporary draft; original text and ink stay unchanged. A reviewed supported question opens the real tutor before showing answers. This is separate from the existing general visualization/example catalog.

The existing exact fractional answer/rounded-decimal policy and private physicsPractice version 1 storage remain unchanged; old sessions retain their prior validation. Focused retry and archive restore also work for the new inverse patterns. Physics and electrical units are kept distinct. Rule-engine source for algebra and physics together is roughly 28 KB; no model download, trained weights, new dependency, internet usage or paid API (source size, not APK measurement). Five added tests cover all five relationships, reversed numerator order, changed and Bangla values, quantity/unit/range error rejection, all nine discoverable examples, owner-scoped archive and focused retry, and a real compact example-picker-to-tutor route.

Source only. No APK, main merge, OCR training or chemistry expansion.
