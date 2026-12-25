# Matrix foundations (Stage 105)

The offline matrix workbench follows the vector and span lessons. It is a
classroom tool, not a large tensor-training system or a general symbolic CAS.

## Written entry and study

- `Matrix: [[1,2,3],[4,5,6]] * [[1,2],[0,1],[2,0]]` → [[7,4],[16,13]].
- `Matrix: [[2,1],[0,1]] * [1,2]` → column [[4],[2]]; the square maps
  through the images of its two standard basis vectors.
- `Matrix: [[1,2],[3,4]] + [[2,1],[0,3]]` (same-shape addition);
  subtraction uses `-` or `−`.
- `Matrix: [[1,-2]] scale -0.5` → [[-1/2,1]].
- `Matrix: [[1,2,3],[4,5,6]] transpose` → [[1,4],[2,5],[3,6]].
- `Matrix: [[1,2],[2,4]] transform` shows a rank-deficient 2D map whose
  unit square collapses to a line; rank computation is deferred.

Editable A, B / column vector / scalar and operation selector. Calculate
again after edits; stale results cannot be saved. The save action stays visible in the bottom bar, clear of confirmation messages. The result grid's cells
are selectable, providing an exact row-column dot product or entrywise
derivation, with row/column highlighting and common-scale signed heatmaps.
Matrix-vector outputs explain the linear combination of columns of A.
The 2D figure uses one common scale for the original and mapped unit
square, basis vectors, and selected input/output vector. Other shapes use
coordinate grids rather than invented high-dimensional geometry.

## Numerical and persistence contract

Matrices have 1–8 rows and 1–8 columns; entries use the vector workbench's
finite decimal/scientific input limits, including Bangla numerals. Exact
rational arithmetic is on canonical round-trip stored doubles, not
arbitrary precision source literals. Figures/colors are approximate;
computed result entries and arithmetic evidence are exact. Wrong dimensions,
ragged rows, invalid numbers and unsupported syntax are rejected without
guessing. No dependency, API, billing, device permission or account change.

Notebook snapshots preserve original input and canonical edited operation,
not claimed outputs. Decoding revalidates and recomputes. Saved library
reopens exact inputs; reports include bounded evidence (labelled excerpts
if necessary), and same-shape/same-operation comparisons summarize
nonzero entry counts, not equality. User-owned archive restore validated.
Two original undergraduate worked examples lead to the interactive model.

Next: exact elimination, rank, determinant, inverse, solution classes
(unique / infinitely many / inconsistent), with explicit dimension checks.
