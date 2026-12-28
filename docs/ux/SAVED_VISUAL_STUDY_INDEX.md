# Saved visual study index

A notebook's Saved visualizations screen now searches validated source,
model titles, categories and edited values. It filters by the primary
worksheet subject (physics, electrical, chemistry, biology, mathematics,
data analysis or unavailable), and sorts newest, oldest or title A–Z.
Filters remain when returning from a study and are explicitly reset with
Clear filters. A no-match result differs from an empty notebook.

Each row is decoded into its recognized saved type only when the local
list is loaded. The list reuses those validated objects as the query
changes and builds visible rows lazily. Reports are calculated only when
opened. Invalid or future-version data remains visible as unavailable;
its raw text isn't indexed or displayed. Removing it still requires
confirmation and leaves other studies and ink intact.

Home study search shares the same index text, so edited formula values,
concentrations, ranges and study categories are searchable across
authorized notebooks. It retains existing local owner checks and limits.
No new schema, uploads, model calls or note mutations are introduced.
