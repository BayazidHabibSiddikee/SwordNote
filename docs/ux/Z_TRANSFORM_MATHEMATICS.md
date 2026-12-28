# Stage 120 — Bilateral z-transform foundations

The supported sequences are finite-support lists with signed start indices,
or one-sided geometric sequences with real rational amplitude A, base a and
integer shift h. For right support k≥h, x[k]=A a^(k−h), X(z)=A z^(1−h)/(z−a),
ROC |z|>|a|. For left support k<h, x[k]=A a^(k−h), X(z)=−A z^(1−h)/(z−a),
ROC |z|<|a|, excluding the origin if h>1. Use a nonzero base on the left.
A zero amplitude is the zero sequence. Right a=0 gives an impulse at h.
Finite sequences have a Laurent sum; a positive nonzero sample index excludes
the origin, otherwise the value at zero is x[0]. Only finite z is considered.

Exact rational complex arithmetic computes the transform only in the ROC
using |z|² versus |a|², not a rounded radius; the circle boundary is excluded.
The same reduced rational expression can have different convergence regions,
and a finite-window sum can exist when the infinite sum diverges. Where both
are defined, subtract the finite window from the full value to obtain the exact
omitted contribution. The graph shows integer stems, normalized to the
displayed maximum, and a separate z-plane ROC diagram. Exact sample values
and complex evaluations are separately available. The selected index is saved
along with original and edited input.

Example: Z transform: right; a=1/2; amp=1; shift=0; from=-4; to=10; z=(2,0); index=3
No generic bilateral rational inversion, arbitrary sequences, sampling of
physical systems, or physical controller implementation is claimed.
