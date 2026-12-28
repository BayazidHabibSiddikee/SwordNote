# Block diagram algebra (Stage 110)

General educational continuous-time transfer algebra, no physical controller,
actuator, device integration, or plant validation. Two proper real rational
blocks (including static gains), each order 0–4, combined order at most 8.
Coefficients are descending powers of s; exact arithmetic operates on the
canonical stored finite decimal numbers, not arbitrary-precision source
literal strings.

Written syntax:
- `Block: series [1] / [1,1]; [2] / [1,2]; probe=1`
- `Block: parallel [1] / [1,1]; [1] / [1,2]; probe=1`
- `Block: negative [2] / [1,1]; [1] / [1,2]; probe=1`
- `Block: positive [2] / [1,1]; [1] / [1]; probe=0`

For G = N_G/D_G and H = N_H/D_H:

| Topology | Signal equation | Exact transfer |
|---|---|---|
| Series | Y = H(GR) | N_G N_H / (D_G D_H) |
| Parallel sum | Y = GR + HR | (N_G D_H + N_H D_G)/(D_G D_H) |
| Negative feedback | E = R − HY; Y = GE | N_G D_H/(D_G D_H + N_G N_H) |
| Positive feedback | E = R + HY; Y = GE | N_G D_H/(D_G D_H − N_G N_H) |

The diagram shows direction of each signal, branching, summing junctions
and feedback sign. The workbench displays actual intermediate polynomial
products, the original denominator/feedback characteristic polynomial,
the exact common factor found by Euclidean rational polynomial GCD, and
the monic reduced transfer. Zero transfer reduces to 0/1. High-frequency
algebraic feedback loops are rejected if 1 ± G∞H∞ = 0, including
identically zero denominators; the system is not silently converted into
a different lower-order model.

Exact substitution at a real s evaluates G and H then composes them
independently, comparing with the reduced rational form. Direct substitution
can be undefined at a block pole even when the equivalent expression has
a finite continuation. For example (s−1)/(s²+s−2) in series with unity
reduces to 1/(s+2), but original substitution at s=1 is undefined.
The original denominator's +1 root is not discarded from the analysis.

If a denominator order is at most two, the prior exact pole analysis
reports candidate original modes or external BIBO verdict for the reduced
transfer. Higher-order stability is explicitly not determined in this
lesson. Reduced external BIBO stability is never identified with internal
stability, since given transfer blocks alone do not establish all hidden
realization states. The response lesson can be opened only if the
*unreduced* model is first/second-order strictly proper with exact common
integer scaling into supported coefficient limits, preserving candidate
original modes rather than silently opening a smaller canceled model.

Immutable notebook snapshot preserves original and canonical edited
connection, coefficient lists and probe; all derived values recompute.
Original examples cover series, parallel, both feedback signs and an
exact cancellation. The next educational stage is Routh–Hurwitz
classification for higher-order characteristic polynomials.
