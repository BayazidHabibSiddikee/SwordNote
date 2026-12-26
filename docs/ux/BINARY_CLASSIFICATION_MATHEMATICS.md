# Binary classification and confusion counts
The worksheet evaluates supplied rational scores s in [0,1] paired with
known binary labels. Predict 1 if s>=threshold, otherwise 0. Equality is
included, so tied scores cannot be split by changing row order. At
threshold 1, score 1 remains positive; at threshold 0, every row is positive.
TP and TN are correct positive/negative predictions, FP and FN are
incorrect positive/negative predictions. All counts use original rows.
Accuracy=(TP+TN)/n; precision=TP/(TP+FP); recall=TP/(TP+FN);
specificity=TN/(TN+FP); FPR=FP/(FP+TN); F1=2TP/(2TP+FP+FN).
Balanced accuracy=(recall+specificity)/2 when both classes have
observations. An undefined denominator is explicitly unavailable, not
zero or one. Exact rational comparison and original counts drive the
plot, table, reports and saved studies; percentages are approximations.
The supplied scores are not assumed calibrated. No model is trained,
no actual held-out accuracy is claimed, and threshold selection using
evaluation data can overfit that data. ROC/PR and learning follow later.
