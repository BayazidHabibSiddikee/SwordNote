# Regression numerical precision
Data studies store bounded binary64 observations, not exact decimal
arithmetic. Distinct decimal tokens which map to an identical coordinate
are rejected before parsing normalized CSV or paired data; equivalent
spellings and actual duplicate rows are retained. Original text is
preserved, and coordinate labels use shortest round-trip formatting.
Scatter plots use offsets relative to a displayed origin on each axis;
the least-squares fit uses its centered expression, avoiding loss of
small differences when adding a large fitted response origin.
The introductory gradient lesson standardizes training x as
((x-originX)-meanOffset)/scaleX. For training y tightly clustered far from
zero (max deviation from first row < abs(first y)/1024), that first y is
the response origin. Otherwise the origin is zero, preserving the
ordinary zero-output lesson. Scale by the maximum absolute training
response offset, or one when zero. Zero scaled weights initially predict
the response origin. Residuals and losses use centered coordinates, so
subtracting rounded displayed absolute predictions may differ.
The analytical reference uses only the same training prefix and never
updates the gradient model. Held-out rows are evaluation examples only;
the split is positional, not a claim of representative sampling.
The shifted four-row example has training slope 2, initial held-out loss
36, after one step at 0.1 held-out response offset 1.2 and MSE 23.04.
No claim of arbitrary precision or performance on real unseen examples.
