# Stage 103 — vector foundations before matrix algebra

## Supported dimensionality and learning operations

The real local vector worksheet accepts two explicitly supplied,
equal-length vectors with **2 to 512 components**, so a student can
experiment with feature arrays or parameter vectors substantially larger
than 3D, including the size of SwordNote's 310-parameter teaching hint
model. This bound is for a mobile educational worksheet, not a claim of
large neural-network training or tensor computation.

Examples (parentheses and square brackets are both supported):

- `Vectors (3,4) - (-1,2)`
- `Vectors (1,2,3) cross (4,-1,2)`
- `Vectors [1,2,3,4,5,6] dot [6,5,4,3,2,1]`
- `Vectors [1,2,3,4] line [4,3,2,1]; k=2`

The operation selector shows addition/subtraction, scalar multiplication,
affine-line point A+kB, dot product, cross product (2D signed normal or 3D
right-handed normal only), angle/cosine similarity and projection. The
results also include Euclidean norms, unit vectors, distance, signed
scalar projection and orthogonal rejection. N-dimensional angle and
cosine use every coordinate. The affine line degenerates to a point when
B is zero; a zero norm makes direction, angle, cosine or projection
undefined as mathematically appropriate. Projection onto nonzero B is
valid even if A is zero.

Input numbers are bounded finite decimals or scientific notation (and
Bangla digits); no inferred physical units. Compensated sums reduce
cancellation; higher-dimensional angles use the normalized half-angle
identity rather than acos alone near parallel/opposite vectors.
Calculations use double precision, not arbitrary-precision symbolic
algebra. Cross product is intentionally not generalized beyond three
dimensions in this introductory worksheet.

## Honest higher-dimensional visualization

A 2D worksheet draws Cartesian arrows to common scale. Spatial vectors
can use an isometric orthographic view or a selected coordinate plane;
the 3D cross arrow represents its direction scaled for visibility rather
than the magnitude, whose actual components are reported separately.

For 4–512 dimensions:

- Choose any two distinct 1-based coordinate indices for a plane
  projection, with the output for the selected operation.
- A component plot draws all coordinates of A, B and the selected
  vector result on a common vertical numerical scale; connecting lines
  are a visual guide between discrete indices, not continuous data.
- A coordinate probe exposes actual values of A, B, sums, differences,
  scalar and affine-line results, unit directions, projection/rejection
  at the selected index. Entire arrays remain editable; lengthy result
  and report lists display an explicitly labeled preview.

Projections can distort distances and angles and cannot represent a
complete higher-dimensional geometry. Metrics always use the full
vector, not its projected components. This is deliberately more honest
than drawing an invented 4D shape. All drawing and calculations are
local and bounded; it is not a trained dimensionality-reduction model.

## Study preservation

Legacy v1 two-dimensional additive snapshots remain compatible.
Expanded v2 snapshots preserve exact round-trip component strings,
dimension, selected operation, scalar and original written source.
Coordinate-view axes and component probes are transient view settings.
There are guarded limits of 32,768 source characters and 65,536
serialized vector characters; other study families retain their
individual stricter decoder limits. The existing archive's overall
16 MiB limit remains enforced. Long vector paste uses non-truncating
input validation. Archive restore, owner-scoped pin storage, library
search and reports accept the expanded format. High-dimensional
comparison is deliberately a summary using all coordinates and only
compatible dimensions; no huge component-delta table.

## Independent checks

Reference 3D cross of (1,2,3) and (4,-1,2) is (7,10,-9), with zero dot
against both original vectors. For A=(1,2,3,4,5,6) and B=(6,5,4,3,2,1),
the dot is 56, squared norms are 91 each and cosine similarity is 56/91.
Tests also check projection/rejection identities, the affine line,
opposite/perpendicular/near-parallel/zero vectors, component bounds,
512-dimensional data persistence, and a real 310-component composer
paste, component plot, axis selection and exact-index probe. Legacy 2D
workflows remain part of the regression suite.

The college question bank includes original cross-product and ML
feature-vector similarity examples linked to the working models.

Next: vector span, basis and independence if needed for learning; then
matrix transformations and linear systems. No research-grade tensor
engine, no paid inference, chemistry expansion, APK or main merge.
