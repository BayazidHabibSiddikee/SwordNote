#!/usr/bin/env python3
"""Train SwordNote's small offline numeric mistake classifier.

Generated practice data contains no student records. The model ranks coaching
strategies; it never evaluates, grades or generates a mathematical solution.
Training requires NumPy (not an app dependency). Evaluation and feature
extraction below also work with the Python standard library.
"""
import argparse
import json
import math
import random
from collections import Counter
from pathlib import Path

CLASSES = ("sign", "reorder", "reciprocal", "scale", "precision", "recalculate")
INPUTS = 12
HIDDEN = 16
SEED = 43171
MARGIN = 0.65
ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "lib/features/science_lab/hint_model_weights.dart"
REPORT = ROOT / "docs/ux/HINT_MODEL_EVALUATION.json"


def features(actual, target):
    """Same bounded feature schema as Dart; first mismatched ordered field."""
    i = next(i for i, (a, t) in enumerate(zip(actual, target)) if a != t)
    a, t = float(actual[i]), float(target[i])
    def similarity(x, y):
        return 1 / (1 + 20 * abs(x - y) / max(abs(x), abs(y), 1e-12))
    if a and t:
        r = math.log(abs(a)) - math.log(abs(t))
        reciprocal = math.exp(-3 * abs(math.log(abs(a)) + math.log(abs(t))))
        factor2 = math.exp(-6 * abs(abs(r) - math.log(2)))
        factor10 = math.exp(-6 * abs(abs(r) - math.log(10)))
        same_magnitude = math.exp(-4 * abs(r))
    else:
        r = reciprocal = factor2 = factor10 = same_magnitude = 0.0
    others = [j for j in range(len(target)) if j != i and target[j] != target[i]]
    cross = max((similarity(a, target[j]) for j in others), default=0.0)
    mutual = max((similarity(a, target[j]) * similarity(actual[j], t)
                  for j in others), default=0.0)
    return [
        -1.0 if a * t < 0 else 1.0 if a * t > 0 else 0.0,
        max(-1.0, min(1.0, r / 4)),
        same_magnitude, reciprocal, factor2, factor10, cross, mutual,
        similarity(a, t), float(a == 0), float(t == 0), (len(target)-1)/2,
    ]


def dataset(split, size_per_class):
    """Separate seeds, number families and rounding formats across splits.

    Train: integer and decimal hundredth values. Validation: uncommon
    rational denominators. Test: unseen rational denominators, larger/smaller
    scales, and different rounding noise. Labels describe the injected
    misconception; observational ambiguities remain, rather than being
    silently discarded to inflate the score.
    """
    if split not in ("train", "validation", "test"):
        raise ValueError(split)
    rng = random.Random(SEED + {"train": 0, "validation": 1, "test": 2}[split])
    def value(nonzero=False):
        if not nonzero and rng.random() < 0.08:
            return 0.0
        sign = rng.choice((-1, 1))
        if split == "train":
            return sign * rng.randint(1, 999) / rng.choice((1, 10, 100))
        if split == "validation":
            return sign * rng.randint(1, 399) / rng.choice((3, 7, 13, 29))
        return sign * rng.randint(1, 997) / rng.choice((11, 17, 31, 101, 1009))
    rows = []
    for label in CLASSES:
        for _ in range(size_per_class):
            length = rng.choice((1, 2, 3)) if label != "reorder" else rng.choice((2, 3))
            target = [value() for _ in range(length)]
            i = rng.randrange(length)
            t = target[i] = value(nonzero=True)
            actual = list(target)
            if label == "sign":
                actual[i] = -t
            elif label == "reorder":
                j = rng.choice([k for k in range(length) if k != i])
                while target[j] == t:
                    target[j] = value()
                actual = list(target)
                actual[i], actual[j] = actual[j], actual[i]
            elif label == "reciprocal":
                while abs(t) == 1:
                    t = target[i] = value(nonzero=True)
                actual[i] = 1 / t
            elif label == "scale":
                actual[i] = t * rng.choice((.5, 2, .1, 10))
            elif label == "precision":
                magnitude = rng.uniform(.0001, .025 if split == "test" else .018)
                actual[i] = t * (1 + rng.choice((-1, 1)) * magnitude)
            else:
                # Distinct arithmetic blunders, including zeros and a few
                # accidental near-misses. No class is removed after training.
                if rng.random() < .15:
                    actual[i] = 0
                else:
                    actual[i] = t + rng.choice((-1, 1)) * abs(t) * rng.uniform(.07, 3.5)
            rows.append((features(actual, target), CLASSES.index(label)))
    rng.shuffle(rows)
    return rows


def infer(x, params):
    w1,b1,w2,b2,s1,s2 = (params[k] for k in ("w1","b1","w2","b2","s1","s2"))
    hidden = [max(0.0, s1 * (b1[j] + sum(x[i]*w1[i*HIDDEN+j] for i in range(INPUTS)))) for j in range(HIDDEN)]
    return [s2*(b2[k]+sum(hidden[j]*w2[j*len(CLASSES)+k] for j in range(HIDDEN))) for k in range(len(CLASSES))]


