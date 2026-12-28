# Stage 23 — vector study across mathematics and physics

Open Text to visualize and enter `Vectors (3, 4) + (-1, 2)`, or select that
exact recognized notebook line. The explicit prefix and two Cartesian
component pairs are required; unsupported expressions are never guessed.
The original source text is unchanged. The four components can be edited,
and Reset restores the original values.

One shared Cartesian scale draws A, B, A+B and the translated B arrow.
The numerical worksheet explains component addition, individual and
resultant magnitudes, directions (degrees from +x), signed planar cross
product, dot product and angle between vectors. Example: (3,4)+(-1,2)
= (2,6); magnitude sqrt(40); dot=5; signed cross=10; angle≈63.43495°.
Opposite vectors yield zero resultant with undefined direction; any zero
operand makes the between-angle undefined. The angle calculation uses
atan2(abs(cross), dot) to avoid inverse-cosine loss near 0 and 180 degrees.

Input values are finite, within ±1e6, with nonzero absolute components
at least 1e-9; reject exponent underflow, NaN, infinity, unsupported
expressions, ambiguous units and third dimensions. Display values are rounded,
not silently used for computation. All components must be in the same unit;
the tool does not infer forces, physical dimensions, or a real mechanism.
The diagram is schematic, with explicit shared scales; subpixel/zero arrows
may be invisible and numeric values remain available.

This local worksheet is transient, not a saved formula snapshot, and makes
no API calls. Device acceptance and persistent vector-study snapshots remain
future stages; no APK, main merge or release.
