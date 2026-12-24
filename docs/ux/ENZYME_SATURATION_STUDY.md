# Enzyme saturation study

Use the biology catalog or enter the explicit request:
`Enzyme: S=2 mM, Km=2 mM, Vmax=8 mM/s, range=20 mM`.

The abstract Michaelis–Menten initial-rate equation is
v = Vmax × S / (Km + S). At S = Km the rate is Vmax/2; at S = 9Km
it is 90% of Vmax. The model also computes the local slope
Vmax × Km / (Km + S)², in inverse seconds. Change all inputs and
the graph range, or move the substrate slider. The curve and the point
are computed from the entered values, with a dashed asymptotic limit
and a half-maximum marker when it lies within the range. Values beyond
the displayed window are explicitly marked. Invalid input hides old data.

This is a single-substrate steady-state initial-rate model, not a time
course, measurement, binding-occupancy calculation or procedure for a
particular enzyme or organism. Km is the half-max concentration in the
model, not automatically a dissociation constant. No inhibition,
cooperativity, reverse or competing pathways are included.

From a notebook, save original source plus exact substrate, Km, Vmax and
range. Outputs are recomputed on restore. The owner-scoped experiment
library supports safe save retry, search, portable backup and a study
report including numerical results and assumptions. All calculations
run offline, no paid or external model.
