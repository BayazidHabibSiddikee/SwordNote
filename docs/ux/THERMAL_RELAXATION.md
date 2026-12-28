# Thermal relaxation worksheet

From a notebook or the visualization catalog, enter one explicit Newtonian
heating/cooling model, e.g. `Thermal: T0=80 °C, Ta=20 °C, k=0.05 1/s, time=60 s`.
The grammar requires Celsius temperatures, inverse-second relaxation constant,
and seconds. It does not infer material properties, heat-transfer coefficients,
or unstated units. Temperatures are bounded from −100 to 200 °C, k from
0.0001 to 5 per second, and duration from 0.1 to 10000 seconds. All values
must be finite. These are application bounds, not real-world operating limits.

The locally evaluated model is T(t) = Ta + (T0 − Ta) exp(−kt).
The signed gap and dT/dt = −k(T − Ta) distinguish heating, cooling and
initial equilibrium. The remaining gap fraction is undefined when the initial
gap is zero. One time constant leaves exp(−1) of the original gap; the
half-gap time is ln(2)/k. Both landmarks can be selected when inside the
observation interval. Play/pause, reset, and time scrub inspect actual
calculated states; six real seconds represent the selected model window.
The graph samples the analytic model, including points near rapid relaxation.
No overshoot in the mathematical model; finite precision can round a tiny gap
to zero. The model assumes uniform object temperature, fixed ambient, constant
positive k, no internal heating, phase change or separate radiation model.
It is not a measurement or a material-specific prediction.

Save to the notebook freezes the exact source, edited parameters and selected
time fraction. On reopen the study is paused, with results recomputed, not
trusted from stored outputs. The existing strict experiment schema, local
owner-scoped storage, backup validation, study search, comparison and report
workflows handle this new worksheet. Comparisons preserve signed differences
and units; undefined values have no invented numeric delta. No paid API,
network service, APK, or deployment is required.
