# Unit conversion workbench

Enter `Convert: 72 km/h to m/s` from a notebook, or choose a measurement
example from the visualization catalog. Explicit supported symbols are
case-sensitive (e.g. mL, MPa, mmol/L, kΩ). A few documented aliases such as
`cm^2`, `m^3`, `um`, `degC`, `deltaF`, and `ohm` map to their known symbols.
No arbitrary compound-unit expression, missing quantities, unit inference or
cross-dimensional conversion is performed. The registry includes length,
area, volume, mass, time, substance amount, speed, pressure, force, energy,
power, density, concentration, frequency, current, voltage, resistance,
absolute temperature and temperature differences (19 explicit groups).

Linear units use defined scale factors relative to each group's canonical
unit, with the factors and calculation shown. Absolute temperatures convert
through kelvin using Celsius/Fahrenheit offsets; direct Celsius↔Fahrenheit
uses its equivalent affine formula to avoid cancellation at the freezing
point. Temperatures below absolute zero are rejected. Temperature differences
use ΔK, Δ°C, Δ°F and scale only, so 18 Δ°F = 10 Δ°C and 1 Δ°C = 1 ΔK.
Absolute and difference groups are not interchangeable. Signed linear values
represent a numeric conversion, not a claim that negative physical quantities
are necessarily possible. Input is finite zero or magnitude 10⁻⁶⁰–10⁶⁰;
nonzero underflow and unknown units are rejected. Calculations are
floating-point; display is rounded for readability.

Choose a quantity, edit the value, select compatible source/target units, and
swap with the calculated result as the new input when within input bounds.
Reset restores the original request. Save creates a new notebook study with
the exact source, edited numeric value and stable unit identifiers; results
are recalculated and invalid archived payloads rejected. The library indexes
edited values, and same-quantity comparisons subtract canonical numbers rather
than mismatched raw units; reports preserve the original conversion and
calculation. No API, APK, deployment or network dependency.
