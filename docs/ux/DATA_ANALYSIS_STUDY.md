# Stage 28 — paired observations across subjects

Text to visualize supports `Data: (1, 2), (2, 4), (3, 6), (4, 7)` from typed text or an exact recognized line. Edit the pairs, label both axes including units, inspect the original observation order, toggle the least-squares line, and reset to the original text. Duplicate observations are retained, including repeated x values. The plot uses observed pairs, and the fit line is restricted to the observed x range. Padded axes include both data and visible fit. No values are fabricated.

The fit uses centered sums: b = sum((x−meanX)(y−meanY))/sum((x−meanX)^2); a = meanY−b meanX. R² is squared Pearson correlation for a nonconstant response, with rounding bounded to [0,1]. Constant x gives no fit; constant y gives slope zero and undefined R². For (1,2),(2,4),(3,6), slope=2, intercept=0, R²=1. Input supports finite values from 10⁻⁹ to 10⁹ in magnitude, or zero; strict syntax, 2–80 points, 4096 characters in the worksheet (512 in the composer). Reject unsupported syntax rather than extracting partial data.

This is a descriptive study tool, not causal inference, extrapolation, a significance test or an error model. It is local and transient; notebook source is unchanged. No new dependencies, paid API, APK or release.
