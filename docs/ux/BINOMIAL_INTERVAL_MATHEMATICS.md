# Equal-tailed binomial confidence intervals
For a fixed sample of n independent Bernoulli trials sharing probability p,
observe k successes. Use q=(1-confidence)/2. The lower endpoint is zero
when k=0, otherwise solves P_p(X>=k)=q. The upper endpoint is one when k=n,
otherwise solves P_p(X<=k)=q. Monotonicity gives exact dyadic root brackets
at resolution 2^-40; approximate displayed midpoint is not an exact root.
For rational probe a/b, each mass has integer numerator C(n,j)a^j(b-a)^(n-j)
and denominator b^n. Include an outcome interval when both relevant inclusive
tails are at least q (with the zero/all-success boundary exceptions).
Repeated-sampling coverage is the sum of masses of included outcome intervals;
it is at least nominal confidence, not the probability of the fixed parameter
given this particular observed sample. A probe is hypothetical, not fitted.
The chart and exact table expose discretization and conservatism. Bounds:
1<=n<=60; rational confidence and probe with at most 12 digits per part.
No independent trials claim is made for real observations or adaptive stopping.
