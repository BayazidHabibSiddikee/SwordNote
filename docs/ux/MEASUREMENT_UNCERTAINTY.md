# Measurement uncertainty

Enter `Uncertainty: op=multiply, a=3 ± 0.1 m, b=4 ± 0.2 m, rho=0`
from the notebook or choose a Measurement catalog example. Operations are
addition, subtraction, product and quotient (`add`, `subtract`, `multiply`,
`divide`). Enter the two values, their nonnegative **standard** uncertainties
in the same units as each input, and a supplied correlation coefficient ρ
from −1 to 1. Zero is only used for uncorrelated quantities when explicitly
chosen. `+/-` and `ρ` are accepted alternatives to `±` and `rho`.

Input magnitudes are finite zero or 10⁻¹²–10¹². Units are explicit from the
measurement registry. Addition and subtraction require the same quantity
group; each quantity is normalized with its scale factor before arithmetic.
Products and quotients display the explicit canonical unit product/ratio,
not an inferred physical law. Absolute temperatures with affine offsets are
excluded; actual temperature differences use Δ units. Quotients require a
nonzero denominator. Products/quotients limit each standard uncertainty to
20% of the absolute input (zero input must have zero uncertainty); this is
an educational guard against inappropriate first-order approximations,
not a guarantee of their accuracy.

For f(a,b) the signed sensitivity terms are cₐ=(∂f/∂a)u(a) and
cᵦ=(∂f/∂b)u(b), calculated in canonical units. The first-order variance is
cₐ² + cᵦ² + 2ρcₐcᵦ. A mathematically equivalent nonnegative decomposition
(cₐ+ρcᵦ)² + (1−ρ²)cᵦ² reduces cancellation error near |ρ|=1. The result is
reported with its combined standard uncertainty (square root of variance).
Relative uncertainty is unavailable for a zero result. The separate term
magnitudes and signed covariance are shown, not misleading percentages of
variance. Zero from first-order cancellation does not prove perfect measurement.
No coverage factor, confidence interval, distribution, instrument resolution,
or uncertainty is invented from displayed decimal places.

The notebook saves the exact original text, edited values, standard
uncertainties, explicit unit identifiers, operation and supplied correlation.
Computed results are independently recalculated on reopening, search,
comparison, report and archive validation. Numeric comparisons require the
same operation and operand quantity groups and use common canonical units.
The input note remains unchanged. No network or API, APK, or deployment.
