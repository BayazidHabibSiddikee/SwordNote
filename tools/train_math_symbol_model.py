#!/usr/bin/env python3
"""Train a compact CPU-only glyph classifier on local BHMSDS images.

Source: https://github.com/wblachowski/bhmsds, MIT license, commit
07d208e41923b061e338c241e59daacdd2752d53.
No user ink is accessed, no dataset is checked in. See docs/recognition.
"""
from __future__ import annotations

import argparse
import base64
import json
import pathlib
import subprocess

import numpy as np
from PIL import Image
from sklearn.neural_network import MLPClassifier

SOURCE_COMMIT = "07d208e41923b061e338c241e59daacdd2752d53"
LABELS = (*map(str, range(10)), "dot", "minus", "plus", "slash", "w", "x", "y", "z")
N = 16
INNER = 14
HIDDEN = 48


def image_features(path: pathlib.Path) -> np.ndarray:
    ink = 255 - np.asarray(Image.open(path).convert("L"), dtype=np.uint8)
    ys, xs = np.where(ink >= 80)
    if len(xs) == 0:
        raise ValueError(f"Empty source image {path.name}")
    crop = Image.fromarray(ink[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    w, h = crop.size
    scale = INNER / max(w, h)
    size = (max(1, int(w*scale+.5)), max(1, int(h*scale+.5)))
    fit = crop.resize(size, resample=Image.Resampling.BOX)
    canvas = Image.new("L", (N, N))
    canvas.paste(fit, ((N-size[0])//2, (N-size[1])//2))
    return np.asarray(canvas, dtype=np.float32).flatten()/255


def load(dataset: pathlib.Path):
    commit = subprocess.check_output(["git", "-C", str(dataset), "rev-parse", "HEAD"], text=True).strip()
    if commit != SOURCE_COMMIT:
        raise ValueError(f"Source commit mismatch: {commit}")
    X, y, ids = [], [], []
    for i, label in enumerate(LABELS):
        files = sorted((dataset/"symbols").glob(f"{label}-*.png"))
        if len(files) != 1500:
            raise ValueError(f"Expected 1500 {label} samples, found {len(files)}")
        for path in files:
            X.append(image_features(path))
            y.append(i)
            ids.append(int(path.stem.rsplit("-", 1)[1]))
    return np.array(X), np.array(y), np.array(ids)


def quantize(values):
    scale = float(np.max(np.abs(values))/127) or 1
    data = np.clip(np.rint(values/scale), -127, 127).astype(np.int8)
    return data, scale


def accuracy(logits, target):
    pred = np.argmax(logits, axis=1)
    return float(np.mean(pred == target))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("dataset", type=pathlib.Path)
    parser.add_argument("--out", type=pathlib.Path, required=True)
    parser.add_argument("--report", type=pathlib.Path, required=True)
    args = parser.parse_args()
    X, y, ids = load(args.dataset)
    # Separate ID ranges, no overlap; source omits writer IDs. Do not claim
    # writer-independent accuracy or choose the model using test outcomes.
    train = ids < 1050
    validation = (ids >= 1050) & (ids < 1200)
    test = ids >= 1200
    model = MLPClassifier(hidden_layer_sizes=(HIDDEN,), activation="relu",
                          random_state=12, max_iter=24, batch_size=128,
                          learning_rate_init=.002, tol=0, n_iter_no_change=100)
    model.fit(X[train], y[train])
    q1, s1 = quantize(model.coefs_[0])
    q2, s2 = quantize(model.coefs_[1])
    b1, b2 = (np.array(b, dtype=np.float32) for b in model.intercepts_)
    # Quantized inference is tested with the exact exported values.
    logits = np.maximum(0, X @ (q1.astype(np.float32)*s1) + b1) @ (q2.astype(np.float32)*s2) + b2
    # Fixed conservative model-score gate, used by Dart. This does not
    # measure segmentation quality and is not an out-of-distribution guarantee.
    sorted_logits = np.sort(logits, axis=1)
    max_score = 1 / np.exp(logits - sorted_logits[:, -1, None]).sum(axis=1)
    accepted = (sorted_logits[:, -1] - sorted_logits[:, -2] >= 1.2) & (max_score >= .75)
    report = {
        "source_commit": SOURCE_COMMIT,
        "labels": LABELS,
        "parameter_count": int(q1.size+q2.size+b1.size+b2.size),
        "encoded_weight_bytes": int(q1.size+q2.size+b1.nbytes+b2.nbytes),
        "train": int(train.sum()),
        "validation": int(validation.sum()),
        "test": int(test.sum()),
        "train_accuracy": accuracy(logits[train],y[train]),
        "validation_accuracy": accuracy(logits[validation],y[validation]),
        "test_accuracy": accuracy(logits[test], y[test]),
        "test_top3_accuracy": float(np.mean(np.any(np.argsort(logits[test],axis=1)[:,-3:]==y[test,None],axis=1))),
        "class_accuracy": {label:accuracy(logits[test & (y==i)],y[test & (y==i)]) for i,label in enumerate(LABELS)},
        "test_score_gate_coverage": float(np.mean(accepted[test])),
        "test_score_gate_accuracy": accuracy(logits[test & accepted], y[test & accepted]),
        "validation_score_gate_coverage": float(np.mean(accepted[validation])),
        "validation_score_gate_accuracy": accuracy(logits[validation & accepted], y[validation & accepted]),
        "writer_independent": False,
    }
    args.report.write_text(json.dumps(report, indent=2)+"\n")
    encode = lambda v: base64.b64encode(v.tobytes()).decode("ascii")
    def literal(value, width=100):
        return "\n".join(f"    '{value[i:i+width]}'" for i in range(0,len(value),width))+";"
    arr = lambda x: "[" + ", ".join(f"{float(a):.12g}" for a in x) + "]"
    names = "["+", ".join(repr(x) for x in LABELS)+"]"
    content = f"""// Generated by tools/train_math_symbol_model.py. Do not edit by hand.
// Data source: wblachowski/bhmsds (MIT), 07d208e41923b061e338c241e59daacdd2752d53.
// See docs/recognition/math-symbol-model.md for provenance and limitations.
const mathSymbolLabels = {names};
const mathSymbolInputSize = {N};
const mathSymbolHiddenSize = {HIDDEN};
const mathSymbolLayer1Scale = {s1:.16g};
const mathSymbolLayer2Scale = {s2:.16g};
const mathSymbolLayer1Bias = <double>{arr(b1)};
const mathSymbolLayer2Bias = <double>{arr(b2)};
const mathSymbolLayer1Weights =
{literal(encode(q1))}
const mathSymbolLayer2Weights =
{literal(encode(q2))}
"""
    args.out.write_text(content)
    print(json.dumps(report,indent=2))


if __name__ == "__main__":
    main()
