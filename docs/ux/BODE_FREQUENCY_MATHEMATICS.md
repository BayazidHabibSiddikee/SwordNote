# Stage 112 — complex frequency response
A general offline educational transfer H(s)=N(s)/D(s), proper with orders
0–8. Written example: Bode: [1] / [0.1,1]; min=0.1; max=1000; probe=10.
Coefficients descend in powers of s. Decimal/scientific input is converted
directly to exact rational numbers; the earlier Routh worksheet now shares
this parser. Old canonical snapshots retain their saved values.

At s=jω, exact rational Horner substitution uses (a+jb)jω=−bω+jaω;
complex division uses the squared denominator norm. Magnitude, log gain
20 log10|H| and principal angle are numeric approximations of the exact
complex value. ω is rad/s, f=ω/(2π) is Hz. Probe may be zero; the logarithmic
axis requires positive bounds and a range ratio of at least 1.000001. Zero magnitude gives −∞ dB and undefined
phase; a pole is undefined, not a finite measurement.

The RC low-pass example with R=1 kΩ and C=100 µF yields τ=0.1 s and
H(j10)=1/(1+j)=0.5−0.5j, −3.0103 dB, −45°. This links the time-domain
charging example to the same corner in frequency. An ideal integrator,
all-pass, imaginary-axis pole and removable singularity provide additional
original examples. Exact common factors are retained in the original model
and canceled only for the plotted external transfer. At an original
singularity the reduced continuation is labeled separately.

The two curves use 121 log-spaced exact decimal sample frequencies.
For nonzero ω, numerator or denominator vanishing requires common roots
of the even and odd real polynomials in t=ω². Exact polynomial GCD and
square-free Sturm variations mark any affected interval, including roots
not present in the samples, with a gap. Principal phase wraps are also
broken; optional sampled unwrap resets after singular gaps. Narrow peaks
and rapid phase rotation between samples may be missed. This is not a
certificate of no crossover, a gain/phase margin, Nyquist criterion or
internal stability. Bounds and rational-intermediate guards can reject
extreme requests. Saving stores original source and canonical edited
inputs, never sampled outputs. Reopen recalculates.

Stage 113 adds independently calculated exact crossover equations and classifications; see FREQUENCY_CROSSOVER_MATHEMATICS.md. Sampled curves alone remain insufficient to infer counts or margins.
