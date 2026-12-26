# Exact ROC and precision–recall threshold sweeps
Start above the maximum score (a separate sentinel, not threshold 1).
At each distinct descending score include every tied observation together.
ROC metrics are false positive rate versus true positive rate, requiring
both actual classes. Exact trapezoid area across successive operating
points is checked against the independent pair-rank identity:
(correctly ordered positive-negative pairs + half the tied pairs)/(P*N).
The straight segments are a plotting and area convention, not extra
attainable thresholds. Precision–recall requires actual positives.
Precision at the above-maximum sentinel is undefined: no predicted positives.
AP is the exact sum of recall increments times precision after each group
enters. The PR steps visualize this sum; no invented sentinel precision dot
or trapezoidal PR area is used. With no negatives, ROC AUC is undefined but
AP=1 for a nonempty all-positive dataset. With no positives both are undefined.
Score order, counts, metrics and selected operating point survive saved
studies. Scores are supplied, not assumed calibrated probabilities.
