# Matrix elimination (Stage 106)

A follow-up to the bounded matrix workbench, operating entirely offline.
Study matrices with 1–8 rows and columns. Use written syntax:

* `Eliminate: [[2,1],[1,-1]] -> [7,2]`: unique solution (3,1), determinant −3.
* `Eliminate: [[1,2,3],[2,4,6]] -> [4,8]`: infinitely many solutions,
  particular (4,0,0), free directions (−2,1,0) and (−3,0,1).
* `Eliminate: [[1,2],[2,4]] -> [3,7]`: inconsistent, rank(A)=1 and
  rank([A|b])=2.
* `Eliminate: [[2,1],[1,1]]`: determinant 1, inverse [[1,−1],[−1,2]].

Analyze A directly from the preceding matrix workbench or enter a request
in the notebook visualizer. Matrix-only mode does not guess a right-hand
side from an earlier multiplication. Edit A and the optional b column,
then calculate. Stale values are cleared, including the save action.

The algorithm uses deterministic exact Gauss–Jordan row swaps, pivot
normalization and row elimination over rational values derived from
canonical stored decimals. The step viewer retains original and
intermediate row states. For square matrix-only mode an identity block
tracks the transformation; for a singular A that block is not called an
inverse. Rank and augmented rank are distinguished, pivot/free columns
shown, determinant accounts for swaps and original pivots, nullity obeys
rank-nullity, and inverse exists only for square full-rank matrices. Exact
particular solutions and null vectors are verified against the original
matrix; inverse columns are independently checked by A·A⁻¹ = I.
No tolerance turns a nonzero decimal pivot into zero.

For two unknowns, plot actual equation lines on a common approximate
coordinate plane, with one computed solution marked when present.
A zero-coefficient row is explicitly all points or impossible. Exact
classification is independent of pixel resolution; near-coincident
lines may look identical. For other dimensions use coordinate matrices
and null-space basis rather than inventing geometry.

Snapshot stores only the original request and canonical edited input,
recomputes on decode, and keeps owner-scoped archive/report workflows.
Report excerpts stay bounded. Compatible comparisons show rank summaries,
not claims of equal solutions. Introduces four original college
worked examples linked to the actual worksheet, with free-variable and
inverse cases. No network, new dependency, APK or main merge.
