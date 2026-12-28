# Exact ridge regression and validation selection
Input paired rational one-dimensional features and responses, with an
explicit training prefix, contiguous validation group and remaining
final test group. Training features must vary for the ordinary least-squares
reference. Candidate λ values are distinct, increasing, nonnegative and
start with zero. Minimize training mean squared error + λ w², with
unpenalized intercept. Centered population moments over training only
give w=Cov(x,y)/(Var(x)+λ), b=mean(y)-w*mean(x).
The lesson is exact rational arithmetic; charts are numeric projections.
Feature units affect the penalty (no standardization is implied).
Each candidate displays training error, penalty, objective, validation
error and slope magnitude. Choose minimum validation MSE, ties choose
smaller λ in the sorted list. Browsing does not change that choice.
Only the fixed validation choice is evaluated on final test when revealed;
test error is never used for selection or plotted as a candidate sweep.
The source text is visible, so the exercise demonstrates algorithmic
separation, not a blinded benchmark. Changing setup after inspecting its
test data may overfit; do not present that test as independent evidence.
Ridge may improve or worsen generalization. No causal/research claims.
