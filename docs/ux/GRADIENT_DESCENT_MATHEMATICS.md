# Exact fixed-rate gradient descent
For one or two coordinates, L(x)=½ sum a_i (x_i-c_i)^2 with a_i≥0.
Gradient g_i=a_i(x_i-c_i). Fixed learning rate α≥0 gives
x_i(k+1)=x_i(k)-αg_i(k), or error e_i(k+1)=(1-αa_i)e_i(k).
For an initially nonzero error and positive curvature, 0<αa_i<2
contracts, αa_i=1 reaches zero in one step, αa_i=2 gives a two-cycle,
αa_i>2 diverges, α=0 freezes. Already stationary and zero-curvature
directions stay fixed regardless of step; the latter make the minimum
nonunique. The all-positive-axis contraction bound 0<α<2/max(a_i)
is sufficient, while actual start-dependent behavior is also shown.
Every iteration and objective is computed exactly with rational arithmetic;
positions and losses in charts are approximate numeric projections.
Limits: one or two coordinates, 1–20 updates, six-digit rational parts,
absolute input magnitude at most 1000. Larger requests are rejected rather
than rounded or truncated. This classroom quadratic does not imply
convergence guarantees for arbitrary neural-network objectives.
