# Reaction kinetics study

The catalog includes three explicit, offline text requests, for example
`Kinetics: order=1, A0=1 mol/L, k=0.2 1/s, time=20 s`.
The worksheet models an abstract irreversible **A → B** conversion, not a
specific reaction, mechanism or experimental procedure. Volume and k are
constant, with one unit of B formed per unit of A consumed.

- Zero order: A = max(0, A₀ − kt), k in mol/L/s; half-life A₀/(2k).
  Rate becomes zero after depletion.
- First order: A = A₀ exp(−kt), k in 1/s; half-life ln(2)/k.
- Second order (rate = k[A]²): A = A₀/(1 + kA₀t), k in L/mol/s;
  half-life 1/(kA₀).

Change order, initial concentration, coefficient and observation time.
Changing order changes k's dimensions, so equal numeric k values are not
equal physical coefficients. The rate and half-life are derived quantities,
not fixed animation labels. Play, pause or scrub the observation interval;
the entire simulated window plays in six wall-clock seconds. Solid/dashed
curves show A and B with extra samples near rapid early changes. Invalid
inputs hide the previous result and disable save.

From a notebook, save an independent experiment containing source, exact
inputs and selected time fraction. Reopen paused, search, restore archives
and generate a report with recalculated values and assumptions. No measured
data, raw chemical procedures or derived outputs are stored. Everything runs
locally. No provider or paid inference is required.
