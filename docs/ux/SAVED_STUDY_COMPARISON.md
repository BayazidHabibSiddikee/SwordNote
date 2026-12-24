# Compare saved studies

Choose **Compare saved studies** from a notebook with at least two supported
saved visualizations. Pick A and B using the searchable saved-study list;
the same pin cannot be selected twice and invalid data cannot be chosen.
Swap A and B to reverse the direction of differences. The comparison is
read-only: it never changes either input, notebook or original ink.

Compatible models display saved inputs and recalculated results in A/B
columns with numerical **B − A** differences. Undefined values stay
undefined. The comparison requires matching exact interpreted equation
and units (and integration axis for calculus), equal chemical formula and
worksheet for chemistry, the same reaction order for kinetics, the same
acid/base kind for pH, or identical nonempty explicit axis labels for data
studies. It never subtracts incompatible measurements merely because
they share a displayed unit. Composition amounts and dilution volumes
are converted to common units. Each study uses its own saved state or time.

For incompatible models or missing labels, individual computed evidence
remains available without invented deltas. No inference is made that an
input change caused an output change when multiple inputs differ. Data
axis labels are supplied by the student, not independently verified units;
all calculated models keep their existing assumptions and limitations.
No remote model, new storage schema or paid service is involved.

## Record a comparison in the notebook

Create comparison report freezes the current A/B order, exact original
source, saved settings, calculated evidence and model limitations for both
studies. Compatible metrics include their units and B minus A; unavailable
values are labelled. Incompatible studies retain both sets of evidence, with
no numeric differences. The student may add a reflection and explicitly
append it to the notebook as a normal editable typed section. It is a static
record, not a live link or an automatic causal conclusion. No saved study or
ink is changed. Reports respect existing notebook ownership, transaction,
search, export, archive, and section limits. The library binds write callbacks
to the profile that opened it and keeps authentication current offstage;
a profile change requires reopening the library. An oversized report cannot be
saved in one section and is never silently shortened. Individual study reports
remain available. No new storage schema or network service is needed.
