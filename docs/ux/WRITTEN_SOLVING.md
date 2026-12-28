# Written solving requests

Text to visualize recognizes explicit `solve` requests with one x, y or z
variable, a numeric target on either side, and a structurally supported
linear/quadratic expression or one quotient. For example, `solve x² = 4`,
`solve 2x+3=7`, and `solve 4=y²`. The default model interval is shown,
not an unbounded symbolic solution. A complete equation review is required.

Four explicit SI inverse-physics question patterns are supported: weight and
gravity to mass, net force and mass to acceleration, kinetic energy and mass
to speed, voltage and current to resistance. Missing values, extra clauses,
wrong unit case, multiple variables and unsupported functions are not guessed.
Bangla digits are accepted, original text is retained.

Saved written solving studies keep the question separately from the validated
canonical formula and numerical inputs. Reopening validates both interpretations,
recomputes roots, preserves edited target/bounds and permits reset to the
written question. It never modifies the original notebook text or applies a
root. The selected unknown and physically fixed quantities do not change.