def evaluate(rows, params):
    confusion = [[0]*len(CLASSES) for _ in CLASSES]
    decided = correct_decided = correct = 0
    for x, truth in rows:
        logits = infer(x,params)
        first, second, *_ = sorted(range(len(CLASSES)), key=lambda k: -logits[k])
        confusion[truth][first] += 1
        correct += first == truth
        if logits[first]-logits[second] >= MARGIN:
            decided += 1
            correct_decided += first == truth
    return {
        "samples":len(rows), "correct":correct, "accuracy":round(correct/len(rows),6),
        "majority_baseline":round(max(Counter(y for _,y in rows).values())/len(rows),6),
        "margin_accepted":decided, "margin_correct":correct_decided,
        "margin_accuracy":round(correct_decided/max(decided,1),6),
        "confusion":confusion,
    }


def train():
    import numpy as np
    rng = np.random.default_rng(SEED)
    train_rows = dataset("train",1100)
    validation_rows = dataset("validation",240)
    x = np.array([a for a,_ in train_rows],dtype=np.float64)
    y = np.array([b for _,b in train_rows])
    n = len(CLASSES)
    w1 = rng.normal(0,.22,(INPUTS,HIDDEN))
    b1 = np.zeros(HIDDEN)
    w2 = rng.normal(0,.22,(HIDDEN,n))
    b2 = np.zeros(n)
    # Adam, seeded mini-batches; no validation/test samples updated weights.
    arrays = [w1,b1,w2,b2]
    moments = [np.zeros_like(a) for a in arrays]
    velocities = [np.zeros_like(a) for a in arrays]
    step = 0
    def quantize():
        def layer(w,b):
            scale = max(float(np.max(np.abs(w))),float(np.max(np.abs(b))),1e-9)/127
            return (np.rint(w/scale).astype(int).ravel().tolist(),
                    np.rint(b/scale).astype(int).ravel().tolist(),float(scale))
        a,b,s1 = layer(w1,b1)
        c,d,s2 = layer(w2,b2)
        return dict(w1=a,b1=b,w2=c,b2=d,s1=s1,s2=s2)
    best = None
    for epoch in range(100):
        order = rng.permutation(len(x))
        for offset in range(0,len(x),128):
            ii = order[offset:offset+128]
            xx = x[ii]
            h = np.maximum(0,xx@w1+b1)
            z = h@w2+b2
            ez = np.exp(z-z.max(axis=1,keepdims=True))
            dz = ez/ez.sum(axis=1,keepdims=True)
            dz[np.arange(len(ii)),y[ii]] -= 1
            dz /= len(ii)
            dh = (dz@w2.T)*(h>0)
            grads = [xx.T@dh,dh.sum(axis=0),h.T@dz,dz.sum(axis=0)]
            step += 1
            for p,m,v,g in zip(arrays,moments,velocities,grads):
                m[:] = .9*m+.1*g
                v[:] = .999*v+.001*g*g
                p[:] -= .012*(m/(1-.9**step))/(np.sqrt(v/(1-.999**step))+1e-8)
        if epoch % 10 == 9:
            params = quantize()
            metrics = evaluate(validation_rows,params)
            if best is None or metrics["correct"] > best[0]:
                best = (metrics["correct"],epoch+1,params,metrics)
    _,epoch,params,val = best
    test = evaluate(dataset("test",300),params)
    report = {"version":1,"seed":SEED,"architecture":[INPUTS,HIDDEN,len(CLASSES)],
              "parameters":sum(len(params[k]) for k in ("w1","b1","w2","b2")),
              "weight_precision":"signed int8, two float scale factors",
              "train_samples":len(train_rows),"selected_epoch":epoch,
              "classes":list(CLASSES),"validation":val,"held_out_test":test,
              "logit_margin_threshold":MARGIN,
              "data":"synthetic injected numeric mistakes; no real learner outcomes, no calibrated confidence"}
    return params,report


def render_dart(params,report):
    lines = ["// Generated by tools/train_hint_model.py; do not hand-edit.",
             "// Training and held-out evaluation: docs/ux/HINT_MODEL_EVALUATION.json.",
             "abstract final class HintModelWeights {",
             f"  static const int inputs = {INPUTS};",
             f"  static const int hidden = {HIDDEN};",
             f"  static const int outputs = {len(CLASSES)};",
             f"  static const int parameterCount = {report['parameters']};",
             f"  static const double margin = {MARGIN};"]
    for k in ("s1","s2"):
        lines.append(f"  static const double {k} = {params[k]:.16g};")
    for k in ("w1","b1","w2","b2"):
        lines.append(f"  static const List<int> {k} = [")
        lines.extend("    "+", ".join(map(str,params[k][i:i+16]))+"," for i in range(0,len(params[k]),16))
        lines.append("  ];")
    lines.append("}")
    return "\n".join(lines)+"\n"


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--verify",action="store_true",help="retrain and require byte-identical weights/report")
    a=parser.parse_args()
    params,report = train()
    dart=render_dart(params,report)
    j=json.dumps(report,indent=2)+"\n"
    if a.verify:
        assert OUTPUT.read_text()==dart and REPORT.read_text()==j,"retraining changed artifact"
    else:
        OUTPUT.write_text(dart)
        REPORT.write_text(j)
    print(j)


if __name__=="__main__":
    main()
