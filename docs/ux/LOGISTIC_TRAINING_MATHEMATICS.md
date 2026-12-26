# Introductory offline logistic regression training
One rational feature, binary actual labels, 3–80 rows, a fixed positional
training prefix containing both classes and varying features; at least
one held-out row. Start weight and bias at zero. Training-only feature
origin (first row), relative mean offset and population standard deviation
define z=((x-origin)-offset)/scale. Exact feature differences are converted
to binary64; model training and predictions remain numerical approximations.
Logit l=wz+b, sigmoid p=1/(1+exp(-l)). Stable branches avoid exponential
overflow and BCE is softplus(l) for label 0 and softplus(-l) for label 1;
a tiny exponential tail is evaluated separately rather than rounded away.
Simultaneous batch gradients mean((p-y)z) and mean(p-y) update both
parameters; only training rows influence updates, scaling, and loss curve.
The rate is bounded (0,1], steps 0–200. No optimizer early stops using
held-out data. Compare training and held-out loss and exact confusion
counts. Classify by comparing logit to log(t/(1-t)) for 0<t<1, with
inclusive tie convention. For finite logits, t=0 predicts every row positive,
t=1 every row negative even if a displayed sigmoid rounds to 0 or 1.
Threshold change leaves weights and BCE unchanged. Settings regenerate
deterministic training at the chosen iteration; model weights are not
external or user data transmitted. This is not calibrated or real-world
generalization evidence. Positional splits are visible and adjustable.
