# Probability reliability and Brier score
Compare two supplied lists of probabilities against identical observed
binary labels. Brier = sum((p-y)^2)/n exactly, without a factor of two.
Grouping uses 2–10 equal-width intervals [i/b,(i+1)/b) except last includes 1.
Each nonempty bin records count, positive count, mean probability and
observed positive fraction. A signed gap is mean prediction minus observed
fraction. The sample-weighted mean absolute gap (binned ECE) is
sum(n_bin/n * abs(gap_bin)); empty bins have no rate, mean or gap.
The reliability diagram plots the actual nonempty bin means without
interpolating. Marker size conveys sample count; equality diagonal
is an empirical reference, not proof about future cases.
The two eight-row forecasts 1/4,3/4 vs 1/20,19/20 (four of each)
on labels 0,0,0,1,0,1,1,1 share AUC 3/4, AP 11/16 and accuracy
3/4 at threshold 1/2. Brier scores differ: 3/16 and 91/400.
B is overconfident on these fictional rows. Brier combines probability
quality aspects and does not isolate calibration; binned gap depends on
bin choice and finite sample. No calibration mapping, training or
real-student data is inferred. ROC/PR uses the existing exact rank lesson.
