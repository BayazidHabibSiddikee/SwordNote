# Saved equation-solving studies

The solver never clamps a candidate outside the selected real interval into a
verified solution. Numerically ambiguous interval membership is reported as
uncertain; the scale-aware margin does not treat small negative values as zero.
Near a boundary, exact dyadic arithmetic checks the extracted binary64
polynomial instead of relying on rounded evaluation; an endpoint still needs
an original-expression check. This is numerical
validation, not arbitrary symbolic proof.

The notebook saves the original interpreted formula and exact input values,
selected unknown, target and both interval endpoints. It does not serialize
roots, coefficients, status or a selected solution. On reopen, the solver
recomputes all admissible roots. Unique, multiple, no-root and identity studies
are valid; unresolved, invalid and unsupported studies cannot be saved.
A detached saved study does not apply a root to another worksheet.
Reports and search use recomputed evidence; root sets are not paired as scalar
comparison rows. Existing owner-scoped pin and archive validation are reused.
