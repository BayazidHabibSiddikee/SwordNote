# Stage 24 — notebook vector experiments

From a notebook's recognized text, typed study content or saved visualization
library, enter a validated vector expression and edit its four components.
Save vector study to notebook creates a new immutable experiment. Reopen it
from Saved visualizations; the original source and exact edited component
values are restored, and geometry/results are recalculated. Reset means the
values at entry (saved state when reopened). Save creates a new copy rather
than overwriting the old one. Removing a pin never removes ink or original text.

Storage reuses the existing owner-scoped local visualization table
`note_formula_pins`. The discriminator `kind: vector2d`, integer schema
version 1, exact source and four canonical decimal strings form a bounded
payload. No renderer, derived results, code or inferred units are stored.
Unknown versions, extra keys, malformed, nonfinite, out-of-range or lossy
components fail closed. Formula payloads retain their existing format.
The 100-pin bound applies across both families. The existing explicit
guest claim moves all pins in the ownership transaction.

Portable archives include both formula and vector pins; restored IDs are
remapped by the existing archive flow, while source and component values
remain unchanged. Older versions that only understand formula pins cannot
open vector pins and will reject archives containing the unfamiliar kind
rather than silently dropping them. No database migration or new dependency.
No cloud synchronization is introduced.

Verification includes real host SQLite owner isolation, shared cap, explicit
guest claim, archive restore, malformed version rejection and same-note
deletion; compact notebook entry, edit, save, reopen and preserved ink.
Physical device testing remains outstanding. No APK, production release,
main merge or paid service.
