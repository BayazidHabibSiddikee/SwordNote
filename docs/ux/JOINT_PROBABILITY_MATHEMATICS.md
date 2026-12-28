# Stage 124 — Exact joint probability and covariance

Numeric discrete supports X and Y, each with 1–6 distinct values, rows
represent X and columns Y. An exact rational probability table must
sum to exactly one and be nonnegative. A separately selected integer
count table must have positive total; normalize counts to empirical
relative frequencies. Never silently repair a non-normalized probability
table or label observed frequencies as known population probabilities.
Cell indices are one-based in the written request.

Marginals are exact sums of rows and columns. At a selected cell, compare
p(x,y) with p_X(x)p_Y(y). Independence tests the identity at every cell.
Conditional distributions divide by the selected row or column marginal
only when positive; zero evidence gives undefined, not zero. Both directions
are explicit. The heatmap uses probability shade on a fixed [0,1] scale,
and marginal/conditional bars retain exact numeric values.

Compute E[X], E[Y], E[XY], variance as centered squared expectation,
covariance as centered product expectation; independently verify
Cov=E[XY]−E[X]E[Y] and Cov²≤Var(X)Var(Y) exactly. Correlation normalizes
by sqrt(Var(X)Var(Y)), numeric display approximate, undefined for zero
variance. Do not interpret zero covariance as independence. For X uniform
on −1,0,1 and Y=X², covariance is zero but conditioning on X=0 gives
P(Y=0|X=0)=1≠P(Y=0)=1/3. Variance is a distribution moment, not
the sample n−1 estimator.

Request example: Joint: X=[0,1]; Y=[0,1]; p=[[1/2,0],[0,1/2]]; cell=(2,2)
Original counts/probabilities, source, and exact edited selection survive saved
studies. No statistical inference or arbitrarily large contingency tables claimed.
